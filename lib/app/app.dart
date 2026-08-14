import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_restart.dart';
import '../core/auth/auth_state.dart';
import '../core/env/flavor.dart';
import '../core/l10n/app_language.dart';
import '../core/prefs/prefs.dart';
import '../core/motion/motion_scope.dart';
import '../core/perf/perf.dart';
import '../features/auth/presentation/auth_screens.dart';
import '../features/onboarding/presentation/onboarding_flow.dart';
import '../features/shell/presentation/app_shell.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/nastaliq_metrics.dart';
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

  /// REG → OTP → shell. Static routes; the auth state machine replaces these
  /// with go_router redirects once the backend lands (TODO(day-3-backend)).
  void _toOtp(String email) {
    _navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            OtpScreen(email: email, onVerified: () => _toShell(email)),
      ),
    );
  }

  void _toShell(String email) {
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
          if (seen) return const AppShell();
          return OnboardingFlow(
            onDone: (register) => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => register
                    ? RegisterScreen(onSubmitted: _toOtp)
                    : LoginScreen(onSubmitted: _toShell),
              ),
            ),
            onDevSkip: Env.flavor != Flavor.dev
                ? null
                : () {
                    ref
                        .read(devTierOverrideProvider.notifier)
                        .set(AppAuthState.approved);
                    _toShell('');
                  },
          );
        },
      ),
    );

    final perf = widget.perf;
    return perf == null ? app : PerfScope(perf: perf, child: app);
  }
}
