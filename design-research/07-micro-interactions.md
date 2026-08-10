# Cluster 07 — Micro-Interactions (Sonner, NumberFlow, OriginKit, 21st.dev, MotionSites)

Framework-agnostic extraction of motion/design intelligence, with explicit Flutter translation.
Target app: **Anjuman Gulzar-e-Qasmi** — premium dark Flutter app (#0b0b0b base, #171717 cards, #c8102e primary, #e63946 accent, silver/white foreground).

---

## Sites covered

| URL | Status | Notes |
|---|---|---|
| https://sonner.emilkowal.ski/ | **Partially read → then fully recovered** | The marketing homepage is JS-heavy and returned almost nothing usable. Recovered full detail from `/toast`, `/styling`, `/toaster` (props table), the author's essay `emilkowal.ski/ui/building-a-toast-component`, and the raw source `github.com/emilkowalski/sonner/src/styles.css` + `src/index.tsx`. All numbers below are read, not inferred. |
| https://sonner.emilkowal.ski/toast | **Read** | toast() API + options table + defaults. |
| https://sonner.emilkowal.ski/styling | **Read** | classNames parts, `unstyled`, headless, icons. |
| https://sonner.emilkowal.ski/toaster | **Read** | Full Toaster props table with defaults. |
| https://sonner.emilkowal.ski/getting-started | **Read (thin)** | Setup only; points at /toast and /styling. |
| https://emilkowal.ski/ui/building-a-toast-component | **Read** | The design essay — stacking maths, swipe velocity, hover-gap trick, height equalisation. Highest-value single page in this cluster. |
| `raw.githubusercontent.com/emilkowalski/sonner/main/src/styles.css` | **Read** | Exact CSS custom properties, transitions, keyframes, colour ramps. |
| `raw.githubusercontent.com/emilkowalski/sonner/main/src/index.tsx` | **Read (constants block)** | Exact magic numbers. |
| https://number-flow.barvian.me/ | **Read** | Overview, props, plugins, CSS vars, limitations. |
| https://number-flow.barvian.me/vue | **Read** | Fullest prop/API table + `digits`, `NumberFlowGroup`, countdown pattern. (`/docs` and `/react` are 404 — docs are per-framework routes.) |
| `raw.githubusercontent.com/barvian/number-flow/main/packages/number-flow/src/lite.ts` | **Read** | The literal `defaultProps` timing constants. Gold. |
| `.../packages/number-flow/src/styles.ts` | **Read** | Mask gradients, digit translate maths, scaleX/counter-scaleX trick. |
| https://github.com/barvian/number-flow | **Read (thin)** | Repo metadata only; README content not in the fetched shell. |
| https://www.originkit.dev/ | **FAILED — HTTP 403** | Cloudflare/bot-block on WebFetch for `www.originkit.dev`, `originkit.dev/docs`, and `/llms.txt` (all 403/404). Recovered indirectly and completely enough via `github.com/vellum-ai/originkit` README (the official MCP plugin) + web search. Category URL scheme confirmed: `originkit.dev/category/<slug>`, component URLs `originkit.dev/components/<slug>`. |
| https://21st.dev/ | **Read** | Model, scale, contributors. |
| https://21st.dev/components | **Read** | Full category taxonomy. |
| https://21st.dev/s/toast, /s/numbers, /s/notifications | **Read** | Component name inventories + counts. |
| https://21st.dev/pricing | **Read** | Plans. |
| https://motionsites.ai/ | **Read** | Categories + template names. |
| https://motionsites.ai/mcp | **Read** | MCP offering, 500+ prompts. |
| https://motionsites.ai/academy | **Read** | Tutorial scope. |
| https://motionsites.ai/sites | **FAILED — 404** | Route does not exist. |

---

# 1. SONNER — the reference implementation of a toast stack

Everything here is a *behaviour spec*, not React code. This is the single most transferable component in the cluster.

## 1.1 The hard numbers (from `src/index.tsx` constants block)

```
VISIBLE_TOASTS_AMOUNT   = 3
VIEWPORT_OFFSET         = '24px'      // source constant
MOBILE_VIEWPORT_OFFSET  = '16px'
TOAST_LIFETIME          = 4000        // ms
TOAST_WIDTH             = 356         // px
GAP                     = 14          // px, between toasts when expanded
SWIPE_THRESHOLD         = 45          // px
TIME_BEFORE_UNMOUNT     = 200         // ms, DOM removal delay after dismiss
```
Swipe velocity threshold: **0.11 px/ms** (= **110 px/s** in Flutter units).

> ⚠️ Discrepancy worth knowing: the public docs table lists `offset` default as **`32px`** while the source constant is **`24px`**. Docs are newer. Pick one deliberately — we'll use 24 on phones with a 16 mobile floor.

## 1.2 Toaster props (authoritative table, with defaults)

| Prop | Type | Default |
|---|---|---|
| `theme` | `'light' \| 'dark' \| 'system'` | `'light'` (does **not** follow OS unless set) |
| `richColors` | boolean | `false` |
| `expand` | boolean | `false` (i.e. collapsed stack; expands on hover) |
| `visibleToasts` | number | `3` |
| `position` | 6 values | `'bottom-right'` |
| `closeButton` | boolean | `false` |
| `offset` | string \| number \| `{top,right,bottom,left}` | `'32px'` |
| `mobileOffset` | same | `'16px'` (applies < 600px) |
| `swipeDirections` | array | derived from `position` |
| `dir` | `'ltr' \| 'rtl' \| 'auto'` | `'ltr'` |
| `hotkey` | string | `⌥/alt + T` (focuses the toast region) |
| `invert` | boolean | `false` |
| `gap` | number | `14` |
| `icons` | `{success,info,warning,error,loading}` | – |
| `id` | string | – (multi-toaster targeting) |
| `toastOptions` | object | – |

## 1.3 toast() options (authoritative)

| Option | Default | Notes |
|---|---|---|
| `duration` | **4000** ms | `Infinity` = persistent |
| `description` | – | ReactNode or function returning JSX |
| `dismissible` | `true` | |
| `closeButton` | `false` | |
| `invert` | `false` | |
| `icon` | – | `null` removes the default |
| `action` | – | `{label, onClick}`; closes unless `preventDefault()` |
| `cancel` | – | secondary variant, always closes |
| `id` | – | **calling toast() again with same id UPDATES in place** |
| `unstyled` | `false` | |
| `classNames` | – | parts: `toast, title, description, actionButton, cancelButton, closeButton` |
| `onDismiss` | – | fires on close-button **or swipe** |
| `onAutoClose` | – | fires on timeout only — *these are separate callbacks; there is no unified onClose* |
| `containerAriaLabel` | `'Notifications'` | |
| `toasterId` | – | route to a specific Toaster |

Functions: `toast()`, `.success/.error/.info/.warning`, `.loading`, `.promise(p, {loading, success, error})`, `.custom(t => jsx)`, `.dismiss(id?)`, `.getActiveToasts()`, `useSonner()`.

**Promise state machine:** `loading` toast renders immediately with a spinner and `duration: Infinity` semantics until settle → swaps type+content in place (same id, same DOM node, height animates). `success`/`error` accept a *function of the resolved value*, so the final copy can quote real data ("Saved 3 majalis").

## 1.4 The stack geometry (the part that makes it feel premium)

**Collapsed state (default).** Only 3 toasts visible. Each toast behind the front one is:
- translated by `GAP × index` toward the screen edge → **14px, 28px**
- scaled down by `0.05 × index` → **1.0, 0.95, 0.90**
- forced to `height: var(--front-toast-height)` — **every stacked toast adopts the height of the frontmost toast**, so the stack reads as an even deck of cards regardless of content length. This is the detail nobody implements and it is the whole trick.

Literal CSS:
```css
[data-sonner-toast][data-expanded='false'][data-front='false'] {
  height: var(--front-toast-height);
  --scale: var(--toasts-before) * 0.05 + 1;
  --y: translateY(calc(var(--lift-amount) * var(--toasts-before)))
       scale(calc(-1 * var(--scale)));
}
--lift: 1 for top positions, -1 for bottom positions
--lift-amount: calc(var(--lift) * var(--gap))
```

**Expanded state (hover / `expand`).** Each toast's offset = `heightIndex × GAP + sum(heights of toasts before it)` — i.e. real measured heights, not a uniform pitch. Scale returns to 1.
```css
[data-expanded='true'] { --y: translateY(calc(var(--lift) * var(--offset))); }
```

**Hover-gap trick.** When expanded there are 14px voids between cards; crossing one would fire `mouseleave` and collapse the stack. Sonner paints an invisible `::after` bridge on every toast:
```css
[data-sonner-toast][data-expanded='true']::after {
  content:''; position:absolute; left:0; bottom:100%;
  width:100%; height: calc(var(--gap) + 1px);
}
```
**FLUTTER:** Flutter has no `mouseleave` problem on touch, but the equivalent matters for *tap-outside* and for a desktop/tablet build — wrap the whole stack in one `MouseRegion`/`Listener` rather than per-card regions, and pad hit areas with `Transform.translate` + `HitTestBehavior.opaque` or an outer `Padding` inside the card's `GestureDetector`.

## 1.5 Transitions & keyframes (exact)

```css
[data-sonner-toast] {
  transition: transform 400ms, opacity 400ms, height 400ms, box-shadow 200ms;
}
```
No easing is declared → CSS default **`ease` = cubic-bezier(0.25, 0.1, 0.25, 1)**.
**FLUTTER: `Curves.ease` is byte-for-byte the same cubic — `Cubic(0.25, 0.1, 0.25, 1.0)`. Use `Curves.ease` at 400ms for transform/opacity/height and 200ms for shadow.**

Enter / exit:
```css
/* pre-mount */  --y: translateY(100%)  /* bottom positions; -100% for top */ ; opacity: 0
/* mounted */    [data-mounted='true'] { --y: translateY(0); opacity: 1 }
/* removed */    [data-removed='true'][data-front='true'][data-swipe-out='false'] {
                   --y: translateY(calc(var(--lift) * -100%)); opacity: 0 }
/* invisible */  [data-visible='false'] { opacity: 0; pointer-events: none }
```
Critically: **CSS transitions, not keyframe animations** — because transitions are *interruptible mid-flight*. A toast dismissed while still entering reverses smoothly from wherever it is.
**FLUTTER: this maps exactly to implicit animations (`AnimatedSlide`, `AnimatedOpacity`, `AnimatedScale`, `AnimatedContainer`) or to an `AnimationController` where you call `.animateTo()` from the current `value` — never `.reset()` + `.forward()`. Do NOT reach for `flutter_animate` one-shot `.animate()` chains here; they are fire-and-forget and will snap.**

Keyframes:
```
@keyframes sonner-fade-in  { 0% { opacity:0; transform:scale(0.8) } 100% { opacity:1; transform:scale(1) } }
@keyframes sonner-fade-out { 0% { opacity:1; transform:scale(1)   } 100% { opacity:0; transform:scale(0.8) } }
@keyframes sonner-spin     { 0% { opacity:1 } 100% { opacity:0.15 } }
@keyframes swipe-out-left / -right / -up / -down   /* 200ms ease-out */
```
The 0.8→1.0 scale pop is used for **icon swaps** (loading spinner → checkmark), not the card.
**FLUTTER: `AnimatedSwitcher(duration: 400ms, transitionBuilder: ScaleTransition(0.8→1.0) + FadeTransition)` for the icon slot.**

## 1.6 Swipe-to-dismiss

- Allowed directions derive from `position` (bottom-right → right & down). Off-axis drags are **dampened, not blocked** — apply friction so the card resists but still moves. Emil specifically calls out friction when dragging *against* the dismiss direction so it "doesn't stop abruptly".
- Dismiss if `|swipe| > 45px` **OR** `velocity > 0.11 px/ms` where `velocity = |distance| / (now - dragStart)`.
- During drag: `transform: var(--y) translateY(var(--swipe-amount-y,0)) translateX(var(--swipe-amount-x,0))` — the drag offset is *composed on top of* the stack transform, never replacing it.
- Pointer capture is taken so the drag survives the cursor leaving the card.
- On release-to-dismiss: run a 200ms `ease-out` swipe-out keyframe, then unmount after `TIME_BEFORE_UNMOUNT = 200ms`.

**FLUTTER:**
```
GestureDetector(onPanStart/onPanUpdate/onPanEnd)
  dx clamped to allowed axis; off-axis: offset = sign * pow(|d|, 0.7)  // friction
  onPanEnd: final v = details.velocity.pixelsPerSecond;
            dismiss if offset.abs() > 45 || v.distance > 110   // 0.11 px/ms → 110 px/s
```
`Dismissible` is *not* good enough — it can't compose with the stack transform and its `dismissThresholds` are fractional, not absolute px. Write a `_SwipeableToast` with `GestureDetector` + `Transform.translate`. Flutter's gesture arena already gives you pointer capture semantics for the winning recognizer.

## 1.7 Visual tokens (exact)

```css
[data-sonner-toaster] { z-index: 999999999; width: var(--width); --border-radius: 8px;
  font-family: ui-sans-serif, system-ui, -apple-system, ... }
[data-sonner-toast][data-styled='true'] {
  padding: 16px; gap: 6px; font-size: 13px;
  background: var(--normal-bg); border: 1px solid var(--normal-border);
  border-radius: var(--border-radius);            /* 8px */
  box-shadow: 0px 4px 12px rgba(0,0,0,0.1);
}
[data-title]       { font-weight: 500; line-height: 1.5 }
[data-description] { font-weight: 400; line-height: 1.4 }
[data-button]      { font-size: 12px; height: 24px; border-radius: 4px; padding: 0 8px }
[data-close-button]{ width: 20px; height: 20px }
@media (max-width: 600px) { width: 100% }
@media (prefers-reduced-motion) { transition: none !important; animation: none !important }
```

Grey ramp (light): `--gray1 hsl(0,0%,99%)`, `2 97.3%`, `3 95.1%`, `4 93%`, `5 90.9%`, `6 88.7%`, `7 85.8%`, `8 78%`, `9 56.1%`, `10 52.3%`, `11 43.5%`, `12 9%`.

Semantic colours — **dark theme is what we care about**:

| Type | bg | border | text |
|---|---|---|---|
| normal | `#000` | `hsl(0,0%,20%)` | `--gray1` |
| success | `hsl(150,100%,6%)` | `hsl(147,100%,12%)` | `hsl(150,86%,65%)` |
| info | `hsl(215,100%,6%)` | `hsl(223,43%,17%)` | `hsl(216,87%,65%)` |
| warning | `hsl(64,100%,6%)` | `hsl(60,100%,9%)` | `hsl(46,87%,65%)` |
| error | `hsl(358,76%,10%)` | `hsl(357,89%,16%)` | `hsl(358,100%,81%)` |

**The pattern to steal:** bg at **6–10% lightness**, border at **+6–10 L**, text at **65–81% L, same hue**. That is a reusable formula for any dark semantic chip. Applied to our brand red `#c8102e` (≈ hsl(350, 85%, 42%)): bg `hsl(350,80%,8%)`, border `hsl(350,80%,16%)`, text `hsl(350,90%,78%)`.

## 1.8 Loading spinner

12 bars, rotating, `animation: sonner-spin 1.2s linear infinite` with per-bar `animation-delay` from `-1.2s` to `-0.1s` in `0.1s` steps; each bar fades `opacity 1 → 0.15`. Container 16×16px.
**FLUTTER: `CustomPainter` + a single 1200ms repeating `AnimationController`; bar `i` opacity = `lerp(1, 0.15, ((t + i/12) % 1))`. Cheaper and more on-brand than `CircularProgressIndicator`. Draw bars in silver `#c9c9c9` for our theme.**

## 1.9 What can't/shouldn't be copied literally

- `z-index: 999999999` → Flutter uses `Overlay` + `OverlayEntry`; there is no z-index. Insert above the app's `Navigator` so toasts survive route pushes.
- The hotkey (`alt+T`) is desktop-only; irrelevant on mobile, but a **`Semantics(liveRegion: true)`** wrapper is the mobile equivalent of the `aria-live` region and IS required for TalkBack/VoiceOver.
- CSS `height` transition on auto-height content: Flutter's `AnimatedSize` (with `Curves.ease`, 400ms) is the direct equivalent and it is well-behaved.

---

# 2. NUMBERFLOW — animated numbers (our countdown-to-next-Majlis engine)

## 2.1 The literal default timings (from `packages/number-flow/src/lite.ts` → `NumberFlowLite.defaultProps`)

```js
transformTiming: {
  duration: 900,
  easing: `linear(0,.005,.019,.039,.066,.096,.129,.165,.202,.24,.278,.316,.354,.39,
           .426,.461,.494,.526,.557,.586,.614,.64,.665,.689,.711,.731,.751,.769,.786,
           .802,.817,.831,.844,.856,.867,.877,.887,.896,.904,.912,.919,.925,.931,.937,
           .942,.947,.951,.955,.959,.962,.965,.968,.971,.973,.976,.978,.98,.981,.983,
           .984,.986,.987,.988,.989,.99,.991,.992,.992,.993,.994,.994,.995,.995,.996,
           .996,.9963,.9967,.9969,.9972,.9975,.9977,.9979,.9981,.9982,.9984,.9985,
           .9987,.9988,.9989,1)`
},
spinTiming:    undefined,                        // falls back to transformTiming
opacityTiming: { duration: 450, easing: 'ease-out' }
```

Read the curve: **900ms, heavily front-loaded ease-out** — 50% of the distance is covered by ~19% of the time, 90% by ~40%, 99% by ~68%, then a long imperceptible settle. It is a critically-damped spring rendered as a sampled linear() curve.

**FLUTTER — two options, both exact enough:**
1. **Port the samples verbatim.** The 88 stops are evenly spaced across `t ∈ [0,1]`. Subclass `Curve`:
   ```dart
   class NumberFlowCurve extends Curve {
     static const _s = <double>[0, .005, .019, .039, /* …all 88… */, 1];
     @override double transformInternal(double t) {
       final x = t * (_s.length - 1);
       final i = x.floor().clamp(0, _s.length - 2);
       return ui.lerpDouble(_s[i], _s[i + 1], x - i)!;
     }
   }
   ```
   This is a **1:1 reproduction** — do this for the hero countdown.
2. **Approximate:** `Curves.easeOutQuint` @ 900ms is within a few percent throughout. Good enough for secondary counters.
3. **Or a real spring:** `SpringSimulation(SpringDescription(mass: 1, stiffness: 90, damping: 20), …)` gives the same character with interruptibility (better if the value can change mid-animation, which for a 1Hz countdown it constantly does).

Opacity: **450ms, `Curves.easeOut`** for characters entering/leaving (e.g. when the countdown drops from `03:12:45` to `12:45` and the hour column disappears).

## 2.2 Full prop surface (with defaults)

| Prop | Type | Default |
|---|---|---|
| `value` | number | – |
| `format` | `Intl.NumberFormatOptions` | – |
| `locales` | `Intl.LocalesArgument` | – |
| `prefix` / `suffix` | string | – |
| `transformTiming` | EffectTiming | see above (900ms) |
| `spinTiming` | EffectTiming | `undefined` → transformTiming |
| `opacityTiming` | EffectTiming | `{450, ease-out}` |
| `animated` | boolean | `true` |
| `respectMotionPreference` | boolean | `true` |
| `trend` | `(old,new)=>-1\|0\|1` or number | `Math.sign(value - oldValue)` |
| `digits` | `Record<position, {max?: number}>` | – (**not reactive**) |
| `plugins` | array | – (`continuous`) |
| `isolate` | boolean | `false` |
| `willChange` | boolean | `false` |
| `nonce` | string | – |
| events | `animationsstart`, `animationsfinish` | – |
| helper | `useCanAnimate({respectMotionPreference})` → boolean | – |
| grouping | `<NumberFlowGroup>` syncs sibling transitions | – |

`trend`: `+1` = digits always roll **up**, `-1` = always **down**, `0` = each digit picks its own direction. **For a countdown, set `trend: -1`** so every column consistently rolls downward — this is the single setting that makes a countdown read as a countdown rather than as noise.

`digits`: positions are indexed by power of ten (for `342.5` → positions `2,1,0,-1`). Constrain per position, e.g. `{1: {max: 5}}` on a seconds tens-column so it wraps `59 → 00` through 5 rather than through 9. **This is exactly what a clock/countdown needs and is the reason NumberFlow beats a naive counter.**

## 2.3 Digit mechanics (from `styles.ts`)

- Each digit slot renders a **vertical column of the digits 0–9** (a `.digit`), and the visible one is chosen by translating the column:
  ```
  .digit__num { transform: translateY(var(--y)); }
  --y:      clamp(-100%, var(--offset) * 100%, 100%);
  --offset: mod(var(--length) + var(--n) - mod(var(--c), var(--length)), var(--length));
  ```
  i.e. modular arithmetic on the current value `--c` places each numeral `--n` at its correct signed offset, and `clamp(-100%,…,100%)` means **only the neighbouring numerals are ever rendered off-screen ±1 slot** — the column doesn't spin through all ten digits, it takes the shortest modular path. Cheap and smooth.
- Width morphing without glyph distortion — the classic **scaleX + counter-scaleX** trick:
  ```
  .number        { transform: translateX(var(--_number-flow-dx)) scaleX(var(--scale-x)); }
  .number__inner { transform: scaleX(calc(1 / var(--scale-x))) translateX(calc(-1 * var(--_number-flow-dx))); }
  ```
  The container scales; the content un-scales; the *net* effect is a width animation with perfectly crisp text.
  **FLUTTER: `Transform(transform: Matrix4.diagonal3Values(sx,1,1))` on the outer, `Matrix4.diagonal3Values(1/sx,1,1)` on the inner. Or simply `AnimatedSize`/`SizeTransition` + `ClipRect` — Flutter can animate real width cheaply, so the trick is less necessary; use `AnimatedSize(duration: 900ms, curve: NumberFlowCurve())`.**
- Delta CSS vars driving the animation: `--_number-flow-dx`, `--_number-flow-d-opacity`, `--_number-flow-d-width`, `--_number-flow-d`.

## 2.4 Edge masks

```
--number-flow-mask-height: .25em   (also applied as top/bottom padding)
--number-flow-mask-width:  .5em
```
Mask composition: `linear-gradient(to bottom, transparent 0, #000 <maskHeight>, …)` × `linear-gradient(to right, transparent 0, #000 <maskWidth>, …)` plus **four corner `radial-gradient(at <corner>, #000 0, transparent 71%)`** so the fade is rounded at the corners rather than a hard cross.
**FLUTTER: `ShaderMask(shaderCallback: …, blendMode: BlendMode.dstIn)` with a `LinearGradient` for the vertical fade. The four radial corner gradients cannot be composed in one Flutter shader as easily — either stack two `ShaderMask`s, or accept a vertical-only fade (visually 90% of the effect for a countdown), or write a `FragmentShader` (Impeller supports `.frag` shaders) for the exact composite.**

Recommended type settings: `line-height: 1` (examples use `0.85` for tight numerals), `font-variant-numeric: tabular-nums` **mandatory** to stop the layout jittering.
**FLUTTER: `TextStyle(height: 0.85, fontFeatures: [FontFeature.tabularFigures()])`. Verify the chosen font ships `tnum` — Inter, Roboto, Geist, SF do; many display faces do not. If not, hard-set each digit slot to a fixed width via `SizedBox(width: digitWidth)` measured from the glyph `'0'` with a `TextPainter`.**

## 2.5 The `continuous` plugin

Makes the number appear to **pass through the intermediate values** rather than each digit taking its own shortest path (e.g. 91 → 3 sweeps down through 90, 89 … rather than the tens column jumping 9→0 and the ones 1→3 simultaneously). No-op when `trend: 0`.
**FLUTTER: implement as a single `Tween<double>` on the *value* driving a formatter, rather than per-digit tweens. Use `TweenAnimationBuilder<double>` and `format(v.round())`. This is actually easier in Flutter than in the DOM.**

## 2.6 Documented limitations — **two of these hit us directly**

1. **No RTL locale support.**
2. **No non-Latin digits** (so Eastern Arabic-Indic numerals ۱۲۳ are unsupported).
3. No scientific/engineering notation.
4. Backgrounds/borders on the number don't scale smoothly (the scaleX trick distorts them) — author recommends Motion for React instead.

⚠️ **Flag for us:** our app has an **Urdu RTL** surface. If we want Urdu numerals in the Urdu locale, NumberFlow's *approach* still ports, but we must build the digit column ourselves in Flutter with the Urdu glyph set (`۰۱۲۳۴۵۶۷۸۹`) and lay the columns out right-to-left (`Row(textDirection: TextDirection.rtl)`). The modular-offset maths is digit-set agnostic, so it carries over unchanged.

---

# 3. ORIGINKIT — free animated component library (403 to WebFetch; reconstructed)

`www.originkit.dev` hard-blocks WebFetch (403 on `/`, `/docs`, `/llms.txt`). Everything below comes from the official MCP plugin repo `github.com/vellum-ai/originkit` and search results. **Not read first-hand: individual component pages, animation parameter values.**

**What it is:** a free library of **50 animated components** (one source claims 250+) for modern websites. Positioned explicitly as "AI-cheap": pre-built animated components with documented variables so an agent edits props instead of authoring animation from scratch. Preview videos per component.

**Categories & named components (the complete set that is documented):**

| Category (`/category/<slug>`) | Components named |
|---|---|
| `interactive-elements` | Black Hole, Fluid Trail, SVG Particles, Kinetic Grid |
| `image-gallery` | Spiral Images, **Coverflow Carousel**, Coverflow Gallery, **Swipe Stack**, Infinity Canvas, Hover Image Reveal |
| `text` | Smoky Text, **Text Morph**, **Scramble Text**, Weight Hover |
| `animation` | **Pixel Reveal**, Star Burst, Particle Tunnel, Glitter Wrap |
| `background-animation` | Snow Fall, Blinking Squares, **Character Waves** |
| `button` | **Emoji Burst**, Link Preview |

Component pages live at `originkit.dev/components/<slug>` (e.g. `/components/coverflowcarousel`).

**Delivery:** MCP server `https://mcp.originkit.dev/vellumai`, JSON-RPC 2.0 + bearer token. Tools: `originkit_browse` (no key), `originkit_get` (key required), `originkit_setup`. Params: `stack` ∈ {react, nextjs, vite, framer}, `styling` ∈ {css, tailwind, cssmodules}, language TS default. **10 fetches/day per free key**, resets midnight UTC; browsing unlimited. Config: `{"apiKey": "cmp_live_..."}`.

**Which of these are worth stealing for a reverent Shia community app** (most are not — Black Hole / Star Burst / Emoji Burst are the wrong register entirely):

| Component | Why | Flutter |
|---|---|---|
| **Coverflow Carousel / Gallery** | 3D-perspective photo browsing — dignified, cinematic, right for a majlis photo gallery | `PageView` with `viewportFraction: 0.72` + `Transform(Matrix4.identity()..setEntry(3,2,0.001)..rotateY(angle))` driven by `PageController.page`; scale 0.86→1.0, opacity 0.5→1.0 |
| **Swipe Stack** | Card-deck browsing | `Stack` + `GestureDetector`, same swipe maths as Sonner §1.6 |
| **Weight Hover** | Variable-font weight shift on hover/press | `TextStyle(fontVariations: [FontVariation('wght', w)])` animated 400→700 via `TweenAnimationBuilder`. Requires a variable font. Excellent for nav/tab labels. |
| **Text Morph** | Crossfade between two strings | `AnimatedSwitcher` + `FadeTransition`, or per-character stagger |
| **Character Waves** | Per-character offset wave | `flutter_animate` `.animate(interval: 40.ms).moveY(begin: 6, end: 0)` over a `List<Text>` |
| **Pixel Reveal** | Mosaic reveal of an image | `CustomPainter` drawing an N×M grid of rects with per-cell delay, or a `FragmentShader` |
| **Hover Image Reveal** | Image scales/uncovers on interaction | `AnimatedScale(1.0→1.06, 400ms, Curves.easeOutCubic)` inside `ClipRRect` |

**Explicitly NOT portable / not wanted:** Black Hole, SVG Particles, Particle Tunnel, Glitter Wrap, Fluid Trail, Snow Fall are WebGL/Canvas particle systems. Flutter alternatives exist (`CustomPainter` particle system, or a `Rive`/`Lottie` file) but they are heavy and tonally wrong for a mourning-oriented community app. Skip.

---

# 4. 21st.dev — component registry (catalogue only)

**Model:** community registry of React + Tailwind + shadcn components. **12,000+ components, 700+ design-engineer profiles.** Two consumption paths: (a) copy a generated *prompt* into Claude Code / Cursor / v0, (b) shadcn CLI install. Ownership model: "you own it, there is no version of us to upgrade."

**Major contributor libraries:** Aceternity UI (87), shadcn/ui (87), Magic UI (62), Origin UI (44), plus dozens of independents.

**Full taxonomy (verbatim from `/components`):**

*Marketing blocks* — Announcements, ASCII Art, Backgrounds, Borders, Calls to Action, Clients, Comparisons, Docks, FAQs, Features, Footers, Galleries, Gradients, Heroes, Hooks, Images, Maps, Marquees, Navigation Menus, Pricing Sections, Scroll Areas, Shaders, Stats & KPIs, Steppers, Team Sections, Testimonials, Texts, Timelines, Videos.

*UI components* — Accordions, AI Chats, Alerts, Avatars, Badges, Buttons, Calendars, Cards, Carousels, Charts & Data Viz, Checkboxes, Cursors, Dashboards, Date Pickers, Dialogs/Modals, Dropdowns, Empty States, File Trees, File Uploads, Forms, Globes, Grids & Bento, Icons, Inputs, Links, Lists, Menus, **Notifications**, **Numbers**, Onboarding, Paginations, Popovers, Profiles, Progress, Radio Groups, Search Bars, Selects, Sidebars, Sign Ins, Sign Ups, Sliders, Spinner Loaders, Tables, Tabs, Tags, Text Areas, **Toasts**, Toggles, Tooltips.

**Inventory sizes:** Notifications **247**, Toasts **79**, Alerts **240**, Badges **605**.

**Toast components worth reading:** Toast Notification (framecn); Toast (tigran tumasov — variants: `preserve, success, warning, error, action, undo, with-a-link, multi-line, default`); Basic Toast (Abraham — variants: `toast-promise, custom-durations, updatable, with-action, positions, variants`); Sonner (shadcn); Sync Status Toast (ShadcnSpace); Achievement Unlocked (trophyso); Google Drive Uploader Toast (Suraj Gaud); Reshaped Toast; Cookie Banner (Arunachalam); Feedback Toast; Order Confirmation Toast; Save Changes Toast; Payment Error Toast. **The `undo` and `updatable` variants are the two patterns we should adopt** (see §6).

**Animated-number components (`/s/numbers`) — a menu of digit-transition idioms:**
Sliding Number (Julien Thibeaut) · Animated Number Flip (Ruixen) · Animate Count (unlumen) · **Animated Blur Number** (Serafim — digit blurs during transit; `ImageFiltered(ImageFilter.blur)` in Flutter, blur radius ramping 0→3→0 across the tween) · 7-segment number (Jakkapat Boonroj) · Counting Number (Cnippet) · Number Flow (Maxwell Barvian) · Motion Number (ui layout) · Animated Circular Progress Bar (Dillion Verma) · **CountDown Numbers** (reuno-ui) · Animate Digits / Count Up (unlumen) · Number Ticker (Dillion Verma) · **Rolling Digits** (Edwin Vakayil) · Animated Counter (Build UI / Preet Suthar) · **FlipCountdown** (Hossain Jahed — split-flap/airport-board flip).

**Pricing:** free tier = **2 component copies/day**. Builder **$6/mo** (yearly) unlimited copies + MCP/CLI search. Builder + AI **$15/mo**, 500–2,000 AI credits, +100 credits for $5 (rollover). Team **$7.50/seat/mo**, 2–50 seats, shared collections.

**Honest assessment for us:** 21st.dev ships React/Tailwind — **zero Flutter code is reusable**. Its value is (a) a taxonomy of micro-interaction idioms to shop from, (b) reading the actual CSS/Framer-Motion values of a component we like and re-deriving them in Dart. Treat as an idea index, not a dependency. There is also an installed `21st-cli-use` skill in this environment if we want to pull a component's source to read its numbers.

---

# 5. MOTIONSITES.AI — prompt marketplace (lowest value for us)

**Not a component library.** It sells **500+ premium website design *prompts*** for Lovable, Bolt, Cursor and Claude — "copy, paste, launch". Free tier: 3 prompts.

Categories: Apps, Sections, Hero, Landing Pages, SaaS, Agency, Portfolio, 3D Websites, Ecommerce, Travel, Wellness, Carousel, Fintech, Fashion, Technology, 404.
Sample templates: Intelligent Operations (agency), Urban Jungle, Agent Grove (SaaS), Imperial VPN (cybersecurity), Synth Mode / Cloud Kicks (fashion), OYLA (ecommerce), Zenith Realty.
Named prompt archetypes on the MCP page: "3D Collectible Hero", "3D Story", "Robot Battle Arena", animated backgrounds, hero sections.

**MCP:** one-command install for Claude / Cursor / Codex, browser auth, no API key; prompts pulled into the agent. Included in paid plans.
**Academy:** free short-form videos on prompting, scroll-animation, and 3D web, each shipping the prompt used.

**Verdict:** web-only, marketing-landing-page oriented, and the aesthetic register (Robot Battle Arena, 3D collectibles, neon SaaS) is **actively wrong** for a 1933 Shia community organisation. Nothing here is directly applicable. The one transferable idea is structural, not visual: **their prompts are organised as "sections with a named motion signature"** — worth mirroring in our own design docs so every screen has one named, deliberate motion signature rather than ambient animation everywhere.

---

# 6. Cross-cutting cheat sheet → Flutter

| Intent | Value read | Flutter |
|---|---|---|
| Card enter/exit, stack reflow | 400ms, `ease` = `cubic-bezier(.25,.1,.25,1)` | `Curves.ease`, `Duration(milliseconds: 400)` |
| Shadow/elevation change | 200ms | `AnimatedPhysicalModel` / `AnimatedContainer` 200ms |
| Swipe-out flick | 200ms `ease-out` | `Curves.easeOut`, 200ms |
| Unmount delay after dismiss | 200ms | `Future.delayed` before `OverlayEntry.remove()` |
| Number roll | 900ms, sampled ease-out (≈`easeOutQuint`) | custom `Curve` from the 88 samples, or `Curves.easeOutQuint` |
| Character fade in/out | 450ms `ease-out` | `Curves.easeOut`, 450ms |
| Icon swap pop | scale 0.8 → 1.0 + fade | `AnimatedSwitcher` + `ScaleTransition`+`FadeTransition` |
| Stack depth | translate 14px/step, scale −0.05/step, max 3 visible | `Transform.translate` + `Transform.scale`, `.take(3)` |
| Auto-dismiss | 4000ms | `Timer(Duration(seconds: 4), …)`, paused on `MouseRegion`/long-press |
| Swipe dismiss | >45px OR >110 px/s | `details.velocity.pixelsPerSecond.distance` |
| Reduced motion | `@media (prefers-reduced-motion)` → all transitions off | `MediaQuery.disableAnimationsOf(context)` → duration `Duration.zero` |
| Live-region announcement | `aria-live` + `containerAriaLabel: 'Notifications'` | `Semantics(liveRegion: true, label: …)` |
| Edge fade mask | `mask-image` linear + 4 radial | `ShaderMask(blendMode: BlendMode.dstIn)` |
| Width morph, crisp text | scaleX + inner 1/scaleX | `AnimatedSize` (Flutter animates real width cheaply) |
| Tabular digits | `font-variant-numeric: tabular-nums` | `FontFeature.tabularFigures()` |

**Global rule extracted from Sonner:** prefer **interruptible implicit animations** over one-shot sequences. In Flutter that means `Animated*` widgets and `controller.animateTo()` from the current value — never `reset()+forward()`, and be careful with `flutter_animate`'s declarative one-shots on anything the user can interrupt.

---

## Direct applications to Anjuman Gulzar-e-Qasmi

1. **Home dashboard — "Next Majlis in 02 : 14 : 37" hero countdown (NumberFlow, exact).**
   Build a `MajlisCountdown` widget: per-digit columns, `trend: -1` (always roll downward), `digits` constraints so the tens-of-seconds and tens-of-minutes columns wrap through 5 (`59→00` never spins past 6–9), 900ms sampled ease-out curve ported verbatim from NumberFlow's `linear()` samples, `TextStyle(height: 0.85, fontFeatures: [tabularFigures()])`, silver `#e8e8e8` numerals on `#171717`. `ShaderMask` vertical fade at `0.25em` top/bottom so digits appear to roll out of shadow. When the hour column reaches 0 and disappears, fade it out over **450ms `Curves.easeOut`** and let the row width settle with `AnimatedSize(400ms, Curves.ease)`. **This one widget will carry the app's premium impression.**

2. **Majlis detail — Muharram date counter.** Same engine at smaller scale for "Day 7 of Muharram 1447". Use the `continuous`-plugin idea (single `Tween<double>` on the value + `TweenAnimationBuilder`) so scrubbing between days sweeps through intermediate days rather than snapping.

3. **Global toast system — port the Sonner stack wholesale.** `Overlay`-hosted `ToastHost` above the `Navigator`: max **3 visible**, collapsed deck with **14px** pitch and **0.95 / 0.90** scales, every stacked card forced to the **front card's height**, expand on long-press or on tap of the deck (mobile substitute for hover), **4000ms** lifetime, `Curves.ease` 400ms for transform/opacity/height and 200ms for shadow. Card: 16px padding, 8px radius, 13px body, 6px icon-gap, `#171717` bg, `1px` border `hsl(0,0%,20%)`, shadow `0 4px 12px rgba(0,0,0,0.45)` (deepen Sonner's 0.1 alpha for our near-black ground). Position `bottom-center` with **24px** offset, **16px** under 600px width.

4. **Toast semantic palette on brand.** Apply Sonner's dark formula (bg 6–10% L, border +8 L, text 65–80% L, hue locked):
   - success `bg hsl(150,100%,6%) / border hsl(147,100%,12%) / text hsl(150,86%,65%)` (verbatim — it reads well on #0b0b0b)
   - error/brand `bg hsl(350,80%,8%) / border hsl(350,80%,16%) / text hsl(350,90%,78%)` (derived from `#c8102e`)
   - warning and info verbatim from §1.7.

5. **Donation QR screen — `toast.promise` for the payment/pledge flow.** `toast.loading('Recording your pledge…')` with the **12-bar, 1.2s, 0.1s-stagger, opacity 1→0.15** spinner rendered as a silver `CustomPainter`; on settle, swap the icon with a **scale 0.8→1.0 + fade** `AnimatedSwitcher` and update the *same* toast in place — the height change animates over 400ms. Success copy quotes the real value: "Pledge of ₹2,100 recorded."

6. **Member enrollment / application-status — updatable toast with a stable id.** One toast id `enrollment`, mutated through `Submitting → Under review → Approved`. Same node, same position, content and type morph. This is the 21st.dev "updatable" pattern and it removes the toast-spam problem entirely.

7. **Swipe-to-dismiss everywhere, with Sonner's exact physics.** Toasts, notification-centre rows, and the noha "recently read" chips: dismiss when `|dx| > 45px` **or** `velocity > 110 px/s`; off-axis drag dampened with `sign * pow(|d|, 0.7)` friction so nothing feels stuck; 200ms `Curves.easeOut` fly-out, then remove after 200ms. **Do not use `Dismissible`** — it can't compose with the stack transform.

8. **Noha reader — "Copied lyrics" / "Saved to favourites" toasts with an `undo` action.** 24px-tall, 4px-radius, 12px action button in accent red `#e63946`; tapping Undo must **not** close the toast (Sonner's `preventDefault()` semantics) — instead swap it to a success state in place.

9. **Gallery — Coverflow (from OriginKit's `image-gallery` category).** `PageView(viewportFraction: 0.72)` + `Matrix4..setEntry(3,2,0.001)..rotateY(θ)` driven off `PageController.page`, scale `0.86→1.0`, opacity `0.5→1.0`, plus a `Hero` into the full-screen viewer. Reverent, cinematic, and far better than a grid of thumbnails. Add OriginKit's **Swipe Stack** as the alternate "memories" browsing mode.

10. **Language picker (Urdu / Roman Urdu / English) — Weight Hover + Text Morph.** Selected language animates `FontVariation('wght', 400→700)` over 250ms `Curves.easeOutCubic` while the underline/pill slides with a shared `AnimatedAlign`. When switching Urdu↔English the label crossfades via `AnimatedSwitcher` — and the entire subtree's `Directionality` flips, so animate the pill's position in *logical* space, not raw pixels.

11. **RTL/Urdu numerals — build our own digit column.** NumberFlow explicitly does **not** support RTL locales or non-Latin digits. Port the maths, not the library: keep the modular shortest-path offset (`mod(len + n - mod(c, len), len)`, clamped to ±1 slot) but supply the Urdu glyph set `۰۱۲۳۴۵۶۷۸۹` and lay columns in `Row(textDirection: TextDirection.rtl)`. Measure each glyph with a `TextPainter` and hard-set slot widths, because Urdu/Nastaliq fonts frequently lack the `tnum` feature.

12. **Splash → onboarding — one named motion signature, not ambient motion.** Silver Alam logo: `ShaderMask` sweeping a metallic linear gradient (silver `#d8d8d8` → white → `#8a8a8a`, 20° angle) across the mark over 1200ms `Curves.easeInOutCubic`, then a 400ms `Curves.ease` scale `1.0→0.86` + `translateY` into the onboarding header via `Hero`. Borrow MotionSites' *structural* discipline: give every screen exactly one signature move.

13. **Committee contacts — staggered list entry.** `flutter_animate`: `.animate(interval: 40.ms).fadeIn(400.ms, curve: Curves.ease).moveY(begin: 8, end: 0)`. 40ms stagger is the ceiling before a list feels slow; cap the stagger at 8 items then run the rest simultaneously.

14. **Notifications screen — reuse the collapsed-deck geometry as grouping.** Multiple notifications from the same majlis collapse into a deck (14px pitch, 0.95/0.90 scale, front-card height), and tapping expands them to real measured offsets (`heightIndex × 14 + sum(previous heights)`) with 400ms `Curves.ease`. Same code path as the toast host — build it once.

15. **Admin panel — live stat tiles with NumberFlow.** Member count, pledged total, gallery uploads. `trend` left at default (`sign(new − old)`) so an increase rolls up and a decrease rolls down — the direction *is* the information. 900ms curve, tabular figures, and a 450ms `Curves.easeOut` fade for the currency symbol when the magnitude changes (₹9,800 → ₹10,200 adds a column).

16. **Accessibility & reduced motion (non-negotiable).** Sonner kills every transition under `prefers-reduced-motion`; mirror that with `MediaQuery.disableAnimationsOf(context)` → `Duration.zero` everywhere, and wrap the toast host in `Semantics(liveRegion: true, label: 'Notifications')` so TalkBack/VoiceOver announce majlis alerts. NumberFlow's `respectMotionPreference: true` default is the right default for our counters too — render the final number instantly when motion is reduced.
