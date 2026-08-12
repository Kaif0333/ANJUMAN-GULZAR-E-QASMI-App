import 'package:flutter/material.dart';

import 'agq_tokens.dart';
import 'nastaliq_metrics.dart';
import 'tokens/colors.dart';
import 'tokens/radii.dart';
import 'tokens/type.dart';

/// ThemeData assembly — docs/06-DESIGN-SYSTEM.md §11. Dark only, by decision:
/// CHIRAGH is one silver light in near-total darkness; a light theme is not a
/// variant of that, it is a different product.
///
/// Elevation is 0 everywhere — elevation in this product is surface step +
/// hairline + edgeLight (docs/06 §2), never a Material shadow or tint.
abstract final class AgqTheme {
  static ThemeData dark({
    AGQNastaliqMetrics metrics = AGQNastaliqMetrics.fallback,
    bool muharram = false,
  }) {
    final type = AGQTypography(metrics);
    final tokens = muharram
        ? AGQTokens.muharram(type, metrics)
        : AGQTokens.normal(type, metrics);

    final scheme = ColorScheme.dark(
      surface: AGQColors.bg,
      onSurface: AGQColors.fg,
      primary: tokens.accent,
      onPrimary: AGQColors.fg,
      secondary: AGQColors.silver,
      onSecondary: AGQColors.bg,
      error: AGQColors.errorFg,
      onError: AGQColors.bg,
      outline: AGQColors.hairline,
      surfaceContainerHighest: AGQColors.surface5,
      surfaceContainerHigh: AGQColors.surface4,
      surfaceContainer: AGQColors.surface3,
      surfaceContainerLow: AGQColors.surface2,
      surfaceContainerLowest: AGQColors.surface1,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AGQColors.bg,
      canvasColor: AGQColors.bg,
      splashFactory: InkSparkle.splashFactory,
      fontFamily: AGQFonts.inter,
      fontFamilyFallback: AGQFonts.fallback,
      extensions: [tokens],
      // Elevation 0, no tint, no shadow — anywhere.
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0x00000000),
        surfaceTintColor: Color(0x00000000),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      dividerTheme: const DividerThemeData(
        color: AGQColors.hairline,
        thickness: 1,
        space: 1,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AGQColors.surface4,
        surfaceTintColor: Color(0x00000000),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AGQRadii.sheet),
          ),
        ),
      ),
      textTheme: TextTheme(
        displayLarge: AGQTypography.displayXL,
        displayMedium: AGQTypography.display,
        headlineLarge: AGQTypography.h1,
        headlineMedium: AGQTypography.h2,
        titleMedium: AGQTypography.h3,
        bodyLarge: AGQTypography.bodyLg,
        bodyMedium: AGQTypography.body,
        bodySmall: AGQTypography.bodySm,
        labelLarge: AGQTypography.micro,
        labelSmall: AGQTypography.overline,
      ).apply(bodyColor: AGQColors.fg, displayColor: AGQColors.fg),
    );
  }
}
