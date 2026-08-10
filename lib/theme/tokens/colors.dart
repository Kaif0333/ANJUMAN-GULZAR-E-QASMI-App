import 'dart:ui' show Color;

/// AGQ colour tokens — the "CHIRAGH" palette.
///
/// Transcribed from design-research/00-MASTER-DESIGN-BRIEF.md § Color system.
/// This file and its siblings in `lib/theme/` are the **only** place a raw hex
/// literal may appear (docs/15-AI-EXECUTION-CONTRACT.md §2.6).
///
/// Two rules that are easy to get wrong and expensive to fix:
///  1. Elevation is expressed as **+2–3% lightness and a top edge-light**, never
///     as a drop shadow. In dark UI a shadow is invisible; a lighter surface
///     with a lit top edge is what reads as "raised".
///  2. `crimson` measures **3.34:1** on `bg` — it is for fills, strokes and
///     graphics only, and must never carry text below 24sp. `accent` measures
///     **4.72:1** and is the text red.
abstract final class AGQColors {
  // ── Ground / elevation ladder ──────────────────────────────────────────
  /// Scaffold. The unlit room. Never pure #000000 — that reads as "off",
  /// and near-black holds the film grain that keeps gradients from banding.
  static const bg = Color(0xFF0B0B0B);

  /// Sticky headers, sunken wells, scrolled app bar.
  static const surface1 = Color(0xFF101011);

  /// List rows, sheets, input fills.
  static const surface2 = Color(0xFF141415);

  /// **Cards — the default object.**
  static const surface3 = Color(0xFF171717);

  /// Pressed / hovered / raised card, menus, popovers.
  static const surface4 = Color(0xFF1E1E1F);

  /// Dialog stacked on a sheet. Rare — two layers maximum.
  static const surface5 = Color(0xFF232325);

  /// Full-bleed splash and majlis-detail hero only.
  static const bgMarketing = Color(0xFF050506);

  // ── Hairlines and edge light (these replace shadow) ─────────────────────
  /// List dividers, inset 16dp from the leading edge.
  static const hairlineFaint = Color(0x0DFFFFFF); // white 5%

  /// **The default border** — every card, every field.
  static const hairline = Color(0x14FFFFFF); // white 8%

  /// Pressed / focused border.
  static const hairlineStrong = Color(0x24FFFFFF); // white 14%

  /// Selected state, current step.
  static const hairlineEmphasis = Color(0x33FFFFFF); // white 20%

  /// Top-edge bevel on any raised object, as a gradient to transparent.
  static const edgeLight = Color(0x0FFFFFFF); // white 6%

  // ── Crimson (brand) ────────────────────────────────────────────────────
  /// Primary brand crimson. **Fills and graphics only** — 3.34:1 on [bg].
  static const crimson = Color(0xFFC8102E);

  /// Accent crimson. **This is the text red** — 4.72:1 on [bg].
  static const accent = Color(0xFFE63946);

  static const crimsonPressed = Color(0xFFA80D26);
  static const crimsonDim = Color(0x1FC8102E); // 12% wash
  static const crimsonScrim = Color(0x38C8102E); // 22% veil

  // ── Silver / metallic — reserved for the Alam and the wordmark ─────────
  /// Using silver anywhere else destroys its meaning as the app's only
  /// "precious" material.
  static const silverLow = Color(0xFFACAFBC);
  static const silverHigh = Color(0xFFFFFFFF);

  // ── Foreground (warm cast, deliberately — not Linear's cool grey) ──────
  static const fg = Color(0xFFF7F5F4);
  static const fgMuted = Color(0xFFCFC9C7);
  static const fgSubtle = Color(0xFF8E8886);

  /// 3.04:1 — decorative only. **May never carry information.**
  static const fgDisabled = Color(0xFF625D5C);

  // ── Semantic ───────────────────────────────────────────────────────────
  // Red is the BRAND, not the alarm. A rejected application or a failed action
  // resolves to ash, never to crimson — otherwise the brand colour starts to
  // mean "something went wrong".
  static const success = Color(0xFF6FBF8B);
  static const warning = Color(0xFFD9A441);
  static const danger = Color(0xFF8E8886); // ash, deliberately
  static const info = Color(0xFF7FA6C9);

  // ── Overlays ───────────────────────────────────────────────────────────
  static const scrimLight = Color(0x66000000);
  static const scrimHeavy = Color(0xB3000000);

  /// Flat fallback used in place of a BackdropFilter on the lowest device tier.
  static const navScrimFlat = Color(0xF2171717);
}
