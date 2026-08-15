import 'package:anjuman_gulzar_e_qasmi/core/auth/auth_state.dart';
import 'package:anjuman_gulzar_e_qasmi/core/env/flavor.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/features/profile/data/profile_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/profile/presentation/profile_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `PRF` — what the screen must guarantee whatever the backend is doing.
///
/// The load-bearing one is the last: **sign out cannot depend on the member
/// record being readable.** A refused or slow `users/{uid}` read used to hide
/// the only exit in the app, which on a borrowed phone is somebody's session
/// left open with no way to close it.
void main() {
  late SharedPreferences prefs;

  setUp(() async {
    Env.debugReset();
    Env.init(Flavor.dev);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(Env.debugReset);

  /// A 360 dp phone made absurdly tall, so the whole list builds and the rows
  /// below the fold — sign out among them — can be asserted on.
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  MemberProfile member({
    String status = 'approved',
    String? photoUrl,
    String? displayName = 'Sayyid Kaif Abbas',
  }) => MemberProfile(
    uid: 'u1',
    displayName: displayName,
    email: 'kaif@example.com',
    phoneRaw: '90000 00123',
    phoneE164: '+919000000123',
    address: 'Bakshi Bazar, Chowk, Prayagraj 211003',
    yearOfBirth: 1991,
    photoUrl: photoUrl,
    status: status,
    role: 'member',
    createdAt: DateTime.utc(2026, 3, 9),
    fromCache: false,
  );

  Widget harness({
    required AppAuthState tier,
    required AsyncValue<MemberProfile?> record,
  }) => ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authTierProvider.overrideWith((ref) => tier),
      // The screen reads SESSION presence, not tier, to decide whether to
      // offer the way out — so the harness has to supply both. That split is
      // the whole point of the 2026-08-15 fix: a backend that cannot classify
      // a member must not be able to hide their sign-out.
      authSessionProvider.overrideWithValue(
        _FakeSession(signedIn: tier != AppAuthState.unauthenticated),
      ),
      authStateProvider.overrideWith((ref) => Stream<AppAuthState>.value(tier)),
      myProfileProvider.overrideWith(
        (ref) => record.when(
          data: (v) => Stream<MemberProfile?>.value(v),
          loading: () => const Stream<MemberProfile?>.empty(),
          error: (e, s) => Stream<MemberProfile?>.error(e),
        ),
      ),
    ],
    child: MaterialApp(
      theme: AgqTheme.dark(),
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) =>
          MotionScope(reduced: true, tier: DeviceTier.b, child: child!),
      home: const ProfileScreen(),
    ),
  );

  testWidgets('shows what the committee holds, and says who owns each field', (
    tester,
  ) async {
    phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      harness(tier: AppAuthState.approved, record: AsyncValue.data(member())),
    );
    await tester.pump();

    expect(find.text('Sayyid Kaif Abbas'), findsWidgets);
    expect(find.text('kaif@example.com'), findsOneWidget);
    expect(find.text('90000 00123'), findsOneWidget);
    expect(find.text('1991'), findsOneWidget);
    expect(find.text(l10n.profileStatusApproved), findsOneWidget);

    // FR-230 / FR-234 — the rows the member cannot change still show, and
    // each says who to ask instead of silently refusing a tap.
    expect(find.text(l10n.profileEmailLocked), findsOneWidget);
    expect(find.text(l10n.profileFieldLocked), findsNWidgets(2));
  });

  testWidgets('a member under review sees the review chip, not an error', (
    tester,
  ) async {
    phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      harness(
        tier: AppAuthState.applicationPending,
        record: AsyncValue.data(member(status: 'pending')),
      ),
    );
    await tester.pump();

    expect(find.text(l10n.profileStatusPending), findsOneWidget);
    // Not gated: the member still under review is exactly the one who needs
    // to check what the committee received.
    expect(find.text(l10n.profileEdit), findsOneWidget);
  });

  testWidgets('the way out survives a record that never loads', (tester) async {
    phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      harness(
        tier: AppAuthState.approved,
        record: const AsyncValue<MemberProfile?>.data(null),
      ),
    );
    await tester.pump();

    expect(find.text(l10n.profileUnavailable), findsOneWidget);
    expect(
      find.text(l10n.profileSignOut),
      findsOneWidget,
      reason: 'sign out must not depend on users/{uid} being readable',
    );
  });

  testWidgets('signing out asks first, and says the record is untouched', (
    tester,
  ) async {
    phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      harness(tier: AppAuthState.approved, record: AsyncValue.data(member())),
    );
    await tester.pump();

    await tester.ensureVisible(find.text(l10n.profileSignOut));
    await tester.tap(find.text(l10n.profileSignOut));
    await tester.pumpAndSettle();

    expect(find.text(l10n.profileSignOutTitle), findsOneWidget);
    expect(find.text(l10n.profileSignOutBody), findsOneWidget);
    // The cancelling choice exists and is the calm one.
    expect(find.text(l10n.profileStay), findsOneWidget);

    await tester.tap(find.text(l10n.profileStay));
    await tester.pumpAndSettle();
    expect(find.text(l10n.profileSignOutTitle), findsNothing);
  });

  testWidgets('nobody signed in gets an invitation, not a blank screen', (
    tester,
  ) async {
    phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      harness(
        tier: AppAuthState.unauthenticated,
        record: const AsyncValue<MemberProfile?>.data(null),
      ),
    );
    await tester.pump();

    expect(find.text(l10n.profileNotSignedIn), findsOneWidget);
    expect(find.text(l10n.profileSignOut), findsNothing);
  });

  test('initials fall back sensibly across scripts and shapes', () {
    expect(member(displayName: 'Sayyid Kaif Abbas').initials, 'SK');
    expect(member(displayName: 'Kaif').initials, 'KA');
    expect(member(displayName: null).initials, '—');
    // Arabic script has no case; the mapping must simply not corrupt it.
    expect(member(displayName: 'کیف عباس').initials, 'کع');
  });
}

/// The Firebase-free half of the session seam (auth_state.dart).
class _FakeSession implements AuthSession {
  const _FakeSession({required this.signedIn});

  final bool signedIn;

  @override
  bool get isSignedIn => signedIn;

  @override
  String? get signedInEmail => signedIn ? 'kaif@example.com' : null;

  @override
  bool get accountJustCreated => false;

  @override
  Future<MembershipRecord> membershipRecord() async =>
      signedIn ? MembershipRecord.present : MembershipRecord.unknown;
}
