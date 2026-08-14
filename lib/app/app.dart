import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_restart.dart';
import '../core/auth/auth_state.dart';
import '../core/env/flavor.dart';
import '../core/l10n/app_language.dart';
import '../core/prefs/prefs.dart';
import '../core/motion/motion_scope.dart';
import '../core/perf/perf.dart';
import '../features/auth/data/auth_form_repository.dart';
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
        // BEFORE the global delegates: first supporting delegate wins, and
        // this one forces LTR for ur_Latn only (docs/16 §E).
        UrLatnWidgetsLocalizationsDelegate(),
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
        final tierListenable = widget.perf?.tier;
        if (tierListenable == null) {
          return MotionScope(
            reduced: reduced,
            tier: DeviceTier.b,
            child: child!,
          );
        }
        return ValueListenableBuilder<DeviceTier>(
          valueListenable: tierListenable,
          builder: (context, tier, _) =>
              MotionScope(reduced: reduced, tier: tier, child: child!),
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
/// The decision is taken ONCE and then held. The auth stream keeps emitting
/// afterwards (the approval heartbeat, every token refresh); a gate that
/// re-decided on each emission would tear a member out of whatever they were
/// doing the moment the committee pressed approve.
class _ReturningMember extends ConsumerStatefulWidget {
  const _ReturningMember({required this.onSignedIn});

  final VoidCallback onSignedIn;

  @override
  ConsumerState<_ReturningMember> createState() => _ReturningMemberState();
}

class _ReturningMemberState extends ConsumerState<_ReturningMember> {
  Widget? _destination;

  @override
  Widget build(BuildContext context) {
    final held = _destination;
    if (held != null) return held;

    final auth = ref.watch(authStateProvider);
    if (auth.isLoading) {
      // The gap between the splash clearing and Firebase reporting the
      // restored session: a fraction of a second of the app's own black,
      // continuous with the splash that was just on screen. Deliberately not a
      // spinner — there is nothing here worth announcing to a member.
      return const Scaffold(backgroundColor: AGQColors.bg);
    }

    // A stream error means the tier could not be resolved — Firestore
    // unreachable on a cold cache, typically. That says nothing about whether
    // a session exists, and `currentUser` answers that with no network call,
    // so we ask it rather than dumping a signed-in member back at the login
    // screen because their wifi is bad.
    final signedIn = auth.hasValue
        ? auth.requireValue != AppAuthState.unauthenticated
        : ref.read(authFormRepositoryProvider).isSignedIn;

    final destination = signedIn
        ? _signedIn()
        : LoginScreen(onSubmitted: widget.onSignedIn);
    _destination = destination;
    return destination;
  }

  Widget _signedIn() {
    final repo = ref.read(authFormRepositoryProvider);
    final unsent =
        ref.read(sharedPreferencesProvider).getBool(kApplicationNotSentPref) ??
        false;
    // FR-086 across a restart: the Auth account exists but the application
    // never reached the committee, so finish that before anything else. Left
    // alone, this member would sit in a pending shell forever waiting on a
    // decision about an application nobody ever received.
    if (!unsent) return const AppShell();
    return RegisterScreen(
      onSubmitted: widget.onSignedIn,
      resumeEmail: repo.signedInEmail ?? '',
    );
  }
}
