import 'dart:async';

import 'package:anjuman_gulzar_e_qasmi/core/auth/auth_state.dart';
import 'package:anjuman_gulzar_e_qasmi/core/l10n/app_language.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/notifications/push_controller.dart';
import 'package:anjuman_gulzar_e_qasmi/core/notifications/push_host.dart';
import 'package:anjuman_gulzar_e_qasmi/core/notifications/push_intent.dart';
import 'package:anjuman_gulzar_e_qasmi/core/notifications/push_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/nastaliq_metrics.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show
        Directionality,
        Locale,
        MaterialApp,
        MediaQuery,
        Offset,
        Scaffold,
        Size,
        TextDirection,
        TextScaler,
        ThemeMode,
        Widget;
import 'package:firebase_messaging/firebase_messaging.dart'
    show RemoteMessage, RemoteNotification;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `PushHost` — ADR-0021 D5, with no Firebase anywhere.
///
/// Two behaviours are protected:
///
///  * the SYSTEM permission dialog is requested exactly once per install —
///    on the first transition into a signed-in tier, after the shell has
///    settled — and never again: not on a later sign-in, not on a pending →
///    approved change, not on the next launch, whatever the member answered;
///  * a push that arrives while the app is open is drawn as an in-app notice
///    carrying the server text, and a tap on it parks the validated intent
///    for the shell.
class _FakePushRepository extends PushRepository {
  _FakePushRepository({this.available = true});

  final bool available;
  int requests = 0;
  PushPermission platformState = PushPermission.notAsked;
  final foreground = StreamController<PushNotice>.broadcast();

  @override
  bool get isAvailable => available;

  @override
  bool get isSignedIn => true;

  @override
  Future<PushPermission> currentPermission({required bool asked}) async =>
      available ? platformState : PushPermission.unavailable;

  @override
  Future<PushPermission> requestPermission() async {
    requests += 1;
    platformState = PushPermission.granted;
    return platformState;
  }

  @override
  Future<String?> currentToken() async => 'fake-token';

  @override
  Stream<String> get tokenRefreshes => const Stream<String>.empty();

  @override
  Future<bool> registerToken(String token) async => true;

  @override
  Future<PushIntent?> initialIntent() async => null;

  @override
  Stream<PushIntent> get openedIntents => const Stream<PushIntent>.empty();

  @override
  Stream<PushNotice> get foregroundNotices => foreground.stream;

  @override
  Future<bool> openSystemNotificationSettings() async => true;
}

/// The tier, as something a test can move.
class _Tier extends Notifier<AppAuthState> {
  _Tier(this.initial);

  final AppAuthState initial;

  @override
  AppAuthState build() => initial;

  void set(AppAuthState value) => state = value;
}

void main() {
  late SharedPreferences prefs;
  late _FakePushRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = _FakePushRepository();
  });

  tearDown(() async {
    await repo.foreground.close();
  });

  NotifierProvider<_Tier, AppAuthState> tierProvider(AppAuthState initial) =>
      NotifierProvider<_Tier, AppAuthState>(() => _Tier(initial));

  /// The real app's arrangement: PushHost inside `MaterialApp.builder`, above
  /// the navigator, under the localisations and the theme.
  Widget host({
    required NotifierProvider<_Tier, AppAuthState> tier,
    Locale locale = const Locale('en'),
    double scale = 1,
  }) => ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      pushRepositoryProvider.overrideWithValue(repo),
      authTierProvider.overrideWith((ref) => ref.watch(tier)),
    ],
    child: MaterialApp(
      themeMode: ThemeMode.dark,
      darkTheme: AgqTheme.dark(metrics: AGQNastaliqMetrics.fallback),
      localizationsDelegates: const [
        UrLatnWidgetsLocalizationsDelegate(),
        ...AppLocalizations.localizationsDelegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: MotionScope(
          reduced: true,
          tier: DeviceTier.b,
          child: PushHost(child: child!),
        ),
      ),
      home: const Scaffold(),
    ),
  );

  /// Lets the settle pause and the post-frame installation run.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(kFirstEntryAskSettle);
    await tester.pump();
  }

  group('the one permission ask (ADR-0021 D5)', () {
    testWidgets('fires once, on first ARRIVAL in the shell', (tester) async {
      final tier = tierProvider(AppAuthState.unauthenticated);
      await tester.pumpWidget(host(tier: tier));
      await settle(tester);
      expect(repo.requests, 0, reason: 'never before sign-in');

      final container = ProviderScope.containerOf(
        tester.element(find.byType(PushHost)),
      );
      container.read(tier.notifier).set(AppAuthState.applicationPending);
      await settle(tester);
      // The tier flips while the registration form is still on screen (the
      // account exists before the application is filed). That is not
      // arrival, and the once-per-install ask must not be spent there.
      expect(repo.requests, 0, reason: 'a tier flip is not arrival');

      container.read(shellArrivalProvider.notifier).bump();
      await settle(tester);

      expect(repo.requests, 1);
      expect(prefs.getBool(kPushFirstEntryAskedPref), isTrue);
      // The OS-asked flag is spent too, so `notDetermined` afterwards reads
      // as a refusal rather than as an invitation to ask again.
      expect(prefs.getBool(kPushAskedPref), isTrue);
    });

    testWidgets('never asks again in the same session', (tester) async {
      final tier = tierProvider(AppAuthState.unauthenticated);
      await tester.pumpWidget(host(tier: tier));
      await settle(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PushHost)),
      );

      container.read(tier.notifier).set(AppAuthState.applicationPending);
      container.read(shellArrivalProvider.notifier).bump();
      await settle(tester);
      expect(repo.requests, 1);

      // pending → approved is the same session getting a wider view.
      container.read(tier.notifier).set(AppAuthState.approved);
      container.read(shellArrivalProvider.notifier).bump();
      await settle(tester);
      expect(repo.requests, 1);

      // Sign out and back in: still the same install.
      container.read(tier.notifier).set(AppAuthState.unauthenticated);
      await settle(tester);
      container.read(tier.notifier).set(AppAuthState.approved);
      container.read(shellArrivalProvider.notifier).bump();
      await settle(tester);
      expect(repo.requests, 1);
    });

    testWidgets('never asks again on a later launch, even after a refusal', (
      tester,
    ) async {
      // A previous launch spent the ask and the member said no.
      await prefs.setBool(kPushFirstEntryAskedPref, true);
      await prefs.setBool(kPushAskedPref, true);
      repo.platformState = PushPermission.denied;

      final tier = tierProvider(AppAuthState.unauthenticated);
      await tester.pumpWidget(host(tier: tier));
      await settle(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PushHost)),
      );
      container.read(tier.notifier).set(AppAuthState.approved);
      await settle(tester);

      expect(repo.requests, 0, reason: 'a refusal is never nagged');
    });

    testWidgets('does not ask when the session starts already signed in '
        'and merely widens', (tester) async {
      final tier = tierProvider(AppAuthState.applicationPending);
      await tester.pumpWidget(host(tier: tier));
      await settle(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PushHost)),
      );
      container.read(tier.notifier).set(AppAuthState.approved);
      await settle(tester);

      expect(repo.requests, 0);
      // And the ask is still unspent for a genuine arrival later.
      expect(prefs.getBool(kPushFirstEntryAskedPref), isNull);
    });

    testWidgets('spends nothing when there is no messaging platform', (
      tester,
    ) async {
      repo = _FakePushRepository(available: false);
      final tier = tierProvider(AppAuthState.unauthenticated);
      await tester.pumpWidget(host(tier: tier));
      await settle(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PushHost)),
      );
      container.read(tier.notifier).set(AppAuthState.approved);
      await settle(tester);

      expect(repo.requests, 0);
      expect(prefs.getBool(kPushFirstEntryAskedPref), isNull);
      expect(prefs.getBool(kPushAskedPref), isNull);
    });
  });

  group('the foreground notice', () {
    const notice = PushNotice(
      intent: PushIntent(
        type: PushType.announcement,
        route: '/announcements/An1',
        refId: 'An1',
      ),
      title: 'Juloos route change',
      body: 'The 10 Muharram juloos will proceed via Bakshi Bazar.',
    );

    testWidgets('draws the server text and parks the intent on tap', (
      tester,
    ) async {
      final tier = tierProvider(AppAuthState.approved);
      await tester.pumpWidget(host(tier: tier));
      await settle(tester);

      repo.foreground.add(notice);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text(notice.title), findsOneWidget);
      expect(find.text(notice.body!), findsOneWidget);

      await tester.tap(find.text(notice.title));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(PushHost)),
      );
      expect(container.read(pendingPushIntentProvider), notice.intent);
      expect(find.text(notice.title), findsNothing);
    });

    testWidgets('withdraws on its own after the dwell', (tester) async {
      final tier = tierProvider(AppAuthState.approved);
      await tester.pumpWidget(host(tier: tier));
      await settle(tester);

      repo.foreground.add(notice);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text(notice.title), findsOneWidget);

      await tester.pump(kForegroundNoticeDwell);
      await tester.pumpAndSettle();
      expect(find.text(notice.title), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PushHost)),
      );
      expect(container.read(pendingPushIntentProvider), isNull);
    });

    testWidgets('a swipe up dismisses without navigating', (tester) async {
      final tier = tierProvider(AppAuthState.approved);
      await tester.pumpWidget(host(tier: tier));
      await settle(tester);

      repo.foreground.add(notice);
      await tester.pump();
      await tester.pumpAndSettle();

      await tester.fling(find.text(notice.title), const Offset(0, -300), 1000);
      await tester.pumpAndSettle();

      expect(find.text(notice.title), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PushHost)),
      );
      expect(container.read(pendingPushIntentProvider), isNull);
    });

    testWidgets('lays out in Urdu at 200 percent without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final tier = tierProvider(AppAuthState.approved);
      await tester.pumpWidget(
        host(tier: tier, locale: const Locale('ur'), scale: 2),
      );
      await settle(tester);

      repo.foreground.add(
        const PushNotice(
          intent: PushIntent(
            type: PushType.event,
            route: '/events/Ev1',
            refId: 'Ev1',
          ),
          title: 'مجلسِ شبِ عاشور',
          body: 'امام بارگاہ گلزار قاسمی، چوک — دس محرم کی رات، بعد نمازِ عشاء',
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('مجلسِ شبِ عاشور'), findsOneWidget);
      // The Urdu title is RTL inside an Urdu UI.
      final direction = tester
          .widget<Directionality>(
            find
                .ancestor(
                  of: find.text('مجلسِ شبِ عاشور'),
                  matching: find.byType(Directionality),
                )
                .first,
          )
          .textDirection;
      expect(direction, TextDirection.rtl);
    });
  });

  group('PushRepository.noticeOf', () {
    test('carries the notification block over a validated intent', () {
      final notice = PushRepository.noticeOf(
        const RemoteMessage(
          data: {
            'type': 'announcement',
            'refId': 'An1',
            'route': '/announcements/An1',
          },
          notification: RemoteNotification(
            title: 'Juloos route change',
            body: 'Via Bakshi Bazar.',
          ),
        ),
      );
      expect(notice?.title, 'Juloos route change');
      expect(notice?.body, 'Via Bakshi Bazar.');
      expect(notice?.intent.route, '/announcements/An1');
    });

    test('is nothing for a data-only message or an unknown payload', () {
      // No title: a silent push, nothing to draw.
      expect(
        PushRepository.noticeOf(
          const RemoteMessage(data: {'type': 'announcement', 'refId': 'An1'}),
        ),
        isNull,
      );
      // A payload the whitelist refuses never reaches the screen at all.
      expect(
        PushRepository.noticeOf(
          const RemoteMessage(
            data: {'type': 'promo', 'refId': 'x'},
            notification: RemoteNotification(title: 'Buy now'),
          ),
        ),
        isNull,
      );
    });
  });
}
