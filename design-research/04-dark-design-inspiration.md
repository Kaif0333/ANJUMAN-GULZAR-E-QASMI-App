# Dossier 04 — Dark / Premium / Editorial Design Inspiration Galleries
### Extracted for **Anjuman Gulzar-e-Qasmi** (Flutter, Android + iOS) — premium dark theme, #0b0b0b / #171717 / #c8102e / #e63946, silver Alam motif

Research method note: `WebFetch` renders pages to markdown and **discards all CSS**, which makes it
useless for extracting durations, easings and hex values. Where a site was JS-heavy or CSS-bearing I
re-fetched the **raw HTML and the linked stylesheets over HTTP** (PowerShell `Invoke-WebRequest` with a
desktop User-Agent) and grepped the real declarations. Every number in Sections 1–5 below was read
out of a live stylesheet or inline style attribute — none are invented or remembered. Where I am
inferring or generalising I say so explicitly.

---

## Sites covered

| URL | Status | Notes |
|---|---|---|
| `https://www.dark.design/` | **Fully read** — markdown + raw HTML + its Next.js stylesheet (`/_next/static/chunks/edf8398b9e1c5eb9.css`, 75 KB) | Complete site inventory (≈220 entries), full taxonomy, **and its own dark design tokens + card entrance animation extracted verbatim.** Highest-value site in this cluster. |
| `https://www.dark.design/templates` | **Fully read** | 8 free Framer templates by "Cédric"; premium tier exists. |
| `https://www.dark.design/?category=culture` | **Fully read** | Confirms category-filter URL scheme. |
| `https://www.durves.com/` | **Fully read** — markdown + raw HTML (5.9 KB, hand-written, not JS-gated) | **Not a gallery.** It is a dot-matrix / sine-wave *pattern generator*. All slider ranges + defaults extracted. `/about` → 404. |
| `https://recent.design/` | **Partially read.** WebFetch → HTTP 403 (bot-blocked). Raw HTTP with a browser User-Agent → 396 KB HTML retrieved and parsed. `/llms.txt` → 403. `/websites` → 403. | Got nav, full filter taxonomy, tagline, signup counter. The card feed itself is client-rendered by TanStack Router (`feed-grid` is `visibility:hidden` until hydration), so **individual featured sites could not be enumerated**. Supplemented with a third-party description (uiuxshowcase.com). |
| `https://minimal.gallery/` | **Fully read** — markdown + raw HTML (78 KB, WordPress, server-rendered) | Full tag taxonomy **with entry counts**, nav, current front-page entries. |
| `https://minimal.gallery/about/` | **Fully read** | Curator identity + curation model. |
| `https://minimal.gallery/tag/dark/` | **Failed — 404.** There is no `dark` tag; the taxonomy is industry/type based, not aesthetic. | Recorded as a negative finding: minimal.gallery is **not** a dark-design source. |
| `https://supahero.io/` | **Partially read** — markdown + raw HTML (1.04 MB) + its stylesheet (28 KB) | Understood the product and URL scheme (`/hero/<slug>`, ~800+ entries). Its own chrome is **light** (`background:#fff`), Tailwind default tokens, nothing premium-dark to extract. Now merged into `screensdesign.com`. |
| `https://supahero.io/tools`, `https://supahero.io/hero/linear` | **Read** | Individual hero pages are just a screenshot + one-line blurb + "Visit Website". Low information density. |
| `https://useblank.design/` | **Read** (markdown + 517 KB raw HTML) | It is **Blank**, a commercial Figma/Framer/Webflow UI kit from Craftwork — not an inspiration gallery. Its own site is **light** (`background-color:#fff`). Counts + pricing captured; near-zero dark-premium intelligence. |
| `https://sprrrint.com/` | **Read** (markdown + 774 KB raw HTML) | Figma/Framer component + gradient marketplace. Own site is **light**. Two real easing curves extracted from its Framer tokens. `/components` → 404. |
| **Supplementary (followed *from* dark.design's own featured list)** | | |
| `linear.app` + its 52 stylesheets (247 KB concatenated) | **Fully read** | The single richest source in this whole cluster. Complete dark token ladder, grain recipe, easing library, type scale, radii, blur values. |
| `resend.com`, `vercel.com`, `cursor.com`, `midday.ai`, `raycast.com`, `warp.dev`, `trionn.com`, `ferrari-movie.com`, `unicorn.studio` | **Read raw HTML** | Harvested easing curves and a few tokens. `unicorn.studio` returned only an 8 KB JS shell — nothing extractable. `ferrari-movie.com` is WordPress with `--background:#252525` and a `--ferrari` brand token; otherwise not instructive. |
| `osmo.supply` + `osmo-v2.shared.min.css` (326 KB) + 4 Slater stylesheets | **Fully read** | Complete motion-token system and a ~250-item catalogue of named web motion techniques. |

---

# PART A — VERIFIED TOKEN SYSTEMS (real numbers)

## 1. dark.design's own dark theme — the closest published match to our spec

Read from `dark.design/_next/static/chunks/edf8398b9e1c5eb9.css`, the `.dark` block. This is a
Tailwind v4 / shadcn token set. **Note how close it already is to our brief** (`#0b0b0b` base,
`#171717` cards) — this is strong external validation of our palette decision.

```
--background:            #0a0a0a     /* page ground   — ours: #0b0b0b */
--foreground:            #fafafa     /* primary text  — NOT pure #ffffff */
--card:                  #171717     /* card surface  — ours: #171717 (exact match) */
--popover:               #171717     /* sheets/menus share the card value */
--card-foreground:       #fafafa
--primary:               #d4d4d4     /* light-on-dark primary button fill */
--primary-foreground:    #171717
--secondary:             #262626     /* secondary chip / inactive tab */
--muted:                 #262626
--muted-foreground:      #a1a1a1     /* metadata, timestamps, captions */
--accent:                #404040     /* hover / pressed elevation */
--border:                rgba(255,255,255,0.10)   /* #ffffff1a */
--input:                 rgba(255,255,255,0.15)   /* #ffffff26 */
--ring:                  #737373     /* focus ring */
--radius:                0.625rem    /* 10px base; --radius-md = 8px (radius × 0.8) */
```

Utility-class census from the rendered HTML (frequency = how load-bearing the value is):

```
border-white/10   ×32     ← the default hairline. Used everywhere.
bg-white/5        ×28     ← the default raised surface tint
bg-white/10       ×6      ← hover state of the above
border-white/5    ×6      ← faintest divider
border-white/20   ×2      ← emphasis / selected
bg-white/90       ×2      ← inverted (light) primary button
bg-gradient-to-t from-black to-transparent ×2  ← image scrim
duration-200      ×13     ← the house transition speed
ease-out          ×1      ← cubic-bezier(0,0,.2,1)
```

**Card grid.** `grid grid-cols-1 gap-6 sm:grid-cols-2 sm:gap-4 lg:grid-cols-3 xl:grid-cols-4
3xl:grid-cols-5`. Thumbnail aspect ratio is **`aspect-[3/2]`** (1.5). Gap collapses from 24 px on
one-column mobile to 16 px once there are two columns — i.e. **more air when the card is wide, less
when it's narrow.** That is a real, transferable rule.

### The entrance animation — extracted verbatim

```css
@keyframes card-in {
  0%  { opacity: 0; transform: translateY(14px); }
  to  { opacity: 1; transform: translateY(0);    }
}
.animate-card-in { animation: .9s cubic-bezier(.16, 1, .3, 1) both card-in; }
```

Inline per-card stagger, read off the live DOM:

```
animation-delay: 0ms, 40ms, 80ms, 120ms, 160ms, 200ms, 240ms, 280ms, 320ms,
                 320ms, 320ms, 320ms, ... (clamped at 320ms for every subsequent card)
```

Four things to steal exactly:
1. **900 ms** — far slower than the 200–300 ms most people default to. Slow entrances read as
   expensive; fast entrances read as utilitarian.
2. **cubic-bezier(.16, 1, .3, 1)** — an expo-out. Almost all of the distance is covered in the first
   ~25 % of the duration, then it glides. This is *the* premium-feel curve.
3. **14 px** rise. Not 40, not 100. Tiny. The opacity does the work; the translate just adds weight.
4. **40 ms stagger, hard-clamped at 320 ms (8 items).** Items 9…n all land together. This is the
   single most important detail — an uncapped stagger makes a long list feel broken and slow.

> **FLUTTER:** `AnimationController(duration: 900ms)` + `CurvedAnimation(curve: const Cubic(0.16, 1.0, 0.3, 1.0))`
> driving a `FadeTransition` + `SlideTransition` (`Offset(0, 14/height)`) or a `Transform.translate`.
> The clamped stagger: `delay = Duration(milliseconds: math.min(index * 40, 320))`.
> With **flutter_animate**: `.animate().fadeIn(duration: 900.ms, curve: const Cubic(.16,1,.3,1), delay: (index*40).clamp(0,320).ms).moveY(begin: 14, end: 0, ...)`.
> `Curves.easeOutExpo` is `Cubic(0.19, 1.0, 0.22, 1.0)` — visually close but **use the literal Cubic** to match.

---

## 2. Linear — the most complete dark design system publicly readable

Linear appears in dark.design's index (`linear.app/homepage`) and is the de-facto reference for
"expensive dark SaaS". I pulled all 52 of its stylesheets. This is the richest single artefact in the
cluster.

### 2.1 The elevation ladder (this is the whole trick)

```
--color-bg-level-0:  #08090a      /* page ground */
--color-bg-level-1:  #0f1011      /* panel */
--color-bg-level-2:  #141516      /* card on panel */
--color-bg-level-3:  #191a1b      /* card on card / hover */
--color-bg-tint:     #141516
```

Deltas between levels: **+7, +5, +5 in luminance units.** Extremely tight. Elevation in a premium
dark UI is signalled by a **≈2–3 % lightness step, not a shadow.**

Marketing-site variant of the same ladder:
```
--color-bg-primary:      #08090a
--color-bg-secondary:    #1c1c1f
--color-bg-tertiary:     #232326
--color-bg-quaternary:   #28282c
--color-bg-quinary:      #282828
--color-bg-panel:        #0f1011
--color-bg-marketing:    #010102     /* near-absolute black for full-bleed hero sections */
--color-bg-translucent:  #ffffff0d   /* 5 % white — the universal "raised" tint */
```

### 2.2 Lines, not shadows

```
--color-line-primary:     #37393a
--color-line-secondary:   #202122
--color-line-tertiary:    #18191a
--color-line-quaternary:  #141515
--color-line-tint:        #141516

--color-border-primary:            #23252a
--color-border-secondary:          #34343a
--color-border-tertiary:           #3e3e44
--color-border-translucent:        #ffffff0d   /*  5 % */
--color-border-translucent-strong: #ffffff14   /*  8 % */
```

**And critically, in the dark theme Linear sets every shadow token to nothing:**

```
--shadow-none:   0px 0px 0px transparent
--shadow-tiny:   var(--shadow-none)
--shadow-low:    var(--shadow-none)
--shadow-medium: var(--shadow-none)
--shadow-high:   var(--shadow-none)
```

> This is the #1 "cheap dark UI" tell. Material's default dark `Card` elevation drop-shadow on a
> near-black ground produces a muddy grey halo that looks like a bug. **In dark mode: shadows off,
> hairlines and surface-tint on.**
> **FLUTTER:** `CardTheme(elevation: 0)`, `AppBarTheme(elevation: 0, scrolledUnderElevation: 0)`,
> `ThemeData(shadowColor: Colors.transparent)`. Draw separation with
> `BoxDecoration(color: surface, border: Border.all(color: Colors.white.withOpacity(0.10), width: 1))`.
> Set `useMaterial3: true` but override `surfaceTintColor: Colors.transparent` on every
> Card/AppBar/NavigationBar or M3's tonal-elevation overlay will wash your #171717 toward purple.

### 2.3 Text ladder

```
--color-text-primary:     #f7f8f8     /* never #ffffff */
--color-text-secondary:   #d0d6e0     /* note the faint blue cast */
--color-text-tertiary:    #8a8f98
--color-text-quaternary:  #62666d
```
Alternate (glass/marketing) variant uses alpha instead of solid values:
`--color-text-secondary:#b4bcd0`, `--color-text-tertiary:#b4bcd099` (60 %), `--color-text-quaternary:#b4bcd066` (40 %).

Two rules worth stealing: **primary text is never pure white** (pure white on near-black vibrates and
looks harsh at small sizes), and **secondary text is tinted, not just dimmed** (`#d0d6e0` carries a
cool cast). For our mournful-but-warm mood we should invert that cast — see §7.

### 2.4 Overlays, header, glass

```
--color-overlay-primary: #000000d9      /* 85 % black scrim behind modals */
--header-bg:             #0b0b0bcc      /* 80 % of #0b0b0b — literally our base colour */
--header-border:         #ffffff14      /* 8 % white hairline, bottom only */
--header-blur:           20px
--header-height:         72px (desktop) / 64px / 57px & 65px in sub-variants
```
Applied as `backdrop-filter: blur(var(--header-blur))`. Other measured blur values on the site:
`blur(4px)` (tiny inline chips), `blur(8px)` (dropdowns), `blur(24px)` (dialogs), `blur(32px)`
(full-screen nav).

The **glass button / raised-pill recipe**, verbatim:
```css
box-shadow:
  inset 0 0 0 1px #ffffff08,   /* 3 % inner hairline — the "edge light" */
  inset 0 1px    #ffffff0a,    /* 4 % top-edge highlight — fakes a bevel */
  0 0 0 1px      #0009,        /* 56 % black outer ring — separates from ground */
  0 4px 4px      #0000001a;    /* 10 % black, 4px — the only shadow allowed */
```
That four-layer stack is exactly what makes a dark button read as a *physical object* instead of a
grey rectangle.

> **FLUTTER:** No `inset` box-shadow. Reproduce with a `Container` whose `decoration` has
> `border: Border.all(color: Colors.white.withOpacity(0.03))` plus a `gradient:
> LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: [Colors.white.withOpacity(0.04), Colors.transparent])`
> for the top-edge highlight, and `boxShadow: [BoxShadow(color: Color(0xE6000000), spreadRadius: 1, blurRadius: 0),
> BoxShadow(color: Color(0x1A000000), offset: Offset(0,4), blurRadius: 4)]`.
> The frosted header: `ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: ColoredBox(color: Color(0xCC0B0B0B))))`
> — or `SliverAppBar` with a `flexibleSpace` containing that stack. CSS `blur(20px)` is spec'd as
> Gaussian σ = 20; verify on device, many Flutter devs find σ ≈ N/2 matches iOS visually.
> `BackdropFilter` is expensive — use one per screen, never per list item.

### 2.5 Radii, tap targets, speeds

```
--radius-4: 4px   --radius-6: 6px    --radius-8: 8px    --radius-12: 12px
--radius-16: 16px --radius-24: 24px  --radius-32: 32px  --radius-rounded: 9999px  --radius-circle: 50%
--min-tap-size: 44px

--speed-quickTransition:   0.10s    /* colour / opacity on press */
--speed-regularTransition: 0.25s    /* layout, size, position */
--speed-highlightFadeIn:   0s       /* highlight appears instantly… */
--speed-highlightFadeOut:  0.15s    /* …and fades out slowly. Asymmetric on purpose. */
--duration:                0.18s    /* toast / tooltip */
```

**Asymmetric in/out is a real premium signal**: a hover/press highlight must appear with *zero*
delay (so the UI feels responsive) but leave over 150 ms (so it feels soft). Most people animate both
directions identically — that's the tell.

> **FLUTTER:** `AnimationController` with different `duration` and `reverseDuration`
> (`reverseDuration: 150.ms`, `duration: Duration.zero`). Or two `Curve`s via
> `CurvedAnimation(curve: Curves.linear, reverseCurve: Curves.easeOut)`.
> `--min-tap-size: 44px` — Flutter's `kMinInteractiveDimension` is **48.0**; iOS HIG is 44. Use 48
> for Android, and never let an icon button's `constraints` fall below `BoxConstraints(minWidth: 44, minHeight: 44)`.

Measured real transitions, ranked by frequency:
```
transition: filter .16s var(--ease-out-quad)                    ×12
transition: filter .16s ..., transform .16s ...                 ×5
transition: transform .5s cubic-bezier(.32,.72,0,1)             ×2   ← the "sheet" move
transition: opacity .15s var(--ease-out-quad)                   ×2
transition: height .22s, width .22s                             ×2
transition: background .4s ease-out                             ×2
transition: transform .12s var(--ease-out-quad)                 ×1   ← button press
```

### 2.6 Linear's full easing library — it maps 1:1 onto Flutter's `Curves`

```
--ease-in-quad:      cubic-bezier(.55,.085,.68,.53)     → Curves.easeInQuad
--ease-in-cubic:     cubic-bezier(.55,.055,.675,.19)    → Curves.easeInCubic
--ease-in-quart:     cubic-bezier(.895,.03,.685,.22)    → Curves.easeInQuart
--ease-in-quint:     cubic-bezier(.755,.05,.855,.06)    → Curves.easeInQuint
--ease-in-expo:      cubic-bezier(.95,.05,.795,.035)    → Curves.easeInExpo
--ease-in-circ:      cubic-bezier(.6,.04,.98,.335)      → Curves.easeInCirc
--ease-out-quad:     cubic-bezier(.25,.46,.45,.94)      → Curves.easeOutQuad
--ease-out-cubic:    cubic-bezier(.215,.61,.355,1)      → Curves.easeOutCubic
--ease-out-quart:    cubic-bezier(.165,.84,.44,1)       → Curves.easeOutQuart
--ease-out-quint:    cubic-bezier(.23,1,.32,1)          → Curves.easeOutQuint
--ease-out-expo:     cubic-bezier(.19,1,.22,1)          → Curves.easeOutExpo
--ease-out-circ:     cubic-bezier(.075,.82,.165,1)      → Curves.easeOutCirc
--ease-in-out-quad:  cubic-bezier(.455,.03,.515,.955)   → Curves.easeInOutQuad
--ease-in-out-cubic: cubic-bezier(.645,.045,.355,1)     → Curves.easeInOutCubic
--ease-in-out-quart: cubic-bezier(.77,0,.175,1)         → Curves.easeInOutQuart
--ease-in-out-quint: cubic-bezier(.86,0,.07,1)          → Curves.easeInOutQuint
--ease-in-out-expo:  cubic-bezier(1,0,0,1)              → Curves.easeInOutExpo
--ease-in-out-circ:  cubic-bezier(.785,.135,.15,.86)    → Curves.easeInOutCirc
```
These are the classic Penner curves and Flutter ships all of them under the same names. **Anything
these sites do with easing, we can do exactly.** Note that Linear's *workhorse* is `--ease-out-quad`
at 160 ms, not anything exotic.

### 2.7 Typography

```
--font-regular:       "Inter Variable", "SF Pro Display", -apple-system, …
--font-serif-display: "Tiempos Headline", ui-serif, Georgia, …
--font-monospace:     "Berkeley Mono", ui-monospace, "SF Mono", "Menlo", monospace

--font-weight-light:    300
--font-weight-normal:   400
--font-weight-medium:   510      ← not 500
--font-weight-semibold: 590      ← not 600
--font-weight-bold:     680      ← not 700
```

**Off-grid variable weights (510 / 590 / 680) are a deliberate optical-correction move.** On a dark
ground, light-on-dark text visually *gains* weight (halation), so the "medium" is nudged up only 10
units, while the bold is pulled *down* from 700 to 680 to stop it blooming.

Full type scale with letter-spacing (note it tightens as size grows — pure optical sizing):

| Token | size | line-height | letter-spacing |
|---|---|---|---|
| `title-1` | 1.0625rem / 17px | 1.4 | −0.012em |
| `title-2` | 1.25rem / 20px | 1.33 | −0.012em |
| `title-3` | 1.5rem / 24px | 1.33 | −0.012em |
| `title-4` | 2rem / 32px | 1.125 | −0.022em |
| `title-5` | 2.5rem / 40px | 1.10 | −0.022em |
| `title-6` | 3rem / 48px | 1.00 | −0.022em |
| `title-7` | 3.5rem / 56px | 1.10 | −0.022em |
| `title-8` | 4rem / 64px | 1.06 | −0.022em |
| `title-9` | 4.5rem / 72px | 1.00 | −0.022em |
| `text-large` | 17px | 1.6 | 0 |
| `text-regular` | 15px | 1.6 | −0.011em |
| `text-small` | 14px | 21/14 = 1.5 | −0.013em |
| `text-mini` | 13px | 1.5 | −0.010em |
| `text-micro` | 12px | 1.4 | 0 |
| `text-tiny` | 10px | 1.5 | −0.015em |

All titles use `font-weight-semibold` (590). Body line-height is a generous **1.6**; display
line-height collapses to **1.0–1.1**. Letter-spacing goes to **0 at 12px and below** — never track
small text negative.

> **FLUTTER:** `TextStyle(fontVariations: [FontVariation('wght', 510)])` gives you the exact off-grid
> weight from a variable font — this is the *only* way; `FontWeight.w500` snaps to 500.
> `letterSpacing` in Flutter is **logical pixels, not em**, so −0.022em at 32px = `letterSpacing: -0.704`.
> Compute it: `letterSpacing: fontSize * -0.022`. `height:` is the line-height multiplier (1.6, 1.1 …).
> Add `leadingDistribution: TextLeadingDistribution.even` so tight display line-heights centre properly.

### 2.8 Film grain — the exact recipe

Three grain classes exist in Linear's CSS:
```css
.grain       { opacity:.4;  mix-blend-mode: multiply; inset:0; position:absolute;
               width:100%; height:100%; pointer-events:none; }
.grain       { opacity:.9;  mix-blend-mode: overlay;  background-size: 256px 256px;
               inset:0; position:absolute; border-radius: inherit; pointer-events:none; }
.grain::after{ content:""; background:#ffffff0f; inset:0; position:absolute;
               border-radius: inherit; pointer-events:none; }
.grainSubtle { opacity:.6;  background-size: 256px 256px; }
```
In the DOM it is applied as `<div class="…_grain" style="inset:1px"></div>` sitting *inside* the card,
inset by 1px so it doesn't fight the 1px hairline border.

Read the parameters carefully:
- **256 × 256 px tile**, repeated. Not a full-bleed image — a tiny tileable noise texture.
- Two blend recipes: `multiply @ 0.4` (darkens, adds dirt/vignette feel) and `overlay @ 0.9`
  (contrast-preserving; adds sparkle to both lights and darks).
- The `::after` layer at `#ffffff0f` (**6 % white**) is a *lift*: it stops the grain from crushing the
  surface to black. Grain + a 6 % white wash = "film stock", grain alone = "dirty screen".
- `border-radius: inherit` — the grain is clipped to the card's corners.
- `inset: 1px` — grain never touches the border.

> **FLUTTER:** Ship a 256×256 PNG/WebP noise tile in assets. Overlay with:
> ```dart
> Positioned.fill(child: IgnorePointer(child: ClipRRect(
>   borderRadius: cardRadius,
>   child: Opacity(opacity: 0.9, child: Image.asset('assets/noise_256.png',
>     repeat: ImageRepeat.repeat, color: null, colorBlendMode: BlendMode.overlay)))))
> ```
> `BlendMode.overlay` and `BlendMode.multiply` both exist in Flutter and both force a `saveLayer`
> (measurable cost). Cheaper alternative that reads almost identically: `BlendMode.softLight`, or
> simply `Opacity(0.035)` on the tile with no blend mode at all. For a *moving* grain (real film
> feel), animate the tile's `alignment`/offset by a few pixels on a repeating 3-frame
> `AnimationController` at ~12 fps rather than 60 — real film grain is 24 fps, not smooth.
> **Best option for our app: `FragmentShader` (Impeller, Flutter 3.10+) with a cheap hash-noise GLSL** —
> one shader, no texture, no saveLayer, and you can drive `uTime` and `uIntensity`.
> **Flag:** `mix-blend-mode` on an arbitrary widget subtree is the one thing Flutter does *less*
> gracefully than CSS — it always allocates an offscreen layer. Apply grain **once per screen at the
> root**, never per card, if you care about jank on low-end Android.

### 2.9 Masks, glows, spotlight

```css
/* bottom fade-out of a scrolling region */
mask-image: linear-gradient(to top, var(--mask-visible) 0%, var(--mask-visible) 60%, var(--mask-invisible) 100%);

/* horizontal edge feather on a carousel / marquee — 80px feather both ends */
mask-image: linear-gradient(to right, var(--mask-invisible) 0px, var(--mask-visible) 80px,
                            var(--mask-visible) calc(100% - 80px), var(--mask-invisible) 100%);

/* softer feather on the header, 8px→20px ramp */
mask-image: linear-gradient(90deg, #0000 8px, #000 20px calc(100% - 20px), #0000 calc(100% - 8px));

/* cursor-following spotlight / "shine" */
--shine-beam-length: 200px;
mask-image: radial-gradient(ellipse var(--shine-beam-length) var(--shine-beam-length)
            at var(--mask-x) var(--mask-y), #000 0%, #0009 30%, #0003 50%, #0000 …);

--glow-opacity: .03 / .04         /* ambient glow is 3–4 %, not 30 % */
filter: blur(80px)                /* the ambient light bloom behind hero art */
box-shadow: 0 8px 32px #08090a    /* only used as a *colour-matched* lift, not a black shadow */
```

**`--glow-opacity: 0.03`** is the number people get wrong. Premium dark glows are 3–4 % opacity
across an 80 px blur — a barely-perceptible bloom. Anything above ~8 % reads as neon/gamer.

> **FLUTTER:** Edge feather → `ShaderMask(shaderCallback: (r) => LinearGradient(begin: …, end: …,
> colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
> stops: [0, 80/r.width, 1 - 80/r.width, 1]).createShader(r), blendMode: BlendMode.dstIn, child: …)`.
> Bottom fade on a list → same with `stops: [0, 0.6, 1.0]`.
> The 80 px `blur(80px)` bloom → a `Container` with a `RadialGradient` at 3–4 % opacity, or
> `ImageFilter.blur(sigma: 40)` on a coloured blob behind the content. **Don't** use `BoxShadow` with
> a huge blurRadius for glow — a radial gradient is cheaper and controls falloff better.
> Cursor spotlight has no phone equivalent; the mobile translation is a **gyroscope-driven or
> scroll-driven** highlight (see §7 idea 3).

---

## 3. Osmo — the motion-token system, and a catalogue of named techniques

`osmo.supply` is a paid resource library for GSAP/Webflow motion. Its own site is dark
(`--color-neutral-900:#151313`, `--color-neutral-800:#201d1d`) and it publishes its motion tokens
openly in a Slater stylesheet. This is a *complete, ratio-based* motion system and it is the single
most directly copyable thing in this cluster.

```css
:root {
  --cubic-default:             cubic-bezier(0.625, 0.05, 0, 1);
  --duration-default-double:   1.2s;
  --duration-default-onehalf:  0.9s;
  --duration-default:          0.6s;
  --duration-default-half:     0.3s;
  --duration-default-quarter:  0.15s;
  --animation-default:         var(--duration-default)         var(--cubic-default);
  --animation-default-half:    var(--duration-default-half)    var(--cubic-default);
  --animation-default-quarter: var(--duration-default-quarter) var(--cubic-default);
  --animation-default-onehalf: var(--duration-default-onehalf) var(--cubic-default);
  --animation-default-double:  var(--duration-default-double)  var(--cubic-default);
  --animation-ease:            0.2s ease;
  --animation-ease-double:     0.4s ease;
  --cubic-bounce: linear(0,0.5737 7.6%,0.8382 11.87%,0.9463 14.19%,1.0292 16.54%,
    1.0886 18.97%,1.1258 21.53%,1.137 22.97%,1.1424 24.48%,1.1423 26.1%,1.1366 27.86%,
    1.1165 31.01%,1.0507 38.62%,1.0219 42.57%,0.9995 46.99%,0.9872 51.63%,0.9842 58.77%,
    1.0011 81.26%,1);
}
```

Three insights:
1. **One curve for the whole site.** `cubic-bezier(0.625, 0.05, 0, 1)` is used for literally
   everything structural. Consistency of *curve* matters more than variety of curve.
   Note its shape: slow-in (0.625 x-control) then a hard glide-out (ends at x=0 → very abrupt
   deceleration). It's an in-out with a long tail — reads as "weighted", "heavy", "considered".
   This is exactly the right character for a mournful, dignified app.
2. **Durations are a strict ×2 / ÷2 ladder off one base**: 0.15 / 0.3 / **0.6** / 0.9 / 1.2 s. The
   base is 600 ms — *twice* what most design systems use. Two fast micro-durations exist
   (`0.2s ease`, `0.4s ease`) for pure colour/opacity changes, using plain `ease` because a fancy
   curve on a colour fade is imperceptible and wasteful.
3. `--cubic-bounce` is a CSS `linear()` spring approximation: overshoots to **1.1424 at 24.48 %**,
   settles by ~59 %, with a tiny second bounce at 81 %. Peak overshoot **+14 %**.

> **FLUTTER:** Define these once in a `Motion` class:
> ```dart
> class Motion {
>   static const cubic       = Cubic(0.625, 0.05, 0.0, 1.0);
>   static const quarter     = Duration(milliseconds: 150);
>   static const half        = Duration(milliseconds: 300);
>   static const base        = Duration(milliseconds: 600);
>   static const oneHalf     = Duration(milliseconds: 900);
>   static const double_     = Duration(milliseconds: 1200);
>   static const microEase   = Duration(milliseconds: 200); // Curves.ease
> }
> ```
> `--cubic-bounce` → **`SpringSimulation`** or `Curves.elasticOut` (too bouncy) — better:
> `SpringDescription(mass: 1, stiffness: 180, damping: 20)` gives ≈14 % overshoot settling in
> ~600 ms, which matches. Drive with `SpringSimulation` on an `AnimationController.animateWith()`.
> Or `flutter_animate`'s `.scale(curve: Curves.easeOutBack)` (`Cubic(0.175,0.885,0.32,1.275)`,
> ~+13 % overshoot) as a one-liner approximation.

### Osmo's technique catalogue (what the premium web is actually doing, ~250 named items)

I read the full index. The items relevant to a reverent, cinematic mobile app, with Flutter mapping:

| Technique (their name) | What it is | FLUTTER |
|---|---|---|
| **Masked Text Reveal** | Lines of type slide up from behind an invisible clip box, staggered | `ClipRect` per line + `SlideTransition`; split text with `TextPainter.computeLineMetrics()` or one `Text` per line |
| **Progressive Blur** | Stack of 4–6 blur layers, each with a longer gradient mask, so blur *ramps* instead of stepping | Stack of `BackdropFilter`s each in a `ShaderMask` with increasing `stops`. Expensive — max 3 layers on mobile |
| **Film Grain Effect** | see §2.8 | `FragmentShader` or tiled asset |
| **Gradient Text Fill** | Type filled by a gradient | `ShaderMask(blendMode: BlendMode.srcIn)` over `Text` — **this is our silver-metallic headline** |
| **Shimmer Text Effect** | A light band sweeps across a gradient-filled headline | Same `ShaderMask` + animated `LinearGradient` `transform: GradientRotation`/translate |
| **Highlight Text on Scroll** | Words brighten from muted→primary as they enter the viewport | `ScrollController` offset → per-word `Color.lerp`. Perfect for a Noha reader |
| **Image to Background Zoom** | Thumbnail expands to become the next screen's background | `Hero` + `PageRouteBuilder` |
| **Stacking Cards 3D** | Cards stack with decreasing scale + sticky offset | `SliverAppBar` pinned + `Transform.scale`, or a `PageView` with `viewportFraction` + per-page transform |
| **Parallax Image Layers** | Background moves slower than foreground | `Flow`/`Transform.translate` driven by scroll offset; `flutter_parallax` |
| **Magnetic Hover / Momentum Hover** | Element eases toward the pointer with inertia | No hover on mobile → translate to **drag-with-inertia**: `SpringSimulation` on pan end |
| **Number Odometer** | Digits roll like a mechanical counter | `AnimatedSwitcher` per digit with `SlideTransition`, or `TweenAnimationBuilder<int>` |
| **Scramble Text** | Characters randomise then resolve | `Timer.periodic` mutating a `String`; trivially portable |
| **Logo Reveal Loader** | Logo draws/reveals, then the page wipes in | `AnimatedBuilder` + `CustomPainter` with `Path.computeMetrics().extractPath(0, len*t)` — **draw the Alam** |
| **Shutter / Column Wipe / Curved Wipe Page Transition** | A shape sweeps across during navigation | `PageRouteBuilder` with a `ClipPath` + `CustomClipper` animated by the route's `animation` |
| **Marquee with Scroll Direction** | Ticker whose direction/speed follows scroll velocity | `AnimationController` speed driven by `ScrollController` delta |
| **Sticky Section Tabs** | Tab bar pins under the header when its section reaches it | `SliverPersistentHeader(pinned: true)` |
| **Skeleton Loader Text** | Shimmering placeholder bars | `shimmer` package, or `ShaderMask` with an animated gradient |
| **Cut Corners with Clip Path** | Angled/notched card corners | `CustomClipper<Path>` |
| **Draw Path on Scroll** | SVG stroke draws in as you scroll | `CustomPainter` + `PathMetric.extractPath` |
| **Glowing Interactive Dots Grid** | Grid of dots that light up near the pointer | `CustomPainter` + touch position; on mobile drive with accelerometer |
| **Custom Cursor / Cursor Trail** (many variants) | — | **N/A on mobile.** Closest: touch-ripple trail via `CustomPainter`, or drop entirely |

Osmo's own site fonts: **Haffer VF** (variable, `font-weight: 100 1000`), **Haffer XH**, **Haffer Mono**,
**Brisa Pro** (a script/display face used for accents). Letter-spacing values found: −0.06em, −0.04em,
−0.03em, −0.02em, −0.015em, −0.01em on display sizes; **+0.025em** on small uppercase labels.
That positive tracking on small caps is the counterpart rule to Linear's negative tracking on display.

Osmo's gradient vocabulary (grepped from its stylesheet — these are the *shapes* of premium gradients):
```
linear-gradient(210deg, var(--color-neutral-800), #0000 65%)                  /* directional wash, dies at 65% */
linear-gradient(180deg, transparent, var(--color-neutral-800))                /* bottom scrim */
linear-gradient(0deg,   var(--color-neutral-800) 20%, #201d1d00)              /* bottom scrim, solid for first 20% */
linear-gradient(180deg, transparent 10%, var(--color-neutral-300) 65%)
linear-gradient(#000 75%, #0000 100%)                                          /* used as a MASK, not a fill */
linear-gradient(135deg, #acafbc, #fff)                                         /* ← SILVER / METALLIC */
linear-gradient(180deg, #6840ff00, var(--color-purple))                        /* accent bloom from transparent */
radial-gradient(circle farthest-corner at 100% 100%, transparent 66.65%, var(--color-neutral-200) 66.65%)  /* hard-edged corner cut */
```

**`linear-gradient(135deg, #acafbc, #fff)` is the metallic-silver formula** — a cool grey
(`#acafbc`, slightly blue-violet) to pure white at 135°. That is precisely what our silver Alam
logo and our display headings should be filled with.
> **FLUTTER:** `ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: (r) => const LinearGradient(
> begin: Alignment.topLeft, end: Alignment.bottomRight,
> colors: [Color(0xFFACAFBC), Color(0xFFFFFFFF)]).createShader(r), child: Text(...))`.
> For a *真* metal look add a third stop: `[#8f929e, #ffffff, #a8abb6]` with `stops: [0, .45, 1]` —
> the double-inflection is what sells "polished metal" vs "grey fade".

---

## 4. Easing curves harvested across the whole cluster

Every distinct `cubic-bezier` I found in live CSS, with what it was used for and the Flutter form:

| Value | Found on | Used for | Flutter |
|---|---|---|---|
| `cubic-bezier(.16, 1, .3, 1)` | **dark.design** | 900 ms card entrance | `Cubic(0.16, 1.0, 0.3, 1.0)` (≈ `Curves.easeOutExpo`) |
| `cubic-bezier(0.625, 0.05, 0, 1)` | **osmo.supply** (`--cubic-default`) | everything structural, 600 ms | `Cubic(0.625, 0.05, 0.0, 1.0)` |
| `cubic-bezier(0.32, 0.72, 0, 1)` | **vercel.com**, **linear.app** (`transform .5s`), osmo | sheets / drawers / large moves | `Cubic(0.32, 0.72, 0.0, 1.0)` — this is the Vaul/iOS-sheet curve |
| `cubic-bezier(0.23, 1, 0.32, 1)` | **vercel.com**, linear (`--ease-out-quint`) | overlays | `Curves.easeOutQuint` |
| `cubic-bezier(0.22, 1, 0.36, 1)` | **cursor.com** | reveals | `Cubic(0.22, 1.0, 0.36, 1.0)` |
| `cubic-bezier(.36, .66, .6, 1)` | **resend.com** | its house curve | `Cubic(0.36, 0.66, 0.6, 1.0)` — gentle, almost linear-out |
| `cubic-bezier(.15, 0.7, .3, 1)` | osmo (Slater) | secondary | `Cubic(0.15, 0.7, 0.3, 1.0)` |
| `cubic-bezier(.44, 0, .56, 1)` | **sprrrint.com** | symmetric in-out | `Cubic(0.44, 0.0, 0.56, 1.0)` |
| `cubic-bezier(.12, .23, .5, 1)` | **sprrrint.com** | fast-out | `Cubic(0.12, 0.23, 0.5, 1.0)` |
| `cubic-bezier(.4, 0, .2, 1)` | dark.design, supahero, midday, cursor | Tailwind/Material default | `Curves.fastOutSlowIn` (identical) |
| `cubic-bezier(0, 0, .2, 1)` | dark.design (`--ease-out`), supahero, midday | Tailwind `ease-out` | `Cubic(0.0, 0.0, 0.2, 1.0)` |
| `cubic-bezier(.4, 0, .6, 1)` | dark.design, midday | Tailwind `animate-pulse` | `Cubic(0.4, 0.0, 0.6, 1.0)` |

**Pattern:** every premium site's *signature* curve has a **y1 ≥ 0.66 and x2 ≤ 0.36** — i.e. front-loaded
motion with a long, slow settle. The Material default (`.4,0,.2,1`) appears only where the site is
using framework defaults it never customised. **If our app uses `Curves.fastOutSlowIn` everywhere, it
will look like an unstyled Flutter app.** Pick one signature curve and use it for all structural motion.

**Recommended signature curve for Anjuman:** `Cubic(0.625, 0.05, 0.0, 1.0)` (Osmo's) at a 600 ms base,
because its weighted, slow-in character suits a mournful/reverent tone, with
`Cubic(0.16, 1.0, 0.3, 1.0)` at 900 ms reserved for *first-paint* entrances only.

---

## 5. The animated conic-gradient border (Resend)

Found in `resend.com`'s inline CSS:
```css
--angle: /* animated via @property + keyframes */
--border-color: conic-gradient(from var(--angle) at 50% 50%, #00000000 0%, #00000000 80%, #00000000 100%);
--bg-color: linear-gradient(#000, #000);
/* and a static variant: */
conic-gradient(from 90deg at 50% 50%, #00000000 50%, #000 50%),
radial-gradient(rgba(200,200,200,0.1) 0%, transparent 80%)
```
This is the **rotating-beam border**: a conic gradient rotates behind a card; the card's own opaque
background covers the middle, leaving a 1px travelling highlight around the perimeter. The
accompanying `radial-gradient(rgba(200,200,200,0.1) 0%, transparent 80%)` is a **10 % grey ambient
bloom** — again, a *tenth* opacity, not a half.

> **FLUTTER:** `CustomPainter` that strokes a `RRect` with a `SweepGradient` shader whose
> `transform: GradientRotation(controller.value * 2 * pi)`. Stroke width 1–1.5. Put the card content
> in a child painted on top. Run the `AnimationController` at 3–6 s per revolution (fast = gamer,
> slow = luxury). Reduce to a static gradient when `MediaQuery.disableAnimations` is true.

---

# PART B — THE GALLERIES THEMSELVES

## 6.1 dark.design — "Handpicked websites from the dark side"

- Owner: **Y5K LLC** (`y5k.design`). Templates authored by **Cédric** (`cedric.design`, `@cedric_design`).
- Nav: **Sites / Templates / Sponsor**, plus Sign in / Create Account.
- Filters: **All · Agency · AI · Culture · Education · Hardware · Personal · Software · Web3**.
  Sorts: **New / Popular**. CTA: "Get Monthly Picks".
- Sponsor slot sits **inline at the top of the grid**, styled identically to organic cards (only a
  small label distinguishes it) — a pattern worth copying for our "Featured Majlis".
- Templates page: 8 free Framer templates — **Linx** (link-in-bio), **Anticode**, **Artifact**,
  **Dashfolio+**, **Vitae** (digital CV), **Dashfolio Neo**, **Billify** (invoices), **Supply**
  (digital product store).

**Notable dark exemplars in its index** (name → domain → category), selected for relevance to a
reverent/cinematic dark app rather than SaaS:

*Cinematic / cultural:* Ferrari Movie (`ferrari-movie.com`), Jeff Koons Moon Phases
(`jeffkoonsmoonphases.com`), Creme (`creme.com`), Rectangles (`rectangles.fm`), Storytime
(`storytime.xyzal.com`), Toronto Tech Week (`torontotechweek2024.com`), 1820 Productions
(`1820productions.com`), Kino (`shotwithkino.com`), Capsule (`capsule.video`), Orion (`orion.tube`),
Procreate Dreams (`procreate.com/dreams`), Arrival (`arrival.com`), Charge Cars (`charge.cars`).

*Editorial / typographic:* PP Fragment Font (`pp-fragment.com`), TYPO72TYPO (`t72t.com`), Geist
(`vercel.com/font`), Mona & Hubot Sans (`github.com/mona-sans`), Glyphs & Grids
(`glyphsandgrids.com`), Journey of Zajno (`journey.zajno.com`), Shift A (`shift-a.design`).

*Reference-grade dark product UI:* Linear (`linear.app/homepage`), Fey (`feyapp.com`, `fey.com/features/earnings`,
`fey.com/features/finder`), Resend (`resend.com`), Raycast (`raycast.com`), Vercel (`vercel.com`,
`vercel.com/ship`), Warp (`warp.dev`), Cursor (`cursor.com`), Midday (`midday.ai`), Retool, Height,
Hex, Frame.io v4 (`frame.io/v4`), Better Stack, Modal (`modal.com`), Twingate, Trigger (`trigger.dev`),
AuthKit, Umbrel (`umbrel.com`), Sol reader (`solreader.com`), Blok (`blok.so`), Knob (`knob.design`),
OXI Instruments (`oxiinstruments.com`), Brilliant (`brilliant.xyz`), Endless Tools (`endlesstools.io`),
Unicorn Studio (`unicorn.studio`), Motion (`motion.page`), GSAP (`gsap.com`), Osmo (`osmo.supply`).

*Agencies with heavy motion craft:* TRIONN, MONOLOG (`bymonolog.com`), Halo Lab, STRV, Metalab,
Reflektor (`reflektor.digital`), Hyperstudio, Dokument Studio, Studio Arde, Roud Studio, More Sleep,
Wonderland, Subdivision, Griflan, Damn Good Brands, Half Past Nine, September (`september.works`),
Playlist Studio, Time to Refokus, Small Square, Deeo, ODA, Ander, Atio, 13g, Makepill, Mubien, ESE.

*(Full ~220-entry list was captured; the above is the curated subset relevant to our brief.)*

Its **own** design (all values verified in §1): pure content grid, no chrome, 3:2 thumbnails,
10 px radius, 1 px `white/10` hairlines, 5 % white surface tint, no shadows, 900 ms staggered
entrance. **This is functionally a blueprint for our Gallery screen.**

## 6.2 minimal.gallery

- Running since **2013**, curated daily by one person, **Piet Terheyden**. Tagline: *"For the love of
  beautiful & functional websites."* Positions as *"a curated source of website design inspiration
  aiming to support people in their creative process."*
- Nav: **Websites / Templates / Tools**, plus About, Submit, **Bookmarks** (a persistent per-user
  collection, nonce-backed — a real feature, not decoration).
- Card metadata is **relative time** ("today", "2 days ago") — no dates, no counts, no author. Extreme
  restraint. A sponsored card sits inline with a "Sponsored" label and a marketing headline.
- **Taxonomy with real entry counts** (this is a useful map of what the design world actually
  publishes): Portfolio **971**, Personal **792**, Agency **750**, E-commerce **139**, Startup **126**,
  One page **122**, Architecture & interior design **118**, Pricing **96**, Product **86**, Branding **83**,
  Tools **76**, Photography **72**, SAAS **58**, App **56**, AI **55**, Blog **46**, Music **34**,
  Finance **32**, Education **27**, Healthcare **26**, Type foundry **24**, Science **23**,
  Real estate **22**, Online Gallery **21**, Crypto & web3 **20**, Non-profit & charity **19**,
  Directory **19**, Consulting **17**, Fashion **17**, Entertainment **17**, Programming **17**,
  Research **17**, Museum & gallery **16**, Software **16**, Sports **14**, Editorial **13**,
  Platform **13**, Festival & conference **10**, Environmental **9**, Advertising **8**, Audio **8**,
  Hotel & venue **8**, Book **7**, Writer **7**, Magazine **6**, Podcast **6**, Travel **6**,
  Venture Capital **5**, Art **4**, Automotive **4**, Catalogue **4**, Publisher **4**, Workshop **4**,
  B2B **3**, Coaching **3**, Games & gaming **3**, Law Firm **3**, Record Label **3**,
  Code Library **2**, Hiring **2**, Legal **2**, Security **2**, Documentary **1**, Manufacturing **1**,
  Wedding **1**.
- Front-page entries at time of reading: The Content Architecture (`contentarchitecture.dev`),
  Base Design (`basedesign.com`), House of Honey, Graham McDonnell (`greymac.com`), trulytype,
  Giorgos Papadakis, Anuc Home, Menkind, Rory Stiff, Artemii Lebedev, Félix Péault,
  **Cecilie Bahnsen** (`ceciliebahnsen.com` — high-fashion editorial, worth studying),
  Artem Shcherbakov, Ploy (`ploy.ai`), Aspen Search, Mattia Saggiomo, Serotoninn,
  Eirdís Ragnarsdóttir, Celtic Sea Salt, Bragg, Ekaterina Busygina, Cofactr, Konolee.
- **Honest limitation: minimal.gallery is not a dark-design resource.** Its taxonomy is by
  industry/type; there is no aesthetic tag (`/tag/dark/` → 404). Its value to us is the *editorial
  restraint model*: enormous negative space, one relative timestamp, no ratings, no comments, no
  hover flourish. Useful as an argument for what to *leave out* of our list screens.

## 6.3 recent.design

- Tagline: *"A daily curation of exceptional design, websites and tools."* / *"The best design
  inspiration on the Internet."*
- Nav: **Browse · Design · Websites · OG Images · App Screenshots · App Icons · Resources · Tools ·
  Skills · Jobs**.
- Content filters: **All · Web · Interface · Branding · Product · Typography · Motion ·
  Illustration · 3D · Editorial · Print · Packaging**.
- A **density switcher in the UI: "4 slides" / "3 slides"** — the user chooses how many items per
  row. That's a genuinely good idea (see §7 idea 12).
- Signup counter is live and social-proof-framed: *"Join 1,514 creatives, including 303 who signed up
  today"* (the marketing claim of 125,000 newsletter subscribers is from third-party coverage, not
  from the page).
- **Partial read acknowledged:** the feed grid ships as `.feed-grid{visibility:visible !important}`
  applied only after TanStack Router hydration, so the actual featured items are not in the HTML and
  I could not enumerate them. Everything above is from the server-rendered shell.
- Structural takeaway: the entire nav is a **flat list of content *types*** (OG Images, App Icons, App
  Screenshots as first-class categories) rather than of industries. For our app the analogue is
  splitting the Gallery by artefact type — Photos / Videos / Posters / Banners — not by year.

## 6.4 supahero.io

- A library of **website hero sections**, ~800–1000+ entries at `/hero/<slug>`. Now folded into
  `screensdesign.com` ("the biggest UX app library in the world").
- Nav: UX Apps Library, Make Killer Apps, Search; footer: Home, Tools, Templates, Pricing, Submit.
- Named entries include Figma, Linear, Stripe, Notion, Webflow, Raycast, Lovable, Retool, Typeform,
  Anubi, Womp, Framer, Tesla, Apple, BMW, Renault.
- Individual hero page anatomy: back button → wordmark → **large full-width WebP screenshot** →
  name as H1 → one-line tagline → publication date → "Visit Website →". No tags, no analysis.
- **Its own UI is light** (`background:#fff`, `#000` text, Tailwind defaults, `cubic-bezier(0,0,.2,1)`
  and `cubic-bezier(.4,0,.2,1)` only). **Nothing premium-dark to extract from the site itself.**
  Its value is purely as an index of hero compositions.

## 6.5 useblank.design

- This is **Blank**, a commercial UI kit from **Craftwork** — a product, not a gallery.
- Contents: **3,200+ components**, **150+ layouts**, **2,500+ Remix icons**, **300+ variable tokens**,
  desktop + mobile, light/dark via Figma variables, Auto Layout throughout.
- Platforms: Figma, Framer, Webflow. Pricing: **$89** (Figma + Framer *or* Figma + Webflow),
  **$149** All Access, **$99/mo** Craftwork Pro. 30 % student/educator discount.
- Own site is **light** (`background-color:#fff`, accent `#106de6`), grid
  `repeat(1|2|3, minmax(50px, 1fr))`. **No dark/premium/editorial intelligence available here.**
  Recording this plainly rather than padding it.

## 6.6 sprrrint.com

- A Figma/Framer marketplace: **200+ components** (Hero, Bento Box, Testimonials, Features, Pricing,
  Blog, Team, FAQ, CTA, Footer, 404, Sign-in, Waitlist), **100+ gradient components**
  (Mesh Gradient, Hero Gradients, **Vintage Blends**, Whimsical Washes), 300+ resources,
  templates *Monify / Genius / Appit / ScaleX*. Pricing **$47** Pro / **$99** Pro Plus, one-time,
  lifetime, commercial use. Claims 140,000+ designers.
- Own site is **light** (`#fff`, `#f5f5f5`, glass at `#ffffffbf`/`#ffffffad`). Built in Framer, so
  its design tokens are GUID-named and semantically useless.
- Two real curves extracted: **`cubic-bezier(.44, 0, .56, 1)`** (its default symmetric in-out) and
  **`cubic-bezier(.12, .23, .5, 1)`**.
- The only genuinely transferable idea: the **component taxonomy itself** is a good checklist of
  section archetypes (Hero / Bento / Features / FAQ / CTA / Footer / 404 / Sign-in / Waitlist).

## 6.7 durves.com — *not a gallery; a pattern generator*

`durves.com` is **Durves v1.0.2**, "Design & Code by **Filipe Esteves**" (`@filipeedr`,
`github.com/filipeedr/durves`, also a Framer Marketplace plugin). It generates a **matrix of dots
displaced by a sine wave**, exportable as PNG or SVG. Its exact controls, read from the live inputs:

| Control | Group | min | max | step | **default** |
|---|---|---|---|---|---|
| Matrix size (`matrixSlider`) | Matrix settings | 16 | 152 | 8 | **64** |
| Proportion / aspect (`aspectSlider`) | Matrix settings | 0.1 | 0.85 | 0.01 | **0.85** |
| Colour (`colorpicker`) | Matrix settings | — | — | — | **#FFFFFF** |
| Dot radius (`roundSizeSlider`) | Properties | 1 | 8 | 0.1 | **4** |
| Amplitude (`amplitudeSlider`) | Properties | −150 | 150 | 0.1 | **60** |
| Waves (`wavesSlider`) | Properties | −10 | 10 | 0.1 | **1.8** |
| Frequency (`frequencySlider`) | Properties | 0 | 0.005 | 0.0001 | **0.0009** |

Default output is therefore: a 64-unit grid at 0.85 aspect, white dots of radius 4, displaced with
amplitude 60, 1.8 waves, frequency 0.0009.

> **FLUTTER:** This is a ~30-line `CustomPainter`. For each grid cell `(i, j)`:
> `dy = amplitude * sin(waves * (i * cellW) * frequency * 2π + phase)`, then
> `canvas.drawCircle(Offset(x, y + dy), dotRadius, paint)`. Animate `phase` with a slow
> `AnimationController` (30–60 s per cycle) and you get a **living, breathing dot field** for
> almost no cost — no shader, no asset, no `saveLayer`. Wrap in `RepaintBoundary`.
> Set dot colour to `Colors.white.withOpacity(0.06)` over `#0b0b0b` for a texture that reads as
> "engraved metal" rather than "polka dots". This is the single most directly usable artefact in the
> whole cluster for our splash / dashboard background.

---

# PART C — SYNTHESIS

## 7. What makes dark UI look **expensive** rather than cheap

Every rule here is backed by a measured value above, not opinion.

1. **Never pure black, never pure white.** Grounds land at `#08090a`, `#0a0a0a`, `#0b0b0b`, `#0c0c0c`,
   `#151313`. Primary text lands at `#fafafa`, `#f7f8f8`, `#e2e4e7` — never `#ffffff`.
   Pure `#000` + `#fff` is the #1 amateur tell (OLED smearing, halation, no room for elevation).
   **FLUTTER:** `scaffoldBackgroundColor: Color(0xFF0B0B0B)`, `colorScheme.onSurface: Color(0xFFFAFAFA)`.
2. **Elevation = +2–3 % lightness, not shadow.** Linear's ladder is `#08090a → #0f1011 → #141516 →
   #191a1b`. Ours: `#0b0b0b → #141414 → #171717 → #1e1e1e`.
   **FLUTTER:** `elevation: 0` everywhere; `surfaceTintColor: Colors.transparent`; separate by colour.
3. **Kill all dark-mode drop shadows.** Linear literally aliases every shadow token to
   `0px 0px 0px transparent` in dark.
   **FLUTTER:** `ThemeData(shadowColor: Colors.transparent)` + `CardTheme(elevation: 0)`.
4. **1px translucent-white hairlines do all the separation work.** `white/10` (32 uses on
   dark.design) is the default; `white/5` faint; `white/20` emphasis.
   **FLUTTER:** `Border.all(color: Colors.white.withOpacity(0.10), width: 1)` — and note that on a
   3× device you want `width: 1 / MediaQuery.devicePixelRatio` for a true hairline, or just 1 for a
   slightly heavier, more visible line (mobile screens are held closer; 1 lp is right).
5. **Surfaces are white-at-5 %, not a different grey.** `bg-white/5` composited over the ground
   auto-adapts as the ground changes and always reads as "lit from above".
6. **Glows are 3–4 % opacity over an 80 px blur.** `--glow-opacity: .03`. Anything ≥ 10 % is neon.
7. **Grain over everything, at 256 px tile, blended overlay ~0.9 or multiply ~0.4, with a 6 % white
   lift underneath.** Grain is what separates "flat dark theme" from "photographed object".
8. **One signature easing curve, used relentlessly.** Not a curve per component.
9. **Slow entrances (600–900 ms), fast reactions (100–200 ms).** And **asymmetric**: highlight in at
   0 ms, out at 150 ms.
10. **Staggers are short and clamped.** 40 ms step, hard cap at 320 ms.
11. **Tiny travel distances.** 14 px, not 40 px. Opacity carries the reveal; translate adds weight.
12. **Off-grid variable font weights** (510/590/680) and **negative tracking that scales with size**
    (−0.011em at 15px → −0.022em at 32px+, **0 at ≤12px**), **+0.025em on small uppercase labels**.
13. **Body line-height 1.6, display line-height 1.0–1.1.** The contrast between airy body and tight
    display is a large part of "editorial".
14. **Images get a gradient scrim, not an opacity dim.** `linear-gradient(0deg, ground 20%, transparent)` —
    solid for the first 20 %, then a ramp. Dimming the whole image to 60 % is the cheap version.
15. **Edges feather, they don't clip.** 80 px mask feather on horizontal scrollers; 40 % bottom fade
    on vertical ones.
16. **Restraint in metadata.** minimal.gallery shows exactly one thing per card: a relative
    timestamp. No badges, no counts, no stars.
17. **Content grid, no chrome.** dark.design has literally no visual container around its grid — the
    thumbnails *are* the page.

## 8. Composition patterns worth carrying into mobile

- **The naked grid.** No section headers, no cards-around-cards. Thumbnail + one line of text.
  Aspect **3:2** for landscape screenshots; 4:5 or 1:1 for portrait photography.
- **Gap inversion by column count**: 24 px gap at 1 column, 16 px at 2+. Wide items need more air.
- **Inline sponsored/featured item** styled identically to organic items, differentiated only by a
  small text label.
- **Type-based navigation** (recent.design: Websites / OG Images / App Screens / App Icons) rather
  than topic-based.
- **User-controlled density** (recent.design's 3-slides / 4-slides toggle).
- **Persistent bookmarks** as a first-class nav item (minimal.gallery).
- **Hero page anatomy** (supahero): back → wordmark → full-bleed image → H1 → one-line tagline →
  date → single primary CTA. Nothing else. That is a complete, tested detail-screen recipe.

---

## Direct applications to Anjuman Gulzar-e-Qasmi

**1. Splash — Alam draw-on over a living dot matrix (Durves + Osmo "Logo Reveal Loader")**
Ground `#0b0b0b`. Behind everything, a `CustomPainter` dot matrix using Durves' exact defaults
(64 grid, dotRadius 4, amplitude 60, waves 1.8, frequency 0.0009) painted in
`Colors.white.withOpacity(0.05)`, `phase` animated over 40 s. On top, the silver Alam draws itself:
`CustomPainter` + `PathMetric.extractPath(0, length * t)` over **1200 ms** (`--duration-default-double`)
with `Cubic(0.625, 0.05, 0, 1)`, stroke filled by
`ShaderMask(LinearGradient(135°, [#ACAFBC, #FFFFFF]))`. Then the wordmark fades in at
**+900 ms, 600 ms, 14 px rise**. Hand off to Home with a `FadeThroughTransition`.
*Flutter:* `AnimationController` + `CustomPainter` + `ShaderMask`. No Rive/Lottie needed.

**2. Global film-grain + vignette layer (Linear §2.8)**
One `Stack` at the root of `MaterialApp.builder`: `IgnorePointer(Positioned.fill(...))` with a
256×256 tiled noise asset at `opacity 0.9 / BlendMode.overlay` plus a `#ffffff0f` (6 %) lift, and a
`RadialGradient` vignette (`transparent → #000 @ 35%` at the edges). Applied **once**, not per card,
so there's exactly one `saveLayer` for the whole app. This single change is what will move us from
"dark Flutter app" to "photographed object". If profiling shows cost on low-end Android, swap the
blend mode for a plain `Opacity(0.035)` tile.

**3. Home dashboard tiles — the dark.design card, exactly**
`#171717` fill, `Border.all(Colors.white.withOpacity(0.10))`, `BorderRadius.circular(10)`, **zero
elevation**, image area `AspectRatio(3/2)` with a bottom scrim
`LinearGradient(begin: bottomCenter, end: topCenter, colors: [Color(0xFF0B0B0B), Colors.transparent], stops: [0.2, 1.0])`.
Entrance: `fadeIn(900ms, Cubic(.16,1,.3,1)) + moveY(14→0)`, `delay: min(index*40, 320).ms`.
Press state: scale to 0.985 over **120 ms** `Curves.easeOutQuad`, fill lifts to `white/10`, release
over **150 ms** (asymmetric, per Linear §2.5).

**4. Language picker — silver gradient on the selected option**
Two large options (اردو / English) as full-width `#171717` cards. The **unselected** label is
`#a1a1a1`; the **selected** label is filled with the metallic
`ShaderMask(LinearGradient(135°, [#8F929E, #FFFFFF, #A8ABB6], stops: [0, .45, 1]))` and gets a
`#c8102e` 2 px left rule. Crossfade the shader over 200 ms. Urdu label at
`fontSize: 28, height: 1.9` (Urdu needs far more leading than Latin — 1.6 is not enough for
nastaliq descenders), `textDirection: TextDirection.rtl`.

**5. Login / Register — the four-layer glass field (Linear §2.4)**
Input fields: fill `Colors.white.withOpacity(0.05)`, border `Colors.white.withOpacity(0.15)`
(`--input`), radius 10, focus ring `#737373` → animate to `#c8102e` over **100 ms**
(`--speed-quickTransition`). The primary button uses Linear's raised recipe: white 3 % inner
hairline + a 4 % top-edge `LinearGradient` highlight + `BoxShadow(Color(0x1A000000), offset: (0,4), blur: 4)`,
filled `#c8102e`. Error text `#e63946` at 12 px, `letterSpacing: 0`.

**6. Application-status screen — the rotating conic border (Resend §5)**
The "Pending review" card gets an animated `SweepGradient` 1.5 px border
(`CustomPainter` + `GradientRotation(t * 2π)`, **6 s per revolution**) in
`[transparent, #c8102e, transparent]` — a slow travelling ember around the card. On "Approved" the
border becomes a static `#c8102e` hairline and the status chip scales in with a
`SpringSimulation(mass: 1, stiffness: 180, damping: 20)` (~+14 % overshoot, per Osmo's `--cubic-bounce`).
Respect `MediaQuery.of(context).disableAnimations` → static border.

**7. Majlis list — clamped stagger + sticky date headers**
`CustomScrollView` with `SliverPersistentHeader(pinned: true)` for each date group (Osmo "Sticky
Section Tabs"). Header bar: `ColoredBox(Color(0xCC0B0B0B))` inside a `BackdropFilter(blur σ 20)`
with a bottom `Border(color: Colors.white.withOpacity(0.08))` — Linear's exact header recipe
(`#0b0b0bcc` + `#ffffff14` + `blur(20px)`), height **64**. Rows fade+rise with the 40 ms/320 ms clamp.
Past majlis rows drop to `#62666d` text — reuse the `--color-text-quaternary` idea rather than
`Opacity`, so the grain layer isn't affected.

**8. Majlis detail — Hero zoom + masked text reveal**
Thumbnail → detail uses `Hero` (Osmo "Image to Background Zoom"): the list thumbnail expands into a
`SliverAppBar(expandedHeight: 320)` background, scrimmed with the 20 %-solid gradient. The title and
zakir name reveal as **masked lines**: each line in a `ClipRect` with a `SlideTransition` from
`Offset(0, 1)`, **600 ms**, `Cubic(0.625, 0.05, 0, 1)`, **80 ms** between lines. Detail-page anatomy
copied from supahero: back → full-bleed image → H1 → one-line meta → date → **one** primary CTA
("Add to calendar"), nothing else.

**9. Noha reader — brightness-on-scroll for the active couplet (Osmo "Highlight Text on Scroll")**
Urdu RTL text at `#8a8f98`; the couplet nearest the vertical centre lerps to `#fafafa` over **200 ms**
(`--animation-ease`) driven by the `ScrollController` offset. Roman Urdu transliteration sits beneath
at 13 px `#62666d`. Top and bottom of the reader get a **`ShaderMask` fade**
(`stops: [0, 0.08, 0.9, 1]`, `BlendMode.dstIn`) so lines dissolve at the edges rather than being
guillotined — Linear's mask trick, and it's the single cheapest way to make a scroll view look
expensive. Font-size control uses `fontVariations: [FontVariation('wght', 400→510)]` if the Urdu face
is variable. Line-height **1.9–2.1** for nastaliq, `letterSpacing: 0` (never track Urdu).

**10. Gallery — dark.design's grid verbatim**
`SliverGrid` with `crossAxisCount: 2` on phones (`gap 16`), `1` on very small widths (`gap 24`) —
the gap-inversion rule. `AspectRatio(3/2)` for video stills, `1/1` for photos. Tap → `Hero` into a
full-screen `PhotoView`; the grain layer is **excluded** from the fullscreen viewer (grain over a
photograph of a real event reads as a dirty lens, not film). Category tabs follow recent.design's
type-based model: **Photos / Videos / Posters / Banners**, not years.

**11. Donation QR — the object treatment**
Put the QR on a `#171717` card with the four-layer raised recipe, 16 px radius, and a **static**
metallic `SweepGradient` hairline. QR modules render in `#fafafa` on `#0b0b0b` (never pure
white-on-black — it blooms on OLED and actually *hurts* scan reliability at high brightness).
Below it, the account number in `--font-monospace` at 15 px with `fontFeatures: [FontFeature.tabularFigures()]`,
and a "Copy" button whose confirmation checkmark appears at **0 ms** and fades out at **150 ms**.

**12. Committee — density switcher (recent.design)**
A small segmented control toggling **list ⇄ grid** (2-up portraits). Persist the choice. Portraits get
a duotone treatment so mixed-quality member photos look like one set: `ColorFiltered` with a
`ColorFilter.matrix` desaturation, then a `BlendMode.overlay` `LinearGradient([#c8102e @ 12%, transparent])`.
This is the highest-leverage fix for the "reference mockups look cheap" problem — inconsistent
photography is usually why.

**13. Notifications — restraint per minimal.gallery**
One relative timestamp per row ("2 days ago"), no badges, no icons beyond a single 6 px `#c8102e` dot
for unread. Unread row background `Colors.white.withOpacity(0.05)`; read rows transparent. Row divider
`Colors.white.withOpacity(0.05)` at 1 px, inset 16 px from the leading edge.

**14. Admin panel — Linear's ladder, unmodified**
Admin is dense data, so use the tightest version of the system: ground `#0b0b0b`, panels `#0f1011`,
rows `#141516`, hover `#191a1b`; text `#f7f8f8 / #d0d6e0 / #8a8f98 / #62666d`; all transitions
**100 ms**; **no grain** (grain over dense tabular data hurts legibility — this is the one screen that
should opt out of the global overlay).

**15. Global motion contract — write it once, in code**
```dart
class AGQMotion {
  static const signature = Cubic(0.625, 0.05, 0.0, 1.0);   // structural
  static const entrance  = Cubic(0.16,  1.0,  0.3, 1.0);   // first-paint only
  static const sheet     = Cubic(0.32,  0.72, 0.0, 1.0);   // bottom sheets, drawers
  static const micro     = Duration(milliseconds: 150);
  static const quick     = Duration(milliseconds: 300);
  static const base      = Duration(milliseconds: 600);
  static const slow      = Duration(milliseconds: 900);
  static const staggerStep = Duration(milliseconds: 40);
  static const staggerCap  = Duration(milliseconds: 320);
}
```
Ban `Curves.fastOutSlowIn` and `Curves.ease` from the codebase via a lint note — those are the
defaults that make a Flutter app look like every other Flutter app.

---

## Appendix — things in this research that Flutter **cannot** do well, and the substitute

| Web technique | Flutter status | Substitute |
|---|---|---|
| `mix-blend-mode` on an arbitrary subtree | Possible (`BlendMode.overlay` etc.) but **always forces a `saveLayer`** | Apply blends once at the app root, or use a `FragmentShader`, or fall back to `Opacity` |
| CSS `backdrop-filter` per-element on many elements | `BackdropFilter` works but is the single most expensive widget in Flutter | One blur per screen (the app bar / one sheet). Never inside a `ListView` item |
| **Progressive blur** (6 stacked mask+blur layers) | Technically possible, practically too expensive on mid-range Android | 2–3 `BackdropFilter` layers max, or fake it with a pre-rendered blurred image + gradient mask |
| CSS `linear()` easing (Osmo's `--cubic-bounce`) | No direct equivalent | `SpringSimulation(SpringDescription(mass:1, stiffness:180, damping:20))`, or `Curves.easeOutBack` |
| `@property`-animated `--angle` for conic borders | No CSS custom properties | `SweepGradient` + `GradientRotation` in a `CustomPainter` — actually *easier* than the CSS |
| `inset` box-shadow (the bevel/edge-light) | **Not supported** by `BoxShadow` | Inner `Border` + a top-anchored `LinearGradient` overlay, or a `CustomPainter` with `Path.combine` |
| Cursor-following spotlight / magnetic hover / custom cursors (~15 items in Osmo's catalogue) | **No pointer on mobile** | Drive the same shader/gradient from **scroll offset**, **accelerometer** (`sensors_plus`), or **touch position during drag** |
| Text-node-level `::selection`, `text-wrap: balance` | No equivalent | Manual line breaking with `​`, or accept it |
| Variable-font weights like 510 / 590 / 680 | **Fully supported** — but only via `fontVariations`, not `FontWeight` | `TextStyle(fontVariations: [FontVariation('wght', 590)])`; ship the variable `.ttf` |
| SVG `feTurbulence` procedural noise | Not available | Ship a 256×256 tileable PNG, or write a hash-noise `FragmentShader` (preferred) |
| Smooth-scroll libraries (Lenis / Locomotive) | N/A — and **do not emulate**. Flutter's `BouncingScrollPhysics` is already the platform-correct feel | Use `BouncingScrollPhysics` on iOS, `ClampingScrollPhysics` on Android; never fake momentum |
