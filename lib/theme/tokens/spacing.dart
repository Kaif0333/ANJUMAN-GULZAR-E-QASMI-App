import 'package:flutter/material.dart';

/// The 4 pt spatial grid — docs/06-DESIGN-SYSTEM.md §10, verbatim.
///
/// Off-grid values are a bug. If a layout seems to need one, the layout is
/// wrong, not the grid.
abstract final class AGQSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double gutter = 20; // screen gutter on phones — 20, not 16
  static const double xl = 24; // gutter at >= 600 dp
  static const double section = 32; // section-to-section rhythm
  static const double xxl = 40;
  static const double xxxl = 48;
  static const double huge = 64;

  /// heading-to-content is [md]; card padding is 16 compact / 20 default /
  /// 24 hero. List row minimums:
  static const double rowMin = 64;
  static const double rowTwoLine = 76;
  static const double rowAvatar = 56;

  /// The floor for anything touchable, on both axes (06 §12, FR-057).
  /// Enforced centrally by `PressableScale`, so a 20 dp glyph still answers
  /// to a 48 dp thumb.
  static const double tapTarget = 48;

  /// Bottom content padding = MediaQuery.paddingOf(context).bottom + this,
  /// so the last row clears the floating nav bar.
  static const double bottomClearance = 88;
}

/// The only EdgeInsets factories in the product (docs/06 §11). All are
/// directional: raw left/right is a bug in an RTL app.
abstract final class AGQInsets {
  static const screen = EdgeInsetsDirectional.symmetric(
    horizontal: AGQSpacing.gutter,
  );
  static const cardCompact = EdgeInsetsDirectional.all(AGQSpacing.lg);
  static const card = EdgeInsetsDirectional.all(AGQSpacing.gutter);
  static const cardHero = EdgeInsetsDirectional.all(AGQSpacing.xl);

  static EdgeInsetsDirectional listBottom(BuildContext context) =>
      EdgeInsetsDirectional.only(
        bottom:
            MediaQuery.paddingOf(context).bottom + AGQSpacing.bottomClearance,
      );
}
