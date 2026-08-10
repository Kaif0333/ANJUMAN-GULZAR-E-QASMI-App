# Cluster 02 — Animated Component Libraries A (KokonutUI · Magic UI · SmoothUI · Motion-Primitives · Tailark · Watermelon UI)

Extraction target: **Flutter (Dart)** production app "Anjuman Gulzar-e-Qasmi" — premium dark, near-black
(#0b0b0b base / #171717 cards), primary red #c8102e, accent #e63946, silver/white foreground.
Everything below is recorded framework-agnostically (exact numbers) with an explicit `FLUTTER:` line per technique.

All values in this document were read from source. Where a value could not be read, it is marked *(not read)*.

---

## Sites covered

| # | URL | Status | Notes |
|---|-----|--------|-------|
| 1 | `https://kokonutui.com/` | **Read — full source** | `/llms.txt` returned the complete catalogue (46 components, 8 categories). Individual doc pages under `/docs/components/<slug>` render full source to WebFetch (verified: `smooth-drawer`, `smooth-tab`). Several slugs 404 on the doc route (`card-flip`, `carousel-cards`) — pulled those from GitHub `kokonut-labs/kokonutui` → `components/kokonutui/*.tsx` (25 files downloaded and read). |
| 2 | `https://magicui.design/` | **Read — full source** | `/llms.txt` returned the complete component index with URLs + descriptions (80 components). Doc pages give props tables but **not** source; source pulled from GitHub `magicuidesign/magicui` → `apps/www/registry/magicui/*.tsx` (35 files) plus `apps/www/styles/globals.css` for every `@keyframes` definition. |
| 3 | `https://smoothui.dev/` | **Read — catalogue via llms.txt, source via GitHub** | `/llms.txt` returned a complete catalogue: **130 components + 34 blocks** across 8 groups. Doc pages (`/docs/components/<slug>`) render prose/feature bullets only — WebFetch cannot see the code panes. Source pulled from GitHub `educlopez/smoothui` → `packages/smoothui/components/<name>/index.tsx` (25 files). |
| 4 | `https://motion-primitives.com/` | **Site FAILED (403), source fully recovered** | Both `motion-primitives.com/llms.txt` and `/docs` returned **HTTP 403 Forbidden** to WebFetch (Cloudflare/JS gate). Recovered the complete component set from GitHub `ibelick/motion-primitives` → `components/core/*.tsx` — **33 components, all source read**. This turned out to be the highest-value site in the cluster for exact numbers. |
| 5 | `https://tailark.com/` | **Partially read** | Homepage read (marketing copy + "shadcn registry for marketing websites, Base UI + Radix bases"). `/llms.txt` → 404; `/blocks` returned title only (JS-rendered). Structure recovered from GitHub `tailark/blocks`: 3 themes (`dusk`, `mist`, `veil`) × 2 bases (`base` = Base UI, `radix` = Radix), 17 block categories, plus `registry/core` which vendors Magic UI `border-beam` and Motion-Primitives `animated-group / infinite-slider / progressive-blur / text-effect`. Read `app/globals.css` (full theme token set) and 3 block sources. Tailark is **layout/token intelligence, not motion intelligence** — it borrows its motion from sites 2 and 4. |
| 6 | `https://ui.watermelon.sh/` | **Site FAILED (403), source recovered** | `ui.watermelon.sh/` and `/docs` returned **HTTP 403**; `registry.watermelon.sh/registry.json` also 403. Recovered from GitHub `WatermelonCorp/watermellon-registry` → `public/r/*.json` — **1,073 registry items**. Downloaded and read 30 of the items most relevant to our app. Component family counts enumerated below. |

---

## PART 1 — Catalogues (what exists, per site)

### 1.1 KokonutUI — 46 components / 8 categories

**Backgrounds (4)** — Beams Background (canvas drifting light beams, configurable intensity) · Background Paths (flowing SVG line paths) · Shapes Hero (translucent geometric shapes drop in + float over gradient) · Flow Field (canvas noise-driven particle streams, colour themes + density).

**Cards (11)** — Card Flip (3D hover flip → features + CTA) · Stack (product cards expand on click) · Liquid Glass (Apple-style refraction via SVG displacement filters) · Apple Activity Card (concentric progress rings) · Mouse Effect Card (dot pattern repels from cursor) · X Card (post card w/ verified badge, reply thread, hover gradient) · Bento Grid (feature cards with animated charts/counters/timelines) · **Spotlight Cards** (aurora glow + magnetic 3D tilt + siblings dim on hover) · Currency Transfer (multi-step w/ animated progress + SVG checkmark) · Carousel Cards (horizontal scroll cards w/ ratings, badges, arrows).

**Navigation (6)** — Morphic Navbar (active link morphs into rounded pill) · Toolbar (Figma-style: selected tool expands to reveal its label) · **Smooth Tab** (sliding active indicator + card content transition) · Profile Dropdown · Action Search Bar (debounced input, shortcut hints, animated suggestions) · **Smooth Drawer** (bottom sheet, spring slide-in + staggered content reveal).

**Inputs (4)** — File Upload (drag/drop, animated progress, validation, error states) · Avatar Picker (SVG avatars, coloured selection ring) · Team Selector (stacked overlapping avatars, spring, increment controls) · Loader (rotating gradient rings, size variants).

**AI (5)** — AI Input Selector · AI Input Search · AI State Loading (cycling task statuses in a scrolling code-style log + SVG spinner) · **AI Text Loading** (cycling status messages with shimmering gradient text) · AI Voice (recording timer, pulsing waveform bars).

**Texts (8)** — Scroll Text (highlights active word on scroll) · Typing Text (types+deletes multiple sequences, blinking cursor, loop) · **Matrix Text** (letters scramble through binary before revealing) · Dynamic Text (cycles greetings in multiple languages — *directly relevant to our Urdu/English/Roman-Urdu app*) · Glitch Text · Shimmer Text · Sliced Text (splits into two offset slices, merges on hover) · Swoosh Text.

**Buttons (9)** — Particle Button (particle burst on click + scale press) · V0 Button · Gradient Button (layered gradient, soft inner glow, hover overlay) · Magnet Button (pulls floating particles on hover) · **Hold Button** (press-and-hold confirm w/ progress fill) · Social Button (expands into row of social icons, staggered) · Command Button (shimmer sweep) · Switch Button (rotating sun icon theme toggle) · Slide Text Button (vertical text slide on hover).

### 1.2 Magic UI — 80 components

Complete index (name — what it does), grouped by usefulness to us:

**Motion/reveal:** Blur Fade · Text Animate (10 presets) · Text Reveal (fade-in on scroll) · Dia Text Reveal (colour band sweeps across text revealing a gradient shine) · Typing Animation · Word Rotate (vertical rotation of words) · Morphing Text · Hyper Text (scramble-then-reveal) · Comic Text · Kinetic Text (animates font *weight* per character on hover) · Text 3D Flip (per-letter 3D flip, staggered) · Line Shadow Text · Sparkles Text · Aurora Text · Animated Gradient Text · Animated Shiny Text · Spinning Text (text on a circular path) · Video Text (video plays inside text) · Scroll Based Velocity · Highlighter (human-drawn marker stroke).

**Surfaces/glow:** Border Beam (light travels along the container border) · Shine Border · Neon Gradient Card · Magic Card (spotlight follows cursor, highlights border) · Backlight (glow behind videos/images/SVGs) · Glare Hover (diagonal glare) · Meteors · Ripple · Light Rays · Warp Background · Progressive Blur · Noise Texture (SVG feTurbulence) · Particles · Retro Grid · Flickering Grid · Dot / Grid / Hexagon / Striped / Interactive-Grid Patterns · Animated Grid Pattern · Glyph Matrix · Pixel Image.

**Data/UI:** Number Ticker · Animated Circular Progress Bar · **Animated List** (items animate in sequence — built for notification feeds) · Avatar Circles · Marquee · Dock (macOS magnification) · Bento Grid · Orbiting Circles · Animated Beam (beam travels a path between two nodes) · Scroll Progress · File Tree · Terminal · Code Comparison · Confetti · Cool Mode · Lens (zoom into images) · Hero Video Dialog · Tweet Card / Client Tweet Card · Dotted Map · Globe · Icon Cloud · Smooth Cursor · Pointer.

**Buttons:** Shimmer Button · Shiny Button · Pulsating Button · Rainbow Button · Ripple Button · Interactive Hover Button · Animated Subscribe Button · Theme Toggler (View Transitions + animated clip-path masks: circle / polygon / star).

**Mockups:** Android · iPhone · Safari.

### 1.3 SmoothUI — 130 components + 34 blocks

**AI (19):** agent-avatar · ai-approval · ai-artifact · ai-branch · ai-citation · ai-context-meter (ring fills and *shifts hue at the warning threshold*) · ai-conversation (follows bottom only while reader is already there) · ai-diff (added lines wipe in from the left) · ai-loader (dots / sweep bar / pixel grid) · ai-message · ai-orb-face · ai-prompt-input · ai-reasoning (shimmers only while working) · ai-response (words animate in as they arrive) · ai-sources (favicon stack fans out on hover) · ai-suggestions (chips radiate from centre of row) · ai-task-list (drawn checkmark on completion) · ai-tool-call · siri-orb.

**Basic UI (19):** animated-file-upload · animated-input · animated-otp-input · animated-progress-bar · animated-stepper · **animated-tabs** · animated-tags · animated-toggle (morph + icon variants) · animated-tooltip · basic-accordion · basic-dropdown · basic-modal · checkbox (checkmark + indeterminate animations) · form (animated error messages) · **notification-badge** (count + status variants) · radio-group (selection-indicator spring) · rich-popover · searchable-dropdown · **skeleton-loader**.

**Text animation (22):** blur-out-up · bottom-up-letters · depth-parallax-words · fade-through · focus-blur-resolve · kinetic-center-build · line-by-line-slide · **mask-reveal-up** · micro-scale-fade · per-character-rise · per-word-crossfade · reveal-text · scale-down-fade · **shimmer-sweep** · **shine-text** · short-slide-down · short-slide-right · soft-blur-in · spring-scale-in · **stagger-from-center** · **stagger-from-edges** · top-down-letters. Plus shared-axis-x / -y / -z (Material shared-axis transitions).

**Data display (10):** **animated-avatar-group** · contribution-graph · github-stars-animation · image-metadata-preview · **number-flow** · **photo-stack** · price-flow · **reviews-carousel** · tweet-card.

**Layout & nav (12):** breadcrumb (stagger-in) · context-menu (spring, nested submenus) · dialog + alert-dialog · **drawer** (slides from any side) · dropdown-menu · **expandable-cards** · glow-hover-card · infinite-slider · pagination (spring active-page indicator) · **scrollable-card-stack** · scrubber · select.

**Transitions (20, WebGL):** aperture-blur · chroma-blur · organic-merge (soft-min SDF) · prism-sweep · radial-circles · sdf-blob · sdf-circle · warped-circle · shader-reveal (8 variants: circle / luma / noise / planetary / push / stripes / wipe / zoom). **All GPU shader based.**

**Other (35 highlights):** app-download-stack · apple-invites · basic-toast · book (3D CSS book, perspective transforms) · combobox · cursor-follow · **dynamic-island** · figma-comment · gooey-popover · grid-loader (3D grid loading, preset patterns) · interactive-image-selector · morph-surface (pill → panel) · phototab · power-off-slide · product-card · scramble-hover · scroll-reveal-paragraph · smooth-button · social-selector · switchboard-card · typewriter-text · wave-text.

**Blocks (34):** cta ×3, faq ×4, features ×3, footer ×4, header ×6, logo-cloud ×4, pricing ×3, stats ×2, team ×2, testimonials ×3.

### 1.4 Motion-Primitives — 33 components (all source read)

accordion · animated-background · animated-group · animated-number · border-trail · carousel · cursor · dialog · disclosure · dock · glow-effect · image-comparison · in-view · infinite-slider · magnetic · **morphing-dialog** · morphing-popover · progressive-blur · scroll-progress · **sliding-number** · spinning-text · spotlight · **text-effect** · text-loop · text-morph · text-roll · text-scramble · text-shimmer · text-shimmer-wave · tilt · toolbar-dynamic · toolbar-expandable · **transition-panel**.

This is the **highest-signal library in the cluster** — small, orthogonal, every value explicit. Section 2 is largely built from it.

### 1.5 Tailark — 3 themes × 2 bases, 17 block categories

Themes: **dusk** (dark), **mist** (light + indigo primary), **veil** (warm sand/oklch). Bases: `base` (Base UI) and `radix` (Radix UI) — same blocks, different primitive layer.

Block categories (per theme): `call-to-action`, `comparator`, `contact`, `content`, `faqs`, `features` (up to 11 variants), `footer` (×4), `forgot-password`, `hero-section` (up to 10 variants), `integrations`, `login`, `logo-cloud` (×4), `pricing`, `sign-up`, `stats`, `team`, `testimonials`. Plus `pages/landing/one…ten` (full assembled landing pages) and a per-theme `ui/` set (accordion, avatar, button, card, chart, input, kdb, label, logo, select, textarea).

`registry/core/` vendors: Magic UI **border-beam**; Motion-Primitives **animated-group, infinite-slider, progressive-blur, text-effect**. So Tailark's motion vocabulary *is* sections 1.2 + 1.4 — its own value is layout + token discipline (§4).

### 1.6 Watermelon UI — 1,073 registry items

Largest families (count of variants): button 47 · hero 43 · select 37 · alert 37 · footer 31 · badge 28 · avatar 28 · calendar 26 · dialog 24 · textarea 22 · **accordion 20** · auth 19 · switch 19 · checkbox 17 · table 17 · bento 17 · card 16 · tooltip 16 · **pagination 16** · dropdown-menu 15 · data-table 14 · breadcrumb 13 · popover 13 · date-picker 13 · radiogroup 13 · combobox 12 · button-group 12 · input-otp 10 · form 10 · collapsible 10 · widget 9 · announcement 9 · sheet 8 · error 7 · contact 7 · navigation 7 · file-upload 6 · input-mask 6 · faq 6 · feature/integrations/team/pricing/newsletter/cta/ai-input 5 each · stats/blog/testimonials/notification/career/alert-dialog 4 each.

Singleton "signature" components most relevant to us: **list-stack** · **card-swipe** · **notification-list** · **expandable-event-card** · **show-qr** · **share-sheet** · **scroll-island** · **fluid-tabs** · **marquee** · **inline-toast** · **dialog-stack** · **step-indicator** · **timeline** · **motion-carousel** / **minimal-carousel** / **radial-carousel** / **carousel-slider** / **carousel-navigator** · **flip-card** · **wiggling-cards** · **revealing-cards** · **avatar-group** · **user-presence-avatar** · **pin-list** / **pin-item** / **shuffle-pinned-item** · **text-gradient** · **skeleton** · **shimmer-button** · **audio-player-with-waveform** · **voice-note** · **waveform-scrub** · **gooey-menu** · **macos-sidebar** · **onboarding-screen / onboarding-setup / onboarding-checklist** · **feature-tour** · **subscription-calendar** · **event-reminders** · **meeting-card**.

---

## PART 2 — The motion recipe library (exact values + Flutter translation)

Every number below was read from source. Framer Motion springs are `{stiffness k, damping c, mass m}`;
Framer's default mass is `1` unless stated.

### 2.0 Converting Framer springs → Flutter (read this first)

```
Framer:  { type:'spring', stiffness: k, damping: c, mass: m }
Flutter: SpringDescription(mass: m, stiffness: k, damping: c)
         → AnimationController.animateWith(SpringSimulation(spring, from, to, velocity))
```
Damping ratio ζ = c / (2·√(k·m)). ζ < 1 = bouncy overshoot, ζ = 1 = critically damped (no overshoot), ζ > 1 = sluggish.

Framer's *other* parameterisation — `{ type:'spring', bounce: b, visualDuration: d }` (used by Watermelon
`show-qr`, SmoothUI `animated-tabs`) — maps to `SpringDescription.withDampingRatio(mass: 1, stiffness: k, ratio: 1 - b)`
where `k` is solved so the settle time ≈ `d`. Practical shortcut in Flutter: `bounce: 0.05–0.15` with
`duration 0.25s` behaves almost identically to `Curves.easeOutCubic` at `250 ms` — for a mobile UI, **just use
the curve**; keep real `SpringSimulation` only for drag-release gestures where velocity carry-over matters.

Reduced motion: every SmoothUI component gates on `useReducedMotion()`.
**FLUTTER:** `MediaQuery.disableAnimationsOf(context)` → collapse durations to `Duration.zero`.

### 2.1 Staggered text reveal — the single most reusable recipe

**Motion-Primitives `text-effect.tsx`** (verbatim defaults):

| Split unit | stagger between segments |
|---|---|
| `char` | **0.03 s (30 ms)** |
| `word` | **0.05 s (50 ms)** |
| `line` | **0.10 s (100 ms)** |

Per-segment duration: `0.3 s / speedSegment` → **300 ms default**. Container `staggerChildren: 0.05`.
Exit reverses the stagger (`staggerDirection: -1`).

Presets (hidden → visible → exit):
```
fade         : opacity 0 → 1 → 0
slide        : opacity 0, y +20px → y 0 → y +20px
scale        : opacity 0, scale 0 → 1 → 0
blur         : opacity 0, blur(12px) → blur(0px) → blur(12px)
fade-in-blur : opacity 0, y +20px, blur(12px) → y 0, blur(0) → back
```

**Magic UI `text-animate.tsx`** — same idea, more presets. Stagger table: `text 0.06`, `word 0.05`,
`character 0.03`, `line 0.06`. Per-item durations all **0.3 s**; `blurIn*` uses **blur(10px)**, y offset **±20 px**,
and splits its transition: `y 0.3s / opacity 0.4s / filter 0.3s`. `scaleUp` = scale 0.5 → 1 with
`spring{damping:15, stiffness:300}`; `scaleDown` = scale 1.5 → 1, same spring.

> **FLUTTER:** Split the string, build a `Wrap`/`RichText` of per-word (or per-char) widgets, then
> `flutter_animate`: `.animate(interval: 50.ms).fadeIn(duration: 300.ms, curve: Curves.easeOut).moveY(begin: 20, end: 0).blurXY(begin: 6, end: 0)`.
> Prefer **word-level** for Urdu/RTL — per-character splitting breaks Arabic-script shaping and joining
> (`ligatures`, initial/medial/final forms). **This is a hard constraint: never per-character animate Urdu text.**
> For Roman Urdu / English headings per-character is safe.
> CSS `blur(12px)` ≈ `ImageFilter.blur(sigmaX: 12, sigmaY: 12)` as a starting point, but Flutter reads heavier —
> tune to sigma 5–7 and verify on device. `ImageFiltered` (not `BackdropFilter`) blurs the widget's own pixels.

**Motion-Primitives `animated-group.tsx`** — container stagger **0.1 s**, presets:
```
fade       : opacity 0 → 1
slide      : y 20 → 0
scale      : scale 0.8 → 1
blur       : blur(4px) → blur(0)
blur-slide : blur(4px) + y 20 → 0
zoom   : scale 0.5 → 1,  spring{stiffness:300, damping:20}
flip   : rotateX -90° → 0, spring{stiffness:300, damping:20}
bounce : y -50 → 0,       spring{stiffness:400, damping:10}   ← ζ≈0.25, very bouncy
rotate : rotate -180° → 0, spring{stiffness:200, damping:15}
swing  : rotate -10° → 0,  spring{stiffness:300, damping:8}   ← ζ≈0.23
```
> **FLUTTER:** `AnimationLimiter` + `AnimationConfiguration.staggeredList(position: i, duration: 375.ms)` from
> `flutter_staggered_animations`, or `flutter_animate` `.animate(delay: (i*100).ms)`. `rotateX` needs
> `Transform(transform: Matrix4.identity()..setEntry(3,2,0.001)..rotateX(a))`.

### 2.2 Shimmer / shine on text (silver-metallic sweep — perfect for our Alam logotype)

**Motion-Primitives `text-shimmer.tsx`**
```
duration      : 2 s, ease linear, repeat ∞
spread        : children.length × 2  → --spread in px
background    : linear-gradient(90deg,
                  #0000 calc(50% - var(--spread)),
                  var(--base-gradient-color),
                  #0000 calc(50% + var(--spread)))
              , linear-gradient(base-color, base-color)
background-size: 250% 100%
animate       : background-position 100% center → 0% center
light: base #a1a1aa, highlight #000   |   dark: base #71717a, highlight #ffffff
```

**Watermelon `text-gradient.tsx`** — identical technique, tunable: `spread 22px` default, `duration 2 s`,
`background-size: 250% 100%`, keyframes `background-position 100% center → 0% center`, linear, infinite.

**SmoothUI `shine-text.tsx`**
```
duration 2.5 s, repeatDelay 0.6 s, ease linear, repeat ∞
gradient: linear-gradient(110deg, base 40%, shine 50%, base 60%)
background-size 250% 100%
animate backgroundPositionX: '150%' → '-150%'
```
The **110° angle** and the tight `40/50/60%` band is what makes it read as *metal* rather than *neon*. Use this one.

**Magic UI `animated-shiny-text.tsx`** + keyframe:
```css
--animate-shiny-text: shiny-text 8s infinite;
@keyframes shiny-text {
  0%, 90%, 100% { background-position: calc(-100% - var(--shiny-width)) 0; }
  30%,  60%     { background-position: calc(100%  + var(--shiny-width)) 0; }
}
transition: background-position 1s cubic-bezier(.6,.6,0,1);
```
Note the **8 s cycle with a 40 % dwell** — the sweep happens, then the text sits still. Far more dignified
than a continuous loop. **Use the 8 s dwell timing for the mournful/reverent mood, not the 2 s loop.**

**Motion-Primitives `text-shimmer-wave.tsx`** — per-character 3D wave:
```
duration 1 s, ease easeInOut, repeat ∞
per-char delay = (i × duration × (1/spread)) / text.length
repeatDelay    = (text.length × 0.05) / spread
zDistance 10, xDistance 2, yDistance -2, scaleDistance 1.1, rotateYDistance 10°, perspective 500px
colour animates base → highlight → base in the same keyframe
```

> **FLUTTER:** All of the above = `ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: (r) => LinearGradient(
> begin: Alignment(-1 + 4*t, 0), end: Alignment(1 + 4*t, 0), colors: [base, silver, base], stops: [0.4, 0.5, 0.6]
> ).createShader(r))` driven by `AnimationController(duration: 8.s)..repeat()`, with a `Text` painted white.
> For the 110° angle use `begin: Alignment(-1+4t, -0.36), end: Alignment(1+4t, 0.36)`.
> The dwell (`0/90/100%` flat) → wrap `t` in an `Interval(0.3, 0.6, curve: Curves.easeInOut)`.
> Wave version → per-char `Transform` inside a `Row`; again **English/Roman-Urdu only**.

### 2.3 Number counters (donation totals, member counts, majlis countdown)

**Magic UI `number-ticker.tsx`**
```
useSpring(motionValue, { damping: 60, stiffness: 100 })   // mass 1 → ζ = 60/(2√100) = 3.0, heavily overdamped: NO overshoot
trigger: useInView(once: true, margin '0px')
delay prop in seconds; formats via Intl.NumberFormat with decimalPlaces
```
ζ = 3.0 is deliberate: money must never bounce past its value.
> **FLUTTER:** `TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: value), duration: 1200.ms,
> curve: Curves.easeOutCubic, builder: (_, v, __) => Text(NumberFormat.decimalPattern('en_IN').format(v)))`.
> Use `en_IN` locale so ₹1,25,000 renders with Indian lakh grouping. Add `VisibilityDetector` for the in-view trigger.

**Motion-Primitives `animated-number.tsx`** — `useSpring(value, springOptions)` + `Math.round().toLocaleString()`,
class `tabular-nums`.
> **FLUTTER:** `TextStyle(fontFeatures: [FontFeature.tabularFigures()])` — **required**, or the digits jitter.

**Motion-Primitives `sliding-number.tsx`** — odometer roll, per digit:
```
TRANSITION = { type:'spring', stiffness: 280, damping: 18, mass: 0.3 }   // ζ = 18/(2√(280·0.3)) = 0.98 ≈ critical
Each digit column renders 0–9 stacked; y offset = ((10 + n - place) % 10) × digitHeight
if offset > 5 → offset -= 10 × digitHeight   (always takes the SHORTER rotation direction)
container: w-[1ch], overflow-y-clip, overflow-x-visible, leading-none, tabular-nums
```
The "take the shorter path" trick is the whole component — copy it.
> **FLUTTER:** Per digit, a `SizedBox(height: h)` + `ClipRect` + `Transform.translate(offset: Offset(0, -y))`
> over a `Column` of `Text('0')…Text('9')`. Drive `y` with `AnimationController.animateWith(SpringSimulation(
> SpringDescription(mass: 0.3, stiffness: 280, damping: 18), from, to, 0))`. Reuse the ±5 shortest-path rule.

### 2.4 Tabs / segmented controls (sliding indicator)

**KokonutUI `smooth-tab.tsx`** — pill indicator + panel slide:
```
indicator: animate { width: dim.width - 8, x: dim.left + 4, opacity: 1 }
           spring { stiffness: 400, damping: 30 }        // mass 1 → ζ = 0.75, slight overshoot
           style  { height: 'calc(100% - 8px)', top: '4px' }, rounded-lg
panel slide variants:
  enter  : x ±100%, opacity 0, filter blur(8px), scale 0.95
  center : x 0,     opacity 1, blur(0px),        scale 1
  exit   : x ∓100%, opacity 0, blur(8px),        scale 0.95
  transition { duration: 0.4, ease: [0.32, 0.72, 0, 1] }   ← cubic-bezier
container rounded-xl + border; buttons rounded-lg px-2 py-1.5, text-sm font-medium,
text transition-all duration-300; active text-white
```
`cubic-bezier(0.32, 0.72, 0, 1)` is the **Vaul/iOS sheet curve** — fast out, long glide in. Memorise it.
> **FLUTTER:** `Cubic(0.32, 0.72, 0.0, 1.0)` verbatim. Indicator = `AnimatedPositioned`/`AnimatedAlign` +
> `AnimatedContainer` (400 ms would be wrong here — use ~280 ms `Curves.easeOutCubic`, or a real
> `SpringSimulation(mass:1, stiffness:400, damping:30)`). Panel = `PageView` with a
> custom `PageTransitionBuilder`, or `AnimatedSwitcher` with a `SlideTransition` + `ScaleTransition`
> + `ImageFiltered` blur. Direction-aware: track `newIndex > oldIndex` to pick ±.

**Watermelon `fluid-tabs.tsx`** — pill nav, the nicest small detail in the cluster:
```
indicator (layoutId 'active-pill') spring { stiffness: 280, damping: 25, mass: 0.8 }  // ζ = 0.84
label+icon group: animate filter ['blur(0px)','blur(4px)','blur(0px)'] over duration 0.3, ease easeOut
icon: animate scale isActive ? 1.03 : 1, spring { stiffness: 300, damping: 15 }        // ζ = 0.43
container: rounded-full, border 1.6px, px-1 py-1, gap 1–2 (4–8px)
buttons  : rounded-full px-3 py-2.5 (sm: px-4 py-3.5)
indicator fill: linear-gradient(to bottom, #fefefe → gray-50/80)   dark: neutral-700 → neutral-800/90
active text #292926 / white; inactive #585652 / neutral-500
```
The **blur 0 → 4 → 0 pulse on the label as it activates** is a 3-keyframe flourish that costs nothing and
reads as "focus snapping in". Steal it.
> **FLUTTER:** `AnimatedAlign` + `AnimatedContainer(gradient: LinearGradient(begin: topCenter, end: bottomCenter))`;
> label pulse = `TweenSequence` of blur sigma 0→2→0 in an `ImageFiltered`, 300 ms `Curves.easeOut`.
> Note **border width 1.6 px** — Flutter takes doubles, so `Border.all(width: 1.6)` is exact.

**SmoothUI `animated-tabs.tsx`** — 3 variants:
```
SPRING = { type:'spring', bounce: 0.05, duration: 0.25 }
underline: indicator right-0 -bottom-px left-0 h-0.5 (2px) bg-brand
pill     : inset-0 rounded-full border border-border bg-background shadow-sm
segment  : inset-0 rounded-md   border border-border bg-background shadow-sm; tabs flex-1
tab: px-4 py-2 (16/8), text-sm font-medium, gap-2, transition-colors
keyboard: ArrowLeft/Right wrap, Home/End; roving tabIndex (0 active, -1 rest)
```
> **FLUTTER:** `TabBar` with `indicator: UnderlineTabIndicator(borderSide: BorderSide(width: 2, color: accent))`
> for the underline variant, or a custom `Decoration` for the pill. `bounce: 0.05, duration: 0.25` ≈
> `Curves.easeOutCubic @ 250 ms`. Roving focus is `FocusTraversalGroup` + `Shortcuts`.

**Motion-Primitives `animated-background.tsx`** — the generic version: any set of children with `data-id`,
a single `motion.div` with `layoutId` slides between them, `AnimatePresence` fades opacity 0↔1.
Supports `enableHover` (indicator follows hover instead of selection).
> **FLUTTER:** `Stack` + `AnimatedPositioned` measured from `GlobalKey` `RenderBox` rects, or the
> `Hero`-less approach: `TweenAnimationBuilder<Rect?>` with `RectTween`.

### 2.5 Bottom sheets / drawers

**KokonutUI `smooth-drawer.tsx`** (full spec):
```
drawerVariants
  hidden : y '100%', opacity 0, rotateX 5°,   spring { stiffness: 300, damping: 30 }
  visible: y 0,      opacity 1, rotateX 0°,   spring { stiffness: 300, damping: 30, mass: 0.8,
                                                       staggerChildren: 0.07, delayChildren: 0.2 }
itemVariants
  hidden : y 20px, opacity 0, spring { stiffness: 300, damping: 30 }
  visible: y 0,    opacity 1, spring { stiffness: 300, damping: 30, mass: 0.8 }
content radius: rounded-2xl (16px), padding p-6 (24px), inner max-w 340px, vertical rhythm space-y-6 (24px)
primary CTA : h-11 (44px), rounded-xl (12px), gradient rose-500→pink-500,
              shadow-lg shadow-rose-500/20 → hover shadow-xl shadow-rose-500/30, hover transition 500ms
shine sweep : absolute inset-0, translate-x-[-200%] → whileHover x ['-200%','200%'], duration 1.5s easeInOut
icon idle   : rotate [0,15,-15,0] + y [0,-2,2,0], duration 2s easeInOut, repeat ∞, repeatDelay 1s
secondary   : h-11 rounded-xl outline
```
Note the **`rotateX: 5°` on entry** — the sheet tips very slightly toward the viewer as it rises. That single
degree-value is what makes it feel physical rather than a slide. ζ for the visible spring = 30/(2√(300·0.8)) = 0.97.

> **FLUTTER:** `showModalBottomSheet(isScrollControlled: true, backgroundColor: Colors.transparent,
> builder: …)` wrapped in a `Container(decoration: BoxDecoration(borderRadius: BorderRadius.vertical(top: Radius.circular(16))))`.
> Replace the default sheet curve with `AnimationController` + `SpringSimulation(mass:0.8, stiffness:300, damping:30)`.
> `rotateX 5°` = `Transform(transform: Matrix4.identity()..setEntry(3,2,0.0008)..rotateX(0.0873), alignment: Alignment.bottomCenter)`.
> Staggered content: `flutter_animate` `.animate(delay: 200.ms, interval: 70.ms).fadeIn().moveY(begin: 20)`.
> For a draggable sheet with real physics use `DraggableScrollableSheet` or the `wolt_modal_sheet` package.

**SmoothUI `drawer`** — slides from any side. *(source downloaded; variant-driven, same shape as above)*
**Watermelon `share-sheet`, `drawer`, `dialog-stack`** — stacked-dialog pattern (dialogs behind scale down and blur).

### 2.6 Dialogs — the shared-element "morph from card to modal" (best-in-cluster pattern)

**Motion-Primitives `morphing-dialog.tsx`**
```
Trigger  : motion.button layoutId={`dialog-${uid}`}
Content  : motion.div   layoutId={`dialog-${uid}`}   ← SAME id ⇒ FLIP morph
Title    : layoutId={`dialog-title-container-${uid}`}     (+ layout)
Subtitle : layoutId={`dialog-subtitle-container-${uid}`}
Image    : layoutId={`dialog-img-${uid}`}
Desc     : layoutId={`dialog-description-content-${uid}`} (can be disabled)
Backdrop : fixed inset-0, bg-white/40 dark:bg-black/40, backdrop-blur-xs, opacity 0→1→0
Container: createPortal to body, AnimatePresence initial={false} mode='sync'
Close btn: absolute top-6 right-6, XIcon size 24
A11y     : Esc closes, Tab focus-trap between first/last focusable, body overflow-hidden while open,
           focus returns to trigger on close, role=dialog aria-modal
Timing   : inherited from <MotionConfig transition={…}> — set once, applies to every layout animation
```

**Watermelon `expandable-event-card.tsx`** — the concrete version:
```
layoutId per element: card / image-container-<id> / image-<id> / title-<id> / desc-<id>
collapsed card: rounded-xl, border, h-48 image, p-4 sm:p-5, image group-hover:scale-105 duration-500
overlay      : bg-background/80 + backdrop-blur-md, opacity 0↔1
expanded card: rounded-2xl, max-w-2xl, image h-64 sm:h-80, body p-6 sm:p-8, shadow-xl
body content : initial {opacity 0, y 20, blur(4px)} → animate {opacity 1, y 0, blur(0)}
               transition { type:'spring', duration: 0.3, bounce: 0, delay: 0.1 }
close button : 32×32 (h-8 w-8) circle, bg-background/50, backdrop-blur-sm, border
```
The **delay: 0.1 on the body text** is critical — the shell finishes morphing before the copy fades in,
so nothing reflows mid-flight.

> **FLUTTER:** This is exactly `Hero`. Wrap the card and the detail-page root in `Hero(tag: 'majlis-$id')`;
> use separate tags for image (`'majlis-img-$id'`) and title (`'majlis-title-$id'`) — Flutter supports
> multiple heroes per route. Use `flightShuttleBuilder` when the text style differs between states
> (otherwise the text visibly snaps). Route: `PageRouteBuilder(transitionDuration: 350.ms,
> opaque: false, barrierColor: Colors.black54)` + `BackdropFilter(filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8))`
> for the blurred scrim. Body text: `flutter_animate` `.animate(delay: 100.ms).fadeIn(300.ms).moveY(begin: 20).blurXY(begin: 2, end: 0)`.
> Focus trap ≈ `FocusScope` (Flutter traps by default inside a route).

**SmoothUI `dialog`** and **`expandable-cards`** — same family. **Watermelon `dialog-stack`** — stacked modals.

### 2.7 Accordion / disclosure

**Motion-Primitives `accordion.tsx` + `disclosure.tsx`** — both use the identical variant pair:
```
expanded : { height: 'auto', opacity: 1 }
collapsed: { height: 0,      opacity: 0 }
wrapper  : overflow-hidden
AnimatePresence initial={false}
transition supplied via <MotionConfig> at the Accordion root (single knob)
Accordion is single-open (toggleItem sets expandedValue = value | null)
data-expanded / data-closed attributes for CSS hooks
```
**Magic UI / Tailark accordion keyframes:** `accordion-down / accordion-up`, **0.2 s ease-out**.

> **FLUTTER:** `AnimatedSize(duration: 200.ms, curve: Curves.easeOut, alignment: Alignment.topCenter)`
> wrapping the body, plus `AnimatedOpacity`. Or `SizeTransition(sizeFactor: CurvedAnimation(...))`.
> Chevron: `AnimatedRotation(turns: open ? 0.5 : 0, duration: 200.ms)`.
> Do **not** use `ExpansionTile`'s default — it uses 200 ms `Curves.easeIn` and feels sticky; override
> with a custom `ExpansionPanel` or hand-rolled `AnimatedSize`.

### 2.8 Carousels / swipe decks

**Motion-Primitives `carousel.tsx`**
```
content: motion.div drag='x', dragConstraints {left:0,right:0}, dragMomentum: false
animate: translateX = -index × (100 / visibleItemsCount) %
transition default: { type:'spring', damping: 18, stiffness: 90, duration: 0.2 }   // ζ = 0.95
onDragEnd: x <= -10 ⇒ next ;  x >= +10 ⇒ prev        ← only 10px of travel commits the swipe
visibleItemsCount computed by IntersectionObserver(threshold 0.5) on the track children
nav buttons: rounded-full p-2, opacity 0 → 100 on group-hover, transition-opacity 300ms, disabled:opacity-40
indicators : h-2 w-2 rounded-full, space-x-2, active bg-zinc-50 / inactive bg-zinc-100/50, transition 300ms
```

**Watermelon `card-swipe.tsx`** — 3D rotating deck, the most "cinematic" carousel here:
```
ITEM_WIDTH 320, GAP 16, CONTAINER_WIDTH 336
DRAG_BUFFER 50 px, VELOCITY_THRESHOLD 500 px/s
SPRING_OPTIONS { type:'spring', stiffness: 330, damping: 30 }   // ζ = 0.83
perspective 1000, perspectiveOrigin = currentIndex×ITEM_WIDTH + ITEM_WIDTH/2
per-card rotateY: useTransform(x, [prev, current, next] positions, [+90°, 0°, -90°], {clamp:false})
card: 320×420, rounded-[40px], border 1.6px, p-8 (sm:p-10)
icon tile: 80×80 (sm 96×96), rounded-[20px] (sm 24px), shadow 0 6px 20px rgba(0,0,0,0.08)
CTA: rounded-full px-6 py-2.5, whileHover scale 1.02, whileTap scale 0.98
dots: h-2 w-2 rounded-full, gap-3, active bg-zinc-400, transition-colors 200ms
```
**`rotateY` mapped from scroll position with `clamp:false`** is the trick: cards physically rotate away
as they leave the viewport. `radius 40px` on a 320px card is an unusually large radius — it reads premium.

**SmoothUI `photo-stack.tsx`** — Tinder-style deck:
```
resting POSITIONS (index 0 = front): {scale 1, x 0,  y 0}
                                      {scale 0.95, x 16, y 12}
                                      {scale 0.90, x 32, y 24}
transition { type:'spring', stiffness: 320, damping: 30 }   // ζ = 0.84
drag='x' on front card only, dragSnapToOrigin
card: 224×288 (w-56 h-72), rounded-2xl, border black/10
shadow: 0 1px 2px rgba(0,0,0,0.06), 0 14px 32px rgba(0,0,0,0.14)
back cards get a white scrim overlay: pos1 opacity 0.2, pos2 opacity 0.36
caption: gradient-to-t from black/60, p-3.5, name text-sm semibold, role text-xs opacity-85
guard: onDragEnd sets justDragged=true so the trailing onClick doesn't double-cycle   ← real bug fix, keep it
```

**KokonutUI `card-stack.tsx`** — fan-out on tap:
```
CARD_WIDTH 320, CARD_OVERLAP 240
collapsed pose: x = i×10 - (n-1)×5, y = i×2, rotate = i×1.5°
expanded  pose: x = i×(320-240) - totalW/2 + 160, y = 0, rotate = i×5 - (n-1)×2.5
transition { type:'spring', stiffness: 220, damping: 28, mass: 1, delay: expanded ? i×0.04 : 0 }  // ζ = 0.94
card: rounded-2xl p-6, bg-white/60 dark:bg-neutral-900/60, border white/20 dark:neutral-800/40,
      backdrop-blur-xl backdrop-saturate-150,
      shadow 0 8px 20px rgb(0,0,0,0.3) → hover 0 12px 40px rgb(0,0,0,0.4)
      transition-[border-color,box-shadow] 300ms ease-out, transform-gpu
respects useReducedMotion() → rotate forced to 0, transition { duration: 0.2, ease:'easeOut' }
```
The **0.04 s per-card delay on expand only (0 on collapse)** is a deliberate asymmetry — opening feels
choreographed, closing feels instant. Copy that asymmetry.

**Watermelon `list-stack.tsx`** — collapsed pile → expanded list:
```
CARD_HEIGHT 60, GAP 8, COLLAPSED_OFFSET -7
expanded : y = (n-1-i) × (60+8),  z 10
collapsed: y = i × -7,            z = i × 60      ← real Z depth, perspective-[1000px] parent
transition { type:'spring', stiffness: 200, damping: 23 }   // ζ = 0.81
card: w-270px, rounded-2xl, px-3 py-3, backdrop-blur-2xl,
      shadow 0 0 2px rgba(0,0,0,0.1), 0 1px 4px rgba(0,0,0,0.15)
icon tile: 40×40 rounded-md
```

> **FLUTTER (all decks):** `PageView.builder(controller: PageController(viewportFraction: 0.85))` +
> `AnimatedBuilder(animation: controller)` reading `controller.page` to drive per-card `scale`,
> `Matrix4..rotateY`, and translate — this reproduces card-swipe exactly. Perspective 1000 →
> `Matrix4.identity()..setEntry(3, 2, 0.001)`.
> For the tap-to-fan stack: `Stack` + `AnimatedPositioned` + `AnimatedRotation`, per-child
> `Duration` offsets for the 40 ms cascade.
> For the Tinder deck: `GestureDetector(onPanUpdate/onPanEnd)` + `AnimationController`, commit when
> `details.velocity.pixelsPerSecond.dx.abs() > 500` **or** `offset.abs() > 50` — same thresholds.
> `dragSnapToOrigin` = animate back with `SpringSimulation`.
> Dot indicators: `smooth_page_indicator` package or a `Row` of `AnimatedContainer(width: active ? 20 : 8)`.

### 2.9 Marquee / infinite slider

**Magic UI `marquee`** (CSS-driven):
```
props: reverse=false, pauseOnHover=false, vertical=false, repeat=4
--duration default 20s  (Watermelon fork: slow 120s / normal 40s / fast 10s)
--gap default 1rem (Watermelon: 6px)
@keyframes marquee          { from { translateX(0) } to { translateX(calc(-100% - var(--gap))) } }
@keyframes marquee-vertical { from { translateY(0) } to { translateY(calc(-100% - var(--gap))) } }
animation: marquee var(--duration) infinite linear
pauseOnHover → group-hover:[animation-play-state:paused]
reverse      → [animation-direction:reverse]
edge fade: overlay gradients bg-gradient-to-r / -l (w-1/4) with pointer-events-none
demo card: w-64 (256px), gap-4, p-4
3D variant transform: translateX(-100px) translateY(0) translateZ(-100px)
                      rotateX(20deg) rotateY(-10deg) rotateZ(20deg); perspective 300px
```

**Motion-Primitives `infinite-slider`** (JS-driven, speed in px/s — better model):
```
gap 16, speed 100 px/s, speedOnHover?, direction 'horizontal'|'vertical', reverse
duration = (contentSize/2) / speed        ← constant velocity regardless of content length
hover: animates to the new speed over (remainingDistance / newSpeed), then re-loops
children rendered TWICE for seamless wrap
```
Speed-based (px/s) beats duration-based: add a majlis to the ticker and the scroll rate doesn't change.

> **FLUTTER:** `AnimationController(duration: computed)..repeat()` + `Transform.translate` over a
> `Row(children: [...items, ...items])` inside `ClipRect`. Compute `duration = contentWidth / speedPxPerSec`
> after a `LayoutBuilder`/`GlobalKey` measure.
> Edge fade → `ShaderMask(blendMode: BlendMode.dstIn, shaderCallback: (r) => LinearGradient(
> colors: [transparent, black, black, transparent], stops: [0, .12, .88, 1]).createShader(r))`.
> Pause on interaction → `controller.stop()` / `.repeat()`.

### 2.10 Glow, beam, spotlight, aurora surfaces

**Motion-Primitives `glow-effect.tsx`** — 6 modes, all on an `absolute inset-0` blurred layer:
```
default colors ['#FF5733','#33FF57','#3357FF','#F1C40F'], duration 5s, ease linear, repeat ∞
rotate        : conic-gradient(from 0deg at 50% 50%, …) → from 360deg
pulse         : radial-gradient(circle at 50% 50%, color 0%, transparent 100%)
                scale [1, 1.1, 1] × scaleProp, opacity [0.5, 0.8, 0.5], repeatType 'mirror'
breathe       : same radial, scale [1, 1.05, 1], repeatType 'mirror'
colorShift    : conic-gradient(from 0deg, c 0%, next 50%, c 100%), mirror
flowHorizontal: linear-gradient(to right, c, next), mirror
static        : linear-gradient(to right, …all colors)
blur presets  : softest=blur-xs(2px) soft=sm(4) medium=md(12) strong=lg(16) stronger/strongest=xl(24) none
style: willChange transform, backfaceVisibility hidden, transform-gpu, scale-[var(--scale)]
```
**`breathe` at scale [1, 1.05, 1] over 5 s mirrored** is the right register for a reverent app — slow,
almost imperceptible. `pulse` at 1.1 is too eager.

**Motion-Primitives `border-trail.tsx`** — a dot orbiting the border:
```
size 60 (px, aspect-square), transition { repeat:∞, duration: 5s, ease:'linear' }
offsetPath: rect(0 auto auto 0 round 60px)  ; animate offsetDistance '0%' → '100%'
parent mask: [mask-clip:padding-box,border-box] [mask-composite:intersect]
             [mask-image:linear-gradient(transparent,transparent),linear-gradient(#000,#000)]
```
**Magic UI `border-beam.tsx`** — same, gradient-tailed:
```
size 50, duration 6s, delay 0, borderWidth 1px, initialOffset 0, reverse false
colorFrom '#ffaa40' → colorTo '#9c40ff', bg-linear-to-l from-(--color-from) via-(--color-to) to-transparent
animate offsetDistance ['0%','100%'] (reverse: ['100%','0%']), ease linear, repeat ∞, delay: -delay
```
Negative delay = the beam starts mid-path, so stacking two beams with `delay: 0` and `delay: 3`
gives two chasing lights.

> **FLUTTER:** No `offset-path`. Use `CustomPainter`:
> `final metric = path.computeMetrics().first; final t = controller.value;`
> `final pos = metric.getTangentForOffset(metric.length * t)!.position;`
> then paint a blurred circle (or a short `metric.extractPath(d, d+beamLen)` stroked with a gradient
> `Shader`) at `pos`. `MaskFilter.blur(BlurStyle.normal, sigma)` for the glow.
> Cheaper approximation for a rotating conic glow: `Container(decoration: BoxDecoration(gradient:
> SweepGradient(colors: [...], transform: GradientRotation(2*pi*t))))` inside a `ShaderMask` that keeps
> only the 1–2 px border ring (`BlendMode.srcIn` with a rounded-rect stroke mask).
> `mask-composite: intersect` has no direct Flutter analogue — build the ring mask with
> `Path.combine(PathOperation.difference, outerRRect, innerRRect)`.

**Magic UI `magic-card.tsx`** — cursor spotlight + gradient border, two modes:
```
gradient mode: gradientSize 200px, gradientColor '#262626', gradientOpacity 0.8,
               gradientFrom '#9E7AFF', gradientTo '#FE8BBB'
   border      : radial-gradient(200px circle at Xpx Ypx, from, to, var(--color-border) 100%) border-box
   hover glow  : radial-gradient(200px circle at Xpx Ypx, gradientColor, transparent 100%)
                 opacity 0 → 100 on group-hover, transition-opacity 300ms
orb mode     : glowSize 420, glowBlur 60px, glowOpacity 0.9, glowAngle 90°,
               glowFrom '#ee4f27' → glowTo '#6b21ef', mixBlendMode dark:'screen' / light:'multiply'
   orb springs : x/y useSpring { stiffness: 250, damping: 30, mass: 0.6 }   // ζ = 0.77
                 visibility useSpring { stiffness: 300, damping: 35 }
layering: border-box gradient (z0) → bg-background inset-px (z20) → glow (z30) → content (z40)
resets on pointerout / window blur / visibilitychange
```

**Motion-Primitives `spotlight.tsx`** — size 200px, `useSpring({bounce: 0})` (critically damped, no wobble),
`radial-gradient(circle at center, stops, transparent 80%)`, `blur-xl`, `transition-opacity duration-200`.

**KokonutUI `spotlight-cards.tsx`** — the grid version, with focus-dimming (best card-grid pattern in the cluster):
```
TILT_MAX 9°   TILT_SPRING { stiffness: 300, damping: 28 }   GLOW_SPRING { stiffness: 180, damping: 22 }
rotateX = map(normY, [0,1] → [+9°, -9°]) ; rotateY = map(normX, [0,1] → [-9°, +9°])
transformPerspective: 900
dimmed siblings: animate { scale: 0.96, opacity: 0.5 }, transition { duration: 0.18, ease:'easeOut' }
card: rounded-2xl border p-6, gap-5, dark: border-white/6 bg-white/3
static accent tint : radial-gradient(ellipse at 20% 20%, {color}14, transparent 65%)   ← alpha 0x14 = 8%
hover glow layer   : radial-gradient(ellipse at 20% 20%, {color}2e, transparent 65%)   ← alpha 0x2e = 18%
shimmer sweep      : w-[55%] -skew-x-12 gradient via-white/4.5, -translate-x-full →
                     group-hover:translate-x-[280%], duration 700ms ease-out
icon badge         : 40×40 rounded-xl, background {color}18 (9%), boxShadow inset 0 0 0 1px {color}30 (19%)
                     icon size 17, strokeWidth 1.9
accent bottom line : h-[2px] w-0 → group-hover:w-full, duration 500ms,
                     linear-gradient(to right, {color}80, transparent)
title: 14px semibold tracking-tight  |  body: 12.5px leading-relaxed, dark:text-white/40
eyebrow: 10px uppercase, tracking-[0.22em], semibold
page bg dark: #06060f
```
**Every technique here transfers to a dark theme unchanged.** The `{color}14 / {color}18 / {color}2e / {color}30 / {color}80`
alpha ladder (8% / 9% / 18% / 19% / 50%) is a ready-made accent system: swap `{color}` for `#c8102e`.

> **FLUTTER:** Tilt = `Matrix4.identity()..setEntry(3,2,1/900)..rotateX(rx)..rotateY(ry)` — but on mobile
> there is no cursor. Two options: (a) drive `normX/normY` from the **accelerometer** (`sensors_plus`,
> `accelerometerEvents`) for a parallax tilt that follows how the phone is held — this is a genuinely
> premium touch and works beautifully on a dark surface with a silver logo; (b) drive it from
> `onPanUpdate` while the user drags a card.
> Focus-dim = `AnimatedOpacity(opacity: dimmed ? 0.5 : 1, duration: 180.ms)` + `AnimatedScale(0.96)`.
> Glow layers = `Container(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(-0.6,-0.6),
> radius: 0.9, colors: [accent.withOpacity(0.18), Colors.transparent], stops: [0, 0.65])))`.
> Shimmer sweep = `Transform(transform: Matrix4.skewX(-0.21))` + `AnimatedPositioned` or a `ShaderMask`.

**Magic UI ambient effects (keyframes verbatim from `globals.css`):**
```css
--animate-meteor : meteor 5s linear infinite;
@keyframes meteor { 0%{transform:rotate(var(--angle)) translateX(0); opacity:1}
                    70%{opacity:1}
                    100%{transform:rotate(var(--angle)) translateX(-500px); opacity:0} }
/* Meteors props: number 20, minDelay .2s, maxDelay 1.2s, minDuration 2s, maxDuration 10s, angle 215deg
   head: 2px dot bg-zinc-500, shadow 0 0 0 1px #ffffff10; tail: h-px w-12.5 (50px) gradient-to-r */

--animate-ripple : ripple var(--duration,2s) ease calc(var(--i,0)*0.2s) infinite;
@keyframes ripple { 0%,100%{transform:translate(-50%,-50%) scale(1)} 50%{transform:translate(-50%,-50%) scale(0.9)} }
/* Ripple props: mainCircleSize 210px, mainCircleOpacity 0.24, numCircles 8
   ring i: size = 210 + i*70 px, opacity = 0.24 - i*0.03, animationDelay = i*0.06s, border 1px solid var(--foreground)
   container mask: linear-gradient(to bottom, white, transparent) */

--animate-rippling : rippling var(--duration,0.6s) ease-out;
@keyframes rippling { 0%{opacity:1} 100%{transform:scale(2); opacity:0} }      /* button tap ripple */

--animate-pulse : pulse var(--duration) ease-out infinite;
@keyframes pulse { 0%,100%{box-shadow:0 0 0 0 var(--pulse-color)} 50%{box-shadow:0 0 0 var(--distance) var(--pulse-color)} }

--animate-aurora : aurora 8s ease-in-out infinite alternate;
@keyframes aurora { 0%{background-position:0% 50%;   transform:rotate(-5deg) scale(0.9)}
                    25%{background-position:50% 100%; transform:rotate(5deg)  scale(1.1)}
                    50%{background-position:100% 50%; transform:rotate(-3deg) scale(0.95)}
                    75%{background-position:50% 0%;   transform:rotate(3deg)  scale(1.05)}
                    100%{background-position:0% 50%;  transform:rotate(-5deg) scale(0.9)} }
/* AuroraText: colors ['#FF0080','#7928CA','#0070F3','#38bdf8'], linear-gradient(135deg, …, colors[0]),
   background-size 200% auto, animationDuration = 10/speed seconds, bg-clip-text */

--animate-shine : shine var(--duration) infinite linear;
@keyframes shine { 0%{background-position:0% 0%} 50%{background-position:100% 100%} to{background-position:0% 0%} }
/* ShineBorder: borderWidth 1px, duration 14s, shineColor '#000000'|string[],
   radial-gradient(transparent,transparent,COLOR,transparent,transparent), background-size 300% 300%,
   mask: linear-gradient(#fff 0 0) content-box, linear-gradient(#fff 0 0); mask-composite: exclude; padding: var(--border-width) */

--animate-orbit : orbit calc(var(--duration)*1s) linear infinite;
@keyframes orbit { 0%{transform:rotate(A deg) translateY(R px) rotate(-A deg)}
                   100%{transform:rotate(A+360 deg) translateY(R px) rotate(-A-360 deg)} }

--animate-rainbow    : rainbow var(--speed,2s) infinite linear;   /* bg-position 0% → 200% */
--animate-line-shadow: line-shadow 15s linear infinite;           /* bg-position 0 0 → 100% -100% */
--animate-gradient   : gradient 8s linear infinite;               /* to { background-position: var(--bg-size,300%) 0 } */
--animate-blink-cursor: blink-cursor 1.2s step-end infinite;      /* 0-49% opacity 1, 50-100% opacity 0 */
--animate-ping       : ping 1s cubic-bezier(0,0,0.2,1) infinite;  /* 75%,100% { scale(2); opacity 0 } */
--animate-spin-around: spin-around calc(var(--speed)*2) infinite linear;
--animate-shimmer-slide: shimmer-slide var(--speed) ease-in-out infinite alternate;  /* translate(calc(100cqw - 100%),0) */
```
> **FLUTTER:** Meteors / Ripple / Particles / Flow Field / Beams → **one `CustomPainter` + `Ticker`**
> (`SingleTickerProviderStateMixin` + `AnimationController..repeat()`), `RepaintBoundary` around it.
> Ripple rings are trivial: `canvas.drawCircle(center, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 1
> ..color = fg.withOpacity(0.24 - i*0.03))` with `r = (210 + i*70)/2 * scaleAnim`.
> Aurora gradient text → `ShaderMask` with a `LinearGradient` whose `transform: GradientRotation(...)` and
> `begin/end` animate; 8 s `Curves.easeInOut` with `reverse: true` on the controller (= CSS `alternate`).
> Blink cursor → `AnimatedOpacity` stepped, or `Curves.threshold`.

**KokonutUI `beams-background.tsx`** — full canvas spec (drifting light shafts; closest thing in the cluster to
"cinematic mournful ambience"):
```
MINIMUM_BEAMS 20 → totalBeams 30
beam: angle -35° ± 10°, width 30–90px (100–200 on reset), length = height × 2.5,
      speed 0.6–1.8 px/frame (0.5–0.9 on reset), opacity 0.12–0.28 (0.2–0.3 on reset),
      pulse phase random 0–2π, pulseSpeed 0.02–0.05 rad/frame
hue: dark base 190 + range 70 ; light base 210 + range 50
     (reset spreads hue evenly: hueBase + index*hueRange/totalBeams)
saturation dark 85% / light 75% ; lightness dark 65% / light 45%
gradient stops along beam length: 0→alpha 0, 0.1→0.5α, 0.4→α, 0.6→α, 0.9→0.5α, 1→0
opacity multiplier by intensity: subtle 0.7 / medium 0.85 / strong 1.0
ctx.filter = 'blur(35px)' during draw; canvas element also style filter blur(15px)
overlay: backdropFilter blur(50px), opacity animates [0.05, 0.15, 0.05] over 10s easeInOut, repeat ∞
beams reset when beam.y + beam.length < -100; spawn columns = index % 3 across width/3
page bg dark: neutral-950 (#0a0a0a)
```
For our app, change `hueBase` from 190 (cyan) to **~350–355** (deep crimson) with `saturation 55–65%`,
`lightness 30–38%` so the beams read as dim red light through smoke, not neon.
> **FLUTTER:** `CustomPainter` drawing 20–30 rotated `Rect`s filled with `ui.Gradient.linear` and
> `Paint()..maskFilter = MaskFilter.blur(BlurStyle.normal, 18)` (Flutter sigma ≈ CSS px/2 here — the CSS
> stacks 35 + 15 px of blur). **Do NOT stack a `BackdropFilter(blur 50)` on top on mobile** — that is a
> full-screen `saveLayer` every frame and will cost you 6–10 ms. Instead bake the soft haze into the
> painter, or use a static pre-blurred PNG + a slow `Opacity` breathe (10 s, 0.05↔0.15).
> Consider a `FragmentShader` (`.frag` via `flutter_shaders`) if you want this at 60 fps on low-end Androids.

**KokonutUI `background-paths.tsx`** — 12 primary + 15 secondary flowing SVG bezier paths:
```
primary  : amplitude 150, 10 segments, opacity 0.15 + i×0.02, strokeWidth 4 + i×0.3,   duration 25s
secondary: amplitude 100,  8 segments, opacity 0.12 + i×0.015, strokeWidth 3 + i×0.25, duration 20s
accent   : amplitude 60,   6 segments
path from (2400, 800) to (-2400, -800 + i×25); eased = 1-(1-p)²; amplitudeFactor = 1 - eased×0.3
waves: sin(p·π·3 + φ)·0.7A·f + cos(p·π·4 + φ)·0.3A·f + sin(p·π·2 + φ)·0.2A·f ; φ = i×0.2
bezier tension 0.4
```
> **FLUTTER:** Reproduce with `CustomPainter` + `Path.cubicTo` using the same formula, animate
> `pathMetric` dash offset or simply `Transform.translate` the whole layer very slowly. Alternatively export
> as a **Rive** or **Lottie** file if the art is fixed — cheaper and lets a designer own it.

### 2.11 Progressive blur (bottom-of-list fade)

**Motion-Primitives `progressive-blur.tsx`**
```
direction: 'top'|'right'|'bottom'|'left' → gradient angle 0/90/180/270 deg ; default 'bottom'
blurLayers 8 (min 2), blurIntensity 0.25
segmentSize = 1 / (blurLayers + 1)
layer i: mask = linear-gradient(angle, rgba(255,255,255,0) at i*seg,
                                       rgba(255,255,255,1) at (i+1)*seg,
                                       rgba(255,255,255,1) at (i+2)*seg,
                                       rgba(255,255,255,0) at (i+3)*seg)
         backdropFilter = blur(i * 0.25 px)      ← layer 0 = 0px … layer 7 = 1.75px
```
Eight overlapping 1-px-ish blurs stacked = a true blur *gradient*, not a fade. Extremely elegant.
> **FLUTTER:** 8 stacked `BackdropFilter`s is too expensive on mobile. Two viable substitutes:
> (a) a single `ShaderMask(blendMode: BlendMode.dstIn)` gradient fade over the list (no blur — 90 % of the
> perceived effect for 0 % of the cost); (b) 3 `BackdropFilter` layers at sigma 1 / 2.5 / 5 each clipped
> to its own band with `ClipRect` + `ShaderMask`. Use (a) by default, (b) only over the sticky bottom bar.

### 2.12 Notification / toast / list-in animations

**Magic UI `animated-list.tsx`** — the notification-feed pattern:
```
item: initial { scale: 0, opacity: 0 }
      animate { scale: 1, opacity: 1, originY: 0 }
      exit    { scale: 0, opacity: 0 }
      transition { type:'spring', stiffness: 350, damping: 40 }   // ζ = 1.07, no overshoot
      + layout (siblings reflow smoothly)
list: delay 1000ms between items; renders slice(0, index+1).reverse() ⇒ newest on top
container: flex-col items-center gap-4
```

**Watermelon `notification-list.tsx`** — collapsed pile → expanded list on hover:
```
transition { type:'spring', stiffness: 300, damping: 26 }         // ζ = 0.75
card i: collapsed { marginTop: i===0 ? 0 : -44, scaleX: 1 - i*0.05 }
        expanded  { marginTop: i===0 ? 0 : 4,   scaleX: 1 }
zIndex = n - i
label crossfade (2 texts in one grid cell, row/col 1):
  "Notifications" collapsed {opacity 1, y 0} → expanded {opacity 0, y -16}
  "View all"      collapsed {opacity 0, y 16} → expanded {opacity 1, y 0}
  transition { duration: 0.22, ease: 'easeInOut' }
shell: rounded-3xl p-3 w-xs space-y-3; card rounded-xl px-4 py-2, hover shadow-lg transition-shadow 200ms
count chip: size-5 rounded-full bg-neutral-400, text-xs
```
`scaleX: 1 - i*0.05` on the stacked cards (each one 5 % narrower) is the whole illusion of depth.

**SmoothUI `basic-toast.tsx`**
```
initial { opacity 0, scale 0.8, x 50 } → animate { opacity 1, scale 1, x 0 }
exit    { opacity 0, scale 0.8, x 50, transition { duration: 0.15 } }
transition { type:'spring', bounce: 0.1, duration: 0.25 }
default duration 3000ms; position fixed top-4 right-4, w-80, rounded-lg border p-4 shadow-lg, gap-3
types: success emerald-500 / error red-500 / warning amber-500 / info blue-500
       dark surfaces: border-{c}-900 bg-{c}-950
portal to document.body; reduced-motion → opacity only
```

**Watermelon `inline-toast.tsx`** — a copy-confirm bar that doubles as its own progress timer:
```
shell layout='position' spring { stiffness: 260, damping: 24 }; h-16 min-w-320px rounded-full pl-7 pr-2
progress fill: initial {x '-100%'} → animate {x '0%'}, duration = copyDuration/1000 (2s), ease linear
state swap: {opacity 0, blur(4px), scale 0.95} ↔ {opacity 1, blur(0), scale 1},
            transition { type:'spring', bounce: 0, duration: 0.4 }
button: whileHover { y: -1, scale: 1.04 }, whileTap { scale: 0.96 },
        spring { stiffness: 350, damping: 18 }
        shine: span x '-120%' → whileHover '120%', duration 0.6 easeInOut
```

> **FLUTTER:** Notification feed → `AnimatedList` / `SliverAnimatedList` with
> `SizeTransition` + `ScaleTransition` + `FadeTransition`, 350 ms `Curves.easeOutCubic`
> (ζ ≈ 1 means *no bounce* — do not use `elasticOut`).
> Stacked-pile → `Stack` + `AnimatedContainer(margin, transform: Matrix4.diagonal3Values(1 - i*0.05, 1, 1))`.
> Toast → `ScaffoldMessenger.showSnackBar` is too limited; use `overlay_support` or a hand-rolled
> `OverlayEntry` + `SlideTransition(begin: Offset(0.2, 0))` + `ScaleTransition(0.8→1)`, 250 ms.
> Label crossfade in one cell → `AnimatedSwitcher(layoutBuilder: (cur, prev) => Stack(children: [...prev, cur]))`.

### 2.13 QR reveal (donation screen) — Watermelon `show-qr.tsx`

```
collapsed → expanded container:
  animate { width: expanded ? 250 : 180, height: expanded ? measuredHeight : 48 }
  expanded transition  { type:'spring', bounce: 0.25, visualDuration: 0.35 }
  collapsing transition{ type:'spring', bounce: 0.15, visualDuration: 0.35 }   ← LESS bounce on the way out
  container rounded-[32px], bg #F4F4F9 / dark #1C1C1E
collapsed content: {opacity 0, blur(4px)} → {opacity 1, y 0, blur(0)} → exit {opacity 0, blur(4px)}
expanded content : opacity 0 → 1 ; exit { opacity 0, duration 0.2, easeOut }
QR panel: initial { opacity 0, y 60, scale 1.2 } → { opacity 1, y 0, scale 1 }
          220×220 box, rounded-3xl, border, p-4, QR size 200, level 'H', fg currentColor, bg transparent
"Copy → Copied" text morph: per character, layout, spring { stiffness: 200, damping: 20, delay: 0.03*i }
          initial { opacity 0, y 5,  scale 0.7 }
          exit    { opacity 0, y -5, scale 0.7 }
          AnimatePresence mode='popLayout'
copy state auto-resets after 2000ms
```
The QR arriving from **y +60 at scale 1.2** (i.e. rising *and* shrinking into place) is what sells it —
it feels like the code is being *presented*, not revealed.
> **FLUTTER:** `AnimatedContainer(width/height)` (measure the expanded height with a `GlobalKey` +
> `LayoutBuilder`, or use `AnimatedSize`). Error-correction level H is what lets you overlay a logo in the
> centre — `qr_flutter` package: `QrImageView(data: upiUrl, errorCorrectionLevel: QrErrorCorrectLevel.H,
> embeddedImage: AssetImage('assets/alam.png'), embeddedImageStyle: QrEmbeddedImageStyle(size: Size(44,44)))`.
> Per-character morph → `AnimatedSwitcher` per glyph in a `Row`, 30 ms cascade.

### 2.14 Hold-to-confirm — KokonutUI `hold-button.tsx`

```
holdDuration 3000ms default
onHoldStart: controls.set({width:'0%'}); controls.start({width:'100%', transition:{duration: hold/1000, ease:'linear'}})
onHoldEnd  : controls.stop(); controls.start({width:'0%', transition:{duration: 0.1}})
handlers: onMouseDown/Up/Leave + onTouchStart/End/Cancel   ← all six, or it sticks
fill layer: absolute top-0 left-0 h-full, bg-{color}-200/30
button: min-w-40 (160px), touch-none, overflow-hidden
label swaps "Hold me" ⇄ "Release"
```
> **FLUTTER:** `GestureDetector(onTapDown: () => c.forward(), onTapUp/onTapCancel: () => c.animateTo(0, duration: 100.ms))`
> + `AnimatedBuilder` painting a `FractionallySizedBox(widthFactor: c.value)`. Add
> `HapticFeedback.selectionClick()` at 25/50/75 % and `HapticFeedback.heavyImpact()` on completion.
> Use for **destructive admin actions** (delete a majlis, reject an application).

### 2.15 3D card flip — KokonutUI `card-flip.tsx`

```
container: h-320px max-w-280px, perspective 2000px
inner: [transform-style:preserve-3d], transition-[transform] duration-500 ease-[cubic-bezier(0.77,0,0.175,1)]
       isFlipped ? rotateY(180deg) : rotateY(0deg)   |  motion-reduce:transition-none
faces: [backface-visibility:hidden]; front rotateY(0), back rotateY(180deg); both absolute inset-0
front: rounded-2xl, bg-zinc-900, border zinc-800/50, gradient-to-b from-zinc-900 to-black
back features list: transform translateX(-10px → 0), opacity 0 → 1,
       transition-[transform,opacity] duration-300 ease-[cubic-bezier(0.23,1,0.32,1)]
       transitionDelay = index*50 + 150 ms
title lift on hover: translate-y-[-4px], duration 500 ease-out-expo; subtitle delay 50ms
ambient rings (10×): 50×50 rounded-[140px], animate 'scale' 3s linear infinite (2s on hover),
       animationDelay = i*0.3s
@keyframes scale { 0%   { scale(2);                 opacity 0; box-shadow 0 0 50px rgba(255,165,0,0.5) }
                   50%  { translate(0,-5px) scale(1); opacity 1; box-shadow 0 8px 20px rgba(255,165,0,0.5) }
                   100% { translate(0, 5px) scale(0.1); opacity 0; box-shadow 0 10px 20px rgba(255,165,0,0) } }
CTA: hover:scale-[1.02] active:scale-[0.98], transition duration-300
```
`cubic-bezier(0.77, 0, 0.175, 1)` = "ease-in-out-quart" — slow, weighty, ceremonial. Right for a flip.
> **FLUTTER:** `AnimationController(500ms)` + `Transform(transform: Matrix4.identity()..setEntry(3,2,0.0005)
> ..rotateY(pi * t), alignment: Alignment.center)`; swap `child` when `t > 0.5` and counter-rotate the back
> face by `pi` (Flutter has no `backface-visibility`). Curve: `Cubic(0.77, 0, 0.175, 1)`.
> The 10 ascending glow rings = `CustomPainter` with `i*0.3s` phase offsets.

### 2.16 Dock / expanding toolbar / dynamic island

**Motion-Primitives `dock.tsx`**
```
DOCK_HEIGHT 128, DEFAULT_PANEL_HEIGHT 64, DEFAULT_MAGNIFICATION 80, DEFAULT_DISTANCE 150
spring default { mass: 0.1, stiffness: 150, damping: 12 }     // ζ = 0.49, springy
item width = map(mouseDistance, [-150, 0, +150] → [40, 80, 40]) then useSpring
maxHeight = max(128, magnification + magnification/2 + 4)
panel: rounded-2xl px-4 gap-4, dark bg-neutral-900
label: absolute -top-6, opacity 0→1 + y 0→-10, duration 0.2, rounded-md px-2 py-0.5 text-xs, x:'-50%'
icon width = itemWidth / 2
```
Mouse-distance magnification is desktop-only, but the **item 40 → 80 px growth with a springy ζ 0.49**
is exactly right for a *tapped* bottom-nav item.

**KokonutUI `toolbar.tsx`** — icon-only → icon+label pill (the pattern for our bottom nav):
```
transition = { type:'spring', bounce: 0, duration: 0.4 }
button: initial { gap: 0, paddingLeft: '.5rem', paddingRight: '.5rem' }
        animate(isSelected) { gap: isSelected ? '.5rem' : 0,
                              paddingLeft/Right: isSelected ? '1rem' : '.5rem' }
label span: { width: 0, opacity: 0 } → { width: 'auto', opacity: 1 } → exit { width: 0, opacity: 0 }
selected: rounded-lg bg-[#1F9CFE] text-white ; else text-muted-foreground hover:bg-muted
notification pill: {opacity 0, y 10} → {opacity 1, y -10} → exit {opacity 0, y -20}, duration 0.3
underline: scaleX 0 → 1 with x '-50%' → '0%', duration 0.2 easeOut ; exit scaleX 1 → 0, x '50%', easeIn
container: rounded-xl border p-2 gap-3, transition-all 200ms
toggle button: whileHover scale 1.02, whileTap scale 0.98
```

**Watermelon `scroll-island.tsx`** — Dynamic-Island-style floating progress pill:
```
MotionConfig { type:'spring', bounce: 0.2, duration: 0.7 }
pill: animate { width: isOpen ? 400 : 240, height: measured, borderRadius: isOpen ? 24 : 32 }
      bg-neutral-900, border white/10, shadow-2xl, header h-13 (52px), px-4
progress ring: 28×28 rounded-full, background conic-gradient(white {p}%, #333 0),
               inner mask: absolute inset-[2.5px] rounded-full bg-black    ← 2.5px ring thickness
chevron: animate rotate isOpen ? 180 : 0
percentage chip: rounded-full bg-zinc-800 px-2.5, tabular-nums, font-bold
list panel: opacity 0 → 1 ; max-h-[60vh] overflow-y-auto ; divider mx-2 h-px bg-white/5
            items: rounded-xl py-2 text-sm, text-zinc-400 → hover:text-white
scrim: fixed inset-0 bg-black/40 backdrop-blur-sm
section flash on jump: @keyframes flash { 0%,100%{transparent} 50%{rgba(255,255,255,0.05)} }
                       animation: flash 0.6s ease-in-out 3   ← 3 pulses, then stops
```
The **conic-gradient ring + 2.5 px inner mask** is the cheapest possible circular progress indicator.
`animation: flash 0.6s ease-in-out 3` (a *finite* 3-pulse highlight of the jumped-to section) is a lovely,
under-used affordance.
> **FLUTTER:** Pill = `AnimatedContainer(width, height, borderRadius)` 700 ms with
> `Curves.easeOutCubic` (bounce 0.2 ≈ mild overshoot → `Curves.easeOutBack` with a small factor).
> Conic ring = `SweepGradient(colors: [white, white, grey, grey], stops: [0, p, p, 1])` in a
> `Container` + an inner `Container(margin: EdgeInsets.all(2.5), color: black, shape: circle)`.
> Or `CircularProgressIndicator(value: p, strokeWidth: 2.5, strokeCap: StrokeCap.round)`.
> Flash = `TweenSequence` repeated exactly 3× via `controller.repeat(count: 3)` (Flutter 3.13+) or a manual counter.

### 2.17 Panels / route-level transitions

**Motion-Primitives `transition-panel.tsx`** — a 15-line primitive worth internalising:
```
<AnimatePresence initial={false} mode='popLayout' custom={direction}>
  <motion.div key={activeIndex} variants={{enter, center, exit}}
              initial='enter' animate='center' exit='exit' transition={…} />
</AnimatePresence>
```
Direction-aware panel swapping with zero state machinery.
> **FLUTTER:** `AnimatedSwitcher(duration, transitionBuilder: (child, anim) => SlideTransition(
> position: Tween(begin: Offset(dir.toDouble(), 0), end: Offset.zero).animate(anim), child: FadeTransition(...)))`
> keyed on `ValueKey(activeIndex)`. `mode: 'popLayout'` ≈ Flutter's default (out and in overlap).
> For real routes use `PageRouteBuilder` + `SharedAxisTransition` from the `animations` package
> (Material shared-axis X/Y/Z = SmoothUI's `shared-axis-x/y/z`).

**SmoothUI shader transitions (20 components)** — aperture-blur, chroma-blur, organic-merge (soft-min SDF),
prism-sweep, radial-circles, sdf-blob, sdf-circle, warped-circle, and shader-reveal ×8
(circle / luma / noise / planetary / push / stripes / wipe / zoom). All are WebGL fragment shaders wrapping
a persistent canvas that swaps content behind the effect.
> **FLUTTER:** **Possible** but effortful: Flutter 3.7+ supports GLSL fragment shaders
> (`FragmentProgram.fromAsset('shaders/reveal.frag')`, `ShaderMask`/`CustomPainter` + `flutter_shaders`'
> `AnimatedSampler` to sample the outgoing frame). Impeller (default on iOS, and on Android since 3.27)
> handles these well. **Recommendation for us: skip.** A `sdf-circle` reveal is achievable far more cheaply
> with `ClipPath` + a `CustomClipper<Path>` growing a circle from the tap point — which is also exactly
> what Magic UI's Theme Toggler does with `clip-path` and the View Transitions API.

### 2.18 Misc primitives worth stealing verbatim

| Component | Values |
|---|---|
| MP `tilt.tsx` | `rotationFactor 15°`, `perspective(1000px)`, rotateX/Y mapped from pointer `[-0.5, 0.5]`, `useSpring`. **FLUTTER:** `Matrix4..setEntry(3,2,0.001)`. |
| MP `magnetic.tsx` | `SPRING_CONFIG { stiffness: 26.7, damping: 4.1, mass: 0.2 }` (ζ ≈ 0.89, very slow/floaty), `intensity 0.6`, `range 100px`, falloff `scale = 1 - dist/range`. Desktop-only concept. |
| MP `in-view.tsx` | `useInView(viewOptions)` + hidden/visible variants + `once`. **FLUTTER:** `visibility_detector` package, or `SliverVisibility` + a `bool` latch. |
| MP `scroll-progress.tsx` | Scroll-linked progress bar. **FLUTTER:** `ScrollController` + `AnimatedBuilder`, or `NotificationListener<ScrollUpdateNotification>`. |
| MP `text-scramble.tsx` | `duration 0.8s`, `speed 0.04s` (25 fps tick), charset `A-Za-z0-9`; reveal front-to-back as `progress*len > i`. |
| MP `text-roll.tsx` | Per-letter 3D roll: `duration 0.5`, `enterDelay = i*0.1`, `exitDelay = i*0.1 + 0.2`, `rotateX 0→90` / `90→0`, `perspective 10000px`, transform-origin `50% 25%` (enter) and `50% 100%` (exit), `ease easeIn`. |
| MP `text-loop.tsx` | `interval 2s`, `transition { duration: 0.3 }`, variants `{y 20, opacity 0} → {y 0, opacity 1} → {y -20, opacity 0}`, `AnimatePresence mode='popLayout'`. **Perfect for a rotating Urdu/English/Roman-Urdu greeting.** |
| MP `spinning-text.tsx` | `duration 10s` linear ∞, `radius 5ch`, `fontSize 1rem`; per-letter `rotate(360deg/total × i) translateY(-radius ch)`. **FLUTTER:** per-letter `Transform.rotate` inside a `Stack`, or `CustomPainter` text-on-path. |
| MP `image-comparison.tsx` | Slider at 50 %, `clipPath inset(0 0 0 P%)` / `inset(0 (100-P)% 0 0)`, spring `{bounce:0, duration:0}` (instant follow), handle `w-1 cursor-ew-resize`, touch + mouse. **FLUTTER:** `ClipRect(clipper: …)` + `GestureDetector(onHorizontalDragUpdate)`. |
| MagicUI `animated-circular-progress-bar` | `--circle-size: 100px`, container `size-40` text-2xl semibold, `transition: all var(--transition-length) ease var(--delay)`, `--delay: 0s`; two arcs with a gap, `rotate(1turn - 90deg - gap…) scaleY(-1)`. |
| MagicUI `avatar-circles` | 40×40 (`h-10 w-10`), `rounded-full`, `border-2 border-white dark:border-gray-800`, overlap `-space-x-4` (−16px), `rtl:space-x-reverse` ← **already RTL-aware**; overflow chip `+N` on `bg-black dark:bg-white`, `text-xs font-medium`. |
| MagicUI `morphing-text` | `morphTime 1.5s`, `cooldownTime 0.5s`; blur = `min(8/fraction - 8, 100)px`, opacity = `fraction^0.4`; SVG `feColorMatrix` threshold `0 0 0 255 -140` + `blur(0.6px)` to gel the two words. **FLUTTER:** the feColorMatrix threshold has no cheap equivalent — approximate with two cross-fading `ImageFiltered` texts. |
| SmoothUI `animated-avatar-group` | `maxVisible 4`, `size 40`, `overlap 0.3` (→ −12 px), spring `{bounce: 0.1, duration: 0.25}`, per-avatar `delay: i*0.03`, hover-expand → `marginLeft: 4`, `scale 1.05`; overflow chip font-size = `size*0.3` (12px); `border-2 border-background`; gated on `(hover:hover) and (pointer:fine)` — i.e. **disabled on touch**, so on mobile use tap-to-expand. |
| SmoothUI `skeleton-loader` | Two modes: bare block, or wrap children (`invisible` child preserves layout + absolute overlay). Class: `animate-pulse rounded-md bg-muted-foreground/20`, `aria-busy="true"`, `aria-live="polite"`. |
| Watermelon `skeleton` | `bg-accent animate-pulse rounded-md`. Tailwind `animate-pulse` = `opacity 1 → .5 → 1`, **2 s `cubic-bezier(0.4, 0, 0.6, 1)` infinite**. |
| Watermelon `shimmer-button` | Sweep layer `-translate-x-full → group-hover:translate-x-full`, `duration-700`, `bg-linear-to-r from-transparent via-white/20 to-transparent`; button `px-6 py-3 rounded-lg`. |
| KokonutUI `ai-text-loading` | Text cycles every `1500ms`; `initial {opacity 0, y 20}` → `{opacity 1, y 0}` → `exit {opacity 0, y -20}`, `opacity/y 0.3s`; simultaneous `backgroundPosition ['200% center','-200% center']` over **2.5 s linear ∞** on a `bg-[length:200%_100%]` gradient `from-white via-neutral-600 to-white` (dark). Text `3xl bold`, `bg-clip-text text-transparent`. |
| KokonutUI `matrix-text` | `initialDelay 200ms`, `letterAnimationDuration 500ms`, `letterInterval 100ms`; each letter flips to a random `0|1` then resolves; matrix state `color #00ff00`, `textShadow 0 2px 4px rgba(0,255,0,0.5)`; per-letter transition `duration 0.1 easeInOut`; `w-[1ch] font-mono text-4xl md:text-6xl tabular-nums`. (Recolour green → silver `#c9ced6` for us.) |

---

## PART 3 — Cross-library timing & easing cheat-sheet (all values observed, not invented)

**Durations actually used**
| Purpose | Value | Sources |
|---|---|---|
| micro state change (colour, opacity) | 150–220 ms | SmoothUI toast exit 150; Watermelon label swap 220; MP carousel nav 300 |
| accordion open/close | **200 ms ease-out** | Magic UI + Tailark `accordion-down/up` |
| standard enter/exit | 250–400 ms | SmoothUI SPRING 250; MP text segment 300; KokonutUI toolbar 400; smooth-tab panel 400 |
| card flip / ceremonial | **500 ms** `cubic-bezier(0.77,0,0.175,1)` | KokonutUI card-flip |
| shimmer sweep across a button | **700 ms ease-out** | KokonutUI spotlight-cards, Watermelon shimmer-button |
| shine sweep across a CTA | **1500 ms easeInOut** | KokonutUI smooth-drawer |
| morph text word→word | 1500 ms + 500 ms cooldown | Magic UI morphing-text |
| looping text shimmer (urgent) | 2–2.5 s linear | MP text-shimmer, SmoothUI shine-text |
| looping text shimmer (dignified) | **8 s with 40 % dwell** | Magic UI shiny-text |
| glow breathe / conic rotate | 5 s linear or mirror | MP glow-effect |
| aurora gradient drift | 8 s ease-in-out alternate | Magic UI aurora |
| shine-border orbit | 14 s linear | Magic UI shine-border |
| ambient background haze | 10 s ease-in-out | KokonutUI beams-background |
| line-shadow drift | 15 s linear | Magic UI line-shadow |
| marquee (logo/ticker) | 20 s (fast 10 / slow 120) | Magic UI, Watermelon |
| flowing background paths | 20–25 s | KokonutUI background-paths |

**Easing curves observed**
```
cubic-bezier(0.32, 0.72, 0,     1)      ← iOS/Vaul sheet + tab panel   → Flutter: Cubic(0.32,0.72,0,1)
cubic-bezier(0.77, 0,    0.175, 1)      ← ease-in-out-quart, card flip → Flutter: Cubic(0.77,0,0.175,1)
cubic-bezier(0.23, 1,    0.32,  1)      ← ease-out-quint, list items   → Flutter: Cubic(0.23,1,0.32,1)
cubic-bezier(0.16, 1,    0.3,   1)      ← ease-out-expo, pulse-ripple  → Flutter: Cubic(0.16,1,0.3,1)
cubic-bezier(0.6,  0.6,  0,     1)      ← shiny-text bg-position       → Flutter: Cubic(0.6,0.6,0,1)
cubic-bezier(0,    0,    0.2,   1)      ← ping                          → Flutter: Curves.decelerate-ish
cubic-bezier(0.4,  0,    0.6,   1)      ← Tailwind animate-pulse        → Flutter: Cubic(0.4,0,0.6,1)
linear                                   ← every loop/sweep/marquee     → Flutter: Curves.linear
```

**Spring table (with computed damping ratio ζ) — sorted from bounciest to stiffest**
| ζ | Spring | Used for | Flutter |
|---|---|---|---|
| 0.23 | `{k300, c8}` | swing-in | very bouncy — avoid for us |
| 0.25 | `{k400, c10}` | bounce-in | avoid |
| 0.43 | `{k300, c15}` | tab icon scale pop | `elasticOut`-lite |
| 0.49 | `{k150, c12, m0.1}` | dock magnify | springy |
| 0.75 | `{k300, c26}` | notification pile | `easeOutBack` small |
| 0.75 | `{k400, c30}` | tab pill indicator | `easeOutCubic` 280 ms |
| 0.77 | `{k250, c30, m0.6}` | magic-card orb follow | |
| 0.81 | `{k200, c23}` | list-stack expand | |
| 0.83 | `{k330, c30}` | card-swipe deck | |
| 0.84 | `{k280, c25, m0.8}` | fluid-tabs pill | |
| 0.84 | `{k320, c30}` | photo-stack | |
| 0.94 | `{k220, c28, m1}` | card-stack fan | near-critical |
| 0.95 | `{k90,  c18}` | MP carousel | |
| 0.97 | `{k300, c30, m0.8}` | smooth-drawer sheet | |
| 0.98 | `{k280, c18, m0.3}` | sliding-number digit | |
| 1.07 | `{k350, c40}` | animated-list item | **no overshoot** |
| 3.00 | `{k100, c60}` | number ticker | heavily damped — money |

**Rule for our app:** the brand is *reverent, mournful, dignified*. Stay in **ζ 0.85–1.1** everywhere.
Reserve ζ < 0.8 for one or two joyful moments only (e.g. successful membership approval).

---

## PART 4 — Dark-theme token intelligence (validated against our palette)

**Magic UI dark tokens (oklch)** — remarkably close to our brief:
```
--background oklch(0.145 0 0)    ≈ #0a0a0a     ← our #0b0b0b base ✓
--card       oklch(0.205 0 0)    ≈ #171717     ← our #171717 cards ✓ (exact)
--secondary / --muted / --accent oklch(0.269 0 0) ≈ #202020
--muted-foreground oklch(0.708 0 0) ≈ #b5b5b5   ← "silver" secondary text
--foreground oklch(0.985 0 0)    ≈ #fafafa
--border     oklch(1 0 0 / 10%)   = white @ 10 %
--input      oklch(1 0 0 / 15%)   = white @ 15 %
--ring       oklch(0.556 0 0)    ≈ #7d7d7d
--surface    oklch(0.2 0 0)      ≈ #161616
--radius 0.625rem = 10px  → sm 6 / md 8 / lg 10 / xl 14
```
**Tailark `dusk` (dark) theme:**
```
--background zinc-950 (#09090b)
--card       color-mix(in oklab, zinc-800 55%, #000)   ≈ #17171a
--border     alpha(foreground / 7.5%)                   ← only 7.5 % white
--muted / --secondary / --accent  zinc-800 (#27272a)
--muted-foreground zinc-400 (#a1a1aa)
--primary white on --primary-foreground zinc-950
--radius 0.5rem (8px)
fonts: --font-mono 'Geist Mono' / 'Fira Code'; --font-serif 'Asar'
scrollbar: width 2px, thin, transparent thumb
```
**KokonutUI dark surfaces:** page `#06060f` (spotlight-cards) / `neutral-950` (beams);
card `bg-white/3` with `border-white/6`, hover `border-white/14`.

**Consolidated recommendation for Anjuman Gulzar-e-Qasmi (Flutter `ColorScheme.dark`):**
```dart
const base       = Color(0xFF0B0B0B);   // scaffold
const surface1   = Color(0xFF141414);   // sheets, app bar on scroll
const surface2   = Color(0xFF171717);   // cards        (matches MagicUI --card exactly)
const surface3   = Color(0xFF1F1F1F);   // elevated / pressed
const hairline   = Color(0x14FFFFFF);   // white @ 8%   ← between Tailark 7.5% and MagicUI 10%
const hairlineHi = Color(0x24FFFFFF);   // white @ 14%  ← hover/focus border (KokonutUI white/14)
const onBase     = Color(0xFFFAFAFA);
const onBaseMute = Color(0xFFB4B4B4);   // ≈ oklch(0.708) — captions, dates, metadata
const primary    = Color(0xFFC8102E);
const accent     = Color(0xFFE63946);
// accent alpha ladder, lifted verbatim from KokonutUI spotlight-cards:
const accent08 = Color(0x14C8102E); // 8%  – static tint on a card
const accent09 = Color(0x17C8102E); // 9%  – icon badge fill
const accent18 = Color(0x2EC8102E); // 18% – hover/press glow
const accent19 = Color(0x30C8102E); // 19% – inset 1px ring on icon badge
const accent50 = Color(0x80C8102E); // 50% – accent underline gradient start
```
Radii: **8 / 10 / 12 / 16 / 24 / 32** px (observed: rounded-lg 8, -xl 12, -2xl 16, -3xl 24, drawer/pill 32,
card-swipe hero 40). Spacing scale observed everywhere: **4 / 8 / 12 / 16 / 20 / 24 / 32 / 40**.
Shadows on dark surfaces (KokonutUI card-stack, SmoothUI photo-stack):
```
rest  : 0 1px 2px rgba(0,0,0,0.06),  0 8px 20px rgba(0,0,0,0.30)
raised: 0 12px 40px rgba(0,0,0,0.40)
subtle: 0 0 2px rgba(0,0,0,0.10), 0 1px 4px rgba(0,0,0,0.15)
```
> **FLUTTER:** `BoxShadow(color: Colors.black.withOpacity(0.30), blurRadius: 20, offset: Offset(0, 8))`.
> Note CSS `box-shadow: x y blur spread` → Flutter `offset, blurRadius, spreadRadius`; CSS blur radius
> is ~2× Flutter's `blurRadius` for a visual match in some renderers — verify on device.

**Typography values observed:** eyebrow `10px, uppercase, letter-spacing 0.22em, weight 600`;
card title `14px semibold, tracking-tight`; card body `12.5px, leading-relaxed`; section heading
`22px semibold tracking-tight`; hero `5xl→7xl (48–72px) font-medium, tracking-tight, text-balance`;
`tracking-tighter` on large numerals; `tabular-nums` mandatory on every counter.
> **FLUTTER:** `letterSpacing` is in **logical pixels**, not `em` — `0.22em` at 10 px = `letterSpacing: 2.2`.
> `text-balance` has no Flutter equivalent; approximate by constraining `maxWidth` and using `textAlign: center`.
> `tabular-nums` = `fontFeatures: [FontFeature.tabularFigures()]`.

---

## PART 5 — Things in this cluster that CANNOT reasonably be done in Flutter

| Technique | Where | Verdict / closest Flutter alternative |
|---|---|---|
| SVG `feDisplacementMap` refraction ("Liquid Glass") | KokonutUI Liquid Glass | **No.** Flutter has no SVG filter pipeline. Closest: `BackdropFilter(blur)` + a layered specular gradient + a hand-written `FragmentShader` doing UV displacement. High effort, moderate payoff. Skip. |
| `feColorMatrix` threshold gooey merge | Magic UI Morphing Text, SmoothUI gooey-popover | **No direct equivalent.** Approximate with two cross-fading `ImageFiltered` layers; the gooey "sticking" will be lost. |
| `mask-composite: intersect / exclude` | MP border-trail, Magic UI shine-border/border-beam | **No.** Build the ring with `Path.combine(PathOperation.difference, outer, inner)` in a `CustomPainter`. |
| CSS `offset-path` / `offsetDistance` | border-trail, border-beam | **No property**, but exactly reproducible with `PathMetric.getTangentForOffset()`. Easy. |
| WebGL shader page transitions (20 SmoothUI components) | shader-reveal family | **Technically possible** via `FragmentProgram` + `AnimatedSampler` (needs Impeller). **Recommend skipping** — use `ClipPath` circular reveal or `animations` package `SharedAxisTransition` instead. |
| View Transitions API + animated clip-path star/polygon | Magic UI Theme Toggler | No View Transitions API, but `ClipPath` + a custom `CircleClipper`/`StarClipper` animated over a screenshot (`RepaintBoundary.toImage`) reproduces it well. |
| `mix-blend-mode: screen` over live content | Magic UI magic-card orb | Partially: `BlendMode.screen` works in `CustomPainter`/`ColorFiltered`, but forces a `saveLayer` — costly full-screen. Fake it with an additive `RadialGradient` at low opacity. |
| `backdrop-filter` stacked 8 deep | MP progressive-blur | Possible but a frame-killer on mid-range Android. Use a `ShaderMask` opacity fade instead. |
| Cursor-driven effects (spotlight, magnetic, tilt-on-hover, dock magnification, smooth-cursor) | many | **N/A on mobile.** Re-target to: accelerometer parallax (`sensors_plus`), `onPanUpdate` drag-tilt, or long-press. |
| `container query` units (`100cqw` in shimmer-slide) | Magic UI shimmer-button | Use `LayoutBuilder` to get the actual width. |
| Per-character animation of Urdu / Arabic script | any per-char text effect | **Hard constraint — do not do it.** Splitting a `String` per rune destroys Arabic contextual shaping. Animate per **word** or per **line** for Urdu; per-character only for Latin/Roman-Urdu. |

---

## Direct applications to Anjuman Gulzar-e-Qasmi

1. **Splash → app reveal.** Silver Alam logo painted with the **SmoothUI `shine-text` shader** recipe
   (`linear-gradient(110deg, base 40%, silver 50%, base 60%)`, `background-size 250% 100%`,
   `backgroundPositionX 150% → -150%`) — but timed with Magic UI's **8 s / 40 % dwell** envelope so the
   sweep happens *once*, slowly, then rests. Behind it, the **KokonutUI beams-background** canvas with
   `hueBase` retuned from 190 → **352**, saturation 60 %, lightness 34 %, 20 beams, angle −35°.
   **FLUTTER:** `ShaderMask` on the logo `SvgPicture`/`Image`; beams in one `CustomPainter` + `Ticker`
   inside a `RepaintBoundary`; cross-fade to the shell with `FadeTransition` 400 ms `Curves.easeOutCubic`.
   Cap the whole splash at ~1.8 s.

2. **Onboarding (3–4 screens).** `PageView` with the **Watermelon `card-swipe`** rotation model:
   per-page `rotateY` mapped from `controller.page` across `[+90°, 0°, −90°]` with `perspective 1000`
   (`Matrix4..setEntry(3,2,0.001)`), card `rounded-[32px]`, `border 1.6px @ 8% white`, icon tile
   `80×80 rounded-[20px]`. Commit thresholds `50 px` or `500 px/s`. Dots: `AnimatedContainer`
   `width 8 → 20`, 200 ms. **FLUTTER:** `PageView` + `AnimatedBuilder`; `smooth_page_indicator`.

3. **Language picker (Urdu / English / Roman Urdu).** **Watermelon `fluid-tabs`** as a full-width
   segmented control: pill indicator via `AnimatedAlign` + `AnimatedContainer` with
   `LinearGradient(topCenter→bottomCenter, [#1f1f1f, #131313])` and a 1.6 px `#C8102E @ 30%` border;
   label gets the **blur 0 → 4 → 0 pulse** (300 ms, `Curves.easeOut`) as it activates. Spring
   `{k280, c25, m0.8}` → in Flutter, 260 ms `Curves.easeOutCubic`.
   Pair with **MP `text-loop`** (interval 2 s, `y +20 → 0 → −20`, 300 ms) on the greeting above it so it
   cycles "السلام علیکم / As-salamu alaykum / Assalamu Alaikum" while the user chooses.

4. **Login / Register.** Field focus → **MP `border-trail`** on the focused `TextField`: one 60 px dot
   travelling the rounded-rect path (`PathMetric.getTangentForOffset`) in `#e63946`, 5 s linear, only while
   focused. Validation errors use **SmoothUI form**'s pattern (animated error message, `AnimatedSize` +
   `FadeTransition`, 200 ms). Submit button = **KokonutUI smooth-drawer CTA**: `h 44`, `radius 12`,
   gradient `#c8102e → #e63946`, `shadow 0 8px 20px rgba(200,16,46,0.20)`, plus the 1.5 s shine sweep
   fired *once* on successful submit.

5. **Application-status screen.** **Watermelon `step-indicator`** + **`scroll-island`**'s conic progress
   ring (`SweepGradient` with `stops: [0, p, p, 1]`, 2.5 px thick, 28 px diameter). Status transitions
   (Submitted → Under Review → Approved) animate the ring and morph the label with the
   **`show-qr` per-character text morph** (spring `{k200,c20}`, `30 ms` per-glyph cascade).
   The approval moment is the **one place** to use a bouncy spring (ζ ≈ 0.5) + `HapticFeedback.mediumImpact()`.

6. **Home dashboard — hero counters.** Members / Majalis held / Years since 1933 rendered with
   **MP `sliding-number`** (per-digit odometer, spring `{m0.3, k280, c18}`, shortest-path ±5 rule,
   `tabular-nums`). Trigger on scroll-into-view with `visibility_detector`, `once: true`, matching
   Magic UI number-ticker's behaviour. Never overshoot — ζ ≥ 0.95.

7. **Home dashboard — quick-action grid.** **KokonutUI `spotlight-cards`** translated to touch:
   6 cards, `rounded-2xl`, `bg white/3`, `border white/6 → white/14` on press; static accent tint
   `RadialGradient(center: Alignment(-0.6,-0.6), colors: [#c8102e @8%, transparent], stops: [0, 0.65])`;
   icon badge `40×40 rounded-xl` with fill `#c8102e @9%` and `inset ring #c8102e @19%`;
   bottom accent line `h 2, width 0 → full, 500 ms` on press. Replace hover-tilt with
   **accelerometer parallax** (`sensors_plus`, ±9° via `Matrix4..setEntry(3,2,1/900)`) — subtle,
   premium, and it makes the silver Alam watermark catch the light as the phone moves.

8. **Majlis list.** Cards enter with **MP `animated-group` `blur-slide`** (`blur 4px + y 20 → 0`,
   container stagger 100 ms). Live/upcoming majlis gets **Magic UI `border-beam`**
   (`size 50, duration 6 s, colorFrom #c8102e, colorTo #e63946, borderWidth 1`) — implemented as a
   `CustomPainter` walking the RRect path. Loading state = **SmoothUI skeleton-loader**'s wrap mode
   (invisible real child preserves layout, `animate-pulse` overlay: opacity 1 → 0.5 → 1, **2 s**,
   `Cubic(0.4, 0, 0.6, 1)`) — critical because Urdu text metrics vary wildly and a fixed-size skeleton
   will jump on load.

9. **Majlis list → detail.** **MP `morphing-dialog` / Watermelon `expandable-event-card`** pattern,
   which in Flutter is exactly `Hero`: separate tags for card shell (`majlis-$id`), image
   (`majlis-img-$id`) and title (`majlis-title-$id`), with a `flightShuttleBuilder` because the title
   changes size. Route transition 350 ms; scrim `BackdropFilter(blur 8)` + `black @ 55%`; detail body
   text enters with **`delay: 100 ms`** so it lands *after* the shell settles (verbatim from Watermelon).

10. **Noha reader (Urdu RTL + Roman Urdu).** Two things:
    (a) **Verse reveal on scroll** using MP `text-effect` at **`per: 'line'`, stagger 100 ms,
    `fade-in-blur` (y 20 + blur 12 → 0), 300 ms** — line-level only, never per-character, because Urdu
    shaping breaks. `Directionality(textDirection: TextDirection.rtl)` + a Noto Nastaliq Urdu font.
    (b) **Script toggle Urdu ⇄ Roman** with the **SmoothUI `shared-axis-y`** / MP `transition-panel`
    pattern: `AnimatedSwitcher` + `SlideTransition(±0.15)` + `FadeTransition`, 300 ms
    `Cubic(0.32,0.72,0,1)`. Add MP `progressive-blur` (simplified to a single `ShaderMask` `dstIn`
    gradient, stops `[0, 0.12]`) at the top and bottom of the scroll view so verses dissolve into the
    black rather than clipping — this is the highest-impact cheap detail in the whole app.
    Optionally a **karaoke-style active-line highlight** using KokonutUI `scroll-text`'s idea:
    active line at `opacity 1.0`, neighbours `0.45`, `AnimatedDefaultTextStyle` 250 ms.

11. **Gallery.** Grid of `Hero`-tagged thumbnails → full-screen viewer (`PhotoView` / `InteractiveViewer`).
    Grid items stagger in with **Magic UI `blur-fade`** (`duration 0.4 s, offset 6 px, blur 6 px,
    delay 0.04 + i*0.05, ease easeOut`) — those are its literal defaults and they are well judged.
    For a featured-album card use **SmoothUI `photo-stack`**: resting poses
    `{s1, 0, 0} / {s0.95, x16, y12} / {s0.90, x32, y24}`, spring `{k320, c30}`, drag-to-cycle with the
    `justDragged` guard so a short drag doesn't double-advance. Shadow
    `0 1px 2px black@6% + 0 14px 32px black@14%`.

12. **Donation / QR screen.** **Watermelon `show-qr`** almost verbatim: collapsed pill `180×48`
    `radius 32` → expanded `250×measured` `radius 32`; expand spring bouncier (bounce 0.25) than collapse
    (bounce 0.15) — asymmetry is the point. QR panel arrives `{opacity 0, y +60, scale 1.2} → {1, 0, 1}`.
    Use `qr_flutter` with `QrErrorCorrectLevel.H` and the silver Alam embedded at 44×44 in the centre.
    "Copy UPI ID → Copied ✓" uses the per-character morph (`30 ms` cascade, spring `{k200, c20}`) with a
    2 000 ms auto-reset. Amount presets = **Watermelon `inline-toast`**'s progress-fill idea repurposed:
    a linear fill sweeping the button over `copyDuration` while the intent launches.

13. **Committee page.** **SmoothUI `animated-avatar-group`** for each committee's members
    (`size 40, maxVisible 4, overlap 0.3 → −12 px, border-2 in surface colour, +N chip at 12 px`) —
    but because `expandOnHover` is gated to `(hover:hover)` devices, wire it to **tap-to-expand**
    (`marginLeft −12 → 4`, `scale 1.05`, spring `{bounce 0.1, 0.25 s}`, `i*30 ms` cascade).
    Tapping a member opens a `Hero`-morphing profile card. Note MagicUI's avatar-circles already
    carries `rtl:space-x-reverse` — mirror the overlap direction under `Directionality.rtl`.

14. **Notifications / announcements.** **Watermelon `notification-list`**: collapsed pile
    (`marginTop −44`, `scaleX 1 − i*0.05`, zIndex `n − i`) that expands to `marginTop 4, scaleX 1`
    on tap, spring `{k300, c26}`; the "Notifications ⇄ View all" label crossfade in a single grid cell,
    `220 ms easeInOut`. New items arrive with **Magic UI `animated-list`**'s item spring
    `{k350, c40}` (ζ = 1.07, deliberately **no** bounce) + `layout` reflow →
    Flutter `SliverAnimatedList` + `SizeTransition` + `ScaleTransition`.
    Toasts use **SmoothUI `basic-toast`**: `{opacity 0, scale 0.8, x 50} → in`, exit 150 ms,
    auto-dismiss 3 000 ms, top-right, `w 320, radius 8, p 16`.

15. **Bottom navigation.** **KokonutUI `toolbar`**'s expanding-pill: inactive items are icon-only
    (`padding 8`, `gap 0`), the active item animates to `padding 16`, `gap 8`, and its label expands
    `width 0 → auto` with `opacity 0 → 1`, spring `{bounce 0, duration 0.4}` → Flutter
    `AnimatedContainer` + `AnimatedSize` at 320 ms `Cubic(0.32,0.72,0,1)`. Active pill fill
    `#c8102e`, icon+label `#fafafa`; inactive `#b4b4b4`. Add MP `dock`'s tap-scale
    (`40 → 80` mapped down to `1.0 → 1.12`, spring ζ ≈ 0.49) plus `HapticFeedback.selectionClick()`.

16. **Admin panel.** (a) Destructive actions use **KokonutUI `hold-button`** —
    3 000 ms linear fill, all six pointer handlers, haptics at 25/50/75/100 %.
    (b) Membership-application queue uses **MP `accordion`** (single-open, `height 0 ↔ auto` +
    `opacity`, **200 ms ease-out**, chevron `AnimatedRotation` 0.5 turns) → Flutter `AnimatedSize`.
    (c) Long content lists get **Watermelon `scroll-island`**: a floating pill showing scroll % via a
    conic ring, expanding `240 → 400 px` wide, `radius 32 → 24`, with a `black @40% + blur 4` scrim, and
    the target section flashing `white @5%` for exactly **3 pulses × 600 ms** after a jump.
    (d) Bulk-action confirmations use MP `morphing-dialog` (Hero) so admins never lose spatial context.

---

### Local artefacts from this crawl (source downloaded and read)

- `…\scratchpad\mp\*.tsx` — 33 Motion-Primitives components (complete library)
- `…\scratchpad\mg\*.tsx` — 35 Magic UI components + full `globals.css` keyframes
- `…\scratchpad\kk\*.tsx` — 25 KokonutUI components
- `…\scratchpad\sm\*.tsx` — 25 SmoothUI components
- `…\scratchpad\wm\src\*.txt` — 30 Watermelon UI registry items (extracted from registry JSON)

(Scratchpad root: `C:\Users\hp\AppData\Local\Temp\claude\c--Anjuman-App\05f8e086-aaa3-4185-9578-f6feb23be523\scratchpad`)
