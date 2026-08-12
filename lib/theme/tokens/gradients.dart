import 'package:flutter/painting.dart' show Alignment, Color, LinearGradient;

/// AGQ gradient recipes — transcribed from `docs/06-DESIGN-SYSTEM.md` §7.
///
/// A gradient stop is **not** a colour token. `#ACAFBC` and `#FFFFFF` below are
/// stops of `alamSimple` and exist nowhere else; they must never be lifted out
/// as standalone constants in `AGQColors` or copied into a widget
/// (`docs/15-AI-EXECUTION-CONTRACT.md` §2.6 — this directory is the only place a
/// raw hex literal may appear).
///
/// **Metal guard (§7):** a metallic gradient's darkest stop may never fall below
/// `metalFloor #8A8F94`; metal is permitted only at ≥ 28 sp, flattening to
/// `metalFlat #E8E8EA` below that; and metal never carries meaning on its own.
abstract final class AGQGradients {
  /// The flat two-stop fallback for the Alam mark — used where the full
  /// `alamMetal` five-stop ramp and the `alamSheen` sweep are not affordable.
  /// The Azadari ground — a vertical fall from near-void into warm black
  /// with the faintest crimson ember at the base. The splash and marketing
  /// surfaces sit on this, never on a flat fill (00-MASTER-DESIGN-BRIEF).
  static const azadari = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, 0.55, 1.0],
    colors: [Color(0xFF030304), Color(0xFF0B0B0B), Color(0xFF170A0D)],
  );

  static const alamSimple = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight, // 135°
    colors: [Color(0xFFACAFBC), Color(0xFFFFFFFF)],
  );
}
