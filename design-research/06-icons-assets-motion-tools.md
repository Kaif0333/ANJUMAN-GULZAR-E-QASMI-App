# Dossier 06 — Icons, Assets & Motion Tooling (Flutter-targeted)

Research cluster: `icons-assets`. Target product: **Anjuman Gulzar-e-Qasmi** — Flutter (Dart) app, premium dark theme (`#0b0b0b` base, `#171717` cards, primary `#c8102e`, accent `#e63946`, white/silver foreground, silver Alam motif).

Everything below is what was actually read from the sites. Where a number was **not** published, it says so. Flutter-side curve values and package names marked `[Flutter SDK knowledge]` come from the Flutter/Dart ecosystem, not from these vendor pages — they are included because the brief asks for the translation layer.

---

## Sites covered

| # | URL | Status | Notes |
|---|-----|--------|-------|
| 1 | https://pikaicons.com/ | **Read fully** | Home page rendered well. License page read fully. `icon.pikaicons.com` and `/icons` are JS-only / 404 — see note. |
| 2 | https://iconbuddy.com/ | **Failed — HTTP 403 on every path** | Root, `/plugins`, `/free-icons` all returned 403 Forbidden to WebFetch (bot filtering). Reconstructed from web search of indexed pages only; flagged as second-hand throughout. |
| 3 | https://iconsax.io/ | **Read (home + pricing failed), docs read fully** | `iconsax.io/icons`, `/license`, `/pricing`, `/docs` all 404 to fetcher. The real documentation lives on **`docs.iconsax.io`** — read: index, `/features/icon-library`, `/features/iconsax-platform`, `/getting-started`, `/license-and-terms/license`. |
| 4 | https://www.ls.graphics/ | **Partially read** | Home, `/free`, `/abstractions`, `/illustrations`, `/mockups` read — but they are catalogue grids. Per-product specs (formats, resolution, per-item price) are behind individual product pages and were **not** exposed. `/license` 404s. |
| 5 | https://www.svgator.com/ | **Read deeply — best yield of the cluster** | Home, `/create-flutter-animation`, `/create-lottie-animation`, `/help`, `/help/export-and-file-formats`, `/help/animation-and-interactivity`, `/help/export-and-file-formats/lottie-support-in-svgator` (full support matrix), `/help/export-and-file-formats/export-flutter-animations`, `/help/export-and-file-formats/mobile-animations-export-settings`, `/help/animation-and-interactivity/how-to-add-ease-effects`, `/blog/easing-functions/`. |
| 6 | https://jitter.video/ | **Read (home, pricing, templates, changelog, lottie, figma) — help center index read** | `/features/` 404s. Exact dollar prices are **not printed on the pricing page** (tier names + feature matrix only). Changelog gave the richest concrete feature list. |

---

## PART A — ICON SYSTEMS

### A1. Pikaicons — the strongest *stylistic* match for this app

**Read from pikaicons.com and pikaicons.com/license.**

| Spec | Value |
|---|---|
| Library size | 5,000+ icons, 27 categories |
| Grid | **24 px** base grid |
| Stroke weight | **2 px** (stroke style) |
| Corner treatment | **60% corner smoothing** (Figma-style squircle smoothing, not plain radius) |
| Styles per icon | **5**: `Stroke` (2px), `Solid`, `Contrast`, `Duo Stroke`, `Duo Solid` |
| Formats | Optimised **SVG**, React components, native Figma file/components |
| Free tier | 500–537 icons (page says 5,000+ total; "537 icons" on home, "500 icons across 27 categories" on the license page), lifetime, commercial use **with attribution** |
| Paid | One-time lifetime: Solo **$99** (1 seat), Startup **$149** (8 seats, "Most Popular"), Enterprise **$299** (24 seats). No subscription. |
| Search | "intelligent search / smart tagging" |
| Live browser | `icon.pikaicons.com` (JS-only SPA — WebFetch returned only the `<title>`; specs there could not be read) |

**License — verbatim-summarised from `/license`:**
- ✅ "Use the icons in an unlimited number of personal and commercial projects, for yourself or a client."
- ✅ "Incorporate … into design files, presentations, **mobile apps**, websites, or software."
- ⚠️ **Free tier requires visible attribution**: e.g. `Icons by PikaIcons` + link to their site.
- ❌ Cannot "Sell, lease, or sublicense the icons"; cannot "Distribute paid icons to the public, whether for free or as part of another product."
- ❌ Paid icons explicitly **banned from open-source repos** (because that is public redistribution).
- Free icons in open-source: allowed **with attribution**.

> **Decision relevance:** an app repo pushed to a public GitHub would violate the paid-tier term. A **private** repo shipping a compiled APK/IPA is fine. If the Anjuman repo is public, buy nothing here or keep the icon assets out of the public repo.

**FLUTTER:** 2px stroke on a 24px grid maps cleanly to `SvgPicture.asset(..., width: 24, height: 24)` via **`flutter_svg`**. Because the stroke is a *stroke* (not outlined path), you generally **cannot** recolour it with `ColorFilter` reliably unless the SVG uses `currentColor`/single `stroke` attr — check each file. Safest pattern for a one-colour icon system:
```dart
SvgPicture.asset('assets/icons/alam.svg',
  width: 24, height: 24,
  colorFilter: const ColorFilter.mode(Color(0xFFE6E6E6), BlendMode.srcIn));
```
`BlendMode.srcIn` flattens duotone into one colour — so for `Duo Stroke`/`Duo Solid` do **not** use `colorFilter`; instead pre-edit the SVG so the secondary layer carries `opacity="0.35"` and both layers use `currentColor`, then wrap in `DefaultTextStyle`/pass `colorFilter` only when you want mono.

**The 60% corner-smoothing note is the most transferable idea here.** Flutter's `BorderRadius` is a plain circular arc — it does **not** produce iOS-style squircles, and Pikaicons' icon corners will visually disagree with your card corners if you use `RoundedRectangleBorder`.
**FLUTTER:** use `ContinuousRectangleBorder` (closest built-in, but it over-smooths), or the **`figma_squircle`** / **`smooth_corner`** packages which expose a `cornerSmoothing: 0.6` parameter that maps 1:1 onto Pikaicons' 60%. For a premium dark card this is a real, visible quality difference at `borderRadius: 20–24`.

---

### A2. Iconsax — the largest system, best variant coverage, weakest published specs

**Read from iconsax.io home + docs.iconsax.io (multiple pages).**

| Spec | Value |
|---|---|
| Grid | **24×24 px** — docs call it "the UI icon design sweet spot" |
| Styles | **6 master styles**: `Linear`, `Outline`, `Bold`, `Bulk`, `Two-tone`, `Broken` |
| Terminations | **2**: `Rounded` and `Straight` → "up to **12 coherent variations** per base icon" |
| Free tier | **6,000+ icons / 32 categories**, free with registration |
| Premium | +34,000 icons, ~100 categories total (70 categories: 32 free + 47 premium per platform page) |
| Animated | **~1,000 animated icons**, Premium only, shipped as **JSON/Lottie** and **GIF** |
| Stroke width | **Not published.** Docs explicitly omit stroke width, padding, keyline and corner-radius values ("specific values … are not disclosed"). Third-party sources commonly cite 1.5px for the classic 1,000-icon Vuesax set. Treat as unverified. |
| Formats | SVG, PNG, WebP, **Font icons (WOFF, WOFF2, TTF + CSS)**, and copy-paste code for **React, Vue, Svelte, Flutter, JS/TS, Web Components** — the platform page states **"Flutter/Dart: explicitly listed as a supported export option."** |
| Customisation panel | colour (picker or HEX), **stroke weight slider**, size, style variant, light/dark adaptation. Numeric ranges not published. |
| Bulk | "Configuration Panel" applies colour + stroke + size + format to a whole selection at once (Premium: saved "Projects") |
| Extras | Figma plugin, Framer marketplace, npm web-component (`/npm/web-component`), MCP integration marked **coming soon**, AI icon generation on a credit system |
| Status | Site is labelled **BETA** |

**License — read from `docs.iconsax.io/license-and-terms/license`. It is NOT MIT.** (Note: several third-party blogs and the older Vuesax-era set are described as MIT; the *current iconsax.io* license page is a proprietary Free/Premium license. Do not rely on blog claims.)
- Free tier: "**UNLIMITED! Personal and Commercial. Use them integrated into your final product.**"
- ✅ "Embedding Free icons in a **mobile app** or software you develop for a client … is permitted."
- Attribution: **not required in a final product**; **required** when icons appear inside a digital item you sell/distribute (UI kits, templates, frameworks).
- ❌ Redistributing loose icons is forbidden under **both** licenses. No reselling/sublicensing as standalone assets. Modified icons cannot be sold individually.
- Premium adds: 40,000+ icons, animated set, AI features, multi-seat; caps digital-items-for-resale at **500 icons per item**.

> **Decision relevance:** the *free* Iconsax tier is the cleanest legal fit for a community non-profit app — commercial-grade, no attribution obligation in the shipped app, explicit permission for mobile embedding, and the repo-publicity problem only arises if you commit loose SVGs to a public repo (which is "redistributing loose icons"). Keep icons in a private repo or ship a compiled font.

**FLUTTER translation — three routes, in order of preference for this app:**

1. **Icon font (WOFF/TTF)** → best for a one-colour icon system. Convert the TTF to a Flutter `IconData` class (tool: `flutter_font_icons` / `icomoon`-style codepoint map, or the **`icons_launcher`**-adjacent workflow). Then icons are real `Icon` widgets: they inherit `IconTheme`, animate with `AnimatedDefaultTextStyle`, tint free of cost, and add ~30–80 KB total instead of hundreds of SVG files.
   ```dart
   class AgqIcons { static const majlis = IconData(0xe900, fontFamily: 'AgqIcons'); }
   Icon(AgqIcons.majlis, size: 24, color: Color(0xFFE63946));
   ```
   **Only works for `Linear`/`Bold`/`Broken`/`Outline`** — a font glyph is single-colour, so `Bulk` and `Two-tone` lose their second opacity layer.
2. **SVG via `flutter_svg`** → required for `Bulk` / `Two-tone` (two-layer opacity). Cost: XML parse + path build per icon; cache with `SvgPicture` + `precachePicture`, or pre-warm on splash.
3. **`vector_graphics` + `vector_graphics_compiler`** → compiles SVG to a binary `.vec` at build time. **This is the right answer for a production app with 100+ icons**: parsing cost moves to build time, runtime is a straight `CustomPainter` replay. Same API surface as `flutter_svg` (which now sits on top of it).

**The 6-style × 2-termination matrix is the single most reusable idea from Iconsax for this app.** It gives a principled state model:

| UI state | Iconsax style | Rationale for a mournful/reverent dark UI |
|---|---|---|
| Inactive nav / secondary | `Linear`, rounded, silver `#9a9a9a` | quiet, recedes into `#0b0b0b` |
| Active nav | `Bold`, `#e63946` | filled mass reads instantly at 24px on near-black |
| Selected-but-not-focused | `Bulk` (filled body + full-opacity accent) | gives a "lit from within" quality, very good against dark |
| Decorative / illustrative headers | `Two-tone` in silver + `#c8102e` | matches the metallic Alam motif |
| Loading / skeleton | `Broken` | segmented strokes read as "incomplete" — semantically perfect for pending/unverified states (e.g. **application-status: pending**) |

**FLUTTER:** cross-fade between two styles rather than swapping instantly —
`AnimatedSwitcher(duration: Duration(milliseconds: 180), transitionBuilder: (c,a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin:0.86,end:1.0).animate(CurvedAnimation(parent:a, curve: Curves.easeOutBack)), child: c)), child: KeyedSubtree(key: ValueKey(isActive), child: icon))`.

---

### A3. IconBuddy — **could not be read (403)**

Every path (`/`, `/plugins`, `/free-icons`) returned **HTTP 403 Forbidden** to the fetcher; the site blocks non-browser agents. What follows is from **search-engine indexed descriptions only** and should be verified in a browser before relying on it:

- Aggregator of **~200,000–300,000+ open-source SVG icons** from **70+ collections** (Material Design, Bootstrap Icons, Feather, etc.).
- Export: **SVG, PNG (200px–1600px), JSX, Base64**. Customise colour, size, stroke before export.
- No account/login/subscription claimed necessary.
- Licensing is **per source collection** — "most … MIT or Apache". **This is the key caveat: IconBuddy is a search front-end, not a license grantor.** You must check the upstream collection's license for each icon you ship.
- Integrations: Figma plugin, VS Code extension, Chrome extension.

**FLUTTER:** no Flutter export is advertised. Route is SVG → `vector_graphics_compiler`. **Practical use for us:** IconBuddy is best treated as a *discovery* tool to identify which MIT/Apache upstream set (e.g. Phosphor, Lucide, Material Symbols) has the niche glyphs a religious-community app needs — mosque, prayer beads, calendar-hijri, donation, megaphone/announcement — then pull those from the upstream repo directly, where the license is unambiguous and a maintained Flutter package often already exists.

---

### A4. Icon-system decision table for Anjuman Gulzar-e-Qasmi

| Criterion | Pikaicons | Iconsax (free) | IconBuddy sources |
|---|---|---|---|
| Grid | 24 px ✔ | 24 px ✔ | mostly 24 px |
| Stroke | 2 px (published) | not published | varies (1.5–2) |
| Duotone available | ✔ Duo Stroke / Duo Solid | ✔ Bulk / Two-tone | rare |
| Attribution needed in-app | **Yes (free tier)** | **No** | depends on upstream |
| Animated icons | ✘ | ✔ (Premium, Lottie+GIF) | ✘ |
| Flutter export named | ✘ (React only) | ✔ Dart/Flutter listed | ✘ |
| Public-repo safe | ✘ for paid | ✘ (loose redistribution barred) | ✔ if MIT |
| Cost for our scale | $99–$149 one-time | $0 | $0 |

**Recommendation:** build the icon system on **Iconsax free (Linear + Bold + Bulk, rounded terminations)**, compiled to a **single icon font for Linear/Bold** plus a small `vector_graphics` set for the Bulk/Two-tone hero icons. Keep the repo private, or `.gitignore` the raw SVG source and commit only the compiled font + `.vec`. Fall back to an MIT set (found via IconBuddy) for any missing Islamic-specific glyph. **Do not mix stroke weights** — if Iconsax's real weight turns out to be 1.5px and you supplement with a 2px set, the mismatch is visible at 24px on a dark background, where stroke weight differences are *amplified* by the light-on-dark halo effect.

**Dark-theme stroke correction (not from these sites — a physical/optical rule worth recording):** light strokes on near-black bloom optically and read ~10% heavier than the same stroke dark-on-light. If icons look heavy against `#0b0b0b`, either drop to a 1.5px variant for body-level icons or reduce foreground from pure `#ffffff` to `#e6e6e6`/`#d0d0d0`. Reserve pure white for the single focal element per screen.
**FLUTTER:** if using an icon font you cannot change stroke weight — so choose the weight once, per size tier: 20px icons → lighter variant; 24/28px → standard; 32px+ → can take Bold.

---

## PART B — MOTION / ASSET TOOLING

### B1. SVGator — most complete data of the cluster, and the only tool with a *named* Flutter path

**What it is:** browser-based SVG animation editor, keyframe/timeline based, no code.

**Export formats (from home + help):**
- Vector: **animated SVG (CSS-driven or JavaScript-driven)**, **Lottie JSON** + "Optimized JSON"
- Cross-platform: **Flutter (`.dart`)**, **React Native (`.js`)**
- Raster/video: **MP4, MOV, WEBM, MKV, AVI, GIF, WebP, APNG**

**Animation capability set (from home + help category listing):**
morph (node editing + morph animator), motion path, stroke animation (offset / dashes / line-drawing), colour + gradient transitions, mask animation, clipping-mask and clipping-path animation, keyframes with editable origin point, hold keyframes (Step easing), interactivity triggers (**on click, on scroll, on mouse over, reverse on mouse out**) and a Player API.

**Easing (from `/help/animation-and-interactivity/how-to-add-ease-effects` and `/blog/easing-functions/`):**
- **31 ease presets**, including `Linear`, `Step Start`, `Step End`.
- Named families the blog enumerates: `Sine, Quad, Cubic, Quart, Quint, Expo, Circ, Back, Elastic, Bounce`, each in `easeIn / easeOut / easeInOut` → 30, plus `linear`. Plus CSS keywords `ease, ease-in, ease-out, ease-in-out`.
- **No cubic-bezier numbers are published** on either page — SVGator describes the curves in prose only. Do not quote coefficients as if they came from SVGator.
- **Custom easing:** "select Ease and drag the beziers … Drag the handles freely to create custom ease effects", and custom curves can be saved and reappear in the panel.
- **Step easing:** default **1 step**, increasable to **up to 1,000 steps**; a stepped segment is drawn with a **dashed line** on the timeline. Behaviour: "stay in its initial position and jump to the end position with no transition in-between."

**FLUTTER easing map** `[Flutter SDK knowledge — values are Flutter's, not SVGator's]`:

| SVGator preset | Flutter `Curves` | Flutter's underlying cubic |
|---|---|---|
| easeOutQuad | `Curves.easeOutQuad` | `(0.5, 1.0, 0.89, 1.0)` |
| easeOutCubic | `Curves.easeOutCubic` | `(0.215, 0.61, 0.355, 1.0)` |
| easeOutQuart | `Curves.easeOutQuart` | `(0.165, 0.84, 0.44, 1.0)` |
| easeOutQuint | `Curves.easeOutQuint` | `(0.23, 1.0, 0.32, 1.0)` |
| easeOutExpo | `Curves.easeOutExpo` | `(0.19, 1.0, 0.22, 1.0)` |
| easeOutCirc | `Curves.easeOutCirc` | `(0.075, 0.82, 0.165, 1.0)` |
| easeInOutCubic | `Curves.easeInOutCubic` | `(0.645, 0.045, 0.355, 1.0)` |
| easeOutBack | `Curves.easeOutBack` | overshoot cubic |
| easeOutElastic | `Curves.elasticOut` | sine-decay, **not** a cubic |
| easeOutBounce | `Curves.bounceOut` | piecewise, **not** a cubic |
| Step End (n steps) | `Curves.threshold(0.5)` for n=1; for n>1 write a custom `Curve` doing `(t*n).floor()/n` |
| Custom dragged bezier | `Cubic(x1, y1, x2, y2)` — read the four handle numbers out of SVGator's panel and paste them |

For this app's mournful/dignified register: **`Curves.easeOutCubic` (or `easeOutQuart`) is the default**; `elasticOut`/`bounceOut` should be treated as banned — they read playful and would fight the tone. `easeOutBack` is acceptable at very low overshoot only (implement as `Cubic(0.34, 1.26, 0.64, 1.0)`, a gentler back than `Curves.easeOutBack`).

#### B1a. SVGator → Flutter export: **it is a WebView. This matters enormously.**

Read verbatim from `/create-flutter-animation` and `/help/export-and-file-formats/export-flutter-animations`:

- Approach is "**SVG with webview component**."
- Dependencies: `flutter pub add webview_flutter`; optionally SVGator's own external player `svgator_player_flutter: ^1.0.3`.
- Sample `pubspec.yaml` shown on the help page:
  ```yaml
  dependencies:
    flutter:
      sdk: flutter
    svgator_player_flutter: ^1.0.3
    webview_flutter: ^2.0.0
  ```
- Usage: copy the exported `.dart` into the project, `import 'SVGator.dart';`, add `SVGator()` as a widget (class name = filename). Demo asset named `Demo.dart.zip`.
- **Two player modes** (from the mobile-export-settings article): **Embedded player** (player bundled inside every animation file — self-contained but duplicated per animation) vs **External/Single player** (`svgator_player_flutter` shared once — "reducing the file size of your animations"). Use External the moment you have more than one animation.
- Mobile export settings exposed: **start trigger** (`on tap` / `on load` / programmatic via Player API), **direction** (`Normal` / `Reverse`), **iterations** (`Infinite` or a `Count`; `Alternate` and `Alternate reverse` require iterations > 1 or infinite), **fill mode** (`Forwards` stops at last keyframe / `Backwards` returns to initial), **frame rate**, **speed**, **canvas colour** (include/exclude).

> 🚩 **HARD LIMITATION, quoted:** *"Due to the way `webview_flutter` is implemented, our Flutter animations **can't have transparent background**."*
>
> **This disqualifies SVGator's Flutter export for our app.** Our entire visual identity is animated marks floating on `#0b0b0b`. A WebView that cannot be transparent means every SVGator animation ships with an opaque rectangle. You could fake it by setting canvas colour to exactly `#0b0b0b` — but it will not match once you introduce gradients, the grainy background, or a scrolled surface behind it, and the seam will be visible. It also costs a full platform WebView per animation (memory, jank on mid-range Android — the realistic device profile for a community app in Allahabad), and blocks Impeller-path rendering.
>
> **✅ Use SVGator, but export to Lottie JSON, not to Flutter.** Lottie renders natively in Flutter via the **`lottie`** package (`Lottie.asset('a.json')`) with true transparency, GPU compositing, no WebView, and full controller access.

#### B1b. SVGator → Lottie: the complete support matrix (read in full)

This is the most operationally useful table in the whole cluster — it tells you what you may design if the destination is a Flutter `lottie` widget.

**✔ Supported → safe to use**
- Shapes: Path, Ellipse, Rectangle
- Polystar/Polygon (partial): Outer Radius, Inner Radius, Outer Roundness, Inner Roundness
- Fills: Color, Opacity, **Radial gradient, Linear gradient**
- Strokes: Color, Opacity, Width, Line cap, Line join, Miter limit, **Dashes (dash + gap + offset)**, Gradient, **Trim path**, Dashes(animated)+Trim, Dashes(animated)+Trim(animated)
- Transforms: Position, Position split X/Y, Scale, Rotation, Anchor point, Opacity, **Parenting**, Skew
- Interpolation: Linear, **Bezier**, **Hold**, **Spatial bezier**, **Rove across time**
- Mattes: **Alpha Matte**
- Layer effects: Fill, Stroke, Stroke dashes
- Text ✔ **but only on the first layer**
- Precomps (general), Time stretch, **Time remap**, In point / Out point, Images

**✘ NOT supported → will silently break your design**
- Polystar/Polygon: Animated points ("origin point differs"), Rotation
- Fills: Fill Rule
- Strokes: Dashes + Trim (start & end animated); Dashes + Trim (end animated)
- Transforms: **Auto orient**
- Modifiers: **Repeater (step animation), Repeater transform, Pucker/Bloat, Twist, Merge, Offset path, Zig zag**
- Masks: **Mask path, Mask opacity, Add, Subtract, Intersect** — i.e. *masks do not survive*, only Alpha Mattes do
- Mattes: **Alpha Inverted Matte**
- Layer effects: **Tint, Tritone, Levels individual controls, Gaussian blur, Drop shadow**
- Special: "**Skew animation is supported on import but cannot be exported**" (SVG vs Lottie coordinate systems differ)

> **Design consequences for us:**
> - **No Gaussian blur, no drop shadow inside Lottie.** Our cinematic look leans on glow and shadow. Do those in Flutter instead — `BoxShadow`, `ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24))`, or `BackdropFilter`. Composite the Lottie *on top of* a Flutter-rendered glow layer.
> - **Masks are out; use Alpha Matte.** For a "silver sheen sweeping across the Alam" effect, do **not** build it as a mask in the editor — either use an Alpha Matte, or (better) do it in Flutter with `ShaderMask` + an animated `LinearGradient` stop, which is cheaper and fully controllable.
> - **Trim path IS supported** — this is the money feature. A stroke that draws itself is the single most elegant, most on-brand motion for an Alam/standard motif: reverent, deliberate, no bounce. Both Lottie *and* native Flutter (`CustomPainter` + `PathMetric.extractPath(0, len * t)`) can do it.
> - Gradients are supported, so the silver-metallic gradient on the logo survives export.
> - Text only on first layer → do **not** animate Urdu/Roman-Urdu text inside Lottie. Urdu is RTL with complex shaping; Lottie glyph handling will mangle it. Animate text in Flutter with real `Text` widgets.

**Pricing (from svgator.com, annual billing):** Free $0 (watermark-free **SVG** export only, asset library) · Starter **$20/mo** (removes watermark from **Lottie/Flutter/React Native**, Player API) · Pro **$24/mo** (unlimited animations, full exports, sharing, comments) · Team **$27/seat/mo**, min 3 seats.
> ⚠️ **Lottie export is watermarked on the Free plan.** Budget one month of Starter ($20) to produce the app's whole animation set in a single sprint, export everything, then cancel. The exported JSONs are yours.

Integrations: Figma plugin, WordPress plugin, **MCP for AI-driven animation**.

---

### B2. Jitter — faster, more "effects", but a video-first tool

**What it is:** collaborative browser-based motion design tool ("20,000+ creative teams"), infinite canvas, timeline, Figma-first.

**Export formats:** **MP4, MOV, WebM, GIF, Lottie JSON**, transparent video via **ProRes 4444**, frame-by-frame export. Up to **4K / 120 fps**.

**Easing presets — named on the help page:** `Slow down`, `Accelerate`, `Elastic`, `Bounce`, `Overshoot`, "and more", each with an **intensity control**. Users can define **custom easing curves**. No numeric values published anywhere on the site.
**FLUTTER:** `Slow down` ≈ `Curves.easeOut*`; `Accelerate` ≈ `Curves.easeIn*`; `Overshoot` ≈ `Curves.easeOutBack` / a `Cubic` with y2 > 1; `Elastic` ≈ `Curves.elasticOut`; `Bounce` ≈ `Curves.bounceOut`. For a physically-tuned feel instead of a fixed curve, use `SpringSimulation(SpringDescription(mass: 1, stiffness: 180, damping: 22), ...)` — critically-ish damped, no visible wobble, which is the correct register for this app. `flutter_animate` also ships `.slideY()`, `.fadeIn()`, `.blurXY()`, `.shimmer()` with `.animate(interval:)` for stagger.

**Animation properties & features (from `/product/`, help centre, and the changelog — dated, so these are reliable):**

| Date | Feature | Flutter relevance |
|---|---|---|
| Jul 17 2026 | **Letter-spacing animation** for kinetic typography | `TweenAnimationBuilder<double>` → `TextStyle(letterSpacing: v)`. Superb for the app wordmark on splash. |
| Jun 30 2026 | **Effects panel**: distortion, 3D flips, dithering, custom AI shaders | Flutter: `Transform` with `..setEntry(3,2,0.001)` for perspective flip; dithering/distortion need a **fragment shader** (`FragmentProgram`, GLSL, Impeller) — real but advanced. |
| Jun 16 2026 | **Background blur** (depth of field, readable text overlays) | `BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20))` inside a `ClipRRect`. |
| Jun 10 2026 | **Counter animations** — integers, decimals, percentages, formatted numbers | `TweenAnimationBuilder<double>` + `NumberFormat`. Use for donation totals. |
| Jun 2 2026 | File-level **components** with instance sync | ≈ reusable Flutter widget |
| May 19 2026 | **Glass effect**: refraction, depth, dispersion, frost, light controls | `BackdropFilter` + a white gradient overlay at 6–10% + 1px `#ffffff1a` top border. Refraction/dispersion need a fragment shader. |
| May 13 2026 | **Jitter AI** — build custom effects from natural-language prompts | — |
| Apr 20 2026 | **Displacement shaders** (amplitude + repeat controls) | `FragmentProgram` only. |
| Apr 9 2026 | **Independent corner radius** per corner | `BorderRadius.only(...)` |
| Apr 1 2026 | Improved **pen tool** with compound paths and inner cutouts | `Path` + `PathFillType.evenOdd` |
| Nov 4 2025 | **Blend modes**: multiply, screen, overlay | `BlendMode.multiply/screen/overlay` on `ShaderMask` / `ColorFiltered` / `Stack` layers |
| Sep 30 2025 | **Gradients on strokes** (linear + radial) | `Paint()..shader = LinearGradient(...).createShader(rect)` in a `CustomPainter` — this is exactly how you render a silver metallic stroke. |
| Aug 26 2025 / Jul 8 2025 | **Pen tool + morph** — fluid icon animation, shape transitions | Lottie handles it; native Flutter path morphing needs equal point counts or the `morphable_shape` package. |
| Aug 13 2025 | **Text gradients** with animated colour blends | `ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: (r) => LinearGradient(...).createShader(r), child: Text(...))` |
| Jul 16 2025 | Full **Google Fonts library (1,800+)** | `google_fonts` package — relevant for Noto Nastaliq Urdu / Noto Naskh Arabic |
| Jul 21 2026 | **Bulk Create** — CSV-driven variations for localisation | Useful for generating per-language splash/promo variants (Urdu / Roman Urdu / English) |
| Feb 25 2026 | **Figma Draw plugin** — pixel-perfect import with variable strokes/brushes | — |

**Template categories (400+ free templates):** Jitter AI, Devices, Logos, Social media, Video titles, Ads, Branding, Websites, **UI elements**, Charts, **Icons**, **Buttons**, **Text**, **Backgrounds**, Showreels.
Named effects visible in the library: `Gradient Background Loop`, `Blur: Swirl`, `Morph: Inflating Text`, `Ripple Effect`, `Dithering Effect`, `Image Stretch Transition`, `Card Flip`, `Blend Modes: Double Exposure`, `Gooey Effect`, `Countdown: Bold`. Collections named in the changelog include **The Click** (buttons, toggles, micro-interactions — Jan 28 2026) and **Gradients** (ambient backgrounds — Dec 30 2025).

**Figma → Jitter workflow (verbatim steps):** install plugin → select frame/layer in Figma → click **Copy** → new Jitter file → **Ctrl+V** → animate. The site does **not** claim a Smart-Animate/auto-animate equivalent; it offers "dozens of pre-made animation presets" plus custom animation. What the plugin preserves (auto-layout, vectors, text properties) is **not documented** on the pages read.

**Pricing (tiers and gating published; dollar amounts are NOT printed on the page):**

| | Free | Pro | Max | Ultra | Enterprise |
|---|---|---|---|---|---|
| Video / GIF / **Lottie** | ✓ | ✓ | ✓ | ✓ | ✓ |
| ProRes, WebM | ✗ | ✓ | ✓ | ✓ | ✓ |
| **Transparent export** | ✗ | ✗ | ✓ | ✓ | ✓ |
| Frame-by-frame export | ✗ | ✗ | ✓ | ✓ | ✓ |
| Max resolution | 720p | 1080p | 4K | 4K | 4K |
| Max frame rate | 30fps | 60fps | 120fps | 120fps | 120fps |
| **Watermark** | **Yes** | No | No | No | No |
| Files | 3 workspace files, unlimited drafts | unlimited | unlimited | unlimited | unlimited |

> ⚠️ **Lottie export is available on Free — but Free also watermarks.** Verify whether the watermark applies to the Lottie JSON specifically before planning around it. Also note: **transparent export is Max-tier**, so Jitter's *video* route is expensive for the transparent overlays we'd want. Lottie sidesteps this entirely (Lottie is inherently transparent).
>
> ⚠️ **Jitter publishes no Lottie limitation matrix.** SVGator does (see B1b). Since many Jitter effects — shaders, displacement, glass refraction, dithering, blend modes, background blur — are *definitionally* raster/GPU effects, they **cannot** exist in a Lottie JSON. Assume anything from the Effects panel exports only to video. Design Lottie-destined work in Jitter using vectors, transforms, gradients, morph, and trim only.

**SVGator vs Jitter for this project:**

| | SVGator | Jitter |
|---|---|---|
| Lottie limitation matrix published | ✅ exhaustive | ❌ none |
| Best for | precise icon/logo micro-motion, trim-path line drawing | text/kinetic typography, promo video, social assets |
| Flutter path | `.dart` **but WebView + no transparency — avoid** | none; Lottie only |
| Watermark on Lottie | Free plan watermarks Lottie | Free plan watermarks |
| Verdict for us | **Use for the Alam logo animation and all icon micro-motion → export Lottie JSON** | **Use for the Ashura/Muharram announcement videos and social posts → export MP4** |

---

### B3. LS.Graphics — mockups and abstract background assets

**Read partially — catalogue pages only; per-product specs are behind individual pages that were not exposed.**

**Product lines:**
- **Device mockups** — iPhone (710 products), iOS (983), Phone (1,129), Android (568), Samsung (184), iPad (196), Tablet (308). Also environment mockups, longscroll mockups, isolated devices, and **animated mockups (73–80 products)**.
- **Branding/print mockups** — business cards, books, envelopes, shopping bags, apparel, stickers, billboards, frames.
- **Illustrations** — `Guuulp! 2.0` illustration constructor (30+ numbered scenes plus themed sets: Avatars, Fashion, Food, Medicine, Nature, Patisserie, Tools, Hobby); `Yaaam!` — **25+ error/empty-state illustrations, marked Free**: 404, Bad Gateway, Broken Link, Can't Load, Comeback Later, Coming Soon, Done, Downloading, Fatal Error, Get Connected, **List is Empty**, Loading, **Logged Out**, **No Comments**, **No Connection**, **No Messages**, Not Found, **Payment Failed**, **Searching**, Something Went Wrong, Stop. Plus 3D icon packs.
- **Abstractions** — **Grainy Blurs (56+ assets, all marked Free)**, **Glass Aberrations (free, 12–16+ visible)**, **Liquid States**, **Translucent Layers**.
- **Online tools** — Figma plugin, browser mockup editor, `mckp.live` (interactive embeddable mockups, exportable as video).

**Formats stated site-wide:** PSD, Sketch, Figma, PNG, JPG (+ video export from the interactive editor). Per-product format/resolution was **not** published on the pages read.

**Pricing:** individual items **$19–$59**. Subscriptions: **Start $9/mo** (online editor, PNG/JPG export) and **Pro $12/mo** (adds PSD/Sketch/Figma source downloads). Free items exist across every category (12 free mockups enumerated on `/free`, including Pixel Fold 10 Pro, CMF Phone 1, iPad Pro ×2, **free iPhone 17 Pro Scene 1**, tote/shopping/tin-can/sticker/candle/spray-can).
**License page 404s — terms could not be read.** Home page references "commercial and personal projects" without detail. **Verify before shipping anything to the Play Store / App Store listing.**

**What's actually useful to us:**
1. **Grainy Blurs (free, 56 assets).** This is the single best asset match for the brief. A premium dark theme dies from flat `#0b0b0b`; a large, low-opacity grainy red-black blur behind the hero is exactly what turns "black background" into "cinematic".
   **FLUTTER:** ship one 1080×1080 PNG at ~60–120 KB, place in a `Stack` behind content: `Positioned(top: -180, right: -140, child: Opacity(opacity: 0.5, child: Image.asset('assets/bg/grain_red.png', width: 520)))`. Grain is what defeats **banding**, which is otherwise very visible in dark gradients on cheap Android panels. A pure Flutter `LinearGradient` from `#c8102e` to `#0b0b0b` **will band**; a grain overlay at 3–6% opacity (`BlendMode.overlay`) fixes it. Alternative pure-code route: a noise `FragmentProgram`, or a tiny 64×64 tiling noise PNG repeated via `DecorationImage(repeat: ImageRepeat.repeat, opacity: 0.04)`.
2. **Glass Aberrations / Translucent Layers (free)** — pairs with `BackdropFilter` for the bottom nav bar and modal sheets.
3. **`Yaaam!` free empty-state illustrations** — cover our real empty states: no notifications, no connection, list is empty, searching, payment failed. Style is flat vector, likely too playful for the mournful register — **audition, don't assume**. A restrained alternative is a large single-colour outline glyph at `#ffffff14` with a one-line caption.
4. **Device mockups** — for Play Store / App Store screenshots and the committee's promotional material, not for in-app use.

**FLUTTER limitation:** LS.Graphics ships **PSD/Sketch/Figma/PNG** — nothing animated-vector. The only in-app route is a flattened **PNG/WebP**. Convert to **WebP** (`cwebp -q 82`) to roughly halve size vs PNG; Flutter supports WebP natively including animated WebP.

---

## PART C — Cross-cutting Flutter translation notes

**Choosing a runtime format**

| Need | Format | Flutter | Notes |
|---|---|---|---|
| Static icon, one colour, many of them | **Icon font (TTF)** | `Icon(IconData)` | cheapest; free tinting via `IconTheme`; no duotone |
| Static icon, duotone / multi-colour | **SVG → `.vec`** | `vector_graphics` (+`_compiler`) | parse cost moves to build time |
| Short looping vector animation | **Lottie JSON** | `lottie` package | true transparency; controller-driven; **no blur/shadow/mask** (see B1b) |
| Complex interactive/state-machine animation | **Rive `.riv`** | `rive` package | not covered by any site in this cluster, but the correct tool for a stateful animated logo or an interactive prayer-times dial. Smaller + faster than Lottie; has a real state machine with inputs. |
| Anything needing blur, glow, shadow, backdrop | **Do it in Flutter** | `BoxShadow`, `ImageFiltered`, `BackdropFilter`, `ShaderMask` | never bake these into Lottie |
| Full-motion promo | **MP4/WebM** | `video_player` | Jitter's home turf; avoid in-app for decoration (battery, memory) |

**Lottie in Flutter — controller pattern (needed for anything beyond autoplay):**
```dart
late final AnimationController _c = AnimationController(vsync: this);
Lottie.asset('assets/lottie/alam_draw.json',
  controller: _c,
  onLoaded: (comp) => _c
    ..duration = comp.duration          // respect the authored duration
    ..forward());
```
Drive it from app state (e.g. play forward on "verified", reverse on "rejected"). For a Lottie whose colours must follow our theme, use `Lottie.asset(..., delegates: LottieDelegates(values: [ValueDelegate.color(const ['**','**','Fill 1'], value: Color(0xFFC8102E))]))` — pre-plan the layer names in SVGator/Jitter so the delegate paths are addressable.

**Performance budget for the realistic device profile (mid-range Android):**
- Max **one** continuously-looping Lottie visible at a time. Pause off-screen ones with `VisibilityDetector` → `_c.stop()`.
- `BackdropFilter` is expensive — at most one or two per screen, always inside a `ClipRRect` so the blur region is bounded.
- Avoid `Opacity` on large subtrees (offscreen layer); use `FadeTransition`/`AnimatedOpacity` on leaves, or `Color.withOpacity` on paints.
- Prefer `RepaintBoundary` around any animating widget in a scrollable list.

**Accessibility / respect:** honour `MediaQuery.of(context).disableAnimations` (`prefers-reduced-motion`). For a mourning-context app there is an extra reason: some users will be viewing this during Muharram observance where flashy motion is inappropriate. Gate all decorative motion behind a single `MotionPolicy` class so it can be globally reduced.

---

## Direct applications to Anjuman Gulzar-e-Qasmi

1. **Splash — the Alam draws itself (trim path).** Author the silver Alam in SVGator as a single stroked path with a linear-gradient stroke (`#f2f2f2 → #9a9a9a → #d8d8d8`, ~110°), animate **Trim Path 0→100%** over **1100 ms** with `easeOutCubic`, then a **220 ms** fade-up of the wordmark. Trim path and gradients are both ✔ in SVGator's Lottie matrix, so export **Lottie JSON**, not Flutter/WebView. **FLUTTER:** `Lottie.asset` with an explicit `AnimationController`; or go dependency-free with `CustomPainter` + `PathMetric.extractPath(0, metric.length * t)` driven by `AnimationController(duration: 1100ms)` + `CurvedAnimation(curve: Curves.easeOutCubic)`. Add the glow *in Flutter* (`ImageFiltered(ImageFilter.blur(sigmaX:18,sigmaY:18))` copy of the mark tinted `#c8102e` at 35% behind the sharp one) because Lottie cannot carry blur.
2. **Splash background — kill the banding.** Composite an LS.Graphics **Grainy Blur** (free) tinted toward `#c8102e` at ~45% opacity behind the Alam, plus a 64×64 tiling noise WebP at 4% `BlendMode.overlay` across the whole screen. **FLUTTER:** `Stack` + `Positioned` + `DecorationImage(repeat: ImageRepeat.repeat)`. This is the cheapest single change that moves the app from "black" to "cinematic".
3. **Language picker (Urdu / Roman Urdu / English) — Iconsax style-swap as the selection state.** Unselected rows use `Linear` @ `#9a9a9a`; the selected row swaps to `Bulk` @ `#e63946` with the bulk fill at 20% opacity. **FLUTTER:** `AnimatedSwitcher(180ms)` cross-fading two `SvgPicture`s + `AnimatedContainer(200ms, Curves.easeOutCubic)` on the row background `#171717 → #1e1416` and border `#ffffff0d → #c8102e66`. Do **not** bounce the row.
4. **Onboarding — staggered rise, no bounce.** Each panel's elements enter with `translateY 24 → 0` + `opacity 0 → 1` over **420 ms**, `Curves.easeOutCubic`, **70 ms stagger** between siblings. **FLUTTER:** `flutter_animate`: `.animate(interval: 70.ms).fadeIn(duration: 420.ms).slideY(begin: 0.12, end: 0, curve: Curves.easeOutCubic)`. Jitter's `Slow down` preset is the same intent; SVGator's `easeOutCubic` is the exact preset name to pick in-editor if you author it there.
5. **Onboarding page transitions — parallax, not slide.** **FLUTTER:** `PageView.builder` reading `_controller.page` to offset the background art by `-0.35 × pageDelta × width` and the foreground by `1.0×`. Depth without any asset cost.
6. **Login / Register — micro-motion from the Iconsax "Click" idea (Jitter's *The Click* collection is the reference).** Field focus: border `#ffffff14 → #c8102e`, and a 1px underline that **scales in from centre** over **240 ms** `easeOutQuart`. Password visibility toggle: cross-fade `Linear eye` ↔ `Linear eye-slash` at **160 ms**. Submit button: `AnimatedContainer` collapsing width → 52px circle over **300 ms** `easeInOutCubic`, then an indeterminate `CircularProgressIndicator` — never a spinner slapped on top of a static button.
7. **Application-status screen — `Broken` style as the semantic for "pending".** Iconsax `Broken` (segmented strokes) literally reads as incomplete. Pending = `Broken` icon in amber-silver with a **1400 ms** breathing pulse (`opacity 0.55↔1.0`, `Curves.easeInOut`, `repeat(reverse: true)`); Approved = morph/cross-fade to `Bold` check in `#c8102e` with a one-shot trim-path draw; Rejected = `Bold` cross in muted `#6b6b6b` (do **not** use bright red for rejection — red is the brand colour here and would read as celebration). **FLUTTER:** `AnimatedSwitcher` + `AnimationController..repeat(reverse: true)`.
8. **Home dashboard — animated counters for the community stats / donation total.** Jitter shipped counter animations (integers, decimals, percentages, formatted) Jun 2026; the Flutter equivalent is free. **FLUTTER:** `TweenAnimationBuilder<double>(duration: 900ms, curve: Curves.easeOutExpo, tween: Tween(begin: 0, end: total), builder: (_, v, __) => Text(NumberFormat.currency(locale:'en_IN', symbol:'₹').format(v)))`. `easeOutExpo` makes the number land decisively rather than crawling.
9. **Home dashboard — glass bottom nav.** LS.Graphics' Glass Aberrations / Jitter's glass effect, done natively: `ClipRRect(borderRadius: 24) → BackdropFilter(ImageFilter.blur(sigmaX: 24, sigmaY: 24)) → Container(color: #171717CC, border: Border(top: BorderSide(color: #ffffff14, width: 1)))`. Active tab icon = Iconsax `Bold` `#e63946`, inactive = `Linear` `#8a8a8a`, cross-faded at **180 ms**, with a 3px `#c8102e` indicator sliding on `Curves.easeOutCubic` **260 ms**. Use `figma_squircle` with `cornerSmoothing: 0.6` to match Pikaicons' 60% smoothing if you go with that set.
10. **Majlis list → detail — Hero on the date-chip and the title.** **FLUTTER:** `Hero(tag: 'majlis-${id}')` on both the thumbnail and the date badge; wrap the detail header in a `SliverAppBar(expandedHeight: 260, pinned: true, flexibleSpace: FlexibleSpaceBar(...))` so the title settles into the app bar as you scroll. Add a `ShaderMask` bottom fade (`LinearGradient([Colors.transparent, #0b0b0b], stops: [0.55, 1.0])`) over the header image so the near-black surface swallows the photo edge instead of cutting it.
11. **Majlis list — Iconsax `Two-tone` category glyphs.** Majlis / Juloos / Milad / Fatiha each get a Two-tone icon in silver + `#c8102e`. This is where duotone earns its keep: it echoes the metallic Alam without adding a second accent hue. **FLUTTER:** `vector_graphics` compiled `.vec`, not a font (fonts can't hold two colours).
12. **Noha reader — the one screen where motion must nearly disappear.** No entrance animation on the lyrics themselves. Only: (a) a **240 ms** `easeInOutCubic` cross-fade when toggling Urdu (RTL, `Noto Nastaliq Urdu`) ↔ Roman Urdu, using `AnimatedSwitcher` keyed on script, with `Directionality(textDirection: TextDirection.rtl)` for Urdu; (b) an active-line highlight that moves with `AnimatedPositioned`/`AnimatedAlign` **300 ms** `easeOutCubic` if audio-sync exists; (c) auto-scroll via `ScrollController.animateTo(..., curve: Curves.linear)` for scroll-along. **Never animate Urdu text inside a Lottie** — SVGator's matrix allows text on the first layer only, and Lottie glyph handling breaks Nastaliq shaping and RTL.
13. **Gallery — staggered grid reveal + shared-element lightbox.** Tiles fade+scale in `0.94 → 1.0` over **380 ms** `easeOutCubic`, staggered **45 ms** by index (cap the stagger at ~10 items so late tiles don't lag). **FLUTTER:** `flutter_animate` `.animate(delay: (45 * (i % 10)).ms)`. Tap → `Hero` into a full-bleed `PhotoView`/`InteractiveViewer`; dismiss with a vertical drag that maps drag distance to background opacity `1.0 → 0.0` and a `SpringSimulation(SpringDescription(mass:1, stiffness:180, damping:22))` snap-back. Cache with `cached_network_image` and a `#171717` shimmer placeholder.
14. **Donation QR — the highest-trust screen, so make the motion deliberate.** QR enters with `scale 0.92 → 1.0` + fade over **480 ms** `easeOutQuart`, then a **single** silver sheen sweeps diagonally across it once (not looping — looping shimmer reads as "loading" and undermines trust). **FLUTTER:** `ShaderMask` with an animated `LinearGradient` whose stops slide from `-0.3` to `1.3` over 900 ms, `BlendMode.srcATop`. Do **not** build this as a mask in SVGator — masks are ✘ in the Lottie matrix. "Copy UPI ID" → `HapticFeedback.mediumImpact()` + an icon morph `copy → check` for 1200 ms then back.
15. **Committee contacts — restrained list motion.** Avatars are circular with a 1px `#ffffff1f` ring; on tap, `AnimatedScale(0.97, 120ms, easeOut)` press feedback only. Call/WhatsApp/email actions use Iconsax `Bold` icons in a row that expands with `AnimatedSize(250ms, easeOutCubic)`. No card lift, no shadow bloom — keeps the register dignified.
16. **Notifications — `Broken`→`Bold` for unread, plus a badge that never bounces.** Unread rows carry a 6px `#e63946` dot that fades in over 200 ms; the count badge updates with `AnimatedSwitcher` + a 6px vertical slide (`SlideTransition`), **not** a scale-bounce. Pull-to-refresh: replace the stock Material spinner with a `CustomPainter` trim-path arc in `#c8102e` driven by the overscroll value — same trim-path language as the splash, so the app has one motion vocabulary.
17. **Empty states — audition `Yaaam!` (free from LS.Graphics), but have a fallback.** Candidates that map directly: `List is Empty`, `No Connection`, `No Messages`, `Searching`, `Payment Failed`, `Logged Out`. If the flat-vector style fights the mournful tone, fall back to a **96px Iconsax `Linear` glyph at `#ffffff1f`** + a 15px `#8a8a8a` caption — cheaper and more in-register. Whichever you pick, apply it consistently across all eight empty states.
18. **Admin panel — motion budget of zero.** Instant state changes, `AnimatedSize` for expanding forms only, and a `LinearProgressIndicator` in `#c8102e` for uploads. Admins use this repeatedly; every 400 ms animation becomes a tax. Gate the whole app's decorative motion behind one `MotionPolicy` flag that respects `MediaQuery.disableAnimations`, and force it to `reduced` inside the admin routes.
19. **Asset pipeline, concretely.** (a) Pull Iconsax free set → split into *mono* (Linear/Bold/Broken) and *duo* (Bulk/Two-tone). (b) Mono → generate one TTF icon font + a `AgqIcons` `IconData` class. (c) Duo → `dart run vector_graphics_compiler` into `.vec`. (d) One month of SVGator Starter ($20) to author the Alam draw + 6–8 icon micro-animations → export **Lottie JSON only**. (e) LS.Graphics free Grainy Blurs → convert to WebP `-q 82`, keep ≤ 3 background plates. (f) Jitter free tier for the Muharram announcement video → MP4, distributed on WhatsApp, **not** bundled in the app. Total added bundle target: **under 900 KB**.
20. **Legal checklist before store submission.** Iconsax free = ✅ commercial, ✅ mobile embedding, ✅ no in-app attribution — but ❌ do not commit loose SVGs to a **public** repo. Pikaicons free = ✅ commercial but **requires visible "Icons by PikaIcons" attribution** (would need a line in the app's About/Credits screen); paid Pikaicons = ❌ public repo. IconBuddy = license is per upstream collection, verify each. LS.Graphics = license page could not be read — **verify before shipping**. Put an "Acknowledgements" entry in the Committee/About screen listing icon and asset sources; it costs one screen and settles every one of these obligations at once.

---

### Open items that could not be resolved from these sites
- Iconsax's actual **stroke width** and keyline/padding values (docs deliberately omit them). Measure an exported SVG's `stroke-width` attribute before committing to the system.
- **IconBuddy** — blocked by 403 throughout; nothing here is first-hand.
- **LS.Graphics license terms** — `/license` 404s; per-product formats and resolutions are behind individual product pages.
- **Jitter's exact prices** and whether the Free-tier watermark applies to **Lottie JSON** specifically.
- **Jitter's Lottie limitation matrix** — not published at all. Assume the Effects panel (shaders, glass, dithering, background blur, blend modes) does not survive Lottie export.
- Whether Pikaicons SVGs use `currentColor` (determines whether `colorFilter` tinting works) — `icon.pikaicons.com` is a JS-only SPA and returned no content.
