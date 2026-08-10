import '../core/env/flavor.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/tokens/colors.dart';
import '../theme/tokens/gradients.dart';
import '../ui/ui.dart';

/// Root widget.
///
/// Day 0 skeleton: a dark [MaterialApp] proving the toolchain, flavors and
/// brand tokens work end to end. Day 1–2 replace [home] with
/// `MaterialApp.router` + the go_router configuration and the auth guards
/// described in docs/03-ARCHITECTURE.md §6.
class AgqApp extends StatefulWidget {
  const AgqApp({super.key, this.onReady});

  /// Releases the deferred first frame once the tree is ready to paint.
  final VoidCallback? onReady;

  @override
  State<AgqApp> createState() => _AgqAppState();
}

class _AgqAppState extends State<AgqApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onReady?.call());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Env.flavor.displayName,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: _provisionalDarkTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const _BootstrapScreen(),
    );
  }
}

/// Provisional theme. Replaced on Day 1 by `AppTheme.dark` built from the full
/// `ThemeExtension<AGQTokens>` — see docs/06-DESIGN-SYSTEM.md.
///
/// Note the three Material-3 defaults we switch off immediately: the tonal
/// surface tint washes #171717 toward the seed hue, and shadows are invisible
/// on near-black, so elevation is expressed by light instead.
final ThemeData _provisionalDarkTheme = ThemeData(
  useMaterial3: true,
  brightness: Brightness.dark,
  scaffoldBackgroundColor: AGQColors.bg,
  canvasColor: AGQColors.bg,
  colorScheme: const ColorScheme.dark(
    primary: AGQColors.red500,
    onPrimary: AGQColors.fg,
    secondary: AGQColors.red400,
    surface: AGQColors.surface3,
    onSurface: AGQColors.fg,
    error: AGQColors.errorFg,
  ),
  cardTheme: const CardThemeData(
    color: AGQColors.surface3,
    elevation: 0,
    shadowColor: AGQColors.transparent,
    surfaceTintColor: AGQColors.transparent,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: AGQColors.bg,
    elevation: 0,
    scrolledUnderElevation: 0,
    surfaceTintColor: AGQColors.transparent,
  ),
  splashFactory: InkSparkle.splashFactory,
);

/// Temporary landing screen. Confirms the flavor, palette and typography render
/// correctly on device before any feature work begins.
class _BootstrapScreen extends StatelessWidget {
  const _BootstrapScreen();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Stand-in for the Alam mark until the shader and CustomPainter
                // land on Day 1.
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
                  style: const TextStyle(
                    color: AGQColors.fg,
                    fontSize: 20,
                    height: 1.35,
                    letterSpacing: 2.2,
                    fontWeight: FontWeight.w600,
                  ),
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
                    style: const TextStyle(
                      color: AGQColors.fg,
                      fontSize: 10,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                Text(
                  'Flavor: ${Env.flavor.name}',
                  style: const TextStyle(
                    color: AGQColors.fgTertiary,
                    fontSize: 12,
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
