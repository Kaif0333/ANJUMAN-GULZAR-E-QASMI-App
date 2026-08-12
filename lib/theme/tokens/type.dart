import 'package:flutter/material.dart';

import '../nastaliq_metrics.dart';

/// Font families — docs/06-DESIGN-SYSTEM.md §9.1. All four bundled, never a
/// runtime fetch. The two Nastaliq faces ship via an on-demand Play Asset
/// Pack; until it lands the engine falls back down [fallback].
abstract final class AGQFonts {
  static const inter = 'Inter'; // Latin UI + ALL numerals (wght axis, tnum)
  static const gulzar = 'Gulzar'; // Nastaliq body + matching Latin for verse
  static const naskh = 'NotoNaskhArabic'; // Urdu UI chrome < 16 sp
  static const nastaliqFallback = 'NotoNastaliqUrdu'; // fontFamilyFallback only

  /// So a stray Latin glyph inside an Urdu string never falls back to a
  /// random system face (docs/06 §9.1).
  static const fallback = [inter, gulzar, nastaliqFallback, naskh];
}

/// The type scale — docs/06-DESIGN-SYSTEM.md §9.2 (Latin) and §9.3 (Urdu),
/// transcribed row-for-row.
///
/// Latin weights are off-grid variable axes (light-on-dark text visually
/// gains weight, so medium goes UP to 510 and bold DOWN to 680);
/// FontWeight.w500 snaps to 500, so fontVariations is mandatory.
///
/// Urdu heights are TARGETS, not literals: the shipped height is
/// max(target, measured natural ratio) via [AGQNastaliqMetrics.heightFor].
/// letterSpacing 0 always on Arabic script — spacing breaks a joined script.
@immutable
class AGQTypography {
  const AGQTypography(this.metrics);

  final AGQNastaliqMetrics metrics;

  static TextStyle _latin(
    double size,
    double wght,
    double height,
    double ls, {
    bool tabular = false,
  }) => TextStyle(
    fontFamily: AGQFonts.inter,
    fontFamilyFallback: AGQFonts.fallback,
    fontSize: size,
    height: height,
    letterSpacing: ls,
    fontVariations: [FontVariation('wght', wght)],
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
  );

  // ── §9.2 Latin scale ──────────────────────────────────────────────────────
  static final displayXL = _latin(40, 600, 1.00, -0.88); // splash wordmark only
  static final display = _latin(32, 590, 1.06, -0.70); // majlis-detail hero
  static final h1 = _latin(28, 590, 1.14, -0.62); // screen title
  static final h2 = _latin(22, 590, 1.27, -0.44); // section heading
  static final h3 = _latin(17, 560, 1.40, -0.20); // card title
  static final bodyLg = _latin(17, 400, 1.60, 0); // lead paragraph
  static final body = _latin(15, 400, 1.60, -0.17); // default
  static final bodySm = _latin(14, 400, 1.50, -0.18); // dense lists
  static final caption = _latin(13, 400, 1.50, -0.13); // metadata, timestamps
  static final micro = _latin(12, 510, 1.40, 0); // chips, badges
  static final overline = _latin(10, 600, 1.50, 2.2); // uppercase eyebrows

  /// Countdown — tabularFigures mandatory on every counter, member number,
  /// year and time (docs/06 §9.2).
  static final numeralHero = _latin(44, 600, 0.90, -1.00, tabular: true);
  static final numeralOrnament = _latin(11, 510, 1.40, 0.9, tabular: true);

  // ── §9.3 Urdu Nastaliq scale — instance getters: heights are metric-driven
  TextStyle _urdu(
    double size,
    double target, {
    bool naskh = false,
    TextLeadingDistribution distribution = TextLeadingDistribution.proportional,
  }) => TextStyle(
    fontFamily: naskh ? AGQFonts.naskh : AGQFonts.gulzar,
    fontFamilyFallback: AGQFonts.fallback,
    fontSize: size,
    height: metrics.heightFor(target, naskh: naskh),
    letterSpacing: 0, // ALWAYS — spacing breaks a joined script
    leadingDistribution: distribution,
  );

  /// Noha lyrics, primary verse.
  TextStyle get urVerse => _urdu(24, 2.05);

  /// Card-embedded verse (floor 18).
  TextStyle get urVerseSm => _urdu(20, 2.10);

  /// Majlis title, screen headings.
  TextStyle get urTitle =>
      _urdu(22, 1.90, distribution: TextLeadingDistribution.even);

  /// Urdu prose, descriptions.
  TextStyle get urBody => _urdu(18, 1.95);

  /// Nav labels, tabs, buttons, chips, form labels, errors — Naskh, because
  /// Nastaliq at height >= 1.9 destroys a 44 dp button.
  TextStyle get urLabel =>
      _urdu(15, 1.55, naskh: true, distribution: TextLeadingDistribution.even);

  @override
  bool operator ==(Object other) =>
      other is AGQTypography && other.metrics == metrics;

  @override
  int get hashCode => metrics.hashCode;
}
