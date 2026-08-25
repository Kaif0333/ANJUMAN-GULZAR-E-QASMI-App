import 'package:flutter/material.dart';

/// Curve tokens — docs/07-MOTION-3D-SPEC.md §2, transcribed verbatim.
///
/// `signature` anchors the system: ~62 % of travel in the first ~5 % of
/// progress, then a long flat tail into rest. Everything front-loads and
/// settles slowly; nothing coasts then stops.
///
/// BANNED (docs/07 §2): fastOutSlowIn, Curves.ease as a default, elasticOut,
/// bounceOut, easeOutBack above 1.10 overshoot.
abstract final class AGQCurve {
  static const signature = Cubic(0.625, 0.05, 0.00, 1.00); // THE DEFAULT
  static const entrance = Cubic(0.16, 1.00, 0.30, 1.00); // first paint only
  static const sheet = Cubic(0.32, 0.72, 0.00, 1.00); // sheets, cross-fade
  static const glide = Cubic(0.10, 0.70, 0.00, 1.00); // list items
  static const standard = Curves.easeOutCubic;
  static const micro = Curves.easeOutQuad;
  static const reversible = Curves.easeInOutCubic; // plays backwards
  static const arrive = Easing.emphasizedDecelerate; // (0.05,0.7,0.1,1)
  static const depart = Easing.emphasizedAccelerate; // (0.3,0,0.8,0.15)
  static const ceremony = Curves.easeOutExpo; // the 900 ms moments
  static const scrub = Curves.linear; // anything the finger drives

  /// Glass sheet blur in / out — ease-out-cubic (0.215, 0.61, 0.355, 1)
  /// rising, ease-in-cubic leaving (`core/widgets/glass_sheet.dart`).
  static const glassIn = Curves.easeOutCubic;
  static const glassOut = Curves.easeInCubic;
}
