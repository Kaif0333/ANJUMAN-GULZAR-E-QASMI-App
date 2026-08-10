# Cluster 01 — Motion Engines: Easing, Springs, Timelines, Scroll & Stagger Intelligence
### Extracted for "Anjuman Gulzar-e-Qasmi" (Flutter / Dart, premium dark, reverent-cinematic)

Everything below is transcribed from what was actually read (docs pages or the libraries' own
source files). Where a value came from source rather than a docs page, the file is named.
Lines beginning **FLUTTER:** are the translation layer — they are engineering guidance, not
quotes from the sites.

---

## Sites covered

| URL | Status | Notes |
|---|---|---|
| https://animejs.com/ | **Read in full** | v4.0.0 landing read; then 8 sub-pages read: `/documentation/easings`, `/documentation/animation`, `/documentation/animation/tween-parameters/ease`, `/documentation/engine/engine-defaults`, `/documentation/timeline`, `/documentation/utilities`, `/documentation/events/onscroll`, `/documentation/draggable`, `/documentation/easings/spring`, `/documentation/scope`. The docs pages hide most numeric defaults, so the numbers were pulled from the GitHub source: `src/core/globals.js`, `src/core/consts.js`, `src/easings/eases/parser.js`, `src/easings/spring/index.js`, `src/draggable/draggable.js`, `src/events/scroll.js`. |
| https://motion.dev/ | **Read in full** | Landing + 9 sub-pages read: `/docs/react-transitions`, `/docs/easing-functions`, `/docs/spring`, `/docs/animate`, `/docs/stagger`, `/docs/react-animation`, `/docs/react-scroll-animations`, `/docs/react-layout-animations`, `/docs/react-animate-presence`, `/docs/react-gestures`, `/docs/react-drag`, `/docs/react-use-spring`, `/docs/react-accessibility`. Docs omit exact bezier numbers, so those came from source: `packages/motion-utils/src/easing/{ease,back,circ,anticipate}.ts`, `packages/motion-dom/src/animation/generators/spring.ts`, `packages/motion-dom/src/animation/utils/default-transitions.ts`. |
| https://gsap.com/ | **FAILED — HTTP 403 (Cloudflare) on every path** including `/`, `/docs/v3/`, `/llms.txt`. **Substituted with two legitimate sources actually read:** (a) GSAP's own published source on GitHub — `src/gsap-core.js`, `src/EasePack.js`, `src/ScrollTrigger.js`, `src/Observer.js`, `src/Flip.js`, `src/SplitText.js` (all v3.15.0); (b) the official GSAP-authored skill reference on this machine at `C:\Users\hp\.claude\plugins\cache\claude-design-skillstack\gsap-scrolltrigger\1.0.0\skills\gsap-scrolltrigger\references\{api_reference.md,easing_guide.md}`. Nothing below is invented. |
| https://string-tune.fiddle.digital/ | **Partially read** — the marketing site is thin (only philosophy + v1.2.3 + npm name). The real documentation lives on a different host, `https://tune.fiddle.digital/docs/`, which **was read**: `/docs/overview/`, `/docs/configuration/`, `/docs/api/settings/`, `/docs/api/scroll-state/`, `/docs/modules/glide/`, `/docs/modules/parallax/`, `/docs/modules/magnetic/`, `/docs/modules/progress/`, `/docs/modules/split/`. The settings reference is the richest single number-table in this cluster. |
| https://animmasterlib.dev/ | **Read (shallow by nature)** — it is a paid component *pack*, not a library with an API. No documentation, no parameters, no easing names published anywhere on the site. Extracted its taxonomy + counts + pricing only. |
| https://magicanimator.com/ | **Read (shallow by nature)** — AI vector→motion tool for Figma/Canva/Adobe Express, currently beta v2.0. Publishes **zero** technical specs: no preset names, no easing list, no durations. `/features` and `/blog` return 404. Only actionable fact for us is the Lottie export path. |

---

## 0. TL;DR — the twelve numbers to memorise

| Thing | Value | Source |
|---|---|---|
| GSAP default duration | **0.5 s** | `gsap-core.js` `_defaults = {duration:.5, overwrite:false, delay:0}` |
| GSAP default ease | **`quad.out`** (= `power1.out`) | `gsap-core.js` `_defaults.ease = _easeMap["quad.out"]` |
| Motion default tween duration | **0.3 s** (0.8 s if ≥3 keyframes) | motion.dev `/docs/animate`, `/docs/react-transitions` |
| Motion default ease curve | **cubic-bezier(0.25, 0.1, 0.35, 1)** | `default-transitions.ts` |
| anime.js default duration | **1000 ms** (`duration: K`, `K = 1e3`) | `src/core/globals.js` + `src/core/consts.js` |
| anime.js default ease | **`out(2)`** (power-2 ease-out) | `src/core/globals.js` |
| Motion default UI spring (transforms) | stiffness **500**, damping **25**, mass 1 | `default-transitions.ts` `underDampedSpring` |
| Motion default scale spring | stiffness **550**, damping **2·√550 ≈ 46.9** (→ exactly critical) | `default-transitions.ts` `criticallyDampedSpring` |
| Bounce → damping ratio law | **ζ = 1 − bounce** | motion `spring.ts` |
| Visual-duration → stiffness law | **k = (2π / (visualDuration × 1.2))²**, **c = 2·clamp(0.05,1,1−bounce)·√k** | motion `spring.ts` |
| GSAP scroll-reveal trigger point | **`start: "top 80%"`** | GSAP skill `common patterns` + `api_reference.md` |
| StringTune generic smoothing | **lerp = 0.2** (cursor 0.75, magnetic fixed 0.1) | tune.fiddle.digital `/docs/api/settings/` |

---

## 1. Easing catalogue — exact values, three libraries, one Flutter map

### 1.1 Motion (exact cubic-bezier control points, from `motion-utils/src/easing/*.ts`)

```
easeIn      = cubicBezier(0.42, 0,    1,    1)
easeOut     = cubicBezier(0,    0,    0.58, 1)
easeInOut   = cubicBezier(0.42, 0,    0.58, 1)
backOut     = cubicBezier(0.33, 1.53, 0.69, 0.99)
backIn      = reverseEasing(backOut)
backInOut   = mirrorEasing(backIn)
circIn      = p => 1 - Math.sin(Math.acos(p))        // == 1 - sqrt(1 - p²)
circOut     = reverseEasing(circIn)
circInOut   = mirrorEasing(circIn)
anticipate  = p >= 1 ? 1
              : (p *= 2) < 1 ? 0.5 * backIn(p)
              : 0.5 * (2 - Math.pow(2, -10 * (p - 1)))
linear, steps(n)  // steps is spec-compliant with CSS `steps()`
```
Motion's *implicit* default when nothing is specified: `ease: [0.25, 0.1, 0.35, 1], duration: 0.3`.
Modifiers `reverseEasing` (ease-in ⇄ ease-out) and `mirrorEasing` (ease-in → ease-in-out) are
first-class — you author **one** curve and derive the other two.

**FLUTTER:** every one of these is a literal `Cubic(a,b,c,d)`. Define them once as constants:
```dart
const kEaseIn      = Cubic(0.42, 0.00, 1.00, 1.00);
const kEaseOut     = Cubic(0.00, 0.00, 0.58, 1.00);
const kEaseInOut   = Cubic(0.42, 0.00, 0.58, 1.00);
const kBackOut     = Cubic(0.33, 1.53, 0.69, 0.99);   // overshoots >1 — Cubic handles it
const kMotionEase  = Cubic(0.25, 0.10, 0.35, 1.00);   // Motion's silent default
```
`circIn` and `anticipate` are not beziers — implement as a `Curve` subclass
(`class CircIn extends Curve { double transformInternal(double t) => 1 - math.sin(math.acos(t)); }`)
or use `FlippedCurve` / `Interval` composition. `reverseEasing` ≙ `FlippedCurve`.
`steps(n)` ≙ a custom `Curve` doing `(t * n).floor() / n`, or `Curves.decelerate` is *not* a substitute.

### 1.2 GSAP (from `gsap-core.js` + `EasePack.js`, v3.15.0)

Naming: `power1..power4` ≡ `Quad, Cubic, Quart, Quint`; `Strong` ≡ `power4`; `Power0` ≡ `Linear`/`none`.
Every family exposes `.in`, `.out`, `.inOut`.

| Ease | Config + defaults (verbatim from source) |
|---|---|
| `none` / `linear` | identity |
| `power1..power4` | polynomial exponents 1..5 via `_forEachName("Linear,Quad,Cubic,Quart,Quint,Strong", …)` |
| `sine`, `circ`, `expo` | standard, no params |
| `back` | `_configBack = (type, overshoot = 1.70158)` → **default overshoot 1.70158** |
| `elastic` | `_configElastic = (type, amplitude, period) => { p1 = amplitude >= 1 ? amplitude : 1, p2 = period \|\| (type ? .3 : .45) }` → **amplitude ≥ 1, period 0.3 for `in`, 0.45 otherwise** |
| `bounce` | built from `((n, c) => { n1 = 1/c, n2 = 2*n1, n3 = 2.5*n1 …})(7.5625, 2.75)` → the classic 7.5625 / 2.75 constants |
| `steps(n)` | `SteppedEase.config(steps = 1, immediateStart)` → **default 1 step** |
| `slow` (EasePack) | `linearRatio 0.7`, `power 0.7`, `yoyoMode false` |
| `expoScale` (EasePack) | `start 1`, `end 2`, `ease` none |
| `rough` (EasePack) | `points 20`, `strength 1` (×0.4 internally → 0.4), `randomize true`, `clamp false`, `taper "none"`, `template` none |

**GSAP's own teaching (from the official skill's `easing_guide.md`) — this is the motion *doctrine*, not just an API:**
- The 80/20 rule: **most UI is `power2.out`**. Then `power3.out` for drama, `back.out(1.7)` for play.
- Entrances *and* exits both use `.out`. `inOut` only for things that travel across the whole screen.
- Scroll-scrubbed animation uses **`ease: "none"`** — the user's finger *is* the easing.
- Context mapping they explicitly prescribe:
  `Professional/Corporate → power2.out, power3.out` · `Playful → back.out, elastic.out` ·
  **`Luxury/Premium → expo.out, power4.out`** · `Fast/Responsive → circ.out, power2.out`
- Duration cheat-sheet they publish: default UI **0.3–0.5 s**; hero **0.8–1.2 s**; button hover **0.2 s**;
  modal open **0.4 s**; tooltip **0.2 s**; page transition **0.8 s (`power3.inOut`)**;
  playful button `back.out(1.7)` **0.5 s**; notification `back.out(2)` **0.6 s**; `bounce.out` **1 s**.
- Explicit anti-patterns: `ease: "none"` on UI (robotic); elastic/bounce on *every* element (gimmicky);
  easing at `duration: 0.1` (invisible) or `duration: 2` (sluggish).

> **This is the single most directly-applicable doctrine in the cluster for us: "Luxury/Premium →
> expo.out / power4.out" plus "never elastic on more than one element per screen".**

### 1.3 anime.js v4 (from `src/easings/eases/parser.js`)

Base names `Quad(2) Cubic(3) Quart(4) Quint(5) Sine Circ Expo Bounce Back Elastic`, each combinable
with **four** modifiers: `in`, `out`, `inOut`, **`outIn`** (the only library here with `outIn`).

```
power-based : t => pow(t, p)                 p = 2,3,4,5
Sine        : t => 1 - cos(t * halfPI)
Circ        : t => 1 - sqrt(1 - t*t)
Expo        : t => t ? pow(2, 10*t - 10) : 0
Back        : (overshoot = 1.7)  => t => (overshoot+1)*t³ - overshoot*t²
Elastic     : (amplitude = 1, period = .3)
linear / none => identity
parameterless in()/out()/inOut() use power constant 1.68
```
Also available: `cubicBezier(.7,.1,.5,.9)`, `linear()` (multi-stop CSS-linear style), `steps()`,
`irregular()` (deliberately non-smooth), and `spring()` (§2). Global default is **`out(2)`**.

### 1.4 Consolidated Flutter easing map (use this table when building screens)

| Web ease | Flutter constant | When we use it in this app |
|---|---|---|
| `power1.out` / `outQuad` | `Curves.easeOutQuad` | micro-feedback, 150–200 ms |
| `power2.out` / `outCubic` / anime `out(2)` **default** | `Curves.easeOutCubic` | **our workhorse**, 280–400 ms |
| `power3.out` / `outQuart` | `Curves.easeOutQuart` | card/section entrance, 450–600 ms |
| `power4.out` / `outQuint` | `Curves.easeOutQuint` | **premium** hero reveals, 700–900 ms |
| `expo.out` | `Curves.easeOutExpo` | **premium/cinematic** — splash, majlis-detail open, 800–1200 ms |
| `circ.out` | `Curves.easeOutCirc` | snappy drawers/sheets, 260–320 ms |
| `back.out(1.7)` | `Curves.easeOutBack` (≈ Cubic(0.175,0.885,0.32,1.275)) | **only** on the donate CTA + notification badge |
| `elastic.out(1,0.3)` | `Curves.elasticOut` | **banned** in this app except one optional badge |
| `bounce.out` | `Curves.bounceOut` | **banned** (wrong register for a mourning-adjacent app) |
| `power3.inOut` (page transitions) | `Curves.easeInOutCubic` or `Curves.easeInOutCubicEmphasized` | route transitions, 800 ms → we'll use 420 ms on mobile |
| `ease: "none"` for scrub | `Curves.linear` | anything driven by `ScrollController` / `PageController` |
| Motion silent default `[.25,.1,.35,1]` | `Cubic(0.25,0.1,0.35,1)` | opacity/colour fades, 300 ms |

**FLUTTER:** Material's own `Curves.fastOutSlowIn` (0.4,0,0.2,1) is *stiffer at the start* than any of
these; it reads "productivity app". For a reverent product prefer `easeOutQuart`/`easeOutExpo` on
entrances and `easeInOutCubicEmphasized` on route changes.

---

## 2. Spring physics — three implementations, one Flutter recipe

### 2.1 Motion (`packages/motion-dom/src/animation/generators/spring.ts`) — the most complete model read

```js
springDefaults = {
  stiffness: 100, damping: 10, mass: 1.0, velocity: 0.0,
  duration: 800,          // ms
  bounce: 0.3,
  visualDuration: 0.3,    // seconds
  restSpeed: { granular: 0.01, default: 2 },
  restDelta: { granular: 0.005, default: 0.5 },
  minDuration: 0.01, maxDuration: 10.0,
  minDamping: 0.05,  maxDamping: 1
}
durationKeys = ["duration", "bounce"]        // the "designer" API
physicsKeys  = ["stiffness", "damping", "mass"]  // the "engineer" API
// "Time options will be overridden if any physics options are set."
```
The two conversion laws (this is the valuable part):
```
dampingRatio ζ = 1 - bounce
stiffness  k = (2π / (visualDuration × 1.2))²
damping    c = 2 × clamp(0.05, 1, 1 - bounce) × √k
angularFreq  = undampedFreq × √(1 - ζ²)
```
Note the docs page `/docs/react-transitions` prints a table saying `stiffness: 1` — that contradicts
the source (`100`). **Trust the source.** Docs also list `restSpeed 0.1 / restDelta 0.01` for React,
vs source's granular/default pairs; both were read, flagged here.

Motion's **automatic** per-property defaults (`default-transitions.ts`) — this is real design intelligence:

| Animated property | Transition applied | Values |
|---|---|---|
| non-scale transforms (`x`, `y`, `rotate`) | `underDampedSpring` | stiffness **500**, damping **25**, restSpeed 10 → ζ = 25/(2√500) ≈ **0.56** (visible overshoot) |
| `scale*` | `criticallyDampedSpring` | stiffness **550**, damping **2√550 ≈ 46.9** when target is 0, else **30** → ζ = **1.0** (no overshoot) |
| any keyframe array with ≥3 points | `keyframesTransition` | `duration: 0.8` |
| everything else (opacity, colour, filters) | `ease` | `cubic-bezier(0.25,0.1,0.35,1)`, `duration: 0.3` |

> **Principle to steal:** *position may overshoot, size must not.* Scale springs are critically damped
> because an overshooting scale looks like a bug; an overshooting translate looks alive.

### 2.2 anime.js v4 (`/documentation/easings/spring` + `src/easings/spring/index.js`)

| Param | Default | Range | Notes (verbatim) |
|---|---|---|---|
| `bounce` | **0.5** | −1 … 1 | "Controls the 'bounciness'." <0 = over-damped. **Recommended −0.5 … 0.5** |
| `duration` | **628 ms** | 10 … 10 000 | "The perceived duration … when the animation *feels* complete visually" |
| `mass` | 1 | 1 … 10 000 | higher = heavier, slower |
| `stiffness` | 100 | 0 … 10 000 | higher = tighter, more aggressive |
| `damping` | 10 | 0 … 10 000 | higher = fewer oscillations |
| `velocity` | 0 | −10 000 … 10 000 | "running start" |

Source internals: `restThreshold 0.0005`, `maxDuration 60 000 ms`, solver `timeStep 0.02`,
`restDuration 200 ms`, three regimes (underdamped / critically damped / overdamped) with the
standard closed-form solutions. The perceived model is stated to follow **Apple's SwiftUI spring
model**; the computed settling duration overrides any `duration` you pass.

Cross-check: anime's defaults k=100, c=10, m=1 give ζ = 10/(2√100) = **0.5**, exactly matching its
default `bounce: 0.5` — confirming the same **ζ = 1 − bounce** law Motion uses. Two independent
libraries agree; treat it as canon.

### 2.3 FLUTTER — the spring recipe

```dart
// Designer-friendly wrapper: think in (visualDuration, bounce), not (k, c).
SpringDescription springOf({required double visualDurationSeconds, double bounce = 0.25,
                            double mass = 1.0}) {
  final k = math.pow(2 * math.pi / (visualDurationSeconds * 1.2), 2).toDouble() * mass;
  final zeta = (1 - bounce).clamp(0.05, 1.0);
  return SpringDescription(mass: mass, stiffness: k, damping: 2 * zeta * math.sqrt(k * mass));
}
```
Pre-computed values (mass = 1), ready to paste:

| Feel | visualDuration | bounce | stiffness k | damping c | ζ |
|---|---|---|---|---|---|
| snappy tap / toggle | 0.20 s | 0.20 | **685** | **41.9** | 0.80 |
| Motion "default UI" equivalent | 0.30 s | 0.25 | **305** | **26.2** | 0.75 |
| card settle | 0.45 s | 0.15 | **135** | **19.8** | 0.85 |
| sheet / drawer | 0.60 s | 0.10 | **76** | **15.7** | 0.90 |
| solemn, no bounce at all | 0.80 s | 0.00 | **43** | **13.1** | 1.00 |
| Motion `underDampedSpring` verbatim | — | — | **500** | **25** | 0.56 |
| Motion `criticallyDampedSpring` verbatim | — | — | **550** | **46.9** | 1.00 |
| anime.js drag-release verbatim | — | — | **80** | **20** | 1.12 (overdamped) |

Drive with `AnimationController.animateWith(SpringSimulation(spring, from, to, initialVelocity))`,
or `SpringSimulation` inside a `ScrollPhysics`. For declarative use, `flutter_animate`'s
`.scale()`/`.slide()` with a `Curve` is *not* a spring — for a true spring you need the controller.

---

## 3. Default durations — the ladder the three engines imply

| Engine | Default | Multi-keyframe default | Implied philosophy |
|---|---|---|---|
| Motion | **0.3 s** | **0.8 s** | "assume micro-interaction until proven otherwise" |
| GSAP | **0.5 s** | — | "assume a visible, deliberate move" |
| anime.js | **1.0 s** | — | "assume a showpiece" |

**FLUTTER — the duration ladder we will adopt** (derived from GSAP's published cheat-sheet, tuned
down ~15 % because mobile viewports are smaller so travel distances are shorter):

```
 90 ms  ripple / haptic-paired state flip
150 ms  icon state, chip select, checkbox
200 ms  press-in scale, focus underline
300 ms  standard fade + 16 px rise          <- the app default
420 ms  route transition, bottom-sheet open
550 ms  card / list-section reveal
800 ms  hero + logo moments (splash, majlis detail header)
1200 ms cinematic one-per-session moment (splash Alam draw)
∞/6000 ms  ambient loops (vignette breathing) — sine.inOut, yoyo
```
Rule: any duration >600 ms must be **once per screen**, on **one** element.

---

## 4. Stagger — three dialects, one Flutter implementation

### 4.1 anime.js `stagger(value, options)` (richest of the three)

| Option | Default | Meaning |
|---|---|---|
| `start` | `0` | base offset added to every item |
| `from` | `0` | index, or `'first' \| 'center' \| 'last' \| 'edges'` |
| `reversed` | `false` | |
| `ease` | `'linear'` | **easing applied to the distribution of delays themselves** |
| `grid` | `undefined` | `[columns, rows]` — 2-D distance-based stagger |
| `axis` | `undefined` | `'x' \| 'y' \| 'z'` — constrain grid stagger to one axis |
| `modifier` | `undefined` | post-process each computed value |
| `use` | `undefined` | pick which property drives it |
| `total` | `undefined` | force item count |
| `jitter` | `0` | randomisation |

Three modes: **time-based** (delays), **value-based** (distribute numbers, e.g. `translateX`),
**grid-based** (distance from an origin cell).

### 4.2 GSAP stagger
`stagger: 0.1` (shorthand = `each`), or
`stagger: { each: 0.1, amount: <total>, from: "start"|"center"|"end"|"edges"|"random"|<index>,
grid: "auto"|[rows,cols], axis: "x"|"y", ease: "power2.inOut", repeat, yoyo }`.
Also `gsap.utils.distribute({base, amount, from, ease})` for value-staggering.

### 4.3 Motion `stagger(duration, options)`
`{ startDelay: 0, from: "first" | "center" | "last" | <index>, ease: "linear" }`.
Negative `startDelay` lets the stagger start mid-animation.
In React it is passed as `transition: { delayChildren: stagger(0.1) }`, combined with
`when: "beforeChildren" | "afterChildren"`, and orchestration defaults
`delay 0, repeat 0, repeatType "loop", repeatDelay 0, delayChildren 0`.

### 4.4 FLUTTER

```dart
// Time-based stagger inside one AnimationController.
Animation<double> staggered(AnimationController c, int i, int n,
    {double each = 0.06, double itemDur = 0.42, Curve curve = Curves.easeOutCubic,
     Curve distributionCurve = Curves.linear, String from = 'first'}) {
  final idx = switch (from) {
    'last'   => (n - 1 - i).toDouble(),
    'center' => (i - (n - 1) / 2).abs(),
    'edges'  => ((n - 1) / 2 - (i - (n - 1) / 2).abs()),
    _        => i.toDouble(),
  };
  final t = n <= 1 ? 0.0 : distributionCurve.transform(idx / (n - 1));   // <- anime's `ease` option
  final start = (t * each * (n - 1)) / c.duration!.inMilliseconds * 1000;
  return CurvedAnimation(parent: c, curve: Interval(start.clamp(0,1),
      (start + itemDur).clamp(0,1), curve: curve));
}
```
- **FLUTTER:** `Interval` is the exact analogue of stagger offsets; `flutter_animate` gives the same
  thing declaratively via `.animate(delay: (60 * i).ms)` or `AnimateList(interval: 60.ms)`.
- **FLUTTER:** grid stagger = compute Chebyshev/Euclidean distance from an origin cell yourself and
  feed it into `Interval`. There is no built-in.
- **Numbers to use:** 40–70 ms between list items (GSAP's published patterns use 0.1 s and 0.15 s on
  desktop; mobile lists are denser, so 60 ms). Cap total stagger span at ~400 ms — beyond that the
  last item feels broken.

---

## 5. Timelines & sequencing

### anime.js Timeline position parameter
`500` (absolute ms) · `'+=500'` · `'-=500'` · `'*=2'` (scale current duration) · `'labelName'` ·
`'<'` (timeline start) · `'<<'` (**previous animation's start**) · omitted = append after last.
Methods: `add(target, params, position)`, `add(timerParams, position)`, `sync(otherTimeline, position)`,
`call(fn, position)`, `label(name, position)`, `set()`, `stretch()`.
Controls: `play, pause, reverse, restart, resume, complete, reset, seek(t)`.

### GSAP Timeline
`gsap.timeline({repeat, repeatDelay, yoyo, paused, onComplete})`; position param `2`, `"-=0.5"`,
`"+=1"`, `addLabel("mid")`, `"midpoint+=0.5"`. Controls: `play/pause/resume/reverse/restart/seek(2)/
progress(0.5)/timeScale(2)/kill()`. Tween vars: `duration, delay, repeat (-1 = infinite), repeatDelay,
yoyo, ease, paused, immediateRender: false, overwrite: "auto"`. Callbacks: `onStart, onUpdate,
onComplete, onRepeat, onReverseComplete, callbackScope`.

### Motion sequences (JS `animate([...])`)
```js
animate([
  ["ul", { opacity: 1 }, { duration: 1 }],
  ["li", { x: [100, 0] }, { at: 0.5, delay: stagger(0.05) }],
])
// at:  0.5 | "label" | "<" (previous start) | "+0.5" | "-0.2" | "<0.5" | "<-0.2"
```
Returned controls: `play() pause() complete() cancel() stop() .time .speed .duration .then()`.
`speed = -1` plays in reverse.

**FLUTTER:** one `AnimationController` + N `Interval`s **is** a timeline; `'<'`/`'+='` map to computing
interval starts. For long choreographies use `TweenSequence` (sequential, weighted) or
`flutter_animate`'s `.then(delay:)` chaining which mirrors GSAP's `"+="`. `timeScale`/`.speed` maps to
`AnimationController.duration` reassignment or `controller.animateTo(..., duration:)`.
`progress(0.5)`/`seek` map to `controller.value = 0.5`. Reverse = `controller.reverse()`.
There is no built-in "sync another timeline at position X" — nest controllers and drive children from
the parent's `value` via `CurvedAnimation(parent: parent, curve: Interval(...))`.

---

## 6. Scroll-driven motion

### 6.1 GSAP ScrollTrigger (source `ScrollTrigger.js` + official API reference)
```
_defaults = { toggleActions: "play", anticipatePin: 0 }
```
- `start` / `end` grammar: **`"[trigger position] [viewport position]"`** →
  `"top top"`, `"top center"`, `"top 80%"`, `"top top+=100"`, `"center center"`, `"bottom top"`,
  functions `() => "+=" + el.offsetHeight`.
- `scrub: true` = 1:1 with scroll; `scrub: 1` = **1 second of catch-up smoothing** (this is the
  single most useful scroll idea in the cluster).
- `toggleActions: "onEnter onLeave onEnterBack onLeaveBack"` — 4 slots, values
  `play/pause/resume/reverse/restart/reset/complete/none`. Common: `"play none none reverse"`.
- `pin`, `pinSpacing`, `anticipatePin` (internally multiplied by 45).
- `snap: { snapTo: "labels" | 0.1 | [0,0.5,1] | fn, duration: {min: 0.1, max: 2} (source) /
  {min:0.2,max:3} (docs example), delay: scrubSmooth/2 or 0.1, ease: "power3" (source) /
  "power1.inOut" (docs), directional: true }`.
- Markers debug defaults: `startColor "green"`, `endColor "red"`, `indent 0`, `fontSize "16px"`,
  `fontWeight "normal"`.
- `ScrollTrigger.config({ limitCallbacks: true, syncInterval: 15 /*ms*/, ignoreMobileResize: true })`.
- `ScrollTrigger.batch(".el", { onEnter: b => gsap.to(b, {opacity:1, stagger:0.15}), start: "top 80%" })`
  — batching many elements into one staggered tween instead of N triggers.
- Instance: `.isActive`, `.progress` (0–1), `.direction` (±1), `.getVelocity()`, `.scroll(px)`.

### 6.2 anime.js `onScroll` / ScrollObserver (source `src/events/scroll.js`)
Defaults read from source: **`sync: 'play pause'`**, **`enter: 'end start'`**, **`leave: 'start end'`**,
**`axis: 'y'`**, **`repeat: true`**.
Threshold grammar is `"<container edge> <target edge>"` using `top/center/bottom/start/end/min/max`,
px, %, or relative offsets.
Sync modes: method names (`play pause restart reverse` in 4 slots), **playback-progress scrubbing**,
**smooth scrubbing with a numeric factor** — when `sync` is a number < 1 the source applies
`lerp(0.01, 0.2, syncMode)` as the per-frame smoothing coefficient (lower number = smoother/laggier,
closer to 1 = snappier) — and **eased scrubbing** (an easing name remaps scroll→progress).
Callbacks: `onEnter, onLeave, onEnterForward, onEnterBackward, onLeaveForward, onLeaveBackward,
onUpdate, onSyncComplete, onResize, onAfterResize`. `debug: true` draws the threshold lines.

### 6.3 Motion scroll
`useScroll()` → `scrollX/scrollY` (px) and `scrollXProgress/scrollYProgress` (**0→1**).
Element tracking: `useScroll({ target: ref, offset: ["start end", "end start"] })` — **that pair is the
default** ("top of target meets bottom of container" → "bottom of target meets top of container").
Other common pair: `["start start", "end end"]`.
`useTransform(scrollYProgress, [0,1], ["blur(0px)", "blur(10px)"])` — interpolates *strings*, so
filters/colours/shadows are all scroll-mappable.
`whileInView` + `viewport={{ once: true, root: ref, amount, margin }}`.
`useSpring(scrollYProgress, { skipInitialAnimation: true })` — **the canonical way to soften a
scroll-linked value**; `skipInitialAnimation` prevents a mount-time lurch from DOM measurement.
Hardware path: native `ScrollTimeline` where supported.

### 6.4 StringTune scroll model (`tune.fiddle.digital/docs`)
`ScrollState` fields: `target, current, transformedCurrent, delta, **lerped**, **displacement**,
isScrollingDown, topPosition, bottomPosition, direction, container, elementContainer,
scrollContainer, mode, modeMobile, modeDesktop, speed, speedAccelerate`.
Modules derive motion from `data.scroll.lerped` then integrate into `data.scroll.displacement`.
- **StringProgress** — normalises element travel to 0..1, writes CSS var (`string-key`, default
  `--progress`), remapped by `string-easing` (default `cubic-bezier(0.25,0.25,0.25,0.25)`), bounded by
  `enter-el: top / enter-vp: bottom / exit-el: bottom / exit-vp: top` (i.e. the same "top…bottom"
  grammar GSAP uses). Emits `object:progress:<id>`.
- **StringParallax** — `string-parallax` default **0.2**; offsets computed as
  `abs(value) × viewportHeight`; sign = direction; `string-parallax-bias` default **0.0** redistributes
  travel around the midpoint. Applies `translate3d(0, Npx, 0)` inline. No CSS var.
- **StringGlide** — converts scroll *energy* into soft inertial drift. Multiplier default **1**;
  translation **capped at ~10 % of viewport height**; **resets to 0 on scroll stop**; velocity
  constants `glide-base-velocity 0.00125`, `glide-reduce-velocity 0.0000625`,
  `glide-negative-velocity -0.0001`. Desktop/"smooth" mode only — auto-disconnected on mobile.

**FLUTTER:**
- Scroll progress 0..1 → `NotificationListener<ScrollNotification>` or, better,
  `ScrollController` + `AnimatedBuilder(animation: controller)`; or `CustomScrollView` +
  `SliverPersistentHeader` whose `shrinkOffset/maxExtent` **is** `scrollYProgress`.
- `scrub: 1` (1 s catch-up) ≙ keep a `_smoothed` double and lerp toward the raw value each frame:
  `_smoothed = lerpDouble(_smoothed, raw, 1 - math.exp(-dt / 0.16))!` (τ ≈ 0.16 s ≈ GSAP scrub 1
  perceptually). anime's `lerp(0.01, 0.2, sync)` is the same idea expressed as a per-frame α.
- `whileInView` + `once: true` ≙ `VisibilityDetector` (package) or a `Sliver` + manual bounds check;
  keep a `Set<int> _revealed` so items animate once.
- `pin` ≙ `SliverPersistentHeader(pinned: true)` or `SliverAppBar(pinned: true, floating: false)`.
- Parallax with factor 0.2 ≙ `Transform.translate(offset: Offset(0, scrollPx * -0.2))` inside the
  item builder — exactly StringTune's model.
- `useTransform` on a *string* like `blur(0px)→blur(10px)` ≙ `BackdropFilter` with
  `ImageFilter.blur(sigmaX: lerpDouble(0, 10, t)!)` — but see §12 (blur cost on Android).
- Glide's "reset to 0 on scroll stop" ≙ on `ScrollEndNotification`, animate the drift back with a
  200–300 ms `Curves.easeOutCubic`.

---

## 7. Gesture, drag and release physics

### anime.js Draggable (source `src/draggable/draggable.js`) — the most complete numbers we found
```
release spring (X and Y):  mass 1, stiffness 80, damping 20        // ζ ≈ 1.12 → overdamped, no overshoot
releaseEase:               eases.outQuint
minVelocity 0 · maxVelocity 50 · velocityMultiplier 1
dragSpeed 1
dragThreshold: 3 (mouse) / 7 (touch)        // px before a drag is recognised
scrollSpeed 1.5 · scrollThreshold 20
containerFriction 0.8 · releaseContainerFriction 0.8   // resistance past bounds ("rubber band")
containerPadding [0, 0, 0, 0]
snap: undefined
cursor: { onHover: 'grab', onGrab: 'grabbing' }
```
Docs also list `releaseStiffness / releaseDamping / releaseMass / releaseEase`, snap, flick and throw.

### Motion gestures
`whileHover, whileTap, whileFocus, whileDrag, drag`; events `onHoverStart/End, onTapStart, onTap,
onTapCancel, onPan`. `dragMomentum` **on by default**; `dragElastic` **on by default** (0..1 — "tug
with some elasticity" past constraints); `dragDirectionLock` **false** by default.
`dragTransition` is `type: "inertia"` (power / timeConstant / bounceStiffness / bounceDamping) —
the docs pages read did not print those numeric defaults, so **not recorded**.

### GSAP Observer (source `Observer.js`)
`tolerance 1e-9`, `dragMinimum 0`, `wheelSpeed 1`, `debounce true` (rAF-batched),
`onStopDelay 0.25 s`, click-vs-drag window **300 ms**, synthetic click delay **0.08 s**,
velocity refresh interval **50 ms**, velocity drops to zero after `max(500, min×3)` ms.

**FLUTTER:**
- `dragThreshold 3/7 px` ≙ Flutter's `kTouchSlop` (18 px) — Flutter is *far* more conservative;
  for a swipe-to-dismiss notification card, override with a custom `GestureRecognizer` or accept 18.
- Release spring ≙ `AnimationController.animateWith(SpringSimulation(SpringDescription(mass: 1,
  stiffness: 80, damping: 20), from, to, velocity))` — the `velocity` comes straight from
  `DragEndDetails.velocity.pixelsPerSecond.dy / logicalHeight`.
- `containerFriction 0.8` (rubber-band past bounds) ≙ `BouncingScrollPhysics` for scroll, or manual
  `offset * 0.2` past the limit for a draggable sheet (0.8 friction = keep 20 % of the excess).
- `maxVelocity 50` ≙ clamp `velocity` before feeding `SpringSimulation` so a violent flick doesn't
  overshoot off-screen.
- `onStopDelay 0.25 s` ≙ a `Timer(const Duration(milliseconds: 250))` reset on each scroll event, to
  fire "scroll settled" work (e.g. resume the ambient loop, snap the carousel).

---

## 8. Layout / shared-element animation (Motion) — the highest-leverage idea for our app

- `layout` — automatically animates size+position deltas across a re-render.
- `layoutId` — **shared element transition**: two different components with the same id, one
  unmounting and one mounting, are tweened into each other.
- `layout="position"` (animate position only, snap size) — recommended for images changing aspect
  ratio; also `"size"`, `"preserve-aspect"`.
- Motion animates layout using **`transform` (translate + scale), never `width`/`height`** — for
  performance. Consequence: children get distorted by the parent's scale, and you fix it by adding
  `layout` to the child so Motion applies **inverse scale correction**.
- `LayoutGroup` synchronises children that don't re-render together.
- `layoutScroll` for scroll containers, `layoutRoot` for fixed elements, `layoutAnchor` `{x, y}` in
  0..1 (0.5 = centre) to set the pivot.
- **The transition of the element being animated *to* wins.**
- Custom timing: `transition={{ layout: { duration: 0.3 } }}`.

**FLUTTER:** `Hero(tag: ...)` is `layoutId`; the tag must be unique and matched across routes.
`flightShuttleBuilder` gives control of the in-flight widget (use it to cross-fade text styles).
`AnimatedContainer` / `AnimatedPositioned` / `AnimatedAlign` are the `layout` prop for the common
cases; `AnimatedSize` for height changes. The *inverse scale correction* problem is the reason to
prefer `Hero` + `FittedBox`/`AspectRatio` over scaling a card that contains text — Flutter will
happily rasterise-scale text and it will look soft. `layoutAnchor` ≙ `Transform.scale(alignment: ...)`.
`LayoutGroup` ≙ `AnimatedSwitcher` with a shared `layoutBuilder`, or a single parent controller.
**Flutter's `Hero` default is 300 ms `Curves.fastOutSlowIn`** — override to 420 ms
`Curves.easeInOutCubicEmphasized` for a more dignified flight.

`AnimatePresence` (exit animations) — `mode` default **`"sync"`**; `"wait"` (outgoing finishes before
incoming starts, one child at a time); `"popLayout"` (exiting element removed from layout flow so
siblings reflow immediately). `initial={false}` suppresses mount animations. `onExitComplete`.
`propagate` default `false`.
**FLUTTER:** `mode="wait"` ≙ `AnimatedSwitcher` (its default *is* wait-like, with
`transitionBuilder` + `switchInCurve`/`switchOutCurve`; set `duration` and `reverseDuration`
separately). `mode="popLayout"` ≙ `AnimatedList`/`SliverAnimatedList` with a `removedItemBuilder`
that runs `SizeTransition` + `FadeTransition`. `initial={false}` ≙ a `bool _firstBuild` guard.

---

## 9. Text splitting & per-character choreography (critical for the Noha reader)

### GSAP SplitText (source `SplitText.js`, v3.15.0 — now free)
Defaults: `type: "chars,words,lines"`, `aria: "auto"`, `deepSlice: true`, `propIndex: false`,
`tag: "div"`, `autoSplit: false`. Also supports `mask` and `smartWrap`.

### StringTune StringSplit (`/docs/modules/split/`)
Activation `string="split"`. Wrapper classes `.-s-line`, `.-s-word`, `.-s-char`.
Grammar tokens: `line`, `word`, `char`, `char-word`, `char-line`, `word-line`, **`fit`** (scales text
to fill container width). Alignment params: `start`, `center`, `end`, **`random(min,max)`**.

CSS variables published (this is the choreography surface):
```
.-s-line : --line-index, --word-total, --fit-font-size, --line-start / --line-center / …
.-s-word : --word-index, --char-total, --word-start, --wordLine-start
.-s-char : --char-index, --kerning, --char-start, --charWord-start, --charLine-center
source   : --char-global-total, --word-global-total, --line-global-total,
           --fit-font-size, --fit-scale-y, --fit-aspect-ratio
```
Accessibility: generated wrappers get `aria-hidden="true"`, the source element gets an `aria-label`.
Rebuild policy: on connect, on desktop-width resize, on reconnect; **rebuild disabled by default on
mobile viewport changes** (so a keyboard opening doesn't reflow the split).
`string-split-restore-after: <ms>` restores the original HTML after a timeout.

**FLUTTER:**
- Splitting: use `TextPainter` + `computeLineMetrics()` to get real line boxes, or build a
  `RichText`/`Text.rich` from `List<InlineSpan>` you generate per word/char.
- Per-char animation: `WidgetSpan(child: AnimatedOpacity/Transform)` per character — **expensive**;
  for Urdu prefer **per-line or per-word**, never per-glyph.
- **Urdu is cursive-joined RTL script**: splitting into characters *breaks the shaping* — the letters
  will disconnect and it will look broken. **Split Urdu at word level at most, ideally at line level.**
  Roman Urdu transliteration can be split per character safely.
- `--kerning` has no analogue; Flutter shapes text itself. Do not attempt manual kerning.
- The `aria-hidden` + `aria-label` pattern ≙ wrap the animated visual in
  `ExcludeSemantics` and place a `Semantics(label: fullLine)` alongside.
- `fit` (scale-to-width) ≙ `FittedBox(fit: BoxFit.scaleDown)` or `AutoSizeText`.
- **FLUTTER:** the masked line-reveal (GSAP `mask`) ≙ `ClipRect` + `Align(heightFactor:)` animated,
  or a `ShaderMask` with a `LinearGradient` whose stops animate — the latter gives the
  silver-sheen wipe that fits our metallic Alam identity.

---

## 10. Reduced motion & accessibility (Motion + anime.js both address it)

Motion (`/docs/react-accessibility`): `useReducedMotion()` returns a boolean;
`<MotionConfig reducedMotion="user" | "always" | "never">`.
What they say to **disable**: transform animations on large elements, layout animations, parallax,
auto-playing video. What to **keep**: "educational transitions", opacity changes, backgroundColor.
Rationale quoted: animations "can have serious usability implications, even inducing motion sickness".

anime.js `createScope({ mediaQueries: { isSmall: '(max-width: 640px)',
reduceMotion: '(prefers-reduced-motion)' } })` then inside `scope.add(self => {...})`:
`const { isSmall, reduceMotion } = self.matches;` → `duration: reduceMotion ? 0 : 1250`.
Scope also gives shared `defaults`, custom `root`, `refresh()` and batch `revert()`.

**FLUTTER:** `MediaQuery.disableAnimationsOf(context)` (mirrors "Remove animations" on Android /
"Reduce Motion" on iOS). Build one `MotionSpec` inherited widget that returns `Duration.zero` for
transform/parallax durations when it's true but keeps opacity fades at ~150 ms. Also
`MediaQuery.of(context).accessibleNavigation` and `.boldText` should be honoured.
anime's `Scope` ≙ an `InheritedWidget` holding a `MotionConfig` record — this is worth building
before we write any screen, so no widget hardcodes a `Duration`.

---

## 11. Per-site notes not covered above

### anime.js v4.0.0 — engine defaults (`src/core/globals.js`, `src/core/consts.js`)
```js
defaults = {
  id: null, keyframes: null, playbackEase: null, playbackRate: 1,
  frameRate: maxFps /* 240 */, loop: 0, reversed: false, alternate: false,
  autoplay: true, persist: false,
  duration: K /* 1000 */, delay: 0, loopDelay: 0,
  ease: 'out(2)', composition: compositionTypes.replace /* 0 */,
  modifier: noopModifier,
  onBegin/onBeforeUpdate/onUpdate/onLoop/onPause/onComplete/onRender: noop
}
K = 1e3 · maxFps = 240 · minValue = 1e-11 · maxValue = 1e12
tickThreshold = 200 · timeScale = 1 (ms mode) / 0.001 (s mode) · precision = 4
compositionTypes: replace 0, none 1, blend 2      // blend = additive composition
tweenTypes: OBJECT 0, ATTRIBUTE 1, CSS 2, TRANSFORM 3, CSS_VAR 4
valueTypes: NUMBER 0, UNIT 1, COLOR 2, COMPLEX 3
```
Bundle sizes published on the landing page: total **24.50 KB**; Timer 5.60 KB, Animation 5.20 KB,
Draggable 6.41 KB, Scroll 4.30 KB, WAAPI 3.50 KB.
Notable extras: `morphTo()` (SVG shape morphing), `createDrawable()` (SVG line drawing),
`createMotionPath()` (motion along a path), `animatable()` (fast per-property setters),
`composition: 'blend'` (additive blending of concurrent animations on the same property).
Utilities: `clamp, round, snap, wrap, mapRange, lerp, damp, random, shuffle, $, get, set` — all usable
as `modifier` functions inside animations.

**FLUTTER:** `morphTo` ≙ animate between two `Path`s — hard in general; use
`AnimatedPath`/manual `Path.combine` for simple shapes, otherwise **Rive** or **Lottie**.
`createDrawable` ≙ `PathMetric.extractPath(0, length * t)` in a `CustomPainter` — **this is the
splash-screen Alam draw-on and it is genuinely easy in Flutter.**
`createMotionPath` ≙ `PathMetric.getTangentForOffset(d).position` to place a widget along a path.
`composition: 'blend'` (additive) has **no Flutter equivalent** — see §12.

### GSAP extras
- **Flip** (`Flip.js`): no numeric defaults of its own — it inherits core `duration .5` / `quad.out`.
  `clearProps` defaults `true` inside `from()`; `spin` defaults to `1` when `true`, else `0`.
  Reserved option keys: `zIndex, kill, simple, spin, clearProps, targets, toggleClass, onComplete,
  onUpdate, onInterrupt, onStart, delay, repeat, repeatDelay, yoyo, scale, fade, absolute, props,
  onEnter, onLeave, custom, paused, nested, prune`.
  **FLUTTER:** Flip ≙ `Hero` + `AnimatedSwitcher`; `nested` ≙ nested `Hero`s (Flutter supports them
  but they are fragile — prefer one Hero per transition).
- `gsap.utils`: `toArray, shuffle, random, snap, clamp, interpolate, wrap, normalize, mapRange,
  selector, distribute({base, amount, from, ease})`.
  **FLUTTER:** all exist as `lerpDouble`, `clampDouble`, `num.clamp`, and trivial helpers — but
  `mapRange` and `snap` are worth writing once in a `motion_utils.dart`.
- `gsap.matchMedia()` / `ScrollTrigger.matchMedia({ "(min-width: 800px)": fn })` ≙ Flutter
  `LayoutBuilder` + breakpoints; combine with the reduced-motion config from §10.

### StringTune — the full settings reference (`tune.fiddle.digital/docs/api/settings/`)
This is a rare, complete default table. Reproduced because several numbers are directly reusable.

```
global-class          false           offset-top        0%        offset-bottom     0%
key                   --progress      inview-top        0%        inview-bottom     0%
enter-el              top             enter-vp          bottom
exit-el               bottom          exit-vp           top
parallax              0.2             parallax-bias     0.0
lerp                  0.2             cursor-lerp       0.75
radius                150             strength          0.3
glide                 1               anchor            center center
timeout               900             alignment         center
easing                cubic-bezier(0.25, 0.25, 0.25, 0.25)
active/fixed/repeat/abs/self-disable/target-disable/target-style-disable   false
glide-base-velocity      0.00125    glide-reduce-velocity  0.0000625   glide-negative-velocity -0.0001
position-strength  3     position-tension 0.05   position-friction 0.15
position-max-velocity 10 position-update-threshold 0.1
rotation-strength 0.75   rotation-tension 0.06   rotation-friction 0.18
rotation-max-angular-velocity 6   rotation-max-angle 18   rotation-update-threshold 0.15
max-offset 220           sleep-epsilon 0.01      continuous-push true
```
Runtime API: `StringTune.getInstance()`, `.use(Module, {lerp: 0.8})`, `.start(60)` (**60 fps**),
`setupSettings({...})`, events `stringTune.on('object:parallax:hero-layer', px => …)`.
29 modules across Scroll&Motion / Cursor / Content&Layout / Media&Forms / Diagnostics.
Output channels: CSS variables, DOM classes, inline transforms, events, helper nodes.
`StringMagnetic`: `--magnetic-x` / `--magnetic-y` unitless numbers, **internal smoothing fixed at 0.1**,
strength 0.3, radius 150 px.

**FLUTTER (derived — clearly flagged as my conversion, not from the docs):** StringTune's
`tension/friction` are *per-frame* integrator coefficients at 60 fps. To convert to a
`SpringDescription`: `k ≈ tension × 60² ` and `c ≈ friction × 60`. So `position-tension 0.05,
position-friction 0.15` → `k ≈ 180, c ≈ 9` → ζ ≈ 0.34 (quite bouncy); `rotation-tension 0.06,
rotation-friction 0.18` → `k ≈ 216, c ≈ 10.8` → ζ ≈ 0.37. `rotation-max-angle 18` and
`max-offset 220 px` are useful **clamps** regardless of the model.
The **`sleep-epsilon 0.01`** idea — stop ticking when displacement is below a threshold — is exactly
what you should do with a Flutter `Ticker`: `if (value.abs() < 0.01) ticker.stop();`

### animmasterlib.dev — taxonomy only (no API published)
300 hand-coded components, **60 % HTML/CSS/JS · 30 % React · 10 % Next.js**, delivered as a Google
Drive folder. Pricing tiers Junior $3 / PRO $4.99 / Premium $8.
Category counts (useful as a **checklist of effect archetypes** to consider per screen):
Scroll Animations **66** · Hero Animations **26** · Sliders **23** · 3D **22** · Navigation Menus **21** ·
Hover Effects **20** · Mouse Effects **20** · WebGL Shaders **18** · Page Transitions **14** ·
Text Animations **14** · SVG Animations **11** · Background Animations **10** · Grid Animations **10** ·
Physics Effects **10**.
For a *mobile* app, "Hover Effects" and "Mouse Effects" (40 of 300 = 13 %) are **dead categories** —
their nearest touch analogues are press states and long-press previews.

### magicanimator.com — pipeline relevance only
AI vector→motion for Figma / Canva / Adobe Express. One-click animation generation; keyframe editing;
"Animation Assistant" chat marked *coming soon*; beta v2.0; distributed via Figma Community plugin
`1520062874404933233`. **Exports MP4, GIF, and Lottie.** No easing names, preset names, or durations
are published anywhere on the site.
**FLUTTER:** the Lottie export is the only real hook — `lottie` package plays them, and a
`LottieBuilder` driven by an `AnimationController` lets us scrub a logo animation to a
scroll/progress value. Practical use for us: **animate the silver Alam mark once in a vector tool,
export Lottie, scrub it on the splash and reuse a 1-second loop as the pull-to-refresh indicator.**
Caveat: Lottie's Flutter renderer does not support every After Effects feature (no expressions, no
merge paths in some versions, gradient strokes are partial) — validate the export on device.

---

## 12. Things in this cluster that CANNOT be done reasonably in Flutter

| Web technique | Why not | Closest Flutter alternative |
|---|---|---|
| CSS-variable-driven animation (StringTune's whole model: write `--progress`, let CSS consume it) | Flutter has no cascading style layer; there is no "set a variable, 40 widgets react" | An `InheritedWidget` / `ValueNotifier<double>` + `AnimatedBuilder`. Same result, more boilerplate. Build a `MotionScope` once. |
| `mix-blend-mode` / `backdrop-filter` on arbitrary trees | `BackdropFilter` exists but is a full-screen-ish raster op | `BackdropFilter` sparingly (one per screen, small `ClipRRect`), or bake the blur into an asset. On low-end Android this is the #1 jank source. |
| WebGL shader backgrounds (AnimMasterLib's 18 shader components) | No WebGL | **`FragmentProgram` (GLSL via `flutter_gpu_shaders`/`ui.FragmentShader`)** — genuinely works, supports our dark grain/vignette; or a `CustomPainter` + `ImageShader`. |
| Additive/blended animation composition (anime `composition: 'blend'`) | Flutter animations replace, they don't accumulate | Sum multiple `Animation<double>` values yourself inside one `AnimatedBuilder` (`dy = base.value + shake.value`). |
| True cursor effects: magnetic buttons, spotlight, custom cursor (StringTune's `StringMagnetic`, `StringSpotlight`, `StringCursor3`) | No pointer on phones | Replace with **press** affordances: scale-down 0.96 + a radial highlight originating at the touch point (`InkResponse`'s splash already does this; a custom `RadialGradient` following `TapDownDetails.localPosition` gives the "spotlight"). |
| Native `ScrollTimeline` hardware-accelerated scroll-linked animation | Flutter drives everything on the UI/raster thread anyway | `ScrollController` + `AnimatedBuilder` is already off the layout path if you only change `Transform`/`Opacity`. Use `RepaintBoundary`. |
| Smooth-scroll hijacking (Lenis/StringScroller-style) | Fighting the platform scroll physics is a UX crime on mobile and iOS users will notice instantly | **Do not.** Use `BouncingScrollPhysics` on iOS, `ClampingScrollPhysics` on Android. Apply the "lerped" idea only to *derived* values (parallax, header opacity), never to the scroll position itself. |
| SVG shape morphing (`morphTo`) between arbitrary paths | No general path-morph in the framework | Rive (best), Lottie, or hand-authored `Path` interpolation for shapes with matching point counts. |
| `steps()` sprite-sheet easing | No built-in | Custom `Curve` doing `(t*n).floor()/n` + an `Image` with `alignment`/`FractionalOffset` sliding — fine but rarely needed. |

---

## Direct applications to Anjuman Gulzar-e-Qasmi

All numbers below are concrete and ready to implement. Palette references: `#0b0b0b` base,
`#171717` card, `#c8102e` primary, `#e63946` accent, silver `#c9ccd1`.

**1 — Splash: the Alam draws itself.**
`CustomPainter` + `PathMetric.extractPath(0, len * t)` (anime.js `createDrawable` equivalent) strokes
the silver Alam outline over **1200 ms, `Curves.easeInOutCubic`**, stroke width 1.6 → 2.2 px,
colour `#c9ccd1` at 0.9 opacity. At `t = 0.75` start a `ShaderMask` sweep (`LinearGradient` stops
animating −0.3 → 1.3 over 700 ms) to make the silver *catch light* once. Then the whole mark settles
with `springOf(visualDuration: 0.45, bounce: 0.10)` → **k 135 / c 19.8**, scale 1.04 → 1.00.
Total splash budget **1900 ms**, then `Hero(tag: 'alam')` into the home header.
FLUTTER: `AnimationController` + `CustomPainter` + `ShaderMask` + `Hero`.

**2 — Splash → Home handoff.**
`Hero` with `flightShuttleBuilder`, **420 ms `Curves.easeInOutCubicEmphasized`** (not Flutter's
default 300 ms `fastOutSlowIn` — too brisk, reads as "utility app"). Mark scales 1.0 → 0.34 into the
`SliverAppBar` leading slot. This is Motion's `layoutId` pattern verbatim.

**3 — Onboarding pager: two-speed parallax.**
Drive from `PageController.page` (a native 0..N "scrollXProgress"). Background layer moves at
**0.2×** page width (StringTune's `parallax` default), mid layer 0.55×, foreground content 1.0×.
Add a `scale` on the outgoing page 1.0 → 0.92 with `Curves.easeOutCubic`, and `opacity` 1 → 0.35.
FLUTTER: `PageView.builder` + `AnimatedBuilder(animation: pageController)` + `Transform`.

**4 — Language picker (اردو / Roman Urdu / English): staggered entrance + a serious selection.**
Three cards enter with stagger **70 ms**, each `dy 28 → 0` + `opacity 0 → 1` over **420 ms
`Curves.easeOutQuart`** (anime `from: 'first'`). Selection uses the **critically-damped** spring
(Motion's rule: *scale never overshoots*) — `SpringDescription(mass:1, stiffness:550, damping:46.9)`
on scale 1.0 → 1.03, plus a 1.5 px `#c8102e` border fading in over 180 ms.
The Urdu card should animate **from the right** (`dx +28 → 0`) to respect RTL.

**5 — Login / Register: focus, error, success — three distinct registers.**
Focus underline: `Transform.scale(alignment: Alignment.centerLeft)` scaleX 0 → 1, **200 ms
`Curves.easeOutQuad`** (GSAP "button hover 0.2 s / power1.out").
Validation error: a damped shake, **not** `Curves.elasticOut`. Use `TweenSequence` of
`[+6, −5, +3, −2, 0]` px over **320 ms `Curves.linear`** (this is GSAP `RoughEase` with
`points 20, strength 0.4` reduced to a mobile-appropriate 4 oscillations) + haptic
`HapticFeedback.mediumImpact()`.
Success: field border `#c8102e` → silver, **300 ms**, `Cubic(0.25,0.1,0.35,1)` (Motion's default ease).

**6 — Application-status screen: a scrubbed timeline, not a spinner.**
Model the stepper as `progress ∈ 0..1` (anime `StringProgress`/`scrollYProgress` idea applied to
*state* instead of scroll). The connector line is a `CustomPainter` whose stroke is
`PathMetric.extractPath(0, len * progress)`; step nodes pop in at their `Interval`s.
Because this screen carries real consequence for a member, use **zero bounce**:
`springOf(visualDuration: 0.80, bounce: 0.0)` → **k 43 / c 13.1**, ζ = 1.0.
A pending state pulses opacity 0.45 ↔ 0.85 on a **1800 ms** `Curves.easeInOut` yoyo loop.

**7 — Home dashboard: a collapsing header that earns the "cinematic" adjective.**
`SliverAppBar(pinned: true, expandedHeight: 232)`. Map `shrinkOffset/maxExtent` → `t` and drive:
Alam scale **1.0 → 0.58**, title `letterSpacing` **0.4 → 1.6**, title size 26 → 18,
background image `Transform.translate(dy: t * 40)` (parallax 0.2), and a
`BackdropFilter(sigma: lerpDouble(0, 8, t))` **only above t = 0.5** (perf guard, §12).
Add a 1 px `#c8102e` hairline that fades in at t > 0.85.
FLUTTER: `SliverPersistentHeaderDelegate` — `shrinkOffset` *is* the scroll progress; no listener needed.

**8 — Majlis list: batched, once-only reveals.**
GSAP's `ScrollTrigger.batch` pattern: reveal each card when its top passes **80 % of viewport
height** (`start: "top 80%"`), `dy 32 → 0` + `opacity 0 → 1`, **500 ms `Curves.easeOutCubic`**,
stagger **60 ms**, and **`once: true`** (Motion `viewport={{once:true}}`) — cards must not re-animate
on scroll-back; that reads as instability. Track revealed indices in a `Set<int>`.
Also apply StringTune's `glide` idea: on `ScrollEndNotification`, drift the list content back by 0 px
with a 240 ms `easeOutCubic` — but **cap any drift at 10 % of viewport height**, exactly as
StringGlide does.

**9 — Majlis detail: the one "expo.out" moment per session.**
Card → full screen via `Hero`. Header image reveal uses `Curves.easeOutExpo` over **900 ms**
(GSAP's explicit "Luxury/Premium → expo.out" prescription). Title lines stagger in at **90 ms**
with a masked wipe (`ClipRect` + `Align(heightFactor: t)`) rather than a fade — masked line reveals
read as typographic and expensive; fades read as generic.
Date / venue / reciter metadata rows: stagger 50 ms, 300 ms `easeOutCubic`, `dy 12 → 0`.

**10 — Noha reader: line-level choreography, Urdu-safe.**
**Split at LINE level for Urdu, WORD level for Roman Urdu — never per character in Urdu** (§9: it
breaks cursive shaping). On open, lines reveal with stagger **90 ms**, 380 ms `easeOutQuart`, from
the **right** for the RTL column (anime `stagger(90, {from:'last'})` semantics).
Karaoke/active-line highlight: one `AnimationController` per stanza; the active line lifts
`dy 0 → −2`, `opacity 0.55 → 1.0`, and gets a `#c8102e` 2 px right-edge marker scaling in over
**220 ms `Curves.easeOutCirc`** (circ = snappy, appropriate for a beat-locked cue).
Auto-scroll must be *lerped*, not jumped: `_target = lerpDouble(_current, lineOffset,
1 - exp(-dt/0.22))` — StringTune's `lerp 0.2` / anime's `lerp(0.01,0.2,sync)` model.
Respect reduced motion: with `disableAnimations`, jump lines instantly and keep only the opacity change.

**11 — Gallery: grid → immersive, with size-safe springs.**
Grid thumbnails enter with a **grid stagger** — delay = `distance from centre cell × 45 ms`
(anime `stagger({grid:[3,n], from:'center'})`). Tap opens via `Hero`; because aspect ratios differ
between the grid tile and full view, use Motion's `layout="preserve-aspect"` lesson: wrap both ends
in `AspectRatio`/`FittedBox` so the Hero doesn't distort. Pinch-zoom release uses
`SpringDescription(mass:1, stiffness:550, damping:46.9)` — **critically damped, no scale overshoot**.
Skeleton loaders: a `LinearGradient` shimmer translating −1 → 2 over **1200 ms `Curves.linear`**,
looping; silver at 6 % opacity on `#171717`.

**12 — Donation QR: the only place `easeOutBack` is allowed.**
QR card enters with `Curves.easeOutBack` (≈ `back.out(1.7)`) over **500 ms** — GSAP's exact
"playful button" recipe, used once, deliberately, because donating should feel welcoming.
A "scan me" ring pulses: `scale 1.0 → 1.18`, `opacity 0.35 → 0`, **1600 ms `Curves.easeOut`**,
repeating with a 400 ms gap. Copy-UPI-ID button: press-in `scale → 0.96` with
`springOf(0.20, bounce: 0.2)` → **k 685 / c 41.9** + `HapticFeedback.selectionClick()`, then a
checkmark cross-fade via `AnimatedSwitcher(duration: 200ms)`.

**13 — Committee: grid stagger from centre + press physics.**
Member avatars in a 3-column grid, stagger by **Euclidean distance from the centre cell × 40 ms**,
scale 0.88 → 1.0 + opacity, **380 ms `Curves.easeOutQuart`**. Tapping a member expands an inline
detail with `AnimatedSize(duration: 300ms, curve: Curves.easeOutCubic)` and reveals the phone/email
row with a 120 ms delayed fade. No hover states — that whole StringTune/AnimMasterLib category is
dead on mobile (§11).

**14 — Notifications: `popLayout` semantics and real drag-release physics.**
`SliverAnimatedList`. Insert: `SizeTransition` + `dy 16 → 0` fade, **320 ms `easeOutCubic`**.
Dismiss: swipe with `Dismissible`, but replace the default fling with anime.js's release spring —
`SpringDescription(mass:1, stiffness:80, damping:20)` (ζ ≈ 1.12, **no overshoot on release**),
seeded with the real `DragEndDetails.velocity`, clamped to anime's `maxVelocity` idea.
Past-bounds resistance `× 0.2` (= `containerFriction 0.8`). Removal reflows siblings immediately —
that's Motion's `mode="popLayout"`, and `SliverAnimatedList`'s `removedItemBuilder` gives it free.
Unread badge is the *one* place `Curves.elasticOut` may appear, 600 ms, and only on a genuinely new
majlis announcement.

**15 — Admin panel: deliberately boring motion.**
Everything is `Curves.easeOutCubic` at **250 ms**; tables and forms fade only (no translate);
no springs, no overshoot, no stagger beyond 30 ms. GSAP's doctrine — "be consistent; match easing to
context; professional → power2.out" — applied literally. Admins use this screen fifty times a day;
personality here becomes friction.

**16 — Global: a `MotionScope` before any screen is written.**
One `InheritedWidget` exposing the duration ladder (§3), the curve map (§1.4) and the spring table
(§2.3), and returning `Duration.zero` for transform/parallax when
`MediaQuery.disableAnimationsOf(context)` is true while keeping opacity fades at 150 ms (Motion's
"keep opacity and backgroundColor, drop transforms and parallax"). This is anime.js's `Scope` +
Motion's `MotionConfig` in one object, and it stops the codebase accumulating magic numbers.
Ambient layer: a single very slow `#0b0b0b → #101010` vignette breathe, **6000 ms
`Curves.easeInOut`, yoyo, infinite**, paused when the app is backgrounded and when reduced motion is
on. It is the mournful-but-warm heartbeat of the whole app, and it must be the only infinite
animation on any screen.
