import 'package:flutter/physics.dart';

/// Spring tokens — docs/07-MOTION-3D-SPEC.md §3, verbatim. ζ = c / (2·√(k·m)).
///
/// Content lives at ζ >= 0.95, chrome may reach 0.75, nothing below 0.70.
/// A real SpringSimulation is used ONLY where drag velocity carries over
/// (animateWith); elsewhere a curve is cheaper and indistinguishable.
abstract final class AGQSprings {
  /// ζ 0.80 — press-scale release, toggle.
  static const snappyTap = SpringDescription(
    mass: 1,
    stiffness: 685,
    damping: 41.9,
  );

  /// ζ 0.85 — card returning from a drag; Alam splash settle.
  static const cardSettle = SpringDescription(
    mass: 1,
    stiffness: 135,
    damping: 19.8,
  );

  /// ζ 0.90 — draggable sheet snap.
  static const sheet = SpringDescription(mass: 1, stiffness: 76, damping: 15.7);

  /// ζ 1.00 — status changes, anything consequential.
  static const solemn = SpringDescription(
    mass: 1,
    stiffness: 43,
    damping: 13.1,
  );

  /// ζ 1.00 — EVERY size change: position may overshoot, size must not.
  static const scale = SpringDescription(
    mass: 1,
    stiffness: 550,
    damping: 46.9,
  );

  /// ζ 1.12 — swipe-to-dismiss fling; overdamped, no bounce-back.
  static const dragRelease = SpringDescription(
    mass: 1,
    stiffness: 80,
    damping: 20,
  );

  /// ζ 3.00 — totals must never overshoot their value.
  static const counter = SpringDescription(
    mass: 1,
    stiffness: 100,
    damping: 60,
  );
}
