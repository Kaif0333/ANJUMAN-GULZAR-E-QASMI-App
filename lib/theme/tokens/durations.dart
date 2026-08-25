/// Duration tokens — docs/07-MOTION-3D-SPEC.md §1, transcribed verbatim.
///
/// `ambient` is spent exactly once in the whole product: the ember of the
/// application status card while status == 'pending'. An approved member's
/// app contains ZERO infinite animations — the correct end state for a
/// mourning product.
abstract final class AGQDur {
  static const instant = Duration.zero;
  static const pressIn = Duration(
    milliseconds: 80,
  ); // press-in: 0-90 ms, must feel instantaneous (07 §4 table)
  static const micro = Duration(milliseconds: 120); // press, colour flip
  static const quick = Duration(milliseconds: 180); // icon swap, chip select
  static const standard = Duration(milliseconds: 260); // THE WORKHORSE
  static const reveal = Duration(milliseconds: 420); // list/section entrance
  static const page = Duration(milliseconds: 380); // route transition
  static const pagePop = Duration(milliseconds: 300); // route pop (§4 table)
  static const sheetIn = Duration(milliseconds: 360);
  static const sheetOut = Duration(milliseconds: 240); // asymmetric on purpose
  static const emphasised = Duration(milliseconds: 620); // hero row first paint
  static const ceremonial = Duration(milliseconds: 900); // ONE element, ONCE
  static const draw = Duration(milliseconds: 1100); // Alam trim-path
  static const ambient = Duration(milliseconds: 6000); // the only infinite loop
  static const staggerStep = Duration(milliseconds: 40);
  static const staggerCap = Duration(milliseconds: 320); // items 9…n together

  /// Glass sheet chrome (`core/widgets/glass_sheet.dart`). The blur rides
  /// the sheet's own route animation, so these are the sheet's slide
  /// durations too: in on `standard`, out faster — the asymmetry rule.
  static const glassIn = Duration(milliseconds: 260);
  static const glassOut = Duration(milliseconds: 200);
}
