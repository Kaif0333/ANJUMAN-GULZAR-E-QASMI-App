import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/env/flavor.dart';
import '../core/l10n/app_language.dart';
import '../core/prefs/prefs.dart';
import '../core/motion/motion_scope.dart';
import '../core/perf/perf.dart';
import '../features/auth/presentation/auth_screens.dart';
import '../features/onboarding/presentation/onboarding_flow.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/nastaliq_metrics.dart';
import '../theme/tokens/colors.dart';
import '../theme/tokens/gradients.dart';
import '../theme/tokens/type.dart';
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
      MaterialPageRoute<void>(builder: (_) => const _BootstrapScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = widget.metrics ?? AGQNastaliqMetrics.fallback;
    final language = ref.watch(localeControllerProvider);

    final app = MaterialApp(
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
        final reduced = MediaQuery.disableAnimationsOf(context);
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
          if (seen) return const _BootstrapScreen();
          return OnboardingFlow(
            onDone: (register) => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => register
                    ? RegisterScreen(onSubmitted: _toOtp)
                    : LoginScreen(onSubmitted: _toShell),
              ),
            ),
          );
        },
      ),
    );

    final perf = widget.perf;
    return perf == null ? app : PerfScope(perf: perf, child: app);
  }
}

/// Temporary landing screen. Confirms the flavor, palette and typography
/// render correctly on device before the real splash lands.
class _BootstrapScreen extends StatelessWidget {
  const _BootstrapScreen();

  @override
  Widget build(BuildContext context) {
    // The barrel hides Theme (ADR-0010): type resolves through AGQTypography
    // and colour through AGQColors — the compiler now enforces prohibition #6.
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Stand-in for the Alam mark until the CustomPainter + sheen
                // shader land with the real splash.
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AGQColors.surface3,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AGQColors.hairline),
                  ),
                  alignment: Alignment.center,
                  child: const _SilverGlyph(),
                ),
                const SizedBox(height: 28),
                // Copy comes from the ARB files, never from a literal
                // (15 §2.6). Display casing is applied here, so the stored
                // string stays the organisation's name in sentence case.
                Text(
                  l10n.appTitle.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: AGQTypography.h2.copyWith(color: AGQColors.fg),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AGQColors.red500,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    l10n.establishedLine.toUpperCase(),
                    style: AGQTypography.overline.copyWith(color: AGQColors.fg),
                  ),
                ),
                const SizedBox(height: 40),
                Text(
                  'Flavor: ${Env.flavor.name}',
                  style: AGQTypography.bodySm.copyWith(
                    color: AGQColors.fgTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder for the metallic Alam. The real mark is a CustomPainter
/// trim-path draw-on with a GLSL sheen — see docs/07-MOTION-3D-SPEC.md.
class _SilverGlyph extends StatelessWidget {
  const _SilverGlyph();

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: AGQGradients.alamSimple.createShader,
      child: const Icon(
        Icons.brightness_1_outlined,
        size: 44,
        color: AGQColors.fg,
      ),
    );
  }
}
