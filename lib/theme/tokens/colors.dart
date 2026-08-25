import 'dart:ui' show Color;

/// AGQ colour tokens — the "CHIRAGH" palette.
///
/// Transcribed from `docs/06-DESIGN-SYSTEM.md` §1–§6, which is authoritative for
/// every visual value in `lib/`. Each constant below is named **exactly** as the
/// Token column there (§11.1); a colour that is not in that document does not
/// belong in this file.
///
/// This file and its siblings in `lib/theme/` are the **only** place a raw hex
/// literal may appear (`docs/15-AI-EXECUTION-CONTRACT.md` §2.6).
///
/// Three rules that are easy to get wrong and expensive to fix:
///  1. Elevation is expressed as **+2–3% lightness and a top edge-light**, never
///     as a drop shadow. In dark UI a shadow is invisible; a lighter surface
///     with a lit top edge is what reads as "raised".
///  2. [red500] measures **3.34:1** on [bg] — it is for fills, strokes and
///     graphics only, and must never carry text below 24sp. [red400] measures
///     **4.72:1** on [bg] and is the text red *on ground only*; on a card it
///     drops to 4.30 and fails AA, so red text on a card is [red300]. Use
///     [accentOn] and no screen has to remember it (§8).
///  3. The Muharram-desaturated accent is **theme state, not a palette
///     constant**: `accent` and `accentOnCard` live on
///     `ThemeExtension<AGQTokens>` in `lib/theme/agq_tokens.dart`
///     (`AGQTokens.normal` / `AGQTokens.muharram`), which supplies `lerp()`.
///     Muharram mode is a `ThemeData` swap, never a manual lerp.
abstract final class AGQColors {
  // ── Ground / elevation ladder (§1) ─────────────────────────────────────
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

  /// Donation QR plate. **Never an inverted dark QR — scanners fail on it.**
  static const qrPlate = Color(0xFFF5F5F5);

  // ── Hairlines and edge light (these replace shadow) (§2) ────────────────
  /// List dividers, inset 16dp from the leading edge.
  static const hairlineFaint = Color(0x0DFFFFFF); // white 5%

  /// **The default border** — every card, every field.
  static const hairline = Color(0x14FFFFFF); // white 8%

  /// Pressed / focused border.
  static const hairlineStrong = Color(0x24FFFFFF); // white 14%

  /// Selected state, current step.
  static const hairlineEmphasis = Color(0x33FFFFFF); // white 20%

  /// Top-edge bevel on any raised object. The 1–2 px gradient to transparent is
  /// built from this stop in `lib/theme/tokens/gradients.dart`.
  static const edgeLight = Color(0x0FFFFFFF); // white 6%

  // ── Crimson ramp (§3) ──────────────────────────────────────────────────
  /// Deepest gradient tail.
  static const red900 = Color(0xFF3A0710);

  /// Ember gradient mid.
  static const red800 = Color(0xFF550A18);

  /// Gradient start / pressed fill.
  static const red700 = Color(0xFF7A0A1C);

  /// Button pressed.
  static const red600 = Color(0xFFA00C24);

  /// **Brand primary — fills, seals, indicators, progress.**
  /// **Fills and graphics only** — 3.34:1 on [bg].
  static const red500 = Color(0xFFC8102E);

  /// **Accent — the text red on [bg] / [surface1] / [surface2] only** (4.72:1).
  static const red400 = Color(0xFFE63946);

  /// Link text, focused label, **and the text red on [surface3]+** (6.29:1).
  static const red300 = Color(0xFFF2707A);

  /// Inline error text.
  static const red200 = Color(0xFFF8A9AF);

  // Alpha ladder. **These five are the only crimson alphas** (§3). A wash at any
  // other opacity — a 12% dim, a 22% veil — is a defect, not a variant.
  /// Static card tint.
  static const redA08 = Color(0x14C8102E);

  /// Icon-badge fill.
  static const redA09 = Color(0x17C8102E);

  /// Press glow.
  static const redA18 = Color(0x2EC8102E);

  /// Inset ring on an icon badge.
  static const redA19 = Color(0x30C8102E);

  /// Underline start.
  static const redA50 = Color(0x80C8102E);

  // ── Foreground — warm by decision (§4) ─────────────────────────────────
  /// Primary text. **Never `#FFFFFF`** — pure white halates on OLED.
  static const fg = Color(0xFFF7F5F4);

  /// Subtitles, body on cards.
  static const fgSecondary = Color(0xFFCFC9C7);

  /// Metadata, dates, captions, inactive icons — **and every failure state**.
  static const fgTertiary = Color(0xFF8E8886);

  /// 3.04:1 — disabled, past events, decorative only. **Fails AA; may never
  /// carry information.**
  static const fgQuaternary = Color(0xFF625D5C);

  // ── Silver / metallic — reserved for the Alam and the wordmark ─────────
  // Using silver anywhere else destroys its meaning as the app's only
  // "precious" material.
  /// The Alam mark's flat fallback.
  static const silver = Color(0xFFC9CCD1);

  /// Muharram-mode accent — the desaturated ash-rose both accent tokens lerp
  /// toward (docs/06 §11.1). Reached only through AGQTokens.muharram, never
  /// directly from a screen.
  static const muharramAccent = Color(0xFFB9A7A9);

  /// The sheen band that crosses the Alam once on the splash — the brief's
  /// `alamSheen` highlight (`#FFFFFF` at the 50 % stop) at 55 %, which is the
  /// additive weight the sheen shader gives it. Laid over the logo bitmap
  /// through a `ShaderMask`; never a text or surface colour.
  static const sheenHighlight = Color(0x8CFFFFFF); // white 55%

  /// A metallic gradient's darkest legal stop (6.03:1). Never go below it.
  static const metalFloor = Color(0xFF8A8F94);

  /// Metal flattened below 28 sp — metal is permitted only at ≥ 28 sp.
  static const metalFlat = Color(0xFFE8E8EA);

  // ── Semantic (§5) ──────────────────────────────────────────────────────
  // Sonner's dark formula — bg 6–10% L, border +8 L, text 65–81% L, hue locked.
  // Twelve tokens, three per state: a semantic state is always the triplet,
  // never a lone swatch.
  //
  // 🔴 Red is the BRAND, not the alarm. A rejected application, an expired
  // event, a failed sync or upload, an offline state — none of these turn
  // crimson; they resolve to [fgTertiary]. The error triplet appears **only** in
  // transient toasts and inline field validation.
  static const successBg = Color(0xFF001F0F);
  static const successBorder = Color(0xFF003D1B);
  static const successFg = Color(0xFF59F2A6);
  static const infoBg = Color(0xFF000D1F);
  static const infoBorder = Color(0xFF19233E);
  static const infoFg = Color(0xFF5896F3);
  static const warningBg = Color(0xFF1D1F00);
  static const warningBorder = Color(0xFF2E2E00);
  static const warningFg = Color(0xFFF3CF58);
  static const errorBg = Color(0xFF25040A);
  static const errorBorder = Color(0xFF490813);
  static const errorFg = Color(0xFFF994A5);

  // ── Overlays (§6) ──────────────────────────────────────────────────────
  /// 70% — behind sheets and dialogs.
  static const scrimModal = Color(0xB3000000);

  /// Photo viewer only.
  static const scrimViewer = Color(0xFF000000);

  /// `#171717` @ 92% — the tier-C stand-in for `BackdropFilter` (`07 §7`).
  static const navScrimFlat = Color(0xEB171717);

  /// Fully transparent. Not a design token — it lives here because the Material
  /// barrel hides `Colors` (ADR-0010) and a raw `Color(0x00000000)` may not
  /// appear outside `lib/theme/` (`15 §2.6`). Used to switch off M3's tonal
  /// surface tint and its invisible-on-near-black shadows (§6).
  static const transparent = Color(0x00000000);

  /// The AA-compliant red for text on [surface]. `#E63946` is AA only on
  /// bg/surface1/surface2 (4.72); on surface3+ it drops to 4.30 and fails.
  static Color accentOn(Color surface) =>
      (surface == bg || surface == surface1 || surface == surface2)
      ? red400
      : red300;
}
