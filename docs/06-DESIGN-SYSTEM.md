# 06 — Design System (Token Contract)

> **Status:** Authoritative for every visual value in `lib/`. The 1:1 transcription of
> `design-research/00-MASTER-DESIGN-BRIEF.md` (§"Color system" → §9 "The token contract") into an implementable Dart
> contract: colour, hairlines, gradients, contrast, type, spacing, radius, elevation, iconography. **Motion tokens
> (`AGQDur`, `AGQCurve`, `AGQSprings`) live in `docs/07-MOTION-3D-SPEC.md`** and are only declared here. Where this file
> and the master brief disagree the brief wins on *decisions*; where `docs/16-RESEARCH-FINDINGS.md` states a platform
> fact it wins over both (authority: `docs/15-AI-EXECUTION-CONTRACT.md` §1). §0 lists the only three overrides.

## 0. Reconciliations against the master brief (read first)

| # | Brief said | Binding resolution | Why |
|---|---|---|---|
| R1 | Roman-Urdu verse in **Source Serif 4 Variable**; Urdu in **Noto Nastaliq Urdu** | **Gulzar** (SIL OFL) sets Nastaliq *and* Roman-Urdu verse from one family with a matching Latin. Source Serif 4 is **dropped** — one fewer family in the bundle. Noto Nastaliq Urdu demoted to `fontFamilyFallback`. | `16-RESEARCH-FINDINGS.md` §E marks Gulzar ✅ **Primary** — "Nastaliq with an original matching Latin — one family sets both Urdu and Roman Urdu coherently". Authority 2 > 5. |
| R2 | `leadingDistribution: even` on **all** Urdu styles | `proportional` for **multi-line** Urdu (`urVerse`, `urVerseSm`, `urBody`); `even` only for **single-line Nastaliq in a bounded container** (`urTitle`, `urLabel`). | `16-RESEARCH-FINDINGS.md` §E: "`proportional` (default) for multi-line Urdu body; `even` for single-line Nastaliq in bounded containers (otherwise the glyph floats high)." |
| R3 | Fixed `height:` on the Urdu scale (2.05 / 2.10 / 1.90 / 1.95 / 1.55) | Those are **floors expressed as targets**. The shipped value is `max(target, measuredNaturalRatio)`, measured at runtime by `AGQNastaliqMetrics.probe()` (§11.2). Never hardcoded. | `16-RESEARCH-FINDINGS.md` §E + Unresolved item 7: the ratio of the shipped Gulzar face is unknown and **must be measured**; `height` below it is the #1 cause of Nastaliq clipping. |

Everything else in the brief is transcribed verbatim below.

## 1. Ground and elevation ladder

Opaque `Color(0xFF……)`. Deltas follow Linear's +2–3 % lightness rule. Never `#000000` for ground.

| Token | Hex | Role |
|---|---|---|
| `bg` | `#0B0B0B` | scaffold — "the room" |
| `surface1` | `#101011` | sticky headers, sunken wells, scrolled app bar |
| `surface2` | `#141415` | list rows, sheets, input fills |
| `surface3` | `#171717` | **cards — the default object** |
| `surface4` | `#1E1E1F` | pressed / hovered / raised card, menus, popovers |
| `surface5` | `#232325` | dialog on top of a sheet (rare — two layers maximum) |
| `bgMarketing` | `#050506` | full-bleed splash and majlis-detail hero only |
| `qrPlate` | `#F5F5F5` | donation QR plate — **never an inverted dark QR; scanners fail on it** |

**Rule:** never stack more than three surface levels on one screen. A fourth means you need a route.

## 2. Hairlines and the edge-light that replaces shadow

| Token | Value | Role |
|---|---|---|
| `hairlineFaint` | `#0DFFFFFF` (white 5 %) | list dividers, inset 16 dp from the **leading** edge |
| `hairline` | `#14FFFFFF` (white 8 %) | **the default border** — every card, every field |
| `hairlineStrong` | `#24FFFFFF` (white 14 %) | pressed / focused border |
| `hairlineEmphasis` | `#33FFFFFF` (white 20 %) | selected state, current step |
| `edgeLight` | `LinearGradient(topCenter → center, [#0FFFFFFF, #00FFFFFF])` | 1–2 px top bevel on a raised object |
| `topBorderSheen` | `LinearGradient(90°, [transparent, #1AFFFFFF, transparent])` | 1 px card top border over `majlisCard` |

Flutter has no inset `box-shadow`. **A raised object = surface step + `hairline` border + `edgeLight` overlay.** That
composite is the only permitted elevation cue outside the two shadows in §6.

## 3. Crimson ramp

`red900 #3A0710` deepest gradient tail · `red800 #550A18` ember gradient mid · `red700 #7A0A1C` gradient start /
pressed fill · `red600 #A00C24` button pressed · `red200 #F8A9AF` inline error text.

| Token | Hex | Role |
|---|---|---|
| `red500` | **`#C8102E`** | **brand primary — fills, seals, indicators, progress. FILLS AND GRAPHICS ONLY.** |
| `red400` | **`#E63946`** | **accent — the text red on `bg` / `surface1` / `surface2`** |
| `red300` | `#F2707A` | link text, focused label, **and the text red on `surface3` / `surface4` / `surface5`** (§8) |

Alpha ladder (KokonutUI spotlight-cards): `redA08 #14C8102E` static card tint · `redA09 #17C8102E` icon-badge fill ·
`redA18 #2EC8102E` press glow · `redA19 #30C8102E` inset ring on an icon badge · `redA50 #80C8102E` underline start.
**These five are the only crimson alphas.** A wash at any other opacity — a 12 % dim, a 22 % veil — is a defect, not
a variant.

## 4. Foreground — warm by decision

Linear's secondary text is cool (`#D0D6E0`). We invert the cast: mournful **but warm** — the greys lean red/ochre.

| Token | Hex | Role |
|---|---|---|
| `fg` | `#F7F5F4` | primary text. **Never `#FFFFFF`** — pure white halates on OLED |
| `fgSecondary` | `#CFC9C7` | subtitles, body on cards |
| `fgTertiary` | `#8E8886` | metadata, dates, captions, inactive icons — **and every failure state** |
| `fgQuaternary` | `#625D5C` | disabled, past events, decorative numerals **only — fails AA** |
| `silver` | `#C9CCD1` | the Alam mark's flat fallback |
| `metalFloor` / `metalFlat` | `#8A8F94` / `#E8E8EA` | darkest legal metallic stop / metal flattened below 28 sp |

## 5. Semantic colours — and the rule that overrides them

Sonner's dark formula: bg 6–10 % L, border +8 L, text 65–81 % L, hue locked. Twelve tokens, three per state — the
Token column §11.1 names exactly:

| State | `…Bg` | `…Border` | `…Fg` |
|---|---|---|---|
| success | `successBg` `#001F0F` | `successBorder` `#003D1B` | `successFg` `#59F2A6` |
| info | `infoBg` `#000D1F` | `infoBorder` `#19233E` | `infoFg` `#5896F3` |
| warning | `warningBg` `#1D1F00` | `warningBorder` `#2E2E00` | `warningFg` `#F3CF58` |
| error | `errorBg` `#25040A` | `errorBorder` `#490813` | `errorFg` `#F994A5` |

There is no flat `success`/`warning`/`info` colour: a semantic state is always the triplet, never a lone swatch.

> **🔴 Red is the BRAND, not the alarm.** A `rejected` application, an expired event, a failed sync, a failed upload,
> an offline state — **none of these turn crimson.** They resolve to `fgTertiary` `#8E8886` with a `Broken`-style icon.
> Colouring a refusal in the organisation's own colour reads as celebration. The `error` triplet appears **only** in
> transient toasts and inline field validation — never as a screen state, never on the `rejected` status card
> (`docs/02-SPECIFICATION.md`).

**Status → colour**, binding `users/{uid}.status` and `applications/{uid}.status` (`docs/04-DATA-MODEL.md`):
`pending` → `surface3` + `hairline` + rotating conic ember (`redA18`), text `fgSecondary`, `Broken` icon @
`fgTertiary` · `approved` → `surface3` + `hairlineEmphasis`, text `fg`, `Bold` icon @ accent · `rejected` →
`surface3` + `hairline`, text `fgTertiary`, `Broken` icon @ `fgTertiary`.

## 6. Overlays, scrims, shadows

```
scrimModal  = #B3000000                                        // 70 % — behind sheets and dialogs
scrimPhoto  = LinearGradient(bottomCenter → topCenter, [#0B0B0B 0%, #0B0B0B 20%, transparent 100%])
scrimHeader = #CC0B0B0B + BackdropFilter(sigma 18)             // the ONE BackdropFilter on screen
navScrimFlat = #EB171717                                       // 92 % — tier-C stand-in for the blur (07 §7)
scrimViewer = #FF000000                                        // photo viewer only
shadowFloat = [BoxShadow(#4D000000, (0,1), blur 2), BoxShadow(#66000000, (0,8), blur 24)] // FAB, toast
shadowSheet = [BoxShadow(#8C000000, (0,-8), blur 40)]          // bottom sheet, dialog
```

Exactly two shadows exist; everything else elevates by light (§2). `ThemeData(shadowColor: transparent)` plus
`elevation: 0` and `surfaceTintColor: transparent` on `CardTheme`, `AppBarTheme` (including
`scrolledUnderElevation`), `NavigationBarTheme`, `DialogTheme` and `BottomSheetTheme` — M3's tonal overlay would
otherwise wash `#171717` toward the seed hue.

## 7. Gradient recipes

```
// azadari: the lesson is the DISTRIBUTION — flat silver for 22 %, the whole colour event between
// 30–71 %, then a long tail into black. Splash and majlis-detail hero only.
azadari    = LinearGradient(topCenter → bottomCenter,
               [#C9CCD1, #B9BCC2, #8E6572, #C8102E, #8F0B20, #4A0912, #1A0508, #0B0B0B],
               stops: [0.00, 0.22, 0.32, 0.47, 0.60, 0.73, 0.86, 1.00])
majlisCard = LinearGradient(180°, [#171717 0%, #101010 55%, #0B0B0B 100%]) + topBorderSheen
ember      = SweepGradient(startAngle: π, colors: [#C8102E, #E63946, #6B6B6B, #C8102E])
               → ImageFiltered(blur σ 75) → Opacity(0.16) → Positioned(bottom: −200)
seal       = RadialGradient(center: Alignment(−0.6,−0.6), radius: 0.9,
               colors: [#2EC8102E, transparent], stops: [0, 0.65])
alamMetal  = LinearGradient(135°, [#6E7378 0%, #D8DBDF 31%, #F2F4F6 44%, #9AA0A6 62%, #5B6065 100%])
alamSimple = LinearGradient(135°, [#ACAFBC, #FFFFFF])
alamSheen  = LinearGradient(110°, [transparent 40%, #FFFFFF 50%, transparent 60%])
```

The **110° angle with the tight 40/50/60 % band** is what makes `alamSheen` read as *metal* rather than *neon*. Apply
via `ShaderMask(blendMode: BlendMode.srcIn)`; sweep by translating stops over 2600 ms; any repeating instance runs an
8 s cycle with a 40 % dwell — a 2 s loop reads as a skeleton. **Metal guard:** a metallic gradient's darkest stop may
never fall below `metalFloor #8A8F94` (6.03:1); metal is permitted only at **≥ 28 sp**, flattening to `metalFlat
#E8E8EA` below that; and metal **never carries meaning** — it is never the sole signal for a state.

## 8. Computed WCAG contrast

WCAG 2.2 relative luminance, computed not estimated. Ground L: `#0B0B0B` 0.003346 · `#171717` 0.008570 · `#1E1E1F`
0.013029.

| Foreground | on `#0B0B0B` | on `#171717` | on `#1E1E1F` | Verdict |
|---|---|---|---|---|
| `fg #F7F5F4` | **18.11** | 16.49 | 15.33 | AAA everywhere |
| `fgSecondary #CFC9C7` | **12.03** | 10.96 | 10.18 | AAA |
| `silver #C9CCD1` | **12.22** | 11.13 | 10.35 | AAA |
| `fgTertiary #8E8886` | **5.64** | 5.14 | 4.77 | AA normal text ✔ on all three |
| `fgQuaternary #625D5C` | **3.04** | 2.77 | 2.57 | ✘ text — disabled / decorative only |
| **`red400 #E63946`** | **4.72** | **4.30** | **4.00** | **AA ✔ on `bg`/`surface1`/`surface2` ONLY** |
| `red300 #F2707A` | 6.91 | **6.29** | **5.85** | AA ✔ everywhere — **this is the red for cards** |
| **`red500 #C8102E`** | **3.34** | 3.05 | 2.83 | ✘ body text · ✔ graphics & UI components (3:1) on `bg` |
| `metalFloor #8A8F94` | 6.03 | 5.50 | 5.11 | AA ✔ |
| `fg #F7F5F4` on a `#C8102E` **fill** | **5.41** | — | — | AA ✔ — button labels are safe |

Semantic text on its own semantic bg: success **12.20** · info **6.56** · warning **11.12** · error **8.91**. All AA
or better. **Four non-negotiable consequences.** (1) **Never set `#C8102E` as a text colour below 24 sp** (18.66 sp
bold) — use `#E63946`. (2) **`#E63946` is the text red on ground only**: on `surface3`/`surface4` it drops to
4.30 / 4.00 and fails AA, so **red text on a card is `red300 #F2707A`** — `AGQColors.accentOn(surface)` (§11.1)
resolves this so no screen has to remember it. (3) A 1 px `#C8102E` hairline is a *graphic* (3:1 threshold) so 3.34:1
complies, but it may never be the **only** indicator of state — pair it with position, weight or icon. (4) `#625D5C`
may never carry information a user must read.

> Correction of record: the brief prints 18.4 for `#F7F5F4`, 5.5 for `#F7F5F4` on a crimson fill, and 9.86 for
> `#B4B6B8` on `#171717`. Recomputed: **18.11**, **5.41**, **8.81**. No verdict changes.

## 9. Typography

### 9.1 Families (four, all bundled — never `google_fonts` runtime fetch)

| Role | Family | Delivery | Notes |
|---|---|---|---|
| Urdu ≥ 16 sp, Roman-Urdu verse, Urdu display | **Gulzar** (OFL 1.1) | **on-demand Play Asset Pack** | Nastaliq + an original matching Latin; fetched only when `localePref` becomes `ur`/`urLatn` — the biggest single size win (Nastaliq faces are 300 KB–1.5 MB) |
| Urdu UI chrome < 16 sp | **Noto Naskh Arabic** (OFL 1.1) | base APK | buttons, tabs, chips, form labels, errors. **Nastaliq at `height ≥ 1.9` destroys a 44 dp button** |
| Latin UI, all numerals | **Inter Variable** (OFL 1.1; `wght 100–900`, `tnum`) | base APK | the only family here with a `wght` axis and tabular figures; the scale's off-grid weights depend on it. `16 §E`'s font table concerns the **Urdu** faces only — the Latin UI face is specified here |
| Fallback | **Noto Nastaliq Urdu** (OFL 1.1) | asset pack | `fontFamilyFallback` only |

`fontFamilyFallback: ['Inter','Gulzar','NotoNastaliqUrdu','NotoNaskhArabic']` so a stray Latin glyph inside an Urdu
string never falls back to a random system face. Register every OFL licence via `LicenseRegistry.addLicense()` at
boot. **`--tree-shake-icons` does not apply to text fonts.** Locale → family (drives the `{en, ur, urLatn}` content
maps in `docs/04-DATA-MODEL.md`): `en` LTR → Inter / Inter · `ur` **RTL** → Gulzar Nastaliq / Noto Naskh Arabic ·
`urLatn` **LTR** → Gulzar Latin / Inter. Numerals are always Inter with `tnum`, LTR-isolated inside `ur`.

### 9.2 Latin type scale

`letterSpacing` in Flutter is **logical pixels, not em** — `ls` is already converted. Weights are off-grid variable
axes (light-on-dark text visually gains weight, so medium goes *up* to 510 and bold *down* to 680);
`FontWeight.w500` snaps to 500, so you **must** use `fontVariations`.

| Role | size | wght | height | ls | Use |
|---|---|---|---|---|---|
| `displayXL` | 40 | 600 | 1.00 | −0.88 | splash wordmark only |
| `display` | 32 | 590 | 1.06 | −0.70 | majlis-detail hero title |
| `h1` | 28 | 590 | 1.14 | −0.62 | screen title (expanded app bar) |
| `h2` | 22 | 590 | 1.27 | −0.44 | section heading |
| `h3` | 17 | 560 | 1.40 | −0.20 | card title |
| `bodyLg` | 17 | 400 | 1.60 | 0 | lead paragraph, announcement body |
| `body` | 15 | 400 | 1.60 | −0.17 | default |
| `bodySm` | 14 | 400 | 1.50 | −0.18 | dense lists |
| `caption` | 13 | 400 | 1.50 | −0.13 | metadata, timestamps |
| `micro` | 12 | 510 | 1.40 | 0 | chips, badges |
| `overline` | 10 | 600 | 1.50 | **+2.2** | uppercase eyebrows ("MAJLIS · 1447") |
| `numeralHero` | 44 | 600 | 0.90 | −1.00 | countdown — `tabularFigures()` mandatory |
| `numeralOrnament` | 11 | 510 | 1.40 | +0.9 | Hijri dates, index numbers, "2024" — `fgQuaternary` |

Tracking scales with size (−0.011 em at 15 px → −0.022 em at 32 px+) and reaches **0 at ≤ 12 px**; small uppercase
labels take **+0.22 em positive**. Body 1.6 against display 1.0–1.14 *is* the editorial contrast.
`FontFeature.tabularFigures()` is **mandatory** on every counter, countdown, member number, year and time.

### 9.3 Urdu Nastaliq scale

Targets, not literals — the shipped `height` is `max(target, measuredNaturalRatio)` (§0 R3, §11.2).

| Role | size | height target | family | leadingDistribution | Use |
|---|---|---|---|---|---|
| `urVerse` | 24 | **2.05** | Gulzar | `proportional` | Noha lyrics, primary verse |
| `urVerseSm` | 20 | **2.10** | Gulzar | `proportional` | card-embedded verse (floor 18) |
| `urTitle` | 22 | 1.90 | Gulzar | `even` | majlis title, screen headings |
| `urBody` | 18 | 1.95 | Gulzar | `proportional` | Urdu prose, descriptions |
| `urLabel` | 15 | 1.55 | **Noto Naskh Arabic** | `even` | nav labels, tabs, buttons, chips, form labels, errors |

`letterSpacing: 0` **always** — spacing breaks a joined script. `TextAlign.start` always; **never
`TextAlign.justify`** (no kashida elongation in the engine, flutter#138788). **Never `TextOverflow.ellipsis` on RTL**
(flutter#99736) — `TextOverflow.fade` + `maxLines`. Avoid Nastaliq in `ListTile`, `Chip`, `Tab`, `AppBar.title` and
buttons: all impose heights — use `urLabel` (Naskh).

### 9.4 The nine RTL/LTR mixing rules

1. **Layout is direction-agnostic by construction:** `EdgeInsetsDirectional.only(start:, end:)`, `AlignmentDirectional`,
   `BorderDirectional`, `PositionedDirectional`, `TextAlign.start/.end`. **No `left`/`right` anywhere in `lib/`** —
   this makes the language switch a one-line change.
2. **App direction follows locale.** `supportedLocales: [en, ur, ur_Latn]` with **`en` first**. Flutter treats `ur` as
   RTL so `ur_Latn` would inherit RTL — fixed at source by a custom `WidgetsLocalizations` delegate returning **LTR
   for `ur_Latn`**, listed *before* `GlobalWidgetsLocalizations.delegate` (first supporting delegate wins), plus a
   `RemapLocale` shim mapping `ur_Latn → en_IN` (CLDR has no `ur_Latn`; `DateFormat('…','ur_Latn')` throws).
3. **Per-block override, not per-app.** The Noha reader's Urdu column is wrapped in
   `Directionality(textDirection: TextDirection.rtl)` even when the chrome is English.
4. **Isolate embedded runs** with U+2068 FSI … U+2069 PDI (LRI/RLI where the script is known) via one
   `AgqBidi.isolate(String)` helper — `intl`'s `BidiFormatter.wrapWithUnicode` emits the deprecated Unicode-6.2
   embeddings (LRE/RLE/PDF), so **write our own**. Isolate Latin runs inside Urdu, phone numbers (`LRM` before a
   leading `+`), URLs, time ranges, UPI IDs, unknown-script user content. **Never persist bidi controls to
   Firestore:** `AgqBidi.strip()` before every `Uri.parse`, `tel:`, `wa.me`, UPI string, `searchTokens[]` entry and ID.
5. **Latin digits (0-9) everywhere**, including in `ur`: the countdown and all tabular alignment depend on `tnum`,
   which Nastaliq faces do not ship, and Eastern digits are bidi class AN. `toAsciiDigits()` runs before every URI,
   query and Firestore write.
6. **Never split Urdu below word level** — per-rune splitting destroys contextual shaping and the letters visibly
   disconnect. **Urdu animates per line**, at most per word; Roman Urdu and English may animate per character.
7. **No synthetic bold, no `letterSpacing`, no skew, no per-glyph transform on Nastaliq.** For emphasis change colour
   or size, or use the family's real `wght` axis.
8. **Mirror asymmetric motion:** in RTL, staggers run from last, cards enter from `dx: +28` not `−28`, avatar stacks
   overlap in reverse, progress fills right-to-left. **Do NOT mirror** media transport controls and scrubbers, the
   Alam and wordmark, photographs, checkmarks, clocks, or **the donation QR** — wrap each in an explicit
   `Directionality(textDirection: TextDirection.ltr)`.
9. **Every Urdu string carries `Semantics(attributedLabel:)` with the correct locale** so TalkBack switches TTS voice;
   animated text is `ExcludeSemantics` with a static `Semantics` sibling.

## 10. Spacing, radius, elevation, iconography

**Spacing — 4 pt grid:** `2 · 4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 · 48 · 64`. Screen gutter **20** on phones (not 16 —
the wider gutter is half of what makes a list feel premium), **24** at ≥ 600 dp. Section-to-section **32**;
heading-to-content **12**; card padding 16 compact / 20 default / 24 hero. List row min height **64**, two-line **76**,
avatar row **56**. Grid gap **inverts with column count**: 24 at 1 col, 16 at 2+, 12 at 3+. Bottom content padding =
`MediaQuery.paddingOf(context).bottom + 88` so the last row clears the nav bar.

**Radius:** `4` badge · `8` chip/input/small button · `12` button/icon tile · `16` **card, the default** · `20` large
card and QR plate · `28` bottom-sheet top corners · `999` pill/avatar. Every radius ≥ 16 uses
**`cornerSmoothing: 0.6`** (squircle); a plain circular arc visibly disagrees with the icon set's 60 %-smoothed
corners at 20 dp on a dark card. **Elevation:** surface step + `hairline` + `edgeLight`; the two shadows of §6 are the
only others in the product.

**Iconography:** Iconsax free tier, 24 px grid; mono styles (`Linear`/`Bold`/`Broken`) compiled to one icon font →
`Icon(AgqIcons.majlis)` inheriting `IconTheme`; duotone (`Bulk`, `Two-tone`) shipped as `vector_graphics` `.vec`
because a font glyph cannot hold two colours. **The style matrix is the state model:** inactive nav / secondary action
→ `Linear` @ `fgTertiary` · active nav / primary action → `Bold` @ accent · selected not focused → `Bulk` (20 % fill)
@ `red500` · decorative / category header → `Two-tone` silver + `red500` · **pending / unverified / rejected / failed
→ `Broken` @ `fgTertiary`** (segmented strokes literally read "incomplete"). Sizes **20 / 24 / 28 / 32**; never mix
stroke weights across sets — on near-black, light strokes bloom ~10 % heavier and a 1.5 vs 2.0 px mismatch is visible
at 24 px. Pure `#F7F5F4` icons: **one focal element per screen**. Tap targets `BoxConstraints(minWidth: 48,
minHeight: 48)`. Icon state changes cross-fade over 180 ms (`AGQDur.quick`), never hard-swap.

## 11. `lib/theme/` — the code

**File layout is owned by `docs/03-ARCHITECTURE.md` §2; this section describes contents, never paths.**

`lib/theme/tokens/{colors,spacing,radii,type,durations,curves,springs,gradients}.dart` —
`colors.dart` AGQColors (every `Color` in the product; no other file may hold one) · `spacing.dart`/`radii.dart`
AGQSpacing, AGQRadii, AGQInsets (the only `EdgeInsets` factories) · `type.dart` AGQTypography (§9.2 + §9.3) ·
`durations.dart`/`curves.dart`/`springs.dart` AGQDur/AGQCurve/AGQSprings (specified in
`docs/07-MOTION-3D-SPEC.md`) · `gradients.dart` the §7 recipes and the two §6 shadows. Then
`lib/theme/agq_tokens.dart` `ThemeExtension<AGQTokens>` · `lib/theme/app_theme.dart` `ThemeData` assembly, **dark
only** — elevation 0, transparent tints, no shadow colour · `lib/theme/nastaliq_metrics.dart` AGQNastaliqMetrics +
NastaliqText. The AGQSquircle `ShapeBorder` (Open question 3) sits beside them in `lib/theme/`.

`lib/ui/ui.dart` and `lib/theme/**` are the only paths permitted to import `package:flutter/material.dart`.
`lib/theme/` needs it because the barrel deliberately hides `Theme`, and `AGQTokens.of(context)` must call
`Theme.of(context).extension<AGQTokens>()`. Nothing else in `lib/` may (ADR-0010,
`docs/15-AI-EXECUTION-CONTRACT.md` §6). Use `Color(0x00000000)` not `Colors.transparent`, and
`.withValues(alpha:)` not the deprecated `.withOpacity()`.

### 11.1 `AGQTokens` and `AGQColors`

`AGQColors` is an **`abstract final class` of `static const Color` constants only**, plus one helper
`static Color accentOn(Color surface)` (§8 consequence 2). It holds one constant per row of the §1–§5 tables,
**named exactly as the Token column**. The Muharram-desaturated accent is **not** a constant: `accent` and
`accentOnCard` live on `ThemeExtension<AGQTokens>` in `lib/theme/agq_tokens.dart` (`AGQTokens.normal` /
`AGQTokens.muharram`), which supplies `lerp()` for free and is what `Theme.of(context).extension<AGQTokens>()`
returns. **Muharram mode is a `ThemeData` swap, never a manual lerp**, and a colour-constant class never
duplicates `lerp`.

```dart
@immutable
class AGQTokens extends ThemeExtension<AGQTokens> {
  const AGQTokens({required this.accent, required this.accentOnCard,
                   required this.typography, required this.nastaliq});
  /// The ONE runtime-variable pair — Muharram mode desaturates both. Every other colour
  /// is a compile-time constant on AGQColors, reached statically.
  final Color accent, accentOnCard;
  // Named typography, NOT type: ThemeExtension already declares a type getter that
  // ThemeData uses as the extensions-map key; shadowing it silently breaks
  // Theme.extension<AGQTokens>() lookup. (Corrected 2026-08-12 - the earlier revision
  // of this snippet said type and would not have worked.)
  final AGQTypography typography; final AGQNastaliqMetrics nastaliq;
  // Spacing, radii, gradients and shadows are compile-time constants reached statically
  // (AGQSpacing.gutter, AGQRadii.card) and are deliberately NOT on the extension: only
  // colour, type and the measured font metrics vary at runtime, so only they lerp.
  static AGQTokens of(BuildContext c) => Theme.of(c).extension<AGQTokens>()!;

  static AGQTokens normal(AGQTypography t, AGQNastaliqMetrics n) => AGQTokens(
      accent: AGQColors.red400, accentOnCard: AGQColors.red300, typography: t, nastaliq: n);
  static AGQTokens muharram(AGQTypography t, AGQNastaliqMetrics n) => AGQTokens(
      accent: AGQColors.muharramAccent, accentOnCard: AGQColors.muharramAccent,
      typography: t, nastaliq: n);

  @override
  AGQTokens copyWith({Color? accent, Color? accentOnCard,
                      AGQTypography? typography, AGQNastaliqMetrics? nastaliq}) =>
      AGQTokens(accent: accent ?? this.accent, accentOnCard: accentOnCard ?? this.accentOnCard,
                typography: typography ?? this.typography, nastaliq: nastaliq ?? this.nastaliq);

  @override
  AGQTokens lerp(covariant AGQTokens? o, double t) => o == null ? this : AGQTokens(
      // Muharram mode is the ONLY palette transition in the product: the accent
      // desaturates toward #B9A7A9. Type and metrics snap — never lerp a font size.
      accent: Color.lerp(accent, o.accent, t)!,
      accentOnCard: Color.lerp(accentOnCard, o.accentOnCard, t)!,
      typography: t < 0.5 ? typography : o.typography, nastaliq: t < 0.5 ? nastaliq : o.nastaliq);
}

abstract final class AGQColors {
  // One `static const Color` per row of the §1–§5 tables, named exactly as the Token
  // column: bg, bgMarketing, surface1..surface5, qrPlate, hairlineFaint, hairline,
  // hairlineStrong, hairlineEmphasis, edgeLight, red900..red200, redA08..redA50,
  // fg, fgSecondary, fgTertiary, fgQuaternary, silver, metalFloor, metalFlat,
  // successBg/successBorder/successFg, infoBg/…, warningBg/…, errorBg/…,
  // scrimModal, scrimViewer, navScrimFlat. The load-bearing ones:
  static const bg = Color(0xFF0B0B0B);
  static const surface1 = Color(0xFF101011), surface2 = Color(0xFF141415);
  static const surface3 = Color(0xFF171717), surface4 = Color(0xFF1E1E1F);
  static const surface5 = Color(0xFF232325), muharramAccent = Color(0xFFB9A7A9);
  static const red500 = Color(0xFFC8102E); // FILLS AND GRAPHICS ONLY  — 3.34:1
  static const red400 = Color(0xFFE63946); // text on bg/surface1/2    — 4.72:1
  static const red300 = Color(0xFFF2707A); // text on surface3/4/5     — 6.29:1

  /// The AA-compliant red for text on [surface]. `#E63946` is AA only on
  /// bg/surface1/surface2 (4.72); on surface3+ it drops to 4.30 and fails.
  /// Enforces §8 consequence 2 so no screen has to remember it.
  static Color accentOn(Color surface) =>
      (surface == bg || surface == surface1 || surface == surface2) ? red400 : red300;
}
```

### 11.2 `AGQNastaliqMetrics` — the runtime probe

The natural line-height ratio of the shipped Gulzar face is **unknown and must never be hardcoded**
(`docs/16-RESEARCH-FINDINGS.md` §E, Unresolved item 7). Gulzar arrives in an on-demand asset pack, so the probe is
re-runnable and its result invalidates the theme.

```dart
class AGQNastaliqMetrics {
  const AGQNastaliqMetrics({required this.nastaliqRatio, required this.naskhRatio});
  final double nastaliqRatio, naskhRatio;
  /// Pre-measurement default ONLY — deliberately generous. Too much leading is ugly, too
  /// little clips glyphs, and only one of those is a bug.
  static const fallback = AGQNastaliqMetrics(nastaliqRatio: 2.10, naskhRatio: 1.60);
  /// Exercises the tallest ascenders and deepest descenders in the real Noha corpus: retroflex
  /// and descending loops, i'raab, the ye-hamza cluster, and U+FDFA (ﷺ) — the tallest composite
  /// the app will ever render.
  static const _probeGlyphs = 'ھجٹگےئ حُسَین ﷺ';

  static double _measure(String family, {double px = 100}) {
    final tp = TextPainter(      // height: null — measuring the FONT's metrics, not ours
      text: TextSpan(text: _probeGlyphs,
          style: TextStyle(fontFamily: family, fontSize: px, height: null)),
      textDirection: TextDirection.rtl, maxLines: 1, textScaler: TextScaler.noScaling,
    )..layout();
    final ratio = tp.preferredLineHeight / px;
    tp.dispose();
    return ratio;
  }

  /// Call after WidgetsFlutterBinding.ensureInitialized(), and AGAIN from the asset-pack
  /// completion callback; push the result into the AGQTokens provider both times.
  static AGQNastaliqMetrics probe() => AGQNastaliqMetrics(
      nastaliqRatio: _measure(AGQFonts.gulzar), naskhRatio: _measure(AGQFonts.naskh));

  /// THE RULE: never below the font's natural ratio. Design targets are floors the font may
  /// raise, never ceilings it can be forced under. == / hashCode compare both ratios, so a
  /// late asset-pack probe rebuilds the theme.
  double heightFor(double designTarget, {bool naskh = false}) =>
      math.max(designTarget, naskh ? naskhRatio : nastaliqRatio);
}
```

Write the first measured value into `docs/16-RESEARCH-FINDINGS.md` Unresolved item 7 in the session it is read. If it
exceeds 2.10, every `height` target in §9.3 is decorative and the leading is font-driven — correct, not a bug.

### 11.3 `NastaliqText` — the anti-clipping widget

Flutter does not clip text to font vertical metrics. Clipping is *always* caused by (1) `height` below the natural
ratio, (2) a fixed-height ancestor, or (3) `TextHeightBehavior(applyHeightToFirstAscent: false)`. This widget makes
all three impossible.

```dart
class NastaliqText extends StatelessWidget {
  const NastaliqText(this.data,
      {super.key, required this.style, this.maxLines, this.textAlign = TextAlign.start});
  final String data;
  final TextStyle style;   // always from AGQTypography — never constructed inline
  final int? maxLines; final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final size = style.fontSize!;
    // (1) height can only ever be RAISED by the measured ratio, never lowered.
    final resolved = style.copyWith(
        height: AGQTokens.of(context).nastaliq
            .heightFor(style.height ?? 1.0, naskh: style.fontFamily == AGQFonts.naskh),
        letterSpacing: 0);                     // never spacing on a joined script

    return LayoutBuilder(builder: (context, constraints) {
      final tp = TextPainter(
        text: TextSpan(text: data, style: resolved), maxLines: maxLines,
        textDirection: Directionality.of(context), textAlign: textAlign,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: constraints.maxWidth);
      final needed = tp.height;
      tp.dispose();
      final starved = constraints.hasBoundedHeight && constraints.maxHeight < needed;
      // (2) fixed-height ancestor: fail loudly in debug, survive in release.
      assert(!starved, 'NastaliqText got ${constraints.maxHeight}dp, needs $needed dp at ${size}sp. '
          'Nastaliq must never sit in a fixed-height box (ListTile, Chip, Tab, AppBar.title, '
          'SizedBox, a fixed-height Row). Remove it, or use AGQTypography.urLabel (Naskh).');

      Widget text = Text(data,
          style: resolved, maxLines: maxLines, textAlign: textAlign, softWrap: true,
          // NEVER ellipsis on RTL (flutter#99736) — fade is the only safe overflow.
          overflow: TextOverflow.fade,
          // (3) both flags stay true; `even` only for the single-line styles (§0 R2).
          textHeightBehavior: TextHeightBehavior(
              applyHeightToFirstAscent: true, applyHeightToLastDescent: true,
              leadingDistribution: resolved.leadingDistribution
                  ?? TextLeadingDistribution.proportional),
          // A strut is a FLOOR, never a ceiling: forceStrutHeight stays false.
          strutStyle: StrutStyle(fontFamily: resolved.fontFamily, fontSize: size,
              height: resolved.height, leading: 0, forceStrutHeight: false));
      // Release-mode net: paint outside a too-small parent rather than lose a descender;
      // Flutter does not clip by default, so the glyphs survive.
      return starved
          ? OverflowBox(minHeight: 0, maxHeight: double.infinity,
              alignment: Alignment.center, child: text)
          : text;
    });
  }
}
```

Any parent that must clip uses `Clip.hardEdge` — **never `Clip.antiAliasWithSaveLayer`** (hidden `saveLayer`,
`docs/16-RESEARCH-FINDINGS.md` §B).

### 11.4 `AGQTypography`

```dart
class AGQFonts {
  static const inter = 'Inter', gulzar = 'Gulzar', naskh = 'NotoNaskhArabic';
  static const fallbacks = <String>[inter, gulzar, 'NotoNastaliqUrdu', naskh];
}

class AGQTypography {
  const AGQTypography(this._n);
  final AGQNastaliqMetrics _n;
  static const _prop = TextLeadingDistribution.proportional, _even = TextLeadingDistribution.even;

  static TextStyle _latin(double size, int wght, double h, double ls, {bool tnum = false}) =>
      TextStyle(fontFamily: AGQFonts.inter, fontFamilyFallback: AGQFonts.fallbacks,
          fontSize: size, height: h, letterSpacing: ls, leadingDistribution: _even,
          fontVariations: [FontVariation('wght', wght.toDouble())],
          fontFeatures: tnum ? const [FontFeature.tabularFigures()] : null);

  // §9.2 — one getter per table row, arguments in column order (size, wght, height, ls).
  TextStyle get displayXL => _latin(40, 600, 1.00, -0.88);
  TextStyle get body => _latin(15, 400, 1.60, -0.17);
  TextStyle get numeralHero => _latin(44, 600, 0.90, -1.00, tnum: true);
  // …display, h1, h2, h3, bodyLg, bodySm, caption, micro, overline and numeralOrnament
  // transcribe the remaining §9.2 rows verbatim; numeralOrnament also takes tnum: true.

  TextStyle _urdu(double size, double target, String family, TextLeadingDistribution ld) =>
      TextStyle(fontFamily: family, fontFamilyFallback: AGQFonts.fallbacks, fontSize: size,
          height: _n.heightFor(target, naskh: family == AGQFonts.naskh),
          letterSpacing: 0, leadingDistribution: ld);  // never non-zero on Arabic script

  // §9.3 — always rendered through NastaliqText, never a bare Text().
  TextStyle get urVerse   => _urdu(24, 2.05, AGQFonts.gulzar, _prop);
  TextStyle get urVerseSm => _urdu(20, 2.10, AGQFonts.gulzar, _prop);
  TextStyle get urTitle   => _urdu(22, 1.90, AGQFonts.gulzar, _even);
  TextStyle get urBody    => _urdu(18, 1.95, AGQFonts.gulzar, _prop);
  TextStyle get urLabel   => _urdu(15, 1.55, AGQFonts.naskh,  _even);
  /// Roman Urdu: Gulzar's matching Latin at Latin metrics (§0 R1).
  TextStyle get urLatnVerse => _latin(19, 400, 1.75, 0).copyWith(fontFamily: AGQFonts.gulzar);
}
```

## 12. The contract

> **No raw hex, no raw `Duration`, no raw `Curve`, no raw `EdgeInsets`/`BorderRadius` literal exists anywhere outside
> `lib/theme/`.** Colours resolve through the static `AGQColors` members, or `AGQTokens.of(context).accent` /
> `.accentOnCard` for the one runtime-variable pair; spacing through
> `AGQSpacing`/`AGQInsets`; motion through `AGQDur`/`AGQCurve`; every user-facing string through ARB in `lib/l10n/`.
> That constraint is what makes fifteen screens built over three weeks look like one designed product.

Enforced by `tool/check_tokens.dart` **(Day 1 — the file does not exist yet)**, in the same CI job as
`flutter analyze` and ahead of it. It is plain Dart, not shell, so it runs identically on Windows and on Linux
runners; the greps below state the rule it implements (`EdgeInsets.zero` and `BorderRadius.zero` are the only
literals permitted outside `lib/theme/`):

```bash
! grep -rnE "Color\(0x|Duration\(milliseconds|Curves\.|EdgeInsets\.(all|only|symmetric)\(" \
    lib --include='*.dart' | grep -v '^lib/theme/'          # token literals outside the theme
! grep -rnE "Curves\.(fastOutSlowIn|elasticOut|bounceOut)|TextOverflow\.ellipsis|TextAlign\.justify|Clip\.antiAliasWithSaveLayer|withOpacity\(" \
    lib --include='*.dart'                                  # banned everywhere, theme included
```

`TextOverflow.ellipsis` and `TextAlign.justify` are banned **globally**, not merely in RTL code — a string that is
Latin today becomes Urdu the moment an admin edits `title.ur`. Golden coverage (`alchemist`, 5–10 goldens maximum,
primitives only — `docs/09-QA-TEST-PLAN.md`): the surface ladder with hairline + edgeLight; the full Latin scale; the
Urdu scale at the probed ratio; the status colour map; the Sanad frame.

## Open questions

1. **Does the shipped Gulzar face expose a variable `wght` axis and `tnum`?** Inter is retained for all chrome and
   numerals precisely because this is unknown (§0 R1), but if Gulzar's Latin is single-weight then `urLatnVerse`
   cannot carry emphasis by weight. **Recommendation:** probe the axes with `FontVariation` on Day 1; if absent,
   express Roman-Urdu emphasis by size and colour only.
2. **Muharram-mode scope.** `AGQTokens.muharram` desaturates the accent only; the brief also halves ambient amplitude
   and caps decorative motion, which are motion tokens. **Recommendation:** colour half here, motion half in
   `docs/07-MOTION-3D-SPEC.md`, both driven by one `muharramModeProvider` reading `config/calendar`.
3. **Squircle.** `smooth_corner` / `figma_squircle` are **not on the approved dependency list**
   (`docs/15-AI-EXECUTION-CONTRACT.md` §4). **Recommendation:** implement `cornerSmoothing: 0.6` as a ~60-line
   `ShapeBorder` in `lib/theme/agq_squircle.dart` and record an ADR; do not silently add the package.
4. **Asset-pack timing for Gulzar.** Switching `localePref` to `ur` while offline leaves the Nastaliq face unavailable
   and Urdu falls back to Noto Naskh Arabic at Nastaliq sizes. **Recommendation:** treat that as the designed degraded
   state (Naskh ships in the base APK), surface a quiet one-line notice, never block the switch on a download.
