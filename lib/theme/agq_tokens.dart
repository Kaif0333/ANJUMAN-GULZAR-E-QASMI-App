import 'package:flutter/material.dart';

import 'nastaliq_metrics.dart';
import 'tokens/colors.dart';
import 'tokens/type.dart';

/// The runtime-variable token set — docs/06-DESIGN-SYSTEM.md §11.1, verbatim.
///
/// Only colour, type and the measured font metrics vary at runtime, so only
/// they live here and lerp. Spacing, radii, gradients and shadows are
/// compile-time constants reached statically (AGQSpacing.gutter,
/// AGQRadii.card) and are deliberately NOT on the extension.
///
/// Muharram mode is a ThemeData swap, never a manual lerp.
@immutable
class AGQTokens extends ThemeExtension<AGQTokens> {
  const AGQTokens({
    required this.accent,
    required this.accentOnCard,
    required this.typography,
    required this.nastaliq,
  });

  /// The ONE runtime-variable pair — Muharram mode desaturates both. Every
  /// other colour is a compile-time constant on AGQColors, reached statically.
  final Color accent;
  final Color accentOnCard;

  /// Named typography, NOT type: ThemeExtension already declares a type
  /// getter that ThemeData uses as the extensions-map key — shadowing it
  /// silently breaks `Theme.extension<AGQTokens>()` lookup.
  final AGQTypography typography;
  final AGQNastaliqMetrics nastaliq;

  static AGQTokens of(BuildContext c) => Theme.of(c).extension<AGQTokens>()!;

  static AGQTokens normal(AGQTypography t, AGQNastaliqMetrics n) => AGQTokens(
    accent: AGQColors.red400,
    accentOnCard: AGQColors.red300,
    typography: t,
    nastaliq: n,
  );

  static AGQTokens muharram(AGQTypography t, AGQNastaliqMetrics n) => AGQTokens(
    accent: AGQColors.muharramAccent,
    accentOnCard: AGQColors.muharramAccent,
    typography: t,
    nastaliq: n,
  );

  @override
  AGQTokens copyWith({
    Color? accent,
    Color? accentOnCard,
    AGQTypography? typography,
    AGQNastaliqMetrics? nastaliq,
  }) => AGQTokens(
    accent: accent ?? this.accent,
    accentOnCard: accentOnCard ?? this.accentOnCard,
    typography: typography ?? this.typography,
    nastaliq: nastaliq ?? this.nastaliq,
  );

  @override
  AGQTokens lerp(covariant AGQTokens? other, double t) => other == null
      ? this
      : AGQTokens(
          // Muharram mode is the ONLY palette transition in the product: the
          // accent desaturates toward #B9A7A9. Type and metrics snap — never
          // lerp a font size.
          accent: Color.lerp(accent, other.accent, t)!,
          accentOnCard: Color.lerp(accentOnCard, other.accentOnCard, t)!,
          typography: t < 0.5 ? typography : other.typography,
          nastaliq: t < 0.5 ? nastaliq : other.nastaliq,
        );
}
