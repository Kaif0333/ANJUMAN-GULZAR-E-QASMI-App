import '../../ui/ui.dart';

/// The Alam — the organisation's standard, as filled vector silhouettes.
///
/// Drawn at the client's explicit instruction (2026-08-12) in the traditional
/// form: the panja (the open hand of the Khamsa — Ahl al-Kisa) crowning a
/// pole over a dome finial, flanked by two crescents. Version 2: filled,
/// weighted forms with tapered fingers — a silhouette with real presence,
/// not a stick figure.
///
/// ⚠ Subject to committee approval before the event build; if the client
/// supplies their own vector or logo file, it replaces this and nothing else
/// changes (every consumer takes any Path).
abstract final class AlamMark {
  /// The full standard as ONE filled path (nonZero fill).
  static Path path(Size s) {
    final w = s.width, h = s.height;
    final path = Path()..fillType = PathFillType.nonZero;

    // ── base plinth: a low trapezoid ──
    path
      ..moveTo(w * 0.30, h * 0.965)
      ..lineTo(w * 0.70, h * 0.965)
      ..lineTo(w * 0.66, h * 0.925)
      ..lineTo(w * 0.34, h * 0.925)
      ..close();

    // ── pole: gently tapered, with a knop bead ──
    path
      ..moveTo(w * 0.485, h * 0.925)
      ..lineTo(w * 0.515, h * 0.925)
      ..lineTo(w * 0.508, h * 0.60)
      ..lineTo(w * 0.492, h * 0.60)
      ..close();
    path.addOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.615),
        width: w * 0.055,
        height: h * 0.028,
      ),
    );

    // ── dome finial: a cupola the hand rises from ──
    path
      ..moveTo(w * 0.375, h * 0.585)
      ..cubicTo(
        w * 0.385,
        h * 0.522,
        w * 0.615,
        h * 0.522,
        w * 0.625,
        h * 0.585,
      )
      ..cubicTo(w * 0.56, h * 0.568, w * 0.44, h * 0.568, w * 0.375, h * 0.585)
      ..close();

    // ── the panja ──
    // Wrist rising from the dome into the palm.
    path
      ..moveTo(w * 0.455, h * 0.545)
      ..lineTo(w * 0.545, h * 0.545)
      ..lineTo(w * 0.535, h * 0.468)
      ..lineTo(w * 0.465, h * 0.468)
      ..close();

    // Palm: a soft shield.
    path
      ..moveTo(w * 0.5, h * 0.30)
      ..cubicTo(w * 0.605, h * 0.30, w * 0.625, h * 0.375, w * 0.607, h * 0.44)
      ..cubicTo(w * 0.59, h * 0.492, w * 0.41, h * 0.492, w * 0.393, h * 0.44)
      ..cubicTo(w * 0.375, h * 0.375, w * 0.395, h * 0.30, w * 0.5, h * 0.30)
      ..close();

    // Fingers: five tapered petals, centre tallest, splaying outward.
    void finger(
      double cx,
      double topY,
      double baseY,
      double baseW,
      double lean,
    ) {
      final tip = Offset(w * (cx + lean), h * topY);
      final l = w * (cx - baseW / 2);
      final r = w * (cx + baseW / 2);
      path
        ..moveTo(l, h * baseY)
        ..cubicTo(
          l,
          h * (baseY - (baseY - topY) * 0.55),
          tip.dx - w * 0.012,
          tip.dy + h * 0.03,
          tip.dx,
          tip.dy,
        )
        ..cubicTo(
          tip.dx + w * 0.012,
          tip.dy + h * 0.03,
          r,
          h * (baseY - (baseY - topY) * 0.55),
          r,
          h * baseY,
        )
        ..close();
    }

    finger(0.500, 0.055, 0.335, 0.075, 0.000); // middle
    finger(0.428, 0.095, 0.345, 0.068, -0.012); // index
    finger(0.572, 0.095, 0.345, 0.068, 0.012); // ring
    finger(0.360, 0.160, 0.375, 0.060, -0.022); // thumb
    finger(0.640, 0.160, 0.375, 0.060, 0.022); // pinky

    // Flanking crescents are unioned in as ring-differences below.
    return _withCrescents(path, s);
  }

  static Path _withCrescents(Path body, Size s) {
    final w = s.width, h = s.height;
    Path blade(double cx, bool left) {
      final c = Offset(w * cx, h * 0.435);
      final outer = Path()
        ..addOval(Rect.fromCircle(center: c, radius: w * 0.085));
      final inner = Path()
        ..addOval(
          Rect.fromCircle(
            center: c.translate(w * 0.025 * (left ? 1 : -1), 0),
            radius: w * 0.068,
          ),
        );
      return Path.combine(PathOperation.difference, outer, inner);
    }

    return Path.combine(
      PathOperation.union,
      body,
      Path.combine(
        PathOperation.union,
        blade(0.215, true),
        blade(0.785, false),
      ),
    );
  }
}
