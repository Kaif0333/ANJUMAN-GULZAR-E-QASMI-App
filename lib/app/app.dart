import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/brand/alam_mark.dart';

import '../core/app_restart.dart';
import '../core/auth/auth_state.dart';
import '../core/env/flavor.dart';
import '../core/l10n/app_language.dart';
import '../core/prefs/prefs.dart';
import '../core/motion/motion_scope.dart';
import '../core/notifications/push_host.dart';
import '../core/perf/perf.dart';
import '../features/auth/data/auth_form_repository.dart';
import '../features/consent/domain/consent_purpose.dart';
import '../features/auth/presentation/auth_screens.dart';
import '../features/onboarding/presentation/onboarding_flow.dart';
import '../features/shell/presentation/app_shell.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/nastaliq_metrics.dart';
import '../theme/tokens/colors.dart';
import '../ui/ui.dart';

/// Root widget.
///
/// Wires the three app-wide scopes in order: [PerfScope] (device tier, may
/// demote mid-session), the themed [MaterialApp], and [MotionScope] inside the
/// builder where MediaQuery exists. Day 2 replaces [MaterialApp] with
/// `MaterialApp.router` + the go_router table (docs/03-ARCHITECTURE.md §6).
class AgqApp extends ConsumerStatefulWidget {
  const AgqApp({super.key, this.perf, this.metrics, this.onReady});

  /// Null only in widget tests, where the tier defaults to B and no watchdog
  /// runs. [bootstrap] always passes the real instance.
  final Perf? perf;

  /// Measured Nastaliq line-height ratios; falls back to the deliberately
  /// generous defaults when not yet probed (tests, hot restart).
  final AGQNastaliqMetrics? metrics;

  /// Releases the deferred first frame once the tree is ready to paint.
  final VoidCallback? onReady;

  @override
  ConsumerState<AgqApp> createState() => _AgqAppState();
}

class _AgqAppState extends ConsumerState<AgqApp> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onReady?.call());
  }

  /// REG → shell, and LOG → shell. There is no step between them: ADR-0020
  /// removed every verification screen, so a member who registers is signed in
  /// and the auth stream alone decides what the shell then shows them
  /// (`applicationPending` until the committee decides).
  void _toShell() {
    _navigator.currentState!.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AppShell()),
      (route) => false,
    );
  }

  /// The OS notification dialog is the affirmative act; this is its DPDP
  /// record (docs/12 §4), written with the same evidence text Settings uses.
  Future<void> _recordPushConsent(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    const purpose = ConsentPurpose.pushNotifications;
    await ref
        .read(authRepositoryProvider)
        .setConsent(
          purpose: purpose.id,
          granted: true,
          locale: (ref.read(localeControllerProvider) ?? AppLanguage.en).name,
          noticeText: purpose.evidenceText(l10n),
          version: purpose.version,
        );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = widget.metrics ?? AGQNastaliqMetrics.fallback;
    final language = ref.watch(localeControllerProvider);
    final restartTick = ref.watch(appRestartProvider);

    final app = MaterialApp(
      // Keyed so the demo panel's replay can restart from the splash.
      key: ValueKey('app-$restartTick'),
      navigatorKey: _navigator,
      title: Env.flavor.displayName,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: AgqTheme.dark(metrics: metrics),
      // null until the chooser is visited — the system locale resolves.
      locale: language?.locale,
      localizationsDelegates: const [
        // BEFORE the global delegates: for each localizations type the first
        // supporting delegate wins, and these three intercept ur_Latn only.
        // They force LTR and hand Roman Urdu the en_IN Material and Cupertino
        // chrome, so a member who chose the Latin script does not get Nastaliq
        // dialog buttons, date pickers and semantics labels (docs/16 §E).
        ...kUrLatnLocalizationsDelegates,
        ...AppLocalizations.localizationsDelegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        // Production honours the OS reduce-motion setting (accessibility,
        // non-negotiable). Dev builds force motion ON: many Windows/OEM
        // machines ship with animation effects off, which silently turns a
        // design review into a review of the accessibility fallback.
        final reduced = Env.flavor == Flavor.dev
            ? false
            : MediaQuery.disableAnimationsOf(context);
        // PushHost sits ABOVE the navigator and below the localisations, so a
        // notification tap that arrived while the app was terminated is
        // already waiting on `pendingPushIntentProvider` by the time the shell
        // is built and can act on it.
        final content = PushHost(
          child: child!,
          onPermissionGranted: () => _recordPushConsent(context),
        );
        final tierListenable = widget.perf?.tier;
        if (tierListenable == null) {
          return MotionScope(
            reduced: reduced,
            tier: DeviceTier.b,
            child: content,
          );
        }
        return ValueListenableBuilder<DeviceTier>(
          valueListenable: tierListenable,
          builder: (context, tier, _) =>
              MotionScope(reduced: reduced, tier: tier, child: content),
        );
      },
      home: SplashScreen(
        next: (context) {
          final seen =
              ref.read(sharedPreferencesProvider).getBool('onboardingSeen') ??
              false;
          if (seen) return _ReturningMember(onSignedIn: _toShell);
          return OnboardingFlow(
            onDone: (register) => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => register
                    ? RegisterScreen(onSubmitted: _toShell)
                    : LoginScreen(onSubmitted: _toShell),
              ),
            ),
            onDevSkip: Env.flavor != Flavor.dev
                ? null
                : () {
                    ref
                        .read(devTierOverrideProvider.notifier)
                        .set(AppAuthState.approved);
                    _toShell();
                  },
          );
        },
      ),
    );

    final perf = widget.perf;
    return perf == null ? app : PerfScope(perf: perf, child: app);
  }
}

/// Where a member who has already seen onboarding lands once the splash
/// clears.
///
/// This cannot simply open the shell. FR-003 gives the unauthenticated state
/// onboarding, register and login and nothing else, so a member who signed out
/// — or whose session was revoked after a rejection — would otherwise land
/// inside a tiered shell with no tier.
///
/// The decision is held for as long as the SESSION lives, and re-taken when it
/// ends. Both halves matter. The auth stream keeps emitting while a member is
/// signed in (the approval heartbeat, every token refresh) and a gate that
/// re-decided on each emission would tear them out of whatever they were doing
/// the moment the committee pressed approve. But a gate that never re-decided
/// would leave a deleted account — `deleteAccount` signs out, and the screen
/// then unwinds to this route — sitting on a cached shell with no session,
/// where every read comes back permission-denied.
class _ReturningMember extends ConsumerStatefulWidget {
  const _ReturningMember({required this.onSignedIn});

  final VoidCallback onSignedIn;

  @override
  ConsumerState<_ReturningMember> createState() => _ReturningMemberState();
}

/// The Alam, drawn once and still, for the hold screen.
///
/// Deliberately static and deliberately dim: this is a quiet continuation of
/// the splash, not a second performance of it. `fgQuaternary` sits just above
/// the background, so it reads as present without asking for attention.
class _HoldMarkPainter extends CustomPainter {
  const _HoldMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      AlamMark.path(size),
      Paint()..color = AGQColors.fgQuaternary,
    );
  }

  @override
  bool shouldRepaint(_HoldMarkPainter oldDelegate) => false;
}

class _ReturningMemberState extends ConsumerState<_ReturningMember> {
  /// The gap between the splash clearing and the session resolving.
  ///
  /// It carries the mark rather than nothing. The original was a bare black
  /// Scaffold on the reasoning that the gap is a fraction of a second and a
  /// spinner would be noise — sound reasoning, and wrong about the premise:
  /// when the backend fails this screen is what a member looks at, and pure
  /// black with no mark is indistinguishable from a crashed app. The Alam is
  /// continuous with the splash that was just on screen, so a slow start now
  /// reads as the app still arriving.
  ///
  /// Still no spinner and still no copy: this holds for well under a second on
  /// any normal launch, and a message that flashes for 300 ms is worse than
  /// none. The mark alone says "the app is here".
  static const _hold = Scaffold(
    backgroundColor: AGQColors.bg,
    body: Center(
      child: SizedBox(
        width: 96,
        height: 106,
        child: CustomPaint(painter: _HoldMarkPainter()),
      ),
    ),
  );

  /// The destination, held for as long as the session lives.
  Widget? _held;

  /// True while the `users/{uid}` probe is in flight.
  bool _probing = false;

  /// Bumped whenever the session ends, so a probe started for the session that
  /// just ended can never install a destination for the next one.
  int _session = 0;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    // `&& !auth.hasError` is load-bearing. Riverpod reports a provider that is
    // retrying after a failure as loading AND carrying the error at the same
    // time; without this test that state is mistaken for a first load and the
    // member is held on a blank screen for the whole backoff. `authStateProvider`
    // now also opts out of retry entirely (see _noAutoRetry there), so this is
    // the second of two independent guards against the same 2026-08-15 stall.
    if (auth.isLoading && !auth.hasError) return _held ?? _hold;

    if (!_isSignedIn(auth)) {
      // The session ENDED — account deletion, or a rejection that revoked the
      // refresh token. Everything the shell would read now answers
      // permission-denied, so the held destination is dropped and the decision
      // re-taken. This is the ONLY thing that invalidates it.
      if (_held != null || _probing) {
        _held = null;
        _probing = false;
        _session++;
      }
      return LoginScreen(onSubmitted: widget.onSignedIn);
    }

    final held = _held;
    if (held != null) return held;

    if (!_probing) {
      _probing = true;
      unawaited(_decide(auth.value, _session));
    }
    return _hold;
  }

  bool _isSignedIn(AsyncValue<AppAuthState> auth) {
    // A stream error means the tier could not be resolved — Firestore
    // unreachable on a cold cache, typically. That says nothing about whether
    // a session exists, and `currentUser` answers that with no network call,
    // so we ask it rather than dumping a signed-in member back at the login
    // screen because their wifi is bad.
    if (auth.hasError) return ref.read(authSessionProvider).isSignedIn;
    return auth.value != null &&
        auth.requireValue != AppAuthState.unauthenticated;
  }

  Future<void> _decide(AppAuthState? tier, int session) async {
    final destination = await _destinationFor(tier);
    if (!mounted || session != _session) return;
    setState(() {
      _probing = false;
      _held = destination;
    });
  }

  /// Where a signed-in member belongs.
  ///
  /// FR-013 / EC-011: an Auth account with no `users/{uid}` is an interrupted
  /// registration. The committee never received the application, and
  /// `AuthRepository.resolveState` reports a MISSING record as
  /// `applicationPending` — indistinguishable from a real pending member — so
  /// left alone this person waits forever on a decision nobody can make.
  ///
  /// The record itself is therefore the authority and the shared_preferences
  /// flag is only the offline fallback. The flag alone cannot see this at all:
  /// it does not survive clear-data, a reinstall, or signing in on a second
  /// phone, all three of which are ordinary on launch day.
  Future<Widget> _destinationFor(AppAuthState? tier) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final session = ref.read(authSessionProvider);

    // `approved`, `admin` and `rejected` can only exist because the committee
    // saw an application, so the record is already proven and the read is
    // skipped — every cold launch by an enrolled member would otherwise pay
    // for a document fetch that can have only one answer.
    final ambiguous = tier == null || tier == AppAuthState.applicationPending;
    final record = ambiguous
        ? await session.membershipRecord()
        : MembershipRecord.present;

    final outstanding = switch (record) {
      MembershipRecord.absent => true,
      MembershipRecord.present => false,
      // The backend refused the read, so it tells us nothing about this
      // member — and the registration form we would send them to is served by
      // the same backend that just said no. Route them into the shell, where
      // the bundled Noha library still works, rather than into a form that
      // cannot be submitted. FR-086's recovery resumes the moment the backend
      // answers again, because this decision is re-taken every launch.
      MembershipRecord.refused => false,
      // Offline with nothing cached. The local flag is all there is, and it is
      // right far more often than it is wrong: it is written by the only event
      // that can orphan an account in the first place (FR-086).
      MembershipRecord.unknown =>
        prefs.getBool(kApplicationNotSentPref) ?? false,
    };

    if (!outstanding) {
      // The record exists, so a surviving flag is provably a lie — clear it
      // rather than leave a member one bad launch away from being sent back
      // to a form they already completed.
      if (prefs.getBool(kApplicationNotSentPref) ?? false) {
        await prefs.setBool(kApplicationNotSentPref, false);
      }
      return const AppShell();
    }

    // Pre-filled from Auth, per FR-013. The address is all Auth holds: the
    // name lives in `users/{uid}`, which is exactly what is missing here.
    return RegisterScreen(
      onSubmitted: widget.onSignedIn,
      resumeEmail: session.signedInEmail ?? '',
    );
  }
}
