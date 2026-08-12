import '../../ui/ui.dart';

/// The Alam — the organisation's standard, as a normalised vector path.
///
/// Drawn at the client's explicit instruction (2026-08-12) in the traditional
/// form: the panja (the open hand of the Khamsa — Ahl al-Kisa) crowning a
/// pole, over a dome finial, flanked by two crescents. Composed with
/// restraint: a single stroke weight, symmetric, nothing decorative beyond
/// the form itself.
///
/// ⚠ Subject to committee approval before the event build; if the client
/// supplies their own vector, this path is replaced by a trace of it and
/// nothing else changes (the painter consumes any Path).
///
/// Subpath ORDER is the draw-on choreography: base → pole → dome → palm →
/// fingers (centre outward) → crescents. Trim-path renders them in sequence,
/// so the standard rises before the hand appears.
abstract final class AlamMark {
  static Path path(Size s) {
    final w = s.width, h = s.height;
    Offset p(double x, double y) => Offset(w * x, h * y);

    final path = Path()
      // ── base plinth ──
      ..moveTo(w * 0.32, h * 0.94)
      ..lineTo(w * 0.68, h * 0.94)
      // ── pole, rising ──
      ..moveTo(w * 0.5, h * 0.94)
      ..lineTo(w * 0.5, h * 0.545)
      // ── dome finial under the palm ──
      ..moveTo(w * 0.40, h * 0.545)
      ..cubicTo(w * 0.42, h * 0.505, w * 0.58, h * 0.505, w * 0.60, h * 0.545)
      ..moveTo(w * 0.40, h * 0.545)
      ..lineTo(w * 0.60, h * 0.545);

    // ── palm ──
    path.addOval(
      Rect.fromCenter(center: p(0.5, 0.40), width: w * 0.21, height: h * 0.15),
    );

    // ── five digits, centre outward: middle, index, ring, thumb, pinky ──
    // Round caps make each stroke a capsule; lengths follow a real hand.
    path
      ..moveTo(w * 0.500, h * 0.325)
      ..lineTo(w * 0.500, h * 0.115) // middle
      ..moveTo(w * 0.435, h * 0.330)
      ..lineTo(w * 0.415, h * 0.150) // index
      ..moveTo(w * 0.565, h * 0.330)
      ..lineTo(w * 0.585, h * 0.150) // ring
      ..moveTo(w * 0.370, h * 0.350)
      ..lineTo(w * 0.335, h * 0.200) // thumb
      ..moveTo(w * 0.630, h * 0.350)
      ..lineTo(w * 0.665, h * 0.200); // pinky

    // ── flanking crescents, opening outward ──
    path
      ..addArc(
        Rect.fromCircle(center: p(0.235, 0.46), radius: w * 0.075),
        -1.2, // radians; an open arc, not a closed circle
        4.0,
      )
      ..addArc(
        Rect.fromCircle(center: p(0.765, 0.46), radius: w * 0.075),
        2.28,
        4.0,
      );

    return path;
  }
}
