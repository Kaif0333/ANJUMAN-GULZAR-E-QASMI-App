/// Corner radii — docs/06-DESIGN-SYSTEM.md §10, verbatim.
///
/// Every radius >= 16 is drawn with cornerSmoothing 0.6 (squircle) via the
/// AGQSquircle shape; a plain circular arc visibly disagrees with the 60 %-
/// smoothed icon set at 20 dp on a dark card.
abstract final class AGQRadii {
  static const double badge = 4;
  static const double chip = 8; // chip, input, small button
  static const double button = 12; // button, icon tile
  static const double card = 16; // THE DEFAULT
  static const double cardLg = 20; // large card, QR plate
  static const double sheet = 28; // bottom-sheet top corners
  static const double pill = 999; // pill, avatar

  /// Squircle smoothing for radii >= [card].
  static const double cornerSmoothing = 0.6;
}
