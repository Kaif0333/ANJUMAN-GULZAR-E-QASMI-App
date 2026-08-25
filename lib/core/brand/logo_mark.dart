import '../../theme/tokens/colors.dart';
import '../../theme/tokens/gradients.dart';
import '../../theme/tokens/radii.dart';
import '../../ui/ui.dart';
import '../motion/motion_scope.dart';
import '../perf/perf.dart';
import 'alam_mark.dart';

/// The logo, exactly as the client supplied it — ADR-0021 D9.
///
/// `assets/brand/logo_mark.png` is the committee's own artwork with its square
/// plate keyed out: the silver Alam standard over the red badge that carries
/// the organisation's name in Urdu. The badge is PART of the logo; it is
/// artwork, not copy, so it is exempt from language purity (D6) and is never
/// cropped off. The procedural [AlamMark] silhouette survives only as the
/// paint for the frame before the bitmap has decoded, so a splash never
/// opens on an empty stage.
///
/// The mark is never mirrored, rotated, recoloured or stretched (brief,
/// restraint rule 4): its box is always [aspect] and the image is drawn
/// `BoxFit.contain`, which also keeps a Hero flight between two sizes
/// undistorted.
class LogoMark extends StatelessWidget {
  const LogoMark({
    super.key,
    required this.size,
    this.glow = false,
    this.semanticLabel,
  });

  /// The registered asset key — the single source for every logo rendering.
  static const asset = 'assets/brand/logo_mark.png';

  /// Height over width of the source bitmap (703 × 733).
  static const aspect = 733 / 703;

  /// Fraction of the height the silver standard occupies; the red badge sits
  /// below it. The splash clips its sheen to this so only the metal catches
  /// light — a white glint across the badge would read as a pink flash.
  static const alamExtent = 0.82;

  /// Width in logical pixels. Height follows from [aspect].
  final double size;

  /// A quiet ember behind the standard — a radial gradient, never a blur, so
  /// it costs nothing to paint. Off on tier C and under reduce-motion, which
  /// keeps the first paint on a budget phone as plain as it can be.
  final bool glow;

  /// Spoken by a screen reader; null excludes the image from semantics (the
  /// decorative placements beside a title that already names the Anjuman).
  final String? semanticLabel;

  double get height => size * aspect;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final scope = context.dependOnInheritedWidgetOfExactType<MotionScope>();
    final glowAllowed =
        glow && scope != null && !scope.reduced && scope.tier != DeviceTier.c;

    final image = Image.asset(
      asset,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      // Decode at the displayed size: the 703 px source would otherwise cost
      // 2 MB of RAM per placement on the phones this app is measured on.
      cacheWidth: (size * dpr).ceil(),
      excludeFromSemantics: semanticLabel == null,
      semanticLabel: semanticLabel,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) return child;
        return const CustomPaint(painter: _SilhouettePainter());
      },
    );

    Widget mark = SizedBox(width: size, height: height, child: image);
    if (glowAllowed) {
      mark = Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            // Centred on the standard, reaching past the bitmap's bounds so
            // the ember fades into the ground rather than ending at an edge.
            top: -size * 0.30,
            bottom: 0,
            left: -size * 0.35,
            right: -size * 0.35,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AGQGradients.logoEmber,
                ),
              ),
            ),
          ),
          mark,
        ],
      );
    }
    return mark;
  }
}

/// The pre-decode frame: the Alam silhouette in flat silver where the
/// standard will be, and the badge's red plate beneath it, so the swap to the
/// bitmap a frame later moves nothing.
class _SilhouettePainter extends CustomPainter {
  const _SilhouettePainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Where the standard and the badge sit inside the source bitmap.
    final alam = Rect.fromLTWH(
      size.width * 0.215,
      size.height * 0.09,
      size.width * 0.57,
      size.height * (LogoMark.alamExtent - 0.09),
    );
    final badge = Rect.fromLTWH(
      size.width * 0.15,
      size.height * 0.835,
      size.width * 0.74,
      size.height * 0.14,
    );

    canvas.save();
    canvas.translate(alam.left, alam.top);
    canvas.drawPath(
      AlamMark.path(alam.size),
      Paint()
        ..style = PaintingStyle.fill
        ..shader = AGQGradients.alamSimple.createShader(
          Offset.zero & alam.size,
        ),
    );
    canvas.restore();

    canvas.drawRRect(
      RRect.fromRectAndRadius(badge, const Radius.circular(AGQRadii.chip)),
      Paint()..color = AGQColors.red600,
    );
  }

  @override
  bool shouldRepaint(_SilhouettePainter old) => false;
}
