import 'dart:ui' as ui;

import '../../theme/tokens/colors.dart';
import '../../theme/tokens/durations.dart';
import '../../theme/tokens/spacing.dart';
import '../../ui/ui.dart';
import '../motion/motion_scope.dart';
import '../motion/pressable_scale.dart';
import '../perf/perf.dart';

/// Liquid glass — a translucent surface that refracts and blurs what lies
/// behind it, with a lit top rim and a shaded bottom edge, so chrome reads
/// as a sheet of glass floating over the content rather than a flat plate.
///
/// **Tier-gated, and that is the whole design.** Docs/06 and the master
/// brief allow ONE live blur per screen on mid-tier Android, because a
/// `BackdropFilter` forces a `saveLayer` of everything behind it and costs
/// 6–9 ms on the phones most members carry. So:
///
/// | tier | what a member sees |
/// |---|---|
/// | A (fast) | real backdrop blur + tint + rim — liquid glass |
/// | B (mid)  | tint + rim over the content, no blur — reads as glass, costs nothing |
/// | C (slow) | a flat surface at the same geometry |
///
/// Reduce-motion and high-contrast both collapse to the flat surface: blur
/// under Urdu diacritics fails contrast fast, and a member who asked for
/// less is owed less.
///
/// **Budget (docs/07 §14): one live blur per screen** — the bottom navigation
/// bar owns it; a sheet may take it while it is up (the bar sits behind the
/// barrier). Every other surface passes `force: GlassLevel.tint`, and
/// [GlassGlyph] enforces that itself.
///
/// **Glass over pure black is invisible** — the blur has nothing to blur.
/// Use it where there is imagery or a gradient behind (the Home header
/// plates over the shrine, the Events header, sheet chrome over a screen),
/// and never on dense list rows or under Nastaliq body text.
///
/// Where it lives today: the floating nav bar (the one full-width blur a
/// screen carries), the Home header plates, the Events segmented track over
/// the band's lower edge, the Gallery search plate, every modal sheet
/// through `showGlassSheet`, and the photo viewer's caption strip.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 20,
    this.sigma = 10,
    this.tint = 0.08,
    this.shade = 0,
    this.shape = GlassShape.rounded,
    this.padding,
    this.hairline = true,
    this.force,
  });

  final Widget child;
  final double radius;

  /// Backdrop blur strength on tier A. The skill's conversion: CSS
  /// `backdrop-filter: blur(N)` ≈ sigma N/2; 10 is a 20 px web blur.
  final double sigma;

  /// Strength of the white→grey tint ramp, 0–1. Keep low on dark themes.
  final double tint;

  /// Extra dark under-plate, 0–1, added to the plate's base alpha on the
  /// blur and tint tiers. Zero for chrome over the app's own dark surfaces;
  /// raise it where the backdrop is a bright photograph (the viewer's
  /// caption), because the white [tint] ramp alone lifts the backdrop and
  /// takes the text's contrast with it.
  final double shade;
  final GlassShape shape;
  final EdgeInsetsGeometry? padding;

  /// The 1 px hairline border. Off for surfaces that sit flush in a bar.
  final bool hairline;

  /// Test/preview override of the tier decision.
  final GlassLevel? force;

  static GlassLevel levelFor(BuildContext context) {
    final motion = MotionScope.of(context);
    final mq = MediaQuery.maybeOf(context);
    if (motion.reduced || (mq?.highContrast ?? false)) return GlassLevel.flat;
    return switch (motion.tier) {
      DeviceTier.a => GlassLevel.blur,
      DeviceTier.b => GlassLevel.tint,
      DeviceTier.c => GlassLevel.flat,
    };
  }

  BorderRadius get _radius => switch (shape) {
    GlassShape.rounded => BorderRadius.circular(radius),
    GlassShape.pill || GlassShape.circle => BorderRadius.circular(999),
    GlassShape.sheet => BorderRadius.vertical(top: Radius.circular(radius)),
  };

  /// A sheet is flush with the screen's bottom edge, so its rim is the top
  /// edge only — a full ring would draw a line along the home indicator.
  BoxBorder? _border(Color color) {
    if (!hairline) return null;
    final side = BorderSide(color: color);
    return shape == GlassShape.sheet
        ? Border(top: side)
        : Border.fromBorderSide(side);
  }

  @override
  Widget build(BuildContext context) {
    final level = force ?? levelFor(context);
    final r = _radius;
    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);

    if (level == GlassLevel.flat) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: AGQColors.surface3,
          borderRadius: r,
          border: _border(AGQColors.hairline),
        ),
        child: content,
      );
    }

    // Tint ramp: the shader's `mix(color, ramp, tint)` — src-over alpha IS a
    // lerp, so a gradient at alpha == tint is exact. Rim: the original's
    // multiplicative ±8 % is dead on a near-black theme, so it becomes an
    // additive white edge at the top and a black shade at the bottom.
    final plate = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        // On the tint tier there is no blur to darken through, so a touch
        // of surface colour keeps text legible over a bright photograph.
        color: AGQColors.surface2.withValues(
          alpha: ((level == GlassLevel.tint ? 0.55 : 0.28) + shade).clamp(
            0.0,
            1.0,
          ),
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AGQColors.fg.withValues(alpha: tint),
            AGQColors.silver.withValues(alpha: tint * 0.7),
          ],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.08, 0.92, 1.0],
            colors: [
              AGQColors.fg.withValues(alpha: 0.14),
              AGQColors.transparent,
              AGQColors.transparent,
              AGQColors.bg.withValues(alpha: 0.24),
            ],
          ),
          border: _border(AGQColors.fg.withValues(alpha: 0.12)),
        ),
        child: content,
      ),
    );

    if (level == GlassLevel.tint) {
      return ClipRRect(borderRadius: r, child: plate);
    }

    // Tier A: the real thing. A RepaintBoundary keeps the saveLayer from
    // being re-recorded when only the child repaints.
    return ClipRRect(
      borderRadius: r,
      clipBehavior: Clip.antiAlias,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.clamp,
        ),
        child: RepaintBoundary(child: plate),
      ),
    );
  }
}

enum GlassShape {
  rounded,
  pill,
  circle,

  /// A bottom sheet: top corners only, rim on the top edge only.
  sheet,
}

enum GlassLevel { blur, tint, flat }

/// A round glass plate for a single glyph — the Home header actions, the
/// Gallery search. 48 dp by default (the touch floor, 06 §12); a smaller
/// [size] still answers to a 48 dp thumb because the press response is the
/// app's own [PressableScale], which owns the floor.
///
/// A change of [icon] cross-fades (06 §12 — icon state changes cross-fade,
/// never hard-swap), clamped to the fade budget under reduce-motion.
class GlassGlyph extends StatelessWidget {
  const GlassGlyph({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.size = AGQSpacing.tapTarget,
    this.iconSize = 20,
    this.iconColor,
    this.badge,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final double size;
  final double iconSize;

  /// Defaults to [AGQColors.fg]. A locked destination dims the glyph, never
  /// the plate — the glass is the same everywhere.
  final Color? iconColor;

  /// A small filled dot at the top-end — an unread count's presence, never
  /// its number (FR-243).
  final bool? badge;

  @override
  Widget build(BuildContext context) {
    final motion = MotionScope.of(context);
    return PressableScale(
      semanticLabel: semanticLabel,
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GlassSurface(
                shape: GlassShape.circle,
                sigma: 12,
                tint: 0.10,
                // A glyph never spends the screen's one live blur (docs/07
                // §14): several plates share a header, and the tint tier
                // reads as glass at 44 dp anyway.
                force: GlassLevel.tint,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: motion.fade(AGQDur.quick),
                    child: Icon(
                      icon,
                      key: ValueKey(icon),
                      size: iconSize,
                      color: iconColor ?? AGQColors.fg,
                    ),
                  ),
                ),
              ),
            ),
            if (badge == true)
              PositionedDirectional(
                top: AGQSpacing.md,
                end: AGQSpacing.md,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AGQColors.red400,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
