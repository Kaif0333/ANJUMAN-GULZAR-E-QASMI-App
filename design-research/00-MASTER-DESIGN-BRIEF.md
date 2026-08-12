# 00 — MASTER DESIGN BRIEF
## Anjuman Gulzar E Qasimi · Flutter (Android + iOS) · the document we open before every screen

This is not a summary of the nine research dossiers. It is the **decision record**. Where the
research offered options, a choice has been made here and the alternatives are named and rejected.
Every number below is either read from a real source (dossiers 01–09) or derived and marked
`DERIVED`. Nothing in `lib/` may contain a raw hex, a raw `Duration`, or a raw `Curve` — everything
resolves through the token classes defined in §9.

Source dossiers: `01-motion-engines` · `02-component-libraries-a` · `03-component-libraries-b` ·
`04-dark-design-inspiration` · `05-shaders-gradients-backgrounds` · `06-icons-assets-motion-tools` ·
`07-micro-interactions` · `08-ai-design-tooling` · `09-flutter-ecosystem`.

---

## Design direction

### **CHIRAGH** — چراغ, "the lamp"

One silver light held in near-total darkness, and a single crimson seal.

The screen is an unlit room, not a black rectangle: grounds sit at `#0B0B0B`, never `#000000`, and
every surface above them is raised by **+2–3 % lightness, never by a shadow** (Linear's dark ladder,
dossier 04 §2.1 — in dark mode Linear aliases *every* shadow token to transparent). Separation is
done with 1 px translucent-white hairlines and a **6 % white edge-light** along the top of raised
objects, so cards read as *lit from above* rather than *floating over nothing*. A 256 px film-grain
tile at ~4 % sits over the whole app so the near-black gradients read as photographed stock instead
of banded LCD. Silver — the metallic `#ACAFBC → #FFFFFF` gradient — is reserved almost entirely for
the Alam and the wordmark; it is the app's only "precious" material and it loses all meaning if it
appears on buttons. Crimson `#C8102E` behaves like a wax seal: small, deliberate, load-bearing,
never a wash. Motion is front-loaded and long-tailed (`Cubic(0.625, 0.05, 0, 1)`), slow to arrive
and instant to react, and there is exactly **one** infinite animation in the entire product.
The register is a *plaque*, not a *dashboard*.

### Rejected: "Gilded Arabesque"
Gold foil, tessellated girih patterns as full-bleed backgrounds, arabesque frames on every card,
ornate display type. **Rejected because** gold + dense pattern is the visual language of *weddings,
Eid and mawlid* — festive registers. Azadari is mourning. It is also the exact cliché the reference
mockups already fell into ("only 5 % good"), and pattern-behind-Urdu is a legibility disaster: at
`height: 2.0` Nastaliq descenders need clean ground. We keep *one* ornament — a four-corner hairline
frame (§6.2) — and nothing else.

### Rejected: "Neon Ember"
Glassmorphic cards everywhere, neon crimson glow at 25–40 % opacity, conic beams, aurora
backgrounds, elastic springs. **Rejected because** dossier 04 §2.9 pins premium ambient glow at
`--glow-opacity: 0.03–0.04` over an 80 px blur; anything ≥ 8 % reads gamer/crypto. Also
`BackdropFilter` is the single most expensive widget in Flutter (dossier 09 §5.6) and our real
device profile is mid-range Android in Allahabad. Glass survives in exactly two places (§7.4);
glow survives at 3–8 % only.

### Rejected: "Material Community"
Stock Material 3: `useMaterial3` defaults, tonal surface tint, `Curves.fastOutSlowIn` everywhere,
elevation shadows, `FilledButton` purple-ish seed. **Rejected because** dossier 04 §4 is explicit —
`cubic-bezier(0.4, 0, 0.2, 1)` appears only on sites that never customised their framework. M3's
tonal elevation overlay actively washes `#171717` toward the seed hue. We ship M3 as a *skeleton*
with `surfaceTintColor: Colors.transparent`, `shadowColor: Colors.transparent`, `elevation: 0`
globally, and `Curves.fastOutSlowIn` / `Curves.ease` **banned by lint note**.

> Footnote rejection: **neumorphism**. It is the single largest aesthetic cluster in the Flutter
> component ecosystem (27 of 270 components, dossier 09 §4) and it is categorically impossible here —
> soft-UI needs a mid-grey surface and two-directional light; on `#0B0B0B` it collapses to invisible
> mush.

---

## Color system

All values are opaque `Color(0xFF……)` unless an alpha is written. Ladder deltas follow Linear's
+2–3 % lightness rule; `#171717` is kept because it is simultaneously our brief, Magic UI's `--card`
and dark.design's `--card` (three independent confirmations, dossiers 02 §4 and 04 §1).

### Ground / elevation (5 steps)

| Token | Hex | Use |
|---|---|---|
| `bg` | `#0B0B0B` | scaffold, the room |
| `surface1` | `#101011` | sticky headers, sunken wells, scrolled app bar |
| `surface2` | `#141415` | list rows, sheets, input fills |
| `surface3` | `#171717` | **cards** — the default object |
| `surface4` | `#1E1E1F` | pressed / hovered / raised card, menus, popovers |
| `surface5` | `#232325` | dialog on top of a sheet (rare; two layers max) |
| `bgMarketing` | `#050506` | full-bleed splash & majlis-detail hero only |

Rule: **never stack more than three surface levels on one screen.** If you need a fourth, you need a
route.

### Hairlines & edge light

| Token | Value | Use |
|---|---|---|
| `hairlineFaint` | `#0DFFFFFF` (white 5 %) | list dividers, inset 16 dp from the leading edge |
| `hairline` | `#14FFFFFF` (white 8 %) | **the default border** — every card, every field |
| `hairlineStrong` | `#24FFFFFF` (white 14 %) | pressed / focused border |
| `hairlineEmphasis` | `#33FFFFFF` (white 20 %) | selected state, current step |
| `edgeLight` | `LinearGradient(topCenter→center, [#0FFFFFFF, transparent])` | 1–2 px top-edge bevel on any raised object. **This is what replaces the shadow.** |

Flutter has no inset `box-shadow` (dossier 03 §7.3, dossier 04 appendix): reproduce Linear's
four-layer glass button as `Border.all(hairline)` + `edgeLight` gradient overlay + at most
`BoxShadow(Color(0x1A000000), offset: Offset(0,4), blurRadius: 4)`.

### Crimson ramp

| Token | Hex | Use |
|---|---|---|
| `red900` | `#3A0710` | deepest gradient tail |
| `red800` | `#550A18` | ember gradient mid |
| `red700` | `#7A0A1C` | gradient start, pressed fill |
| `red600` | `#A00C24` | button pressed |
| `red500` | **`#C8102E`** | **brand primary — fills, seals, indicators, progress** |
| `red400` | **`#E63946`** | **accent — text, icons, anything ≤ 18 sp** |
| `red300` | `#F2707A` | link text on dark, focused label |
| `red200` | `#F8A9AF` | inline error text |

Alpha ladder (lifted verbatim from KokonutUI spotlight-cards, dossier 02 §2.10 — it is a
ready-made accent system):
`redA08 #14C8102E` (8 %, static card tint) · `redA09 #17C8102E` (9 %, icon-badge fill) ·
`redA18 #2EC8102E` (18 %, press glow) · `redA19 #30C8102E` (19 %, inset ring on icon badge) ·
`redA50 #80C8102E` (50 %, accent-underline gradient start).

**The decisive rule:** `#C8102E` is a *fill and graphic* colour; `#E63946` is a *text and icon*
colour. See contrast notes below — this is not taste, it is WCAG.

### Foreground (warm, deliberately)

Linear's secondary text carries a cool blue cast (`#D0D6E0`). We invert it: mournful-**but-warm**
means the greys lean red/ochre, not blue.

| Token | Hex | Use |
|---|---|---|
| `fg` | `#F7F5F4` | primary text. **Never `#FFFFFF`** — pure white halates on OLED |
| `fgSecondary` | `#CFC9C7` | subtitles, body on cards |
| `fgTertiary` | `#8E8886` | metadata, dates, captions, inactive icons |
| `fgQuaternary` | `#625D5C` | disabled, past-events, decorative numerals **only — fails AA** |
| `silver` | `#C9CCD1` | the Alam mark's flat fallback colour |

### Silver / metallic treatment

```
alamMetal  = LinearGradient(135°, [#6E7378 0%, #D8DBDF 31%, #F2F4F6 44%, #9AA0A6 62%, #5B6065 100%])
alamSimple = LinearGradient(135°, [#ACAFBC, #FFFFFF])              // Osmo's formula, dossier 04 §3
alamSheen  = LinearGradient(110°, [transparent 40%, #FFFFFF 50%, transparent 60%]) // SmoothUI shine-text
```
The **110° angle with the tight 40/50/60 % band** is what makes it read as *metal* rather than
*neon* (dossier 02 §2.2). Apply with `ShaderMask(blendMode: BlendMode.srcIn)`, animate the sweep by
translating the gradient over **2600 ms**, and use Magic UI's **8 s cycle with a 40 % dwell**
(sweep, then rest) for any repeating instance — a 2 s continuous loop reads as a loading skeleton.

**Accessibility guard:** a metallic gradient's darkest stop must never fall below `#8A8F94`
(6.03:1 on `#0B0B0B`) and metal is only permitted at **≥ 28 sp**. Below that, flatten to `#E8E8EA`.
Metal never carries meaning — it is never the only signal for state.

### Semantic colours (Sonner's dark formula: bg 6–10 % L, border +8 L, text 65–81 % L, hue locked)

| Role | bg | border | text |
|---|---|---|---|
| success | `#001F0F` | `#003D1B` | `#59F2A6` |
| info | `#000D1F` | `#19233E` | `#5896F3` |
| warning | `#1D1F00` | `#2E2E00` | `#F3CF58` |
| error / destructive | `#25040A` | `#490813` | `#F994A5` |

**Rule that overrides the palette:** red is our *brand*, not our *danger*. A rejected membership
application, a failed sync, an expired event — none of these turn red. They go to `fgTertiary`
`#8E8886` with a `Broken`-style icon. `#25040A/#F994A5` appears only in transient toasts and inline
field validation, never as a screen state.

### Overlays & scrims

```
scrimModal    = #B3000000   (70 % black) behind sheets and dialogs
scrimPhoto    = LinearGradient(bottomCenter→topCenter, [#0B0B0B 0%, #0B0B0B 20%, transparent 100%])
scrimHeader   = #CC0B0B0B   (80 %) + BackdropFilter(sigma 18)   // Linear's header recipe
scrimViewer   = #FF000000   full black for the photo viewer only
```
Images always get a **gradient scrim solid for the first 20 %**, never a flat opacity dim
(dossier 04 §7.14).

### Gradient recipes

```
// "Azadari" — the reverent vertical. Splash, majlis-detail hero. DERIVED from WebGradients 063.
LinearGradient(topCenter→bottomCenter,
  colors: [#C9CCD1, #B9BCC2, #8E6572, #C8102E, #8F0B20, #4A0912, #1A0508, #0B0B0B],
  stops:  [0.00,    0.22,    0.32,    0.47,    0.60,    0.73,    0.86,    1.00])
// The lesson is the DISTRIBUTION: flat silver for 22 %, the entire colour event between 30–71 %,
// then a long tail into black.

// "Majlis" — the card body. Near-invisible, which is the point.
LinearGradient(180°, [#171717 0%, #101010 55%, #0B0B0B 100%])
+ 1px top border LinearGradient(90°, [transparent, #1AFFFFFF, transparent])

// "Ember" — the ambient bloom behind the Alam. Lukacho's Background Lights, recoloured.
SweepGradient(startAngle: π, colors: [#C8102E, #E63946, #6B6B6B, #C8102E])
  → ImageFiltered(blur σ 75) → Opacity(0.16) → Positioned(bottom: -200)

// "Seal" — the icon-badge / quick-action tint
RadialGradient(center: Alignment(-0.6,-0.6), radius: 0.9,
  colors: [#2EC8102E, transparent], stops: [0, 0.65])
```

### Contrast notes — WCAG AA on `#0B0B0B` (computed, not estimated)

| Pair | Ratio | Verdict |
|---|---|---|
| `#F7F5F4` on `#0B0B0B` | **18.4:1** | AAA everywhere |
| `#CFC9C7` on `#0B0B0B` | **12.0:1** | AAA |
| `#C9CCD1` (silver) on `#0B0B0B` | **12.2:1** | AAA |
| `#8E8886` on `#0B0B0B` | **5.65:1** | AA normal text ✔ |
| `#8E8886` on `#171717` | **5.14:1** | AA normal text ✔ |
| `#B4B6B8` on `#171717` | **9.86:1** | AAA |
| `#625D5C` on `#0B0B0B` | **3.04:1** | ✘ text. Disabled / decorative only |
| **`#E63946` on `#0B0B0B`** | **4.72:1** | **AA normal text ✔ — this is the red you may set on text** |
| **`#C8102E` on `#0B0B0B`** | **3.34:1** | ✘ body text. ✔ large text (≥18.66 sp bold / 24 sp) and ✔ UI components & graphics (3:1) |
| `#F7F5F4` on a `#C8102E` fill | **5.5:1** | AA ✔ — button labels are safe |
| `#8A8F94` (metal's darkest legal stop) on `#0B0B0B` | **6.03:1** | AA ✔ |

Three consequences, non-negotiable: (1) **never set `#C8102E` as a text colour below 24 sp** — use
`#E63946`; (2) the 1 px `#C8102E` hairline is a *graphic*, so 3.34:1 is compliant, but never make it
the *only* indicator of state (pair with position, weight or icon); (3) `#625D5C` may never carry
information a user must read.

---

## Typography

### Families (three, bundled — never `google_fonts` runtime fetch)

| Role | Family | Notes |
|---|---|---|
| Latin UI + numerals | **Inter Variable** (`wght 100–900`, `tnum`) | off-grid weights via `fontVariations`, tabular figures for every counter |
| Roman-Urdu verse | **Source Serif 4 Variable** | the `book-serif-index` move (dossier 08 §1.2); editorial, readable at 17–19 sp with `height: 1.75` |
| Urdu script | **Noto Nastaliq Urdu** | verse, headings, any run ≥ 16 sp |
| Urdu UI chrome | **Noto Naskh Arabic** | buttons, tabs, chips, labels < 16 sp — **Nastaliq at `height: 2.0` destroys a 44 dp button** |

`fontFamilyFallback: ['Inter', 'NotoNastaliqUrdu', 'NotoNaskhArabic']` so a stray Latin glyph inside
an Urdu string never falls back to a random system face. Register the OFL licences via
`LicenseRegistry.addLicense`.

Weights use **off-grid variable axes** (Linear's optical correction, dossier 04 §2.7): light-on-dark
text visually gains weight, so medium goes *up* to 510 and bold comes *down* to 680 to stop it
blooming. `FontWeight.w500` snaps to 500 — you must use
`TextStyle(fontVariations: [FontVariation('wght', 590)])`.

### Latin type scale

`letterSpacing` in Flutter is **logical pixels, not em** — the `ls` column is already converted.

| Role | size | wght | height | ls | Use |
|---|---|---|---|---|---|
| `displayXL` | 40 | 600 | 1.00 | −0.88 | splash wordmark only |
| `display` | 32 | 590 | 1.06 | −0.70 | majlis-detail hero title |
| `h1` | 28 | 590 | 1.14 | −0.62 | screen title (expanded app bar) |
| `h2` | 22 | 590 | 1.27 | −0.44 | section heading |
| `h3` | 17 | 560 | 1.40 | −0.20 | card title |
| `bodyLg` | 17 | 400 | 1.60 | 0 | lead paragraph, news body |
| `body` | 15 | 400 | 1.60 | −0.17 | default |
| `bodySm` | 14 | 400 | 1.50 | −0.18 | dense lists |
| `caption` | 13 | 400 | 1.50 | −0.13 | metadata, timestamps |
| `micro` | 12 | 510 | 1.40 | 0 | chips, badges |
| `overline` | 10 | 600 | 1.50 | **+2.2** | uppercase eyebrows ("MAJLIS · 1447") |
| `numeralHero` | 44 | 600 | 0.90 | −1.00 | countdown, `tabularFigures()` |
| `numeralOrnament` | 11 | 510 | 1.40 | +0.9 | Hijri dates, index numbers, "2024" — `fgQuaternary` |

Tracking scales with size (−0.011 em at 15 px → −0.022 em at 32 px+) and goes to **0 at ≤ 12 px**.
Small uppercase labels take **+0.22 em positive** tracking. Body line-height 1.6, display 1.0–1.14 —
the contrast between airy body and tight display *is* "editorial".

`fontFeatures: [FontFeature.tabularFigures()]` is **mandatory** on every counter, countdown, price,
member number and time. Without it the digits jitter.

### Urdu scale (Nastaliq)

| Role | size | height | family |
|---|---|---|---|
| `urVerse` | 24 | **2.05** | Nastaliq |
| `urVerseSm` | 20 | **2.10** | Nastaliq |
| `urTitle` | 22 | 1.90 | Nastaliq |
| `urBody` | 18 | 1.95 | Nastaliq |
| `urLabel` | 15 | 1.55 | **Naskh** |

`letterSpacing: 0` always. `leadingDistribution: TextLeadingDistribution.even`.
`TextAlign.start` — **never `TextAlign.justify`**: Flutter's engine does not do kashida elongation,
so justified Nastaliq looks broken (dossier 09 §7.8).

### Mixing LTR Latin with RTL Urdu — the rules

1. **Layout is direction-agnostic by construction.** `EdgeInsetsDirectional.only(start:, end:)`,
   `AlignmentDirectional`, `BorderDirectional`, `TextAlign.start/.end`, `PositionedDirectional`.
   No `left`/`right` anywhere in `lib/`. This is what makes the language switch a one-line change.
2. **App direction follows locale**, via `GlobalWidgetsLocalizations.delegate` +
   `supportedLocales: [Locale('en'), Locale('ur')]`. Roman Urdu ships as `Locale('ur','Latn')` and
   stays **LTR**.
3. **Per-block override, not per-app**, for the Noha reader: the Urdu column is wrapped in
   `Directionality(textDirection: TextDirection.rtl)` even when the app chrome is English.
4. **Isolate embedded runs.** A Latin name or a date inside an Urdu sentence must be wrapped in
   U+2068 (FSI) … U+2069 (PDI), or the bidi algorithm will fling the punctuation to the wrong end.
   Build one helper `isolate(String s)`; use it in every mixed-content string.
5. **Digits: Latin (`0-9`) everywhere by default**, including in the Urdu locale, because our
   countdown and tabular alignment depend on `tnum` which Nastaliq faces do not ship. Eastern
   Arabic-Indic `۰۱۲۳۴۵۶۷۸۹` is a user setting only, and if enabled the odometer must switch to a
   hand-measured `TextPainter` slot width (NumberFlow explicitly supports neither RTL nor non-Latin
   digits — dossier 07 §2.6).
6. **Never split Urdu below word level.** Splitting an Arabic-script string per rune destroys
   contextual shaping (initial/medial/final forms) and the letters visibly disconnect. Urdu animates
   **per line**, at most per word. Roman Urdu and English may animate per character.
7. **No synthetic bold, no letter-spacing, no skew, no per-glyph transform on Nastaliq.** If emphasis
   is needed, change colour or size, or use the family's real `wght` axis.
8. **Mirror asymmetric motion.** In RTL, list staggers run `from: 'last'`, cards enter from
   `dx: +28` not `−28`, avatar stacks overlap in reverse, and progress fills right-to-left.
9. Urdu strings get `Semantics(attributedLabel:)` with the correct locale so TalkBack switches TTS
   voice; animated text is wrapped `ExcludeSemantics` with a static `Semantics(label:)` sibling.

---

## Spacing, radius, elevation, and iconography

### Spacing — 4 pt grid

`2 · 4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 · 48 · 64`

- Screen gutter **20** on phones (not 16 — the wider gutter is half of what makes a list feel
  premium), **24** on ≥ 600 dp.
- Section-to-section **32**; heading-to-content **12**; card padding **16** (compact) / **20**
  (default) / **24** (hero).
- List row min height **64**; two-line row **76**; avatar row **56**.
- Grid gap **inverts with column count** (dossier 04 §1): 24 at 1 column, 16 at 2+, 12 at 3+.
- Bottom safe inset: content bottom padding = `MediaQuery.padding.bottom + 88` so the last row
  clears the nav bar.

### Radius

`4` (badge) · `8` (chip, input, small button) · `12` (button, icon tile) · `16` (**card — default**) ·
`20` (large card, QR plate) · `28` (bottom-sheet top corners) · `999` (pill, avatar).

Use **`smooth_corner` / `figma_squircle` with `cornerSmoothing: 0.6`** for every radius ≥ 16.
Flutter's `BorderRadius` is a plain circular arc; at 20 dp on a dark card the difference against an
iOS-native squircle is visible, and our icon set (Iconsax, 60 %-smoothed corners) will disagree with
it (dossier 06 §A1).

### Elevation — by light, not shadow

```
ThemeData(shadowColor: Colors.transparent),
CardTheme(elevation: 0, surfaceTintColor: Colors.transparent),
AppBarTheme(elevation: 0, scrolledUnderElevation: 0, surfaceTintColor: Colors.transparent),
NavigationBarTheme(elevation: 0, surfaceTintColor: Colors.transparent),
```
A raised object = **surface step + hairline + edgeLight**. Exactly two real shadows exist in the app:

```
shadowFloat = [BoxShadow(#4D000000, offset (0,1),  blur 2),
               BoxShadow(#66000000, offset (0,8),  blur 24)]   // FAB, toast, floating pill
shadowSheet = [BoxShadow(#8C000000, offset (0,-8), blur 40)]   // bottom sheet, dialog
```
Nothing else gets a shadow. Ever.

### Iconography

- **System: Iconsax free tier** (6,000+ icons, 24 px grid, no in-app attribution required, explicit
  mobile-embedding permission — dossier 06 §A2). Keep raw SVGs out of any public repo.
- **Delivery:** mono styles (`Linear`/`Bold`/`Broken`) compiled to **one icon font** →
  `Icon(AgqIcons.majlis)`, inheriting `IconTheme` for free tinting. Duotone styles (`Bulk`,
  `Two-tone`) shipped as **`vector_graphics` `.vec`** — a font glyph cannot hold two colours.
- **The style matrix is our state model** (this is the most reusable idea in dossier 06):

| State | Style | Colour |
|---|---|---|
| inactive nav / secondary action | `Linear`, rounded | `#8E8886` |
| active nav / primary action | `Bold` | `#E63946` |
| selected, not focused | `Bulk` (fill at 20 %) | `#C8102E` |
| decorative / category header | `Two-tone` | silver + `#C8102E` |
| **pending / unverified** | **`Broken`** (segmented strokes literally read "incomplete") | `#8E8886` |

- Sizes **20 / 24 / 28 / 32**. Do **not mix stroke weights** across sets — on near-black, light
  strokes bloom ~10 % heavier and a 1.5 vs 2.0 px mismatch is visible at 24 px.
- Pure `#F7F5F4` icons: **one focal element per screen**. Everything else is `#8E8886` or `#CFC9C7`.
- Tap targets: `BoxConstraints(minWidth: 48, minHeight: 48)` on Android, never below 44 on iOS.
- Icon state changes cross-fade (`AnimatedSwitcher`, 180 ms), never hard-swap.

---

## Motion system

> The single most important section. Every animation in this app is one of these tokens. If a
> proposed animation is not in the table, it does not ship.

### Duration tokens

```dart
class AGQDur {
  static const instant    = Duration.zero;
  static const micro      = Duration(milliseconds: 120);  // press, colour flip, checkbox
  static const quick      = Duration(milliseconds: 180);  // icon swap, chip select, label crossfade
  static const standard   = Duration(milliseconds: 260);  // THE WORKHORSE — state on the same surface
  static const reveal     = Duration(milliseconds: 420);  // in-app list/section entrance
  static const page       = Duration(milliseconds: 380);  // route transition
  static const sheetIn    = Duration(milliseconds: 360);
  static const sheetOut   = Duration(milliseconds: 240);  // asymmetric on purpose
  static const emphasised = Duration(milliseconds: 620);  // first-paint reveal of a screen's hero row
  static const ceremonial = Duration(milliseconds: 900);  // ONE element, ONCE per screen
  static const draw       = Duration(milliseconds: 1100); // Alam trim-path
  static const ambient    = Duration(milliseconds: 6000); // the only infinite loop
  static const staggerStep = Duration(milliseconds: 40);
  static const staggerCap  = Duration(milliseconds: 320); // items 9…n land together
}
```

### Curve tokens

```dart
class AGQCurve {
  static const signature  = Cubic(0.625, 0.05, 0.00, 1.00); // Osmo — structural, weighted, our default
  static const entrance   = Cubic(0.16,  1.00, 0.30, 1.00); // dark.design — first-paint only
  static const sheet      = Cubic(0.32,  0.72, 0.00, 1.00); // iOS/Vaul sheet curve
  static const glide      = Cubic(0.10,  0.70, 0.00, 1.00); // list items, fast-out long-glide
  static const standard   = Curves.easeOutCubic;            // (0.215,0.61,0.355,1)
  static const micro      = Curves.easeOutQuad;             // (0.25,0.46,0.45,0.94)
  static const reversible = Curves.easeInOutCubic;          // (0.645,0.045,0.355,1)
  static const arrive     = Easing.emphasizedDecelerate;    // (0.05,0.7,0.1,1)
  static const depart     = Easing.emphasizedAccelerate;    // (0.3,0,0.8,0.15)
  static const ceremony   = Curves.easeOutExpo;             // (0.19,1,0.22,1) — GSAP's "Luxury/Premium"
  static const scrub      = Curves.linear;                  // anything the finger drives
}
```

**BANNED, enforced by review:** `Curves.fastOutSlowIn` (makes the app look unstyled),
`Curves.ease` as a default, `Curves.elasticOut`, `Curves.bounceOut`, `Curves.easeOutBack`
above a 1.10 overshoot. One exception exists and it is listed in §6.7.

### Springs

`SpringDescription(mass, stiffness, damping)`; ζ = c / (2√(k·m)).

| Feel | k | c | ζ | Use |
|---|---|---|---|---|
| snappy tap | 685 | 41.9 | 0.80 | press-scale release, toggle |
| card settle | 135 | 19.8 | 0.85 | card returning from a drag |
| sheet | 76 | 15.7 | 0.90 | draggable sheet snap |
| **solemn** | 43 | 13.1 | **1.00** | status changes, anything consequential |
| **scale (always)** | 550 | 46.9 | **1.00** | Motion's law: *position may overshoot, size must not* |
| drag release | 80 | 20 | 1.12 | swipe-to-dismiss fling (overdamped, no bounce-back) |
| money / counters | 100 | 60 | 3.00 | totals must never overshoot their value |

**House rule:** content lives at **ζ ≥ 0.95**. Chrome (bottom nav, FAB, slide-to-confirm) may go to
ζ 0.75. Nothing in this app goes below ζ 0.70. Real `SpringSimulation` is used only where drag
velocity carries over; everywhere else a curve is cheaper and indistinguishable.

### Stagger

- **40 ms step, hard-clamped at 320 ms** → `delay = min(i * 40, 320).ms`. An uncapped stagger makes
  a long list feel broken.
- Text: line 100 ms, word 50 ms, character 30 ms — and **Urdu is line-level only**.
- Grids: delay = Euclidean distance from the origin cell × 40 ms.
- RTL: `from: 'last'`.
- Opening is choreographed, **closing is instant** (0 ms stagger on exit). That asymmetry is the
  point (KokonutUI card-stack, dossier 02 §2.8).

### Asymmetry rules (the premium tell)

| Direction | Duration |
|---|---|
| press-in / highlight-on | **0–90 ms** (must feel instantaneous) |
| release / highlight-off | **150–180 ms** |
| sheet in | 360 ms | 
| sheet out | 240 ms |
| expand (with stagger) | 420 ms + 40 ms/item |
| collapse | 240 ms, no stagger |

Implement with `AnimationController(duration:, reverseDuration:)` and
`CurvedAnimation(curve:, reverseCurve:)`.

### Reduced motion

One `MotionScope` `InheritedWidget`, built before any screen. When
`MediaQuery.disableAnimationsOf(context)` is true: **all transform, parallax, scroll-linked and
ambient durations → `Duration.zero`; opacity and colour fades stay at 150 ms** (Motion's own
guidance). The ambient loop stops. Shaders fall back to static gradients.

### Interaction → motion map

| # | Interaction | Spec | Flutter API |
|---|---|---|---|
| 1 | App launch → splash paint | ambient bg alive at 0 ms | `CustomPainter` + `Ticker`, `RepaintBoundary` |
| 2 | Alam draws itself | 1100 ms, `AGQCurve.reversible`, stroke 1.6→2.2 | `PathMetric.extractPath(0, len*t)` in `CustomPainter` |
| 3 | Alam sheen catches light | starts at t=0.75, 700 ms, gradient stops −0.3→1.3 | `ShaderMask` + `LinearGradient` translate |
| 4 | Alam settles | scale 1.04→1.00, spring k135/c19.8 | `animateWith(SpringSimulation(...))` |
| 5 | Wordmark + "est. 2024" | +900 ms, 620 ms, `entrance`, rise 14 px | `flutter_animate .fadeIn().moveY(14→0)` |
| 6 | Splash → Home | 420 ms `arrive`, Alam 1.0→0.34 into app bar | `Hero(tag:'alam')` + `flightShuttleBuilder` |
| 7 | Route push (default) | 380 ms `arrive` in / `depart` out | `FadeForwardsPageTransitionsBuilder` (Android), `CupertinoPageTransitionsBuilder` (iOS) |
| 8 | Majlis card → detail | 450 ms, container transform | `animations` `OpenContainer` — **override `closedColor:#171717`, `openColor:#0B0B0B`, `middleColor:#121212`, elevations 0** |
| 9 | Detail hero image reveal | 900 ms `ceremony` — **the one per-session moment** | `Hero` + `FadeTransition` |
| 10 | Detail title lines | masked wipe, 80 ms between lines, 600 ms `signature` | `ClipRect` + `Align(heightFactor:)` animated |
| 11 | Detail body copy | **delay 100 ms** after shell settles, 300 ms | `.animate(delay:100.ms).fadeIn().moveY(20→0)` |
| 12 | List item reveal (in view, once) | trigger at 80 % viewport, `dy 14→0` + fade, 420 ms `glide`, 40 ms stagger cap 320 | `visibility_detector` + `Set<int> _revealed` + `AnimateList(interval:40.ms)` |
| 13 | First paint of a screen's hero row | 620 ms `entrance`, rise 14 px | `.animate().fadeIn(620.ms, curve: AGQCurve.entrance)` |
| 14 | Card press | scale 1.0→0.985 in **90 ms** `micro`; release **180 ms**; fill → `surface4`, border → `hairlineStrong` | `AnimatedScale` + `AnimatedContainer` with split durations |
| 15 | Button press | scale 0.96, `HapticFeedback.selectionClick()` | `GestureDetector` + `AnimatedScale(120.ms)` |
| 16 | Bottom sheet open | 360 ms `sheet`, rise from 100 %, **`rotateX 5°`→0** so it tips toward the viewer | `showModalBottomSheet(isScrollControlled:true)` + `Matrix4..setEntry(3,2,0.0008)..rotateX()` |
| 17 | Sheet content stagger | delay 200 ms, interval 70 ms, `dy 20→0` | `flutter_animate` |
| 18 | Sheet close | 240 ms `depart` | `reverseDuration` |
| 19 | Dialog | 260 ms fade + scale 0.96→1.0, scrim `#B3000000` + blur σ 8 | `showGeneralDialog` + `BackdropFilter` |
| 20 | Bottom-nav tab change | icon `Linear→Bold` crossfade 180 ms; pill slides 260 ms `standard`; icon scale 1.0→1.12 spring ζ0.49 (**the one springy chrome moment**) | `AnimatedSwitcher` + `AnimatedAlign` + `AnimatedContainer` |
| 21 | Tab label expand (nav) | width 0→auto, gap 0→8, padding 8→16, 320 ms `sheet` | `AnimatedSize` + `AnimatedContainer` |
| 22 | Segmented control (script picker) | indicator 260 ms `standard`; label **blur 0→2→0 px** over 300 ms as it activates | `AnimatedAlign` + `TweenSequence` in `ImageFiltered` |
| 23 | Accordion / disclosure | 200 ms `standard`, chevron `AnimatedRotation` 0.5 turns | `AnimatedSize(alignment: topCenter)` — **not `ExpansionTile`** |
| 24 | Countdown digit roll | 900 ms sampled ease-out (NumberFlow curve), `trend: -1`, shortest modular path ±5 | per-digit `ClipRect` + `Transform.translate` on a 0–9 `Column` |
| 25 | Counter / total | 1200 ms `standard`, ζ 3.0 equivalent, `tabularFigures()`, `en_IN` grouping | `TweenAnimationBuilder<double>` |
| 26 | Countdown column disappears | 450 ms `Curves.easeOut` fade + `AnimatedSize` 400 ms | `AnimatedSize` + `FadeTransition` |
| 27 | Pull to refresh | trim-path arc in `#C8102E` driven by overscroll, release 600 ms | `CustomPainter` + `RefreshIndicator` custom |
| 28 | Skeleton shimmer | period **1900 ms** (not 1500 — that reads impatient), base `#171717`, highlight `#262626`, direction follows locale | `shimmer` or `ShaderMask` |
| 29 | Toast enter | `translateY 100%→0` + fade, 400 ms `Curves.ease`; stack pitch 14 px, scale 1.0/0.95/0.90, max 3, **stacked cards adopt front card's height** | `Overlay` + `AnimatedSlide`/`AnimatedScale` (interruptible — never `reset()+forward()`) |
| 30 | Toast swipe dismiss | commit at **> 45 px OR > 110 px/s**; off-axis friction `sign·pow(|d|,0.7)`; 200 ms `Curves.easeOut` fly-out; unmount +200 ms | `GestureDetector` + `Transform.translate` — **not `Dismissible`** |
| 31 | Notification list item insert | 320 ms `standard`, `SizeTransition` + fade + `dy 16→0`, ζ 1.07 (no bounce) | `SliverAnimatedList` |
| 32 | Swipe to delete | drag release `SpringSimulation(k80,c20)` seeded with real velocity; past-bounds resistance ×0.2 | `AnimationController.animateWith` |
| 33 | Noha script toggle (Urdu ⇄ Roman) | 300 ms `sheet`, shared-axis-Y ±0.15 + fade | `AnimatedSwitcher(transitionBuilder: SlideTransition+FadeTransition)` |
| 34 | Noha active line (audio synced) | opacity 0.45→1.0, `dy 0→−2`, 2 px `#C8102E` edge marker scales in, 220 ms `Curves.easeOutCirc` | `AnimatedDefaultTextStyle` + `AnimatedContainer` from `positionStream` |
| 35 | Noha auto-scroll | **lerped, never jumped**: `t = 1 − exp(−dt/0.22)` | `ScrollController` + `Ticker`, or `Scrollable.ensureVisible(400 ms, alignment 0.35)` |
| 36 | Noha verse reveal on scroll | **line-level**, 100 ms stagger, `opacity 0.1→1` + `blur 8→0` + `dy 20→0`, 380 ms | `flutter_animate` per line. **Base opacity 0.1, not 0** — the text is always faintly present |
| 37 | Scroll-region edges | 160 px band, single `BackdropFilter σ 4`, mask opaque only from the 50 % mark | one `ShaderMask(dstIn)` by default; blur only over the sticky bar |
| 38 | Gallery grid reveal | scale 0.94→1.0 + fade, 380 ms `standard`, delay = distance-from-centre × 40 ms | `AnimateList` |
| 39 | Gallery → viewer | `Hero` + `AspectRatio` at both ends; pinch release spring k550/c46.9 (**critically damped**) | `PhotoViewGallery` + `heroAttributes` |
| 40 | Image load | fade 300 ms `standard`, `memCacheWidth` set, shimmer placeholder | `cached_network_image` |
| 41 | Home header collapse | Alam scale 1.0→0.58, title 26→18 sp, ls 0.4→1.6, parallax dy ×0.2, hairline fades in at t > 0.85 | `SliverPersistentHeaderDelegate` — `shrinkOffset/maxExtent` **is** the progress |
| 42 | Sticky month header | pinned, `#CC0B0B0B` + blur σ 18 + bottom hairline, height 64 | `SliverPersistentHeader(pinned: true)` |
| 43 | Field focus | border `hairline → #C8102E` in **100 ms**; underline scaleX 0→1 from centre, 240 ms `Curves.easeOutQuart` | `AnimatedContainer` + `Transform.scale(alignment: center)` |
| 44 | Field error | damped shake `[+6,−5,+3,−2,0]` px over 320 ms linear + `HapticFeedback.mediumImpact()` — **never `elasticOut`** | `TweenSequence` |
| 45 | Form step change | `AnimatedSize` to measured height + direction-aware slide, 300 ms `sheet` | `AnimatedSize` + `AnimatedSwitcher` |
| 46 | Status pending pulse | opacity 0.45↔0.85, **1800 ms** `Curves.easeInOut`, yoyo | `AnimationController..repeat(reverse: true)` |
| 47 | Status step advance | rail fill via `PathMetric`, node pop with **solemn spring (ζ 1.0, k43/c13.1)** | `CustomPainter` + `SpringSimulation` |
| 48 | Approval moment | single silver sheen wipe 900 ms `ceremony` + `HapticFeedback.mediumImpact()` + scale 0.98→1.0 at ζ 0.75 | `ShaderMask` + `AnimationController` |
| 49 | QR card entrance | `{opacity 0, dy +60, scale 1.2} → {1, 0, 1.0}`, 480 ms `Curves.easeOutQuart` | `flutter_animate` |
| 50 | Copy → Copied | per-glyph morph, 30 ms cascade, auto-reset 2000 ms | `AnimatedSwitcher` per glyph in a `Row` |
| 51 | Hold-to-confirm (admin destructive) | 3000 ms linear fill, haptics at 25/50/75 %, `heavyImpact` on complete | `AnimationController` + `FractionallySizedBox` |
| 52 | Ambient background | vignette breathe `#0B0B0B → #101010`, **6000 ms** `Curves.easeInOut`, yoyo, infinite — **the only infinite animation in the app**; paused when backgrounded or reduced-motion | one `AnimationController..repeat(reverse:true)` |
| 53 | Admin panel, everything | 250 ms `standard`, fade only, no translate, no spring, stagger ≤ 30 ms | — |

---

## Signature moments

Twelve details that will separate this from the reference mockups. Each is specified tightly enough
to build.

**1 — The Alam draws itself, then catches the light.**
`CustomPainter` + `PathMetric.extractPath(0, length × t)`, 1100 ms `Curves.easeInOutCubic`, stroke
1.6 → 2.2 px filled with `alamMetal`. At t = 0.75 a `ShaderMask` sweep (`alamSheen`, stops −0.3 →
1.3, 700 ms) runs **once** so the silver flashes. Settle: scale 1.04 → 1.00 on spring k135/c19.8.
Behind it: the Durves dot-matrix (64 grid, dot r 4, amplitude 60, waves 1.8, frequency 0.0009) in
`white @ 5 %`, phase over 40 s, plus the Ember sweep-gradient bloom at 16 %. Total splash budget
**≤ 1800 ms**, then `Hero(tag:'alam')` into the home header. No Lottie, no Rive, no WebView required.

**2 — The Sanad frame: our one ornament.**
Four L-shaped hairlines at the corners of a surface — `strokeWidth 1`, `#C8102E @ 50 %`, inset 10 dp,
arm length 18 dp, drawn by a 30-line `CustomPainter`. It appears on exactly three things: the
majlis-detail hero, the donation QR plate, and the member card. It reads as a *plaque* or a
*viewfinder*, and it silently says "this is sanctioned" without a badge, a shield icon, or a
gradient. On the QR screen it doubles as the scanner reticle.

**3 — The countdown that behaves like a departure board.**
"Next majlis in **02 : 14 : 37**" at `numeralHero` (44 sp, `tabularFigures`, `height 0.9`) in
`#E8E8EA` on a glass card — the **one** place glass earns its cost, because there is a crimson
gradient behind it. Per-digit odometer columns take the **shortest modular path** (`±5` rule),
`trend: -1` so every column always rolls *downward*, tens columns constrained to wrap through 5.
900 ms NumberFlow curve ported verbatim as a `Curve` subclass. `ShaderMask` fade of `0.25em` top and
bottom so digits roll **out of shadow**. When the hour column empties it fades over 450 ms
`Curves.easeOut` and the row width settles with `AnimatedSize(400 ms)`.

**4 — The Noha reader breathes instead of scrolling.**
Verses sit at `opacity 0.1` — always faintly present, never an empty page — and brighten to 1.0 as
they approach the vertical centre, 200 ms colour lerp driven by `ScrollController`. Top and bottom
of the reader carry a `ShaderMask(dstIn)` gradient (`stops [0, 0.08, 0.90, 1]`) so lines **dissolve
into the black** rather than being guillotined. This is the single cheapest detail in the app that
makes it look expensive, and it costs one widget.

**5 — Urdu ⇄ Roman as a change of voice, not a toggle.**
Shared-axis-Y transition, 300 ms `Cubic(0.32,0.72,0,1)`: the Urdu column exits upward as the Roman
column enters from below, both cross-fading. `Directionality` flips for the verse block only. The
transliteration is set in Source Serif 4 at 17 sp / `height 1.75`; the Nastaliq at 24 sp /
`height 2.05`. Stanza separator: a 1 px `#262626` rule with a 4 dp `#C8102E` diamond at its centre.

**6 — Karaoke, done with restraint.**
When a recitation exists, `just_audio`'s `positionStream` drives the active line: opacity 0.45 →
1.0, a 2 px `#C8102E` marker on the **trailing** edge (right in RTL) scaling in over 220 ms
`Curves.easeOutCirc`, and a **lerped** auto-scroll (`t = 1 − exp(−dt/0.22)`) that never jumps.
Neighbouring lines stay legible at 0.45 — the reader must be able to read ahead. No bouncing ball,
no per-word highlight, no colour cycling.

**7 — Waiting with dignity: the enrollment status screen.**
There is **no spinner**. The screen states an eight-value status honestly (`pending`,
`pendingDocuments`, `pendingVerification`, `pendingApproval`, `active`, `misconfigured`, `failed`,
`unknown`) and **each pending state names its blocker in one line of Urdu and one of English**
("آپ کی شناخت کا انتظار / Waiting on your ID proof" vs "کمیٹی کے پاس / With the committee"). The
rail is a `CustomPainter` whose stroke is `PathMetric.extractPath(0, len × progress)`; completed
nodes fill `#C8102E`; the active node breathes opacity 0.45 ↔ 0.85 over **1800 ms**; future nodes are
`#2A2A2A` hollow rings with a `Broken`-style icon. The pending card carries a **rotating conic
ember**: a `SweepGradient` 1.5 px border, `[transparent, #C8102E @ 30 %, transparent]`, one
revolution per **6 s** — a single slow coal circling the card. Only `active` unlocks member features;
never optimistically unlock on a partial signal.

**8 — Approval: the app's biggest emotional beat, and it does not celebrate.**
No confetti, no fanfare, no sound. One silver sheen wipes across the newly-issued member card over
900 ms `Curves.easeOutExpo`, the Sanad frame draws itself in at the corners (`PathMetric`, 600 ms),
the status chip scales 0.98 → 1.0 at ζ 0.75, and there is a single `HapticFeedback.mediumImpact()`.
That is the whole moment. It is the only place in the app where ζ drops below 0.9.

**9 — The gallery is a magazine, not a spreadsheet.**
`SliverQuiltedGridDelegate(crossAxisCount: 4, repeatPattern: inverted, pattern: [2×2, 1×1, 1×1,
1×2])` so a wall of majlis photographs never grids up. Tiles reveal by **distance from the centre
cell × 40 ms**. Tap → `Hero` into `PhotoViewGallery`; both ends wrapped in `AspectRatio` so the flight
doesn't distort. **The global grain layer is excluded from the full-screen viewer** — grain over a
photograph of a real event reads as a dirty lens, not as film. Viewer chrome fades out after 2.5 s
idle over 400 ms.

**10 — The header that earns "cinematic".**
`SliverAppBar(expandedHeight: 260, pinned: true, stretch: true, stretchTriggerOffset: 100)`. Map
`shrinkOffset/maxExtent → t` and drive: Alam scale 1.0 → 0.58, title 26 → 18 sp, `letterSpacing`
0.4 → 1.6 (the type *tightens into a wordmark* as it shrinks), background parallax `dy = t × 40`,
and a 1 px `#C8102E` hairline that fades in only at t > 0.85. Blur is applied **only above t = 0.5**
as a performance guard.

**11 — The donation QR is presented, not displayed.**
A `#F5F5F5` plate (radius 20, padding 24) floating on full black — never an inverted dark QR;
scanners fail on it. It arrives from `{dy +60, scale 1.2}` → `{0, 1.0}` over 480 ms
`Curves.easeOutQuart`, so it feels *handed to you*. `QrErrorCorrectLevel.H` with the silver Alam
embedded at ≤ 20 % of the QR. The Sanad frame surrounds it. One silver sheen passes across it
**once** — a looping shimmer would read as "loading" and undermine trust on the one screen where
trust is the product. "Copy UPI ID" morphs per-glyph to "Copied" with a 30 ms cascade and resets
after 2000 ms.

**12 — Muharram mode.**
For 1–10 Muharram (computed on-device from the Hijri date) the app enters a restrained state:
the accent desaturates from `#E63946` toward `#B9A7A9`, the ambient loop's amplitude halves,
all decorative motion is capped at the `quick` token, the home screen opens directly on the majlis
schedule instead of the dashboard, and no promotional or announcement banners render. Nothing
flashes, nothing is added — things are *taken away*. This is the most culturally specific thing the
app does and no competitor will have it.

---

## Flutter implementation notes

### Packages (pinned, with the exact reason each exists)

| Package | Version | What it is for | Notes |
|---|---|---|---|
| `flutter_animate` | 4.5.2 | **the motion layer** — `.fadeIn().moveY().blurXY()`, `AnimateList(interval:)` | `MoveEffect` default is `Offset(0,-16)`; set ours explicitly |
| `animations` | 2.2.0 | `OpenContainer` majlis→detail, `SharedAxisTransition`, `FadeThroughTransition` | **must override the white defaults or it flashes white** |
| `go_router` | 17.4.0 | `StatefulShellRoute.indexedStack` for the 5-tab shell; `redirect` for the login → status → home gate | tabs keep scroll position |
| `flutter_riverpod` | 3.4.2 | state; `AsyncValue` maps 1:1 onto skeleton / empty / error screens | |
| `flutter_svg` + `vector_graphics_compiler` | 2.3.0 | duotone icons compiled to `.vec` at build time | parse cost moves to build |
| `cached_network_image` | 3.4.1 | gallery + news images | set `fadeInDuration: 300.ms`, `fadeInCurve: easeOutCubic`, **always set `memCacheWidth`** |
| `flutter_staggered_grid_view` | 0.7.0 | `SliverQuiltedGridDelegate` for the gallery mosaic | |
| `photo_view` | 0.15.0 | zoomable viewer with `heroAttributes` | |
| `just_audio` + `just_audio_background` | 0.10.6 | noha playback, `positionStream` drives the karaoke highlight | background is mandatory — people play noha screen-off |
| `qr_flutter` | 4.1.0 | donation QR, `QrErrorCorrectLevel.H` + `embeddedImage` | |
| `flutter_local_notifications` | 22.3.0 | `zonedSchedule()` majlis reminders, no server needed | one channel per category so users can mute selectively |
| `visibility_detector` | latest | the `IntersectionObserver` equivalent — reveal-once at 80 % viewport | keep a `Set<int> _revealed` |
| `smooth_corner` *or* `figma_squircle` | latest | `cornerSmoothing: 0.6` on radii ≥ 16 | matches the icon set's corner treatment |
| `sensors_plus` | latest | accelerometer parallax — the mobile replacement for cursor-tilt | ≤ 9° via `Matrix4..setEntry(3,2,1/900)` |
| `flutter_shaders` | 0.1.3 | `AnimatedSampler` / `FragmentProgram` helpers | splash only, gated by device tier |
| `shimmer` | 3.0.0 | skeletons — **or hand-roll a `ShaderMask`** | set `period: 1900ms`, direction follows locale |
| `intl` + `flutter_localizations` | sdk | ARB workflow, `en` / `ur`, `en_IN` number grouping (₹1,25,000) | `GlobalWidgetsLocalizations.delegate` is what flips direction |
| `flex_color_scheme` | optional | rigorous dark `ThemeData` generation | only if hand-writing the theme becomes unwieldy |
| `rive` | 0.14.11 | **optional** — only if a designer authors a `.riv` for the Alam / nav icons | state machine beats orchestrating tweens |

**Explicitly rejected packages:** `glassmorphism` (unmaintained 4 years; the recipe is 30 lines) ·
`shadcn_flutter` / `forui` / `getwidget` / `bruno` (impose a whole design language we'd fight) ·
any neumorphic package · **SVGator's Flutter export** (it is a `webview_flutter` wrapper and its own
docs state *"our Flutter animations can't have transparent background"* — fatal for a product whose
identity is marks floating on `#0B0B0B`; use SVGator, but export **Lottie JSON**) · `lottie` unless
we are actually handed an After Effects file.

### Techniques → the screen each one serves

| Technique | Screen | Detail |
|---|---|---|
| `CustomPainter` + `PathMetric.extractPath` | splash (Alam), enrollment status (rail), pull-to-refresh | the app's single motion vocabulary: things *draw themselves* |
| `ShaderMask(BlendMode.srcIn)` | wordmark, section headings, member card | metallic gradient fill on text |
| `ShaderMask(BlendMode.dstIn)` | every scrolling list, noha reader, marquee | edge dissolve — `stops [0, 0.08, 0.90, 1]` |
| `Hero` + `flightShuttleBuilder` | splash→home, majlis→detail, gallery→viewer, committee→profile | use the shuttle whenever text style differs, or the text visibly snaps |
| `OpenContainer` | majlis list → detail | the highest-impact single premium cue we can add |
| `SliverPersistentHeaderDelegate` | home header, sticky Hijri-month headers | `shrinkOffset` **is** the scroll progress; no listener needed |
| `SliverAnimatedList` | notifications | `removedItemBuilder` gives us `popLayout` semantics free |
| `BackdropFilter` | **at most one per screen** — the bottom nav *or* an open sheet | always inside `ClipRRect`; unclipped it blurs the entire layer tree |
| `ImageFiltered` | single-widget blur (label focus pulse) | cheaper than `BackdropFilter` and easier |
| Grain overlay | once, at `MaterialApp.builder` root | 256×256 WebP, `ImageRepeat.repeat`, `opacity 0.04`, `BlendMode.softLight`. **Excluded from the photo viewer and the admin tables** |
| `FragmentProgram` | splash background only, on high-tier devices | Lightswind's Smokey GLSL with `u_color = vec3(0.784,0.063,0.180)`, `iTime × 0.15`, 14 % opacity. Ship a static fallback |
| `Canvas.drawRawAtlas` | any particle work | budget **≤ 800 sprites**; one draw call; pre-render one 64×64 radial sprite at startup |
| `SpringSimulation` | drag release only | everywhere else a curve is cheaper and identical |
| `TweenAnimationBuilder<double>` | counters, totals, progress | + `NumberFormat` with `en_IN` |
| `AnimatedSize` | forms, accordions, toast height, countdown width | Flutter animates real width cheaply — skip the scaleX/counter-scaleX trick |
| `Overlay` + `OverlayEntry` | toast host above the `Navigator` | there is no z-index; toasts must survive route pushes |

### Performance contract

- Ship a `PerformanceTier { high, low }` provider **from day one**, not as a late optimisation.
  On `low`: no `FragmentProgram`, no `BackdropFilter` (substitute a flat `#171717 @ 92 %` scrim),
  no grain, particle budget 0, ambient loop off.
- `RepaintBoundary` around anything that animates inside a scrollable.
- Never `Opacity` on a large subtree — use `FadeTransition`/`AnimatedOpacity` on leaves.
- Every `AnimationController`, `ScrollController`, `PageController`, `TextEditingController`,
  `StreamSubscription` and `Timer` is disposed in `dispose()`. Make it a lint. Animation-heavy dark
  UIs leak controllers faster than anything else.
- Stop tickers below threshold (`if (value.abs() < 0.01) ticker.stop()`), and wrap ambient layers in
  `TickerMode` / `VisibilityDetector` so clocks stop when the screen is not on top.
- Target added asset bundle: **under 900 KB** (icon font + `.vec` set + 1 grain tile + ≤ 3
  background plates as WebP `-q 82`).

---

## Restraint rules

This is a mourning-adjacent product for a 92-year-old religious institution. Dignity outranks
delight, every time. These are prohibitions, not preferences.

1. **No celebration vocabulary, anywhere.** No confetti, no fireworks, no emoji rain, no
   trophy/star/fire icons, no "🎉", no success chimes. The membership-approval moment — the single
   happiest event in the app — gets one silver sheen and one haptic. Nothing else.
2. **No bounce, no elastic, no overshoot on sacred content.** `Curves.elasticOut`, `Curves.bounceOut`
   and `Curves.easeOutBack` are banned outright on anything carrying a majlis, a noha, a name, or an
   Alam. The bottom-nav icon pop (ζ 0.49) and the approval chip (ζ 0.75) are the only two
   exceptions in the product, and both are chrome.
3. **Religious names are never animated as material.** "الله", "محمد ﷺ", "علی", "حسین", the names of
   the Ahl al-Bayt, and any Qur'anic text may **never** be scrambled, dissolved into particles,
   used as a loading skeleton, masked mid-reveal, blurred, sheared, rotated, marquee'd, split per
   character, or scaled below full legibility. They fade in, or they are simply there. Honorifics
   (ع / رضی اللہ عنہ / ﷺ) are part of the string and are never truncated by an ellipsis — measure
   and wrap instead.
4. **The Alam is an identity, not a widget.** It may draw itself and it may catch light. It may not
   spin, wobble, bounce, act as a loading spinner, wave "in the wind", be used as a bullet point, be
   recoloured to anything but its silver ramp, be flipped/mirrored, or be placed under a scrim.
5. **Red is a seal, not an alarm.** A rejected application, an expired event, a failed upload —
   none of these turn `#C8102E`. Rejection reads in `#8E8886` with a `Broken`-style icon, because
   colouring a refusal in the organisation's own brand colour reads as celebration.
6. **No gamification of devotion.** No attendance streaks, no majlis check-in badges, no donor
   leaderboards, no "you've read 12 nohas this month", no progress rings on religious activity, no
   share-your-donation card. Donation confirmation is a receipt, not an achievement.
7. **No sound the user did not ask for.** Zero UI sounds, zero haptic flourish. Haptics are limited
   to `selectionClick()` on discrete selection, `mediumImpact()` on form error and on approval, and
   `heavyImpact()` on a completed destructive confirm. Nothing else vibrates.
8. **No auto-play with audio.** Noha and majlis recordings never start on their own. Video in the
   gallery is muted-by-default and requires a tap. Playback continues in the background because
   people listen with the screen off — but it never *starts* there.
9. **Photographs of the community are handled with care.** No hover-tilt, no parallax on faces, no
   playful crop animation, no duotone crush that renders people unrecognisable. The desaturate +
   12 % crimson overlay treatment (for visual consistency across mixed-quality photos) applies to
   *committee portraits at thumbnail size only*, never to majlis photography.
10. **Nothing decorative competes with the text.** Urdu verse never sits on a pattern, a photograph,
    a gradient with a lightness range wider than 6 %, or a moving background. The noha reader has no
    ambient layer, no grain, no shader, and no entrance animation on the lyrics themselves.
11. **Restraint in metadata.** One relative timestamp per row. No badge counts on everything, no
    "trending", no view counters on nohas, no ratings, no reactions beyond a single silent bookmark.
12. **No monetisation surface.** No ads, no sponsored slots, no paywall, no upsell, no interstitial.
    Mourning content is never gated behind login, and the donation screen never nags.
13. **Muharram supersedes the design system.** During 1–10 Muharram: no announcements or banners
    that are not about majalis, no accent saturation, decorative motion halved, no birthday /
    congratulation / festive copy anywhere in the product, and the app opens on the schedule.
14. **Accessibility is a form of respect, not a checkbox.** Text must survive 200 % scaling without
    clipping; `MediaQuery.disableAnimationsOf` kills every transform; every Urdu string carries a
    correctly-localed `Semantics` label so TalkBack switches TTS voice; animated text always has a
    static semantic sibling; and nothing in the app conveys state by colour alone.
15. **When in doubt, remove.** minimal.gallery shows exactly one piece of metadata per card and has
    run daily since 2013. The reference mockups failed by adding. Our default answer to "should we
    add a flourish here?" is no.

---

## §9 — The token contract

Before any screen is written, `lib/theme/` must exist and contain a 1:1 transcription of this
document: `AGQColors`, `AGQSpacing`, `AGQRadii`, `AGQShadows`, `AGQType`, `AGQDur`, `AGQCurve`,
`AGQSprings`, exposed as a `ThemeExtension<AGQTokens>` and reachable via
`Theme.of(context).extension<AGQTokens>()!`. Plus one `MotionScope` `InheritedWidget` holding the
reduced-motion policy and the `PerformanceTier`.

**Rule, enforced in review: no raw hex, no raw `Duration`, no raw `Curve`, no raw `EdgeInsets`
literal anywhere outside `lib/theme/`.** That single constraint is what will make fifteen screens
built over several months look like one designed product rather than fifteen assembled ones.
