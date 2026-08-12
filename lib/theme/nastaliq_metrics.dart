import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens/type.dart';

/// Runtime probe of the shipped fonts' natural line-height ratios —
/// docs/06-DESIGN-SYSTEM.md §11.2, verbatim.
///
/// The natural ratio of the Gulzar face is unknown and must never be
/// hardcoded (docs/16 §E, Unresolved item 7). Gulzar arrives in an on-demand
/// asset pack, so the probe is re-runnable and its result invalidates the
/// theme.
@immutable
class AGQNastaliqMetrics {
  const AGQNastaliqMetrics({
    required this.nastaliqRatio,
    required this.naskhRatio,
  });

  final double nastaliqRatio;
  final double naskhRatio;

  /// Pre-measurement default ONLY — deliberately generous. Too much leading
  /// is ugly, too little clips glyphs, and only one of those is a bug.
  static const fallback = AGQNastaliqMetrics(
    nastaliqRatio: 2.10,
    naskhRatio: 1.60,
  );

  /// Exercises the tallest ascenders and deepest descenders in the real Noha
  /// corpus: retroflex and descending loops, i'raab, the ye-hamza cluster,
  /// and U+FDFA (ﷺ) — the tallest composite the app will ever render.
  static const _probeGlyphs = 'ھجٹگےئ حُسَین ﷺ';

  static double _measure(String family, {double px = 100}) {
    final tp = TextPainter(
      // height: null — measuring the FONT's metrics, not ours.
      text: TextSpan(
        text: _probeGlyphs,
        style: TextStyle(fontFamily: family, fontSize: px, height: null),
      ),
      textDirection: TextDirection.rtl,
      maxLines: 1,
      textScaler: TextScaler.noScaling,
    )..layout();
    final ratio = tp.preferredLineHeight / px;
    tp.dispose();
    return ratio;
  }

  /// Call after WidgetsFlutterBinding.ensureInitialized(), and AGAIN from the
  /// asset-pack completion callback; push the result into the AGQTokens
  /// provider both times.
  static AGQNastaliqMetrics probe() => AGQNastaliqMetrics(
    nastaliqRatio: _measure(AGQFonts.gulzar),
    naskhRatio: _measure(AGQFonts.naskh),
  );

  /// THE RULE: never below the font's natural ratio. Design targets are
  /// floors the font may raise, never ceilings it can be forced under.
  double heightFor(double designTarget, {bool naskh = false}) =>
      math.max(designTarget, naskh ? naskhRatio : nastaliqRatio);

  @override
  bool operator ==(Object other) =>
      other is AGQNastaliqMetrics &&
      other.nastaliqRatio == nastaliqRatio &&
      other.naskhRatio == naskhRatio;

  @override
  int get hashCode => Object.hash(nastaliqRatio, naskhRatio);
}
