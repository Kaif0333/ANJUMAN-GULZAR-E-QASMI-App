import 'dart:async';

import 'package:anjuman_gulzar_e_qasmi/app/app.dart';
import 'package:anjuman_gulzar_e_qasmi/core/auth/auth_state.dart';
import 'package:anjuman_gulzar_e_qasmi/core/env/flavor.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/features/auth/data/auth_form_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/auth/presentation/auth_screens.dart';
import 'package:anjuman_gulzar_e_qasmi/features/shell/presentation/app_shell.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/nastaliq_metrics.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show Locale, MaterialApp, Size, TextFormField, ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The three ways a membership application can go missing, and the one way it
/// must never be reported as missing when it is not.
///
/// All of this exists because of one asymmetry: `AuthRepository.resolveState`
/// answers `applicationPending` when `users/{uid}` is MISSING, which is
/// character-for-character what a genuinely pending member looks like. So an
/// orphaned account — created, then interrupted before the application was
/// filed — is invisible from the tier alone, and the member sits waiting on a
/// decision about a form the committee never received.
void main() {
  late SharedPreferences prefs;
  late AppLocalizations l10n;

  setUp(() async {
    Env.debugReset();
    Env.init(Flavor.dev);
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  tearDown(Env.debugReset);

  Future<void> withPrefs(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    prefs = await SharedPreferences.getInstance();
  }

  // ───────────────────────────────────────────────────────────────────────────
  // The splash gate
  // ───────────────────────────────────────────────────────────────────────────

  group('the returning-member gate', () {
    late StreamController<AppAuthState> auth;
    late _FakeSession session;

    setUp(() {
      // Single-subscription, deliberately: it BUFFERS the tier emitted before
      // the provider attaches, which is exactly the cold-launch ordering.
      auth = StreamController<AppAuthState>();
      session = _FakeSession();
    });

    tearDown(() => auth.close());

    Future<void> launch(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authStateProvider.overrideWith((ref) => auth.stream),
            authSessionProvider.overrideWithValue(session),
          ],
          child: const AgqApp(),
        ),
      );
      // The splash holds for 1800 ms and hands off with a 420 ms fade. The
      // shell owns live tickers, so this is bounded pumping rather than
      // pumpAndSettle, which would never return once inside it.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    testWidgets('an orphaned account is sent back to registration, not left '
        'sitting in a pending shell', (tester) async {
      // No local flag at all — the member reinstalled, or cleared the app
      // data, or is signing in on a second phone. This is exactly the case
      // shared_preferences alone can never see.
      await withPrefs({'onboardingSeen': true});
      session
        ..record = MembershipRecord.absent
        ..email = 'kaif@example.com';
      auth.add(AppAuthState.applicationPending);

      await launch(tester);

      expect(
        find.byType(RegisterScreen),
        findsOneWidget,
        reason:
            'users/{uid} is absent, so the committee never received this '
            'application (FR-013) — the shell would be a permanent wait',
      );
      expect(find.byType(AppShell), findsNothing);
      expect(
        find.text('kaif@example.com'),
        findsOneWidget,
        reason: 'FR-013 pre-fills the recovery form from Auth',
      );
    });

    testWidgets('the record on the server outranks a stale local flag', (
      tester,
    ) async {
      // The flag survived a failed submit whose retry actually succeeded — or
      // was written by the defect this suite also covers below. Either way the
      // record exists, so the member belongs in the shell.
      await withPrefs({'onboardingSeen': true, kApplicationNotSentPref: true});
      session.record = MembershipRecord.present;
      auth.add(AppAuthState.applicationPending);

      await launch(tester);

      expect(find.byType(AppShell), findsOneWidget);
      expect(find.byType(RegisterScreen), findsNothing);
      expect(
        prefs.getBool(kApplicationNotSentPref),
        isFalse,
        reason:
            'a flag the server has disproved must not survive to bounce '
            'this member again on the next launch',
      );
    });

    testWidgets('offline, the local flag is still the fallback', (
      tester,
    ) async {
      await withPrefs({'onboardingSeen': true, kApplicationNotSentPref: true});
      session.record = MembershipRecord.unknown;
      auth.add(AppAuthState.applicationPending);

      await launch(tester);

      expect(
        find.byType(RegisterScreen),
        findsOneWidget,
        reason:
            'nothing could be established, so the one local signal that means '
            'anything is obeyed',
      );
    });

    testWidgets('an approved member is never made to pay for the probe', (
      tester,
    ) async {
      await withPrefs({'onboardingSeen': true});
      session.record = MembershipRecord.absent; // would route to REG if read
      auth.add(AppAuthState.approved);

      await launch(tester);

      expect(
        session.probes,
        0,
        reason:
            'approved can only exist because the committee saw an '
            'application, so the record is already proven',
      );
      expect(find.byType(AppShell), findsOneWidget);
    });

    testWidgets('the gate re-decides when the SESSION ends', (tester) async {
      await withPrefs({'onboardingSeen': true});
      session.record = MembershipRecord.present;
      auth.add(AppAuthState.applicationPending);

      await launch(tester);
      expect(find.byType(AppShell), findsOneWidget);

      // Account deletion signs out and unwinds to this route; a rejection can
      // revoke the refresh token with the same effect. Every read the shell
      // makes from here answers permission-denied.
      session.signedIn = false;
      auth.add(AppAuthState.unauthenticated);
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }

      expect(
        find.byType(LoginScreen),
        findsOneWidget,
        reason: 'a shell with no session is a dead end, not a destination',
      );
      expect(find.byType(AppShell), findsNothing);
    });

    testWidgets('an approval mid-session does NOT tear the member out of the '
        'shell', (tester) async {
      await withPrefs({'onboardingSeen': true});
      session.record = MembershipRecord.present;
      auth.add(AppAuthState.applicationPending);

      await launch(tester);
      final shell = tester.widget(find.byType(AppShell));

      // The approval heartbeat: the committee decides, the token refreshes,
      // and the stream emits again. The member must not notice.
      auth.add(AppAuthState.approved);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }

      expect(
        tester.widget(find.byType(AppShell)),
        same(shell),
        reason:
            'the held destination is the same widget instance — the shell '
            'was not rebuilt from scratch under the member',
      );
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // The flag that gets written in the first place
  // ───────────────────────────────────────────────────────────────────────────

  group('REG writes the recovery flag only when it means something', () {
    Future<void> pumpForm(
      WidgetTester tester, {
      required AuthFormRepository forms,
      required AuthSession session,
    }) async {
      tester.view.physicalSize = const Size(360, 4800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authFormRepositoryProvider.overrideWithValue(forms),
            authSessionProvider.overrideWithValue(session),
          ],
          child: MaterialApp(
            themeMode: ThemeMode.dark,
            darkTheme: AgqTheme.dark(metrics: AGQNastaliqMetrics.fallback),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) =>
                MotionScope(reduced: true, tier: DeviceTier.b, child: child!),
            home: RegisterScreen(onSubmitted: () {}),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> submitAValidApplication(WidgetTester tester) async {
      Future<void> fill(String label, String value) async {
        await tester.enterText(
          find.widgetWithText(TextFormField, label),
          value,
        );
        await tester.pump();
      }

      await fill(l10n.fieldFullName, 'Kaif Abbas Rizvi');
      await fill(l10n.fieldEmail, 'kaif@example.com');
      await fill(l10n.fieldPhone, '9876543210');
      await fill(l10n.fieldAddress, 'Chowk, Allahabad');
      await fill(l10n.fieldYearOfBirth, '1990');
      await fill(l10n.fieldPassword, 'khidmat2024');
      await fill(l10n.fieldConfirmPassword, 'khidmat2024');

      await tester.tap(find.bySemanticsLabel(l10n.adultDeclaration));
      await tester.pump();

      final button = find.byType(AuthPrimaryButton);
      await tester.ensureVisible(button);
      await tester.pump();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    testWidgets('a failed submit by someone who was ALREADY signed in leaves '
        'no recovery flag', (tester) async {
      await withPrefs({});
      // The trap: `isSignedIn` is true here and always was. It says nothing
      // about whether this attempt created an account, and reading it as if it
      // did writes a durable flag that bounces this member into the
      // registration form on every cold launch from now on.
      await pumpForm(
        tester,
        forms: _FakeForms(AuthFailure.network),
        session: _FakeSession(justCreated: false),
      );
      await submitAValidApplication(tester);

      expect(find.text(l10n.errNetwork), findsOneWidget);
      expect(
        prefs.getBool(kApplicationNotSentPref) ?? false,
        isFalse,
        reason:
            'no account was created by this attempt, so there is nothing '
            'half-finished to recover',
      );
      expect(
        find.text(l10n.regApplicationNotSent),
        findsNothing,
        reason:
            'the form must not claim to have created an account it did '
            'not create',
      );
    });

    testWidgets('a failed submit that DID create the account records it', (
      tester,
    ) async {
      await withPrefs({});
      await pumpForm(
        tester,
        forms: _FakeForms(AuthFailure.network),
        session: _FakeSession(justCreated: true),
      );
      await submitAValidApplication(tester);

      expect(
        prefs.getBool(kApplicationNotSentPref),
        isTrue,
        reason:
            'FR-086: the account exists and the application does not, and '
            'killing the app here must not lose that',
      );
      expect(find.text(l10n.regApplicationNotSent), findsOneWidget);
    });
  });
}

class _FakeSession implements AuthSession {
  _FakeSession({this.justCreated = false});

  bool signedIn = true;
  bool justCreated;
  MembershipRecord record = MembershipRecord.present;
  String? email = 'kaif@example.com';
  int probes = 0;

  @override
  bool get isSignedIn => signedIn;

  @override
  String? get signedInEmail => email;

  @override
  bool get accountJustCreated => justCreated;

  @override
  Future<MembershipRecord> membershipRecord() async {
    probes++;
    return record;
  }
}

/// Every backend call the registration form can make, with no Firebase behind
/// any of it — which is the point of [AuthFormRepository] existing at all.
class _FakeForms implements AuthFormRepository {
  _FakeForms(this.failure);

  final AuthFailure? failure;

  @override
  bool get isSignedIn => true;

  @override
  String? get signedInEmail => 'kaif@example.com';

  @override
  Future<AuthFailure?> register({
    required String email,
    required String password,
    required String displayName,
    required String phoneE164,
    required String phoneRaw,
    required String address,
    required int yearOfBirth,
    required String localePref,
  }) async => failure;

  @override
  Future<AuthFailure?> sendApplication({
    required String displayName,
    required String phoneE164,
    required String phoneRaw,
    required String address,
    required int yearOfBirth,
    required String localePref,
  }) async => failure;

  @override
  Future<AuthFailure?> recordConsent({
    required String purpose,
    required bool granted,
    required String locale,
    required String noticeText,
    required int version,
  }) async => null;

  @override
  Future<AuthFailure?> signIn({
    required String email,
    required String password,
  }) async => failure;

  @override
  Future<AuthFailure?> sendPasswordReset(String email) async => null;
}
