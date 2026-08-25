import '../../ui/ui.dart';

/// The organisation's monogram — traced as vector geometry from the
/// client's own logo (supplied 2026-08-13): a central blade with an inner
/// slot, rising from a ring that carries the G, flanked by two sweeping
/// arms.
///
/// **No longer the logo the app shows.** The client rejected the drawing on
/// 2026-08-19 ("make it exact as I have given", ADR-0021 D9); every
/// member-facing placement renders the supplied bitmap through `LogoMark`.
/// This path survives for exactly two jobs: the silhouette `LogoMark` paints
/// for the frame before the bitmap has decoded, and the app-icon source.
///
/// The mark is never mirrored, rotated, recoloured or stretched
/// (CLAUDE.md brand rules).
abstract final class AlamMark {
  /// The complete mark, ready to fill (carves included).
  static Path path(Size size) {
    final w = size.width, h = size.height;
    Offset p(double x, double y) => Offset(w * x, h * y);

    // ── silhouette: blade head + shaft ──
    final blade = Path()
      ..moveTo(w * 0.500, h * 0.030) // apex
      ..lineTo(w * 0.685, h * 0.235) // right shoulder
      ..lineTo(w * 0.685, h * 0.585) // right flank
      ..lineTo(w * 0.315, h * 0.585) // across the base of the shaft
      ..lineTo(w * 0.315, h * 0.235) // left flank
      ..close();

    // ── the ring the blade stands in ──
    final ringOuter = Path()
      ..addOval(Rect.fromCircle(center: p(0.500, 0.640), radius: w * 0.170));

    // ── arms: two sweeping crescents, tips pointed, mirrored ──
    Path arm(bool right) {
      final sx = right ? 1.0 : -1.0;
      double x(double v) => w * (0.5 + sx * (v - 0.5));
      return Path()
        ..moveTo(x(0.548), h * 0.900)
        ..cubicTo(x(0.800), h * 0.868, x(0.884), h * 0.740, x(0.886), h * 0.560)
        ..cubicTo(x(0.887), h * 0.470, x(0.860), h * 0.385, x(0.812), h * 0.318)
        ..cubicTo(x(0.830), h * 0.430, x(0.812), h * 0.540, x(0.762), h * 0.620)
        ..cubicTo(x(0.712), h * 0.706, x(0.630), h * 0.790, x(0.520), h * 0.828)
        ..close();
    }

    var mark = Path.combine(
      PathOperation.union,
      Path.combine(PathOperation.union, blade, ringOuter),
      Path.combine(PathOperation.union, arm(true), arm(false)),
    );

    // ── carve: the blade's inner slot (echo of the outer form) ──
    final slot = Path()
      ..moveTo(w * 0.500, h * 0.105)
      ..lineTo(w * 0.548, h * 0.235)
      ..lineTo(w * 0.548, h * 0.545)
      ..lineTo(w * 0.452, h * 0.545)
      ..lineTo(w * 0.452, h * 0.235)
      ..close();
    mark = Path.combine(PathOperation.difference, mark, slot);

    // ── carve: the ring interior, then open the G mouth ──
    final ringInner = Path()
      ..addOval(Rect.fromCircle(center: p(0.500, 0.640), radius: w * 0.102));
    mark = Path.combine(PathOperation.difference, mark, ringInner);

    // The G's open mouth: an annular bite on the lower right.
    final mouth = Path()
      ..moveTo(w * 0.500, h * 0.640)
      ..lineTo(w * 0.720, h * 0.712)
      ..lineTo(w * 0.646, h * 0.836)
      ..close();
    mark = Path.combine(PathOperation.difference, mark, mouth);

    // ── the G's crossbar, laid back over the carves ──
    final crossbar = Path()
      ..addRect(Rect.fromLTRB(w * 0.500, h * 0.618, w * 0.618, h * 0.664));
    return Path.combine(PathOperation.union, mark, crossbar);
  }
}
