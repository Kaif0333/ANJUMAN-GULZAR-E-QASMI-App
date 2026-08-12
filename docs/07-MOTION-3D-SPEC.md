# 07 — Motion & 3D Specification

> **Status:** Authoritative for every animation, transform, shader and 3D surface. Governs the motion
> tokens (`lib/theme/tokens/{durations,curves,springs}.dart`), the reduce-motion and performance-tier
> policies (`lib/core/motion/`), the three GLSL fragment shaders in `assets/shaders/`, the faux-3D transform
> vocabulary, and the single real 3D model route. **If a proposed animation is not in the interaction
> map of §5, it does not ship.** Where this document and `design-research/00-MASTER-DESIGN-BRIEF.md`
> differ, the difference is flagged inline and **this document wins**: it is reconciled against
> `docs/16-RESEARCH-FINDINGS.md` §B (Impeller, shader limits, package health) and the approved
> dependency list in `docs/15-AI-EXECUTION-CONTRACT.md` §4, both of which post-date the brief.
> Enforced by `tool/check_tokens.dart` **(Day 1 — the file does not exist yet)**: a raw `Duration(`,
> `Cubic(`, `Curves.`, `Color(0x`, `gl_FragCoord`, or a non-directional `EdgeInsets`/`Alignment` in
> `lib/` outside `lib/theme/` fails CI. Plain Dart, not shell, so it runs identically on Windows and on
> Linux runners.

## 1. Duration tokens

```dart
// lib/theme/tokens/durations.dart — transcribed verbatim from the master brief.
// AGQCurve (§2) is lib/theme/tokens/curves.dart; AGQSprings (§3) is lib/theme/tokens/springs.dart.
class AGQDur {
  static const instant     = Duration.zero;
  static const micro       = Duration(milliseconds: 120);  // press, colour flip, checkbox
  static const quick       = Duration(milliseconds: 180);  // icon swap, chip select, label crossfade
  static const standard    = Duration(milliseconds: 260);  // THE WORKHORSE — state on the same surface
  static const reveal      = Duration(milliseconds: 420);  // in-app list/section entrance
  static const page        = Duration(milliseconds: 380);  // route transition
  static const sheetIn     = Duration(milliseconds: 360);
  static const sheetOut    = Duration(milliseconds: 240);  // asymmetric on purpose
  static const emphasised  = Duration(milliseconds: 620);  // first paint of a screen's hero row
  static const ceremonial  = Duration(milliseconds: 900);  // ONE element, ONCE per screen
  static const draw        = Duration(milliseconds: 1100); // Alam trim-path
  static const ambient     = Duration(milliseconds: 6000); // the only infinite loop
  static const staggerStep = Duration(milliseconds: 40);
  static const staggerCap  = Duration(milliseconds: 320);  // items 9…n land together
}
```

**`ambient` is spent exactly once**, on the ember of the application status card while
`users/{uid}.status == 'pending'`. This settles the brief's internal conflict (it nominated both that
ember and a global vignette breathe as "the one infinite animation"): **the global vignette loop is
cut**, so an *approved* member's app contains **zero** infinite animations — the correct end state for
a mourning product.

## 2. Curve tokens

```dart
class AGQCurve {
  static const signature  = Cubic(0.625, 0.05, 0.00, 1.00); // structural, weighted — THE DEFAULT
  static const entrance   = Cubic(0.16,  1.00, 0.30, 1.00); // first paint only
  static const sheet      = Cubic(0.32,  0.72, 0.00, 1.00); // sheets, script cross-fade
  static const glide      = Cubic(0.10,  0.70, 0.00, 1.00); // list items, fast-out long-glide
  static const standard   = Curves.easeOutCubic;
  static const micro      = Curves.easeOutQuad;
  static const reversible = Curves.easeInOutCubic;          // anything that plays backwards
  static const arrive     = Easing.emphasizedDecelerate;    // (0.05,0.7,0.1,1)
  static const depart     = Easing.emphasizedAccelerate;    // (0.3,0,0.8,0.15)
  static const ceremony   = Curves.easeOutExpo;             // the 900 ms moments
  static const scrub      = Curves.linear;                  // anything the finger drives
}
```

`signature = Cubic(0.625, 0.05, 0, 1)` anchors the system: ~62 % of horizontal travel is spent in the
first ~5 % of vertical progress, then a long flat tail into rest. Everything front-loads and settles
slowly; nothing coasts then stops. **Banned:** `fastOutSlowIn` (reads as an unstyled Flutter app),
`Curves.ease` as a default, `elasticOut`, `bounceOut`, `easeOutBack` above 1.10 overshoot.
*Correction to the brief:* its toast-enter row said `Curves.ease`; toast enter uses `arrive`.

## 3. Springs

`SpringDescription(mass: 1, stiffness: k, damping: c)`; ζ = c / (2·√(k·m)).

| Token | k | c | ζ | Use |
|---|---|---|---|---|
| `snappyTap` | 685 | 41.9 | 0.80 | press-scale release, toggle |
| `cardSettle` | 135 | 19.8 | 0.85 | card returning from a drag; Alam splash settle |
| `sheet` | 76 | 15.7 | 0.90 | draggable sheet snap |
| `solemn` | 43 | 13.1 | **1.00** | status changes, anything consequential |
| `scale` | 550 | 46.9 | **1.00** | **every** size change — position may overshoot, size must not |
| `dragRelease` | 80 | 20.0 | 1.12 | swipe-to-dismiss fling; overdamped, no bounce-back |
| `counter` | 100 | 60.0 | 3.00 | totals must never overshoot their value |

Content lives at ζ ≥ 0.95, chrome may reach 0.75, nothing goes below 0.70. The only sub-0.9 instances
in the product are the bottom-nav icon pop (ζ 0.49) and the approval chip (ζ 0.75) — both chrome.
A real `SpringSimulation` is used **only where drag velocity carries over** (`animateWith`); elsewhere
a curve is cheaper and indistinguishable.

## 4. Stagger law and asymmetry

`Duration stagger(int i) => Duration(milliseconds: math.min(i * 40, 320));`

- **40 ms step, hard-clamped at 320 ms.** Items 9…n land together; an uncapped stagger makes a long list
  feel broken, not choreographed. **Grids:** delay = Euclidean cell distance from the origin × 40 ms
  (gallery origin = centre cell; Home sections = top-leading cell).
- **Text:** line 100 ms · word 50 ms · character 30 ms. **Urdu is line-level only** — splitting an
  Arabic-script run below word level destroys contextual shaping and the letters visibly disconnect
  (`16-RESEARCH-FINDINGS.md` §E). Roman Urdu and English may go per character. **RTL:** stagger from the
  last item; cards enter from `dx: +28`, not `−28`.
- **Opening is choreographed, closing is instant** — exit stagger is always 0 ms. A list that
  un-staggers on the way out reads as slow, not as considered.
- Reveal-once, not per scroll pass. `visibility_detector` is unapproved, so the trigger is first-build:
  `ListView.builder` only builds within viewport + `cacheExtent`, and the list holds a `Set<int>
  _revealed`. If items animate too early, drop `cacheExtent` to 120 rather than adding a package.

| Direction | Duration | Curve |
|---|---|---|
| press-in / highlight-on | **0–90 ms** (must feel instantaneous) | `micro` |
| release / highlight-off | **150–180 ms** | `standard` |
| sheet in / out | 360 / 240 | `sheet` / `depart` |
| expand (with stagger) / collapse | 420 + 40 ms per item / 240, **no stagger** | `glide` / `standard` |
| route push / pop | 380 / 300 | `arrive` / `depart` |

Implement with `AnimationController(duration:, reverseDuration:)` and `CurvedAnimation(curve:,
reverseCurve:)` — never two controllers, never `reset() + forward()` on an interruptible surface.

## 5. Interaction → motion map

Every app event; anything not here does not ship. `d` = distance/delta. Only approved packages appear
(`animations`, `flutter_shaders`, `skeletonizer`, `cached_network_image`, and `flutter_animate` for
leaf entrance polish only).

| # | Event | Duration | Curve | d | Flutter API |
|---|---|---|---|---|---|
| 1 | Splash: Alam draws itself | `draw` 1100 | `reversible` | path 0→1, stroke 1.6→2.2 | `CustomPainter` + `PathMetric.extractPath(0, len*t)` |
| 2 | Splash: sheen (once, from t=0.75), then settle | 700 / spring | `ceremony` / `cardSettle` | `uSweep` −0.30→1.30; scale 1.04→1.00 | `alam_sheen.frag` in `ShaderMask(srcIn)`; `animateWith` |
| 3 | Splash: wordmark, then hand-off to the shell | `emphasised` @ +900 / `reveal` | `entrance` / `arrive` | dy 14→0; Alam 1.0→0.34 | `flutter_animate`; `Hero(tag:'alam')` + `flightShuttleBuilder` |
| 4 | Route push / pop; tab switch | 380 / 300; `standard` | `arrive` / `depart`; `standard` | — | `animations` `SharedAxisTransition(horizontal)`; `FadeThroughTransition` |
| 5 | Bottom-nav icon + pill | `quick` / 260 / spring | `micro` / `standard` / ζ0.49 | `Linear`→`Bold`; scale 1.0→1.12 | `AnimatedSwitcher` + `AnimatedAlign` + `AnimatedScale` |
| 6 | Card press; button press | in 90 / out 180; `micro` | `micro` / `standard` | scale 1.0→0.985, fill→`surface4`; scale 0.96 + `selectionClick()` | `AnimatedScale` + `AnimatedContainer` with split durations |
| 7 | Card → detail | 450 | `signature` | container transform | `animations` `OpenContainer`; colours forced to `#171717`/`#0B0B0B`/`#121212`, elevations 0 |
| 8 | Detail hero image | `ceremonial` 900 | `ceremony` | fade 0→1 | `Hero` + `FadeTransition` — one per screen, per session |
| 9 | Detail title lines; body copy | 600 @ 80 ms apart; 300 @ +100 ms | `signature`; `standard` | masked wipe; dy 20→0 | `ClipRect` + animated `Align(heightFactor:)`; `flutter_animate(delay:)` |
| 10 | Screen hero row, first paint; list item reveal (once) | `emphasised`; `reveal` | `entrance`; `glide` | dy 14→0 | `.fadeIn().moveY()`; `Set<int> _revealed` + `stagger(i)` |
| 11 | Bottom sheet open / content stagger / close | 360 / 70 ms step @ +200 / 240 | `sheet` / `glide` / `depart` | dy 100 %→0, `rotateX 5°→0`; dy 20→0 | `showModalBottomSheet` + `Matrix4..setEntry(3,2,0.0008)..rotateX()`; `reverseDuration` |
| 12 | **Locked-feature sheet** (pending or rejected taps a gated tab) | `sheetIn` | `sheet` | as #11 | same as #11; lock glyph fades `quick`. **No shake, no red, no error** |
| 13 | Dialog; segmented control (script picker) | `standard`; 260 / 300 | `standard` | scale 0.96→1.0; indicator slide, label blur 0→2→0 px | `showGeneralDialog` (scrim `#B3000000`); `AnimatedAlign` + `TweenSequence` in `ImageFiltered` |
| 14 | **Language switch (en/ur/ur_Latn)** | `standard` | `standard` | **cross-fade only, no slide** | `AnimatedSwitcher` at shell root — a direction flip must never *animate* |
| 15 | Accordion / disclosure | 200 | `standard` | chevron 0.5 turns | `AnimatedSize(alignment: topCenter)` — **not `ExpansionTile`** |
| 16 | Countdown digit roll; column empties; counter total | 900; 450 + 400; 1200 | sampled ease-out; `standard`; ζ3.00 `counter` | shortest modular path ±5, `trend:-1` | per-digit `ClipRect` + `Transform.translate` on a 0–9 `Column`; `AnimatedSize`; `TweenAnimationBuilder` |
| 17 | Pull to refresh; skeleton loading | drag, release 600; 1900 period | `scrub` / `standard`; `reversible` | trim-path arc `#C8102E`; **pulse, not shimmer** | custom `RefreshIndicator`; `skeletonizer` `PulseEffect` — *overrides the brief; shimmer reads commercial* |
| 18 | Toast enter / swipe dismiss | 400; 200 + 200 unmount | `arrive`; `standard` | dy 100 %→0, stack pitch 14 px, max 3; commit > 45 px OR > 110 px/s, off-axis friction `sign·pow(abs(d),0.7)` | `Overlay` + `AnimatedSlide`; `Transform.translate` — **not `Dismissible`** |
| 19 | Notification insert; swipe to delete (admin) | 320; drag | `standard`; `dragRelease` ζ1.12 | dy 16→0; past-bounds resistance ×0.2 | `SliverAnimatedList`; `animateWith(SpringSimulation)` seeded with real velocity |
| 20 | **Noha script toggle (Urdu ⇄ Roman)** | 300 | `sheet` | shared-axis-Y ±0.15 + fade | `AnimatedSwitcher(transitionBuilder:)` — **in place, never a route push** |
| 21 | Noha verse reveal on scroll; reader/list edge dissolve | 380, 100 ms/line; scroll-driven | `glide`; `scrub` | opacity **0.1**→1.0, blur 8→0, dy 20→0; stops `[0, 0.08, 0.90, 1]` | per-line `flutter_animate`; `ShaderMask(BlendMode.dstIn)` — no shader program |
| 22 | Favourite toggle | `micro` | `micro` | scale 1.0→1.18→1.0, ζ1.00 | optimistic write, `AnimatedScale` + `selectionClick()` |
| 23 | Gallery grid reveal; → viewer; pinch release | 380; `page` 380; spring | `standard`; `arrive`; `scale` ζ1.00 | scale 0.94→1.0, delay = distance-from-centre × 40 | `stagger()` on grid distance; `Hero` + `InteractiveViewer` (**not** `photo_view` — unapproved) |
| 24 | Image load | 300 | `standard` | fade 0→1 | `cached_network_image`, `memCacheWidth` **mandatory** |
| 25 | Home/majlis header collapse; sticky Hijri-month header | scroll-driven; pinned | `scrub` | Alam 1.0→0.58, title 26→18 sp, ls 0.4→1.6, parallax dy ×0.2; height 64, blur σ18 | `SliverPersistentHeaderDelegate.shrinkOffset` (§9); `SliverPersistentHeader(pinned:)` — **the entire `BackdropFilter` budget** |
| 26 | Field focus; field error | 100 / 240; 320 | `micro` / `easeOutQuart`; `scrub` | border→`#C8102E`, underline scaleX 0→1 from centre; shake `[+6,−5,+3,−2,0]` px + `mediumImpact()` | `AnimatedContainer` + `Transform.scale`; `TweenSequence` — **never `elasticOut`** |
| 27 | Form / OTP step change; digit accepted | 300; `micro` | `sheet`; `micro` | direction-aware slide to measured height | `AnimatedSize` + `AnimatedSwitcher` |
| 28 | **Application status ember** (`status=='pending'`) | `ambient` 6000, ∞ | `scrub` | `uTime` on `ember_bloom.frag` (A/B), else `RotationTransition` on a `SweepGradient` border (C) | **the app's only infinite animation**; paused off-screen and when backgrounded |
| 29 | Status rail advance | 900 | `solemn` ζ1.00 | `PathMetric` fill + node pop | `CustomPainter` + `SpringSimulation` — *the brief's 1800 ms node pulse is cut* |
| 30 | **Approval moment** (once, ever) | `ceremonial` 900 | `ceremony` | silver wipe + Sanad corners 600 + chip 0.98→1.0 ζ0.75 + `mediumImpact()` | `alam_sheen.frag` + `PathMetric` |
| 31 | Locked destinations unlocking; rejection surfaced | `reveal`, 40 ms stagger; `standard` | `glide`; `standard` | lock glyph dissolves, label opacity 0.55→1.0; fade only | `AnimatedSwitcher` per nav item; `fgTertiary` + `Broken` icon — **never crimson, never a shake** |
| 32 | QR card entrance; Copy → Copied | 480; 30 ms per glyph, reset 2000 | `easeOutQuart`; `micro` | `{0, dy +60, scale 1.2}` → `{1, 0, 1.0}` | `flutter_animate`; `AnimatedSwitcher` per glyph in a `Row` |
| 33 | Hold-to-confirm (admin destructive) | 3000 | `scrub` | fill 0→1; haptics at 25/50/75 %, `heavyImpact()` at 1.0 | `AnimationController` + `FractionallySizedBox` |
| 34 | Offline / stale chip; force-update gate | `quick`; `standard` | `micro`; `standard` | fade + `AnimatedSize`; fade only, non-dismissible | driven by `metadata.isFromCache`; full-screen route, no drama |
| 35 | Cover-flow of upcoming majalis | drag-driven | `scrub` | rotateY ≤ 24°, dz −46, scale −10 % | `PageView` + `Matrix4` (§11) |
| 36 | Admin portal, everything | 250 | `standard` | **fade only** — no translate, no spring, stagger ≤ 30 ms | — |

### 5.1 Amendment — onboarding page turn (client-directed, 2026-08-13)

| Interaction | Motion | Duration/curve |
|---|---|---|
| Onboarding page turn | **Depth parallax without shear**: leaving page drifts 36 px against the reading direction, scales to 0.94, dims to 0.60; incoming page reverses. **No rotation of any kind** — the Welcome page carries the Alam and the Nastaliq name, which are never rotated, sheared or flipped (brief restraint rule 4). Mirrored in RTL. Collapses to a plain swipe under reduce-motion. | follows the PageView drag / `page` + `signature` on button advance |

Added at the client's explicit direction for a more dimensional first-run
(conversation, 2026-08-13, "surprise me" review cycle) after the adversarial
review correctly flagged the earlier `rotateY` implementation as both
unsanctioned and a shear of protected marks. The rotation was removed; the
depth treatment above is the sanctioned form. Constants live with the
implementation (`_ParallaxPage`) until a second consumer justifies tokens.

## 6. Reduce motion — the substitution rule

One `MotionScope` `InheritedWidget` above every screen, reading `MediaQuery.disableAnimationsOf`.
`flutter_animate` has **no** reduce-motion support (§B), so every `.animate()` call site routes its
durations through it. **The rule: cross-fades replace movement; opacity and colour survive; nothing is
removed from the screen.** A reduce-motion user gets the same story at the same beat, without
vestibular triggers.

| Category | Reduced behaviour |
|---|---|
| translate, scale, rotate, `Matrix4` perspective, parallax | `Duration.zero`, **end value applied immediately** |
| scroll-scrub `t = f(offset)` | snapped to 0 or 1 at the midpoint, cross-faded over 150 ms |
| path draw (`PathMetric`) | drawn complete, fades in over 150 ms |
| stagger | `Duration.zero` for all i |
| opacity, colour, blur-to-0 | **clamped to 150 ms**, curve `micro` |
| route transitions | `FadeThroughTransition`, 150 ms |
| the ember (∞) | **stopped**; static crimson hairline at 30 % |
| shaders | the Tier-C static fallback in §7 |
| haptics | **unchanged** — reduce-motion is vestibular, not tactile |

```dart
// lib/core/motion/motion_scope.dart
Duration spatial(Duration d) => reduced ? Duration.zero : d;
Duration fade(Duration d)    => reduced ? const Duration(milliseconds: 150) : d;
Duration stagger(int i)      => reduced ? Duration.zero : Duration(milliseconds: math.min(i*40, 320));
bool get ambientAllowed      => !reduced && tier != DeviceTier.c;   // == PerfPolicy.isHigh (03 §7.2)
```

## 7. Performance tiers

Classified once at startup from `device_info_plus`, cached for the session, persisted only on demotion.
**A:** Android `sdkInt >= 31` **and** cores ≥ 8 **and** `physicalRamSize >= 6144` MB; iOS ≥ 4 GB RAM on
15+. **B:** Android `sdkInt >= 26` **and** `physicalRamSize >= 3072` MB; all other iOS. **C:** the rest,
or demoted. **Jank watchdog (built Day 1, never retrofitted):** see `docs/03-ARCHITECTURE.md` §7.2 — a
rolling 120-frame window with **> 25 %** of frames over 32 ms, twice in one session, demotes one tier
permanently and persists `perf.tierFloor`. It **never promotes**. (A "≥ 8 of 120" trigger is 6.7 % and
would demote a device on a single unlucky scroll; the watchdog is a stability control, so the looser
threshold is the correct one.) Every fallback below is a `Widget` chosen by tier at build time, never a
runtime `if` inside `paint()`.

| Effect | A | B | C / reduce-motion fallback |
|---|---|---|---|
| `alam_sheen.frag` | ✅ | ✅ | `LinearGradient(135°, [#ACAFBC, #FFFFFF])` in the same `ShaderMask`, no sweep |
| `grain_vignette.frag` | ✅ | 256² WebP tile + `RadialGradient` | flat `#0B0B0B` |
| `ember_bloom.frag` | ✅ | ✅ (`uIntensity` × 0.6) | `RadialGradient(center (0,1.15), r 0.62, [#C8102E @ 8 %, transparent])` |
| Global grain layer (256² WebP, `softLight`, 4.5 %) | ✅ | ✅ | ❌ |
| `BackdropFilter` (sticky header only) | σ 18 | σ 10 | flat `#171717 @ 92 %` scrim |
| `Matrix4` perspective (§10) | ✅ | ✅ | ✅ — 0 KB, no fill-rate cost |
| Cover-flow `PageView`; scroll-scrub hero | ✅ | ✅ | plain snapping list; scrub without parallax |
| 3D Alam WebView route (§12) — **not in Phase 1, ADR-0016 pending** | — | — | — |
| Particles / `drawRawAtlas` | **not in Phase 1** | — | — |

## 8. 3D and shaders

*Maximum 3D, minimum app size* uniquely determines the answer: **3D is computed on the GPU at runtime,
not shipped as assets.**

| Approach | Download cost | Verdict |
|---|---|---|
| GLSL `FragmentProgram` × 3 | **~20 KB total** (5–8 KB each) | ✅ **ship** |
| `Matrix4` perspective, `Flow`, `CustomPainter`, `SliverPersistentHeader` scrub | **0 KB** | ✅ **ship** |
| One WebView `<model-viewer>` route | ≤ 1.0 MB (`.glb` + local JS) | ✅ ship, opaque, tier-gated (§12) |
| `flutter_unity_widget` | **+25–60 MB per ABI** | ❌ 1–2.4× the entire size budget |
| `thermion_flutter` (Filament) | +8–20 MB, arm64-only, bus factor 1 | ❌ |
| `three_js` · `o3d` · `flutter_scene` | Android crashes · dead · `master` channel only | ❌ |
| Image sequences (36 frames @ 480²) | ~33 MB **decoded RAM** | ❌ |

~20 KB of shaders against a ≤ 25 MB Play budget is **0.08 %**. Unity would cost 100–240 % of the whole
budget for a worse fit: it cannot render Nastaliq, and a game engine's default vocabulary — bounce,
overshoot, particles — is exactly what azadari forbids.

**Universal shader rules**, from `16-RESEARCH-FINDINGS.md` §B; all three `.frag` files obey all seven:
(1) `FlutterFragCoord()`, **never** `gl_FragCoord` — Impeller does not rewrite it; (2) `precision
mediump float;` — Adreno executes mediump materially faster; (3) **static loop bounds only**; (4) **no
GLSL array literals** (`vec3[](…)`) — documented runtime crash, use named `const vec3`; (5)
**premultiplied output** `vec4(rgb * a, a)`; (6) the `#ifdef IMPELLER_TARGET_OPENGLES` y-flip guard,
because budget Indian devices land on Impeller's GLES backend which flips Y; (7) **small rects only** —
cost = `pixels × instructions`, so total shaded area per screen ≤ **700 000 device pixels** (≈ 27 % of a
1080×2400 panel). Two shaders co-exist on exactly one screen — the splash — where nothing scrolls.

```yaml
flutter:
  shaders: [assets/shaders/alam_sheen.frag, assets/shaders/grain_vignette.frag, assets/shaders/ember_bloom.frag]
```

### 8.1 `alam_sheen.frag` — silver metallic sweep

`ShaderMask(blendMode: BlendMode.srcIn)` over the Alam vector and the wordmark; rect ≤ 200×240 dp.
Drives #2, #30 and the QR plate's single pass.

```glsl
#version 460 core
#include <flutter/runtime_effect.glsl>
precision mediump float;
layout(location = 0) uniform vec2  uSize;      // rect size, logical px
layout(location = 1) uniform float uSweep;     // sweep head, -0.30 .. 1.30 (parked at -0.30)
layout(location = 2) uniform float uAngle;     // radians; 1.9199 = 110 deg (1.2217 = 70 deg in RTL)
layout(location = 3) uniform float uMetalMix;  // 1.0; 0.0 = flat #E8E8EA on tier C
layout(location = 4) uniform float uMinLum;    // 0.0 graphics; 0.5412 (#8A8F94) whenever masking text
layout(location = 5) uniform float uOpacity;   // 1.0
out vec4 fragColor;
// named consts, never an array literal — array literals can crash at runtime on Impeller
const vec3 S0=vec3(0.431,0.451,0.471), S1=vec3(0.847,0.859,0.874), S2=vec3(0.949,0.957,0.965);
const vec3 S3=vec3(0.604,0.627,0.651), S4=vec3(0.357,0.376,0.396), FLAT=vec3(0.910,0.910,0.918);
void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  vec2  dir = vec2(cos(uAngle), sin(uAngle));
  float t   = clamp(dot(uv - 0.5, dir) + 0.5, 0.0, 1.0);
  vec3  m   = mix(S0, S1, smoothstep(0.00, 0.31, t));
  m = mix(m, S2, smoothstep(0.31, 0.44, t));
  m = mix(m, S3, smoothstep(0.44, 0.62, t));
  m = mix(m, S4, smoothstep(0.62, 1.00, t));
  m = max(mix(FLAT, m, uMetalMix), vec3(uMinLum));            // WCAG floor when masking text
  float band = 1.0 - smoothstep(0.0, 0.10, abs(t - uSweep));  // 40/50/60 band, half-width 0.10
  m = clamp(m + band * band * 0.55, 0.0, 1.0);                // this tightness reads as metal, not neon
  float a = clamp(uOpacity, 0.0, 1.0);
  fragColor = vec4(m * a, a);                                 // premultiplied
}
```

`uAngle` mirrors to 70° in RTL so the light travels with the reading direction. `uMinLum` **must** be
`0.5412` when the mask covers text — the ramp's darkest stop is 3.0:1 and fails AA. Metal is permitted
only at ≥ 28 sp and never carries meaning alone.

### 8.2 `grain_vignette.frag` — film grain + vignette

**Tier A only, bounded plates only.** The *global* grain stays a 256² WebP tile at 4.5 % `softLight`;
this shader exists for the three plates where banding is visible on a real OLED — the splash plate
(240×240 dp behind the Alam), the majlis-detail hero, the album cover header. **Never** installed at
`MaterialApp.builder`.

```glsl
#version 460 core
#include <flutter/runtime_effect.glsl>
precision mediump float;
layout(location = 0) uniform vec2  uSize;
layout(location = 1) uniform float uTime;      // seconds; held at 0.0 under reduce-motion
layout(location = 2) uniform float uGrain;     // 0.045
layout(location = 3) uniform float uVignette;  // 0.55
layout(location = 4) uniform float uVigStart;  // 0.35
layout(location = 5) uniform float uSeed;      // 15.0
layout(location = 6) uniform float uOpacity;   // 1.0
out vec4 fragColor;
const vec3 INK = vec3(0.043, 0.043, 0.043);    // #0B0B0B
void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv   = frag / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  float tq = floor(uTime * 12.0);        // quantised to 12 fps — 60 fps grain reads as TV static
  float n  = 0.0;
  for (int i = 0; i < 2; i++) {          // two static taps; the bound is a literal
    vec2 p = frag * (1.0 + float(i) * 0.61) + vec2(tq * 37.0, tq * 17.0) + uSeed;
    n += fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
  }
  float ga  = abs(n) * uGrain;
  vec3  gc  = vec3(step(0.0, n));        // white speck or black speck
  float asp = uSize.x / max(uSize.y, 1.0);
  float d   = length((uv - 0.5) * vec2(asp, 1.0)) * 1.4142;
  float va  = smoothstep(uVigStart, 1.0, d) * uVignette;
  vec3  rgb = gc * ga + INK * va * (1.0 - ga);                // both premultiplied
  float a   = ga + va * (1.0 - ga);
  fragColor = vec4(rgb, a) * clamp(uOpacity, 0.0, 1.0);
}
```

`uTime` is advanced by the **screen's own controller**, never a global clock, and frozen when the route
is not on top. Under reduce-motion it holds at `0.0`: the grain is still there, it just stops moving.
Grain is texture, not motion.

### 8.3 `ember_bloom.frag` — crimson bloom

Replaces the brief's `SweepGradient → ImageFiltered(σ 75) → Opacity(0.16)` stack, which costs a
`saveLayer` plus a large-radius blur (6–9 ms). One pass on a ≤ 320×320 dp rect does the same job.
Behind the Alam on the splash, and behind the application status card (#28). Tiers A and B.

```glsl
#version 460 core
#include <flutter/runtime_effect.glsl>
precision mediump float;
layout(location = 0) uniform vec2  uSize;
layout(location = 1) uniform float uTime;       // seconds — the ONLY continuous clock in the product
layout(location = 2) uniform vec2  uCenter;     // (0.5, 1.15) — the ember sits below the frame
layout(location = 3) uniform float uRadius;     // 0.62
layout(location = 4) uniform float uIntensity;  // 0.16 (0.08 in Muharram mode)
layout(location = 5) uniform vec3  uColorCore;  // #C8102E (#B9A7A9 in Muharram mode)
layout(location = 6) uniform vec3  uColorEdge;  // #E63946 (#B9A7A9 in Muharram mode)
out vec4 fragColor;
void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  float asp = uSize.x / max(uSize.y, 1.0);
  vec2  p   = (uv - uCenter) * vec2(asp, 1.0);
  float d   = length(p);
  float th  = atan(p.y, p.x);            // hoisted out of the loop — atan is not cheap
  float w   = 0.0;
  for (int i = 0; i < 3; i++) {          // three static lobes: not a perfect circle
    float fi = float(i);
    w += sin(th * (1.0 + fi) + uTime * (0.12 + fi * 0.05)) * (0.045 / (1.0 + fi));
  }
  float fall = 1.0 - smoothstep(0.0, max(uRadius + w, 0.001), d);
  fall = fall * fall;                                    // quadratic falloff reads as a real blur
  float breathe = 0.86 + 0.14 * sin(uTime * 1.0472);     // 2*pi/6 -> an exact 6.000 s cycle
  float a = fall * uIntensity * breathe;
  fragColor = vec4(mix(uColorEdge, uColorCore, fall) * a, a);   // premultiplied
}
```

Muharram mode is a uniform change — not a second shader, not a widget-tree rebuild.

### 8.4 Precaching and the one-instance-forever rule

Impeller precompiles its *built-in* shaders offline; our custom `FragmentProgram`s still compile on
first use, and `--cache-sksl` is dead (Skia-only). A first-use compile on the majlis hero is a visible
hitch, so **all three are compiled and pipeline-warmed during the splash**, inside its 1800 ms budget.

```dart
// lib/core/motion/shaders.dart — the only place a FragmentShader is ever constructed
static Future<void> warmUp() async {
  if (_ready) return;
  for (final name in const ['alam_sheen', 'grain_vignette', 'ember_bloom']) {
    final p = await ui.FragmentProgram.fromAsset('assets/shaders/$name.frag');
    final s = _byName[name] = p.fragmentShader();
    final rec = ui.PictureRecorder();     // compiling is not enough — the GPU pipeline is created on
    ui.Canvas(rec).drawRect(              // first DRAW. Force it on an 8x8 rect, then throw it away.
        const Rect.fromLTWH(0, 0, 8, 8), ui.Paint()..shader = s);
    rec.endRecording().toImageSync(8, 8).dispose();
  }
  _ready = true;
}
```

**One instance, forever.** `FragmentProgram.fragmentShader()` allocates a uniform buffer; calling it
inside `build()` or `paint()` allocates one per frame and is the fastest way to destroy this app's frame
budget. There are **exactly three** `FragmentShader` instances in the process for its entire lifetime;
painters mutate uniforms and never construct one. **Uniform binding: by name** —
`shader.getUniformFloat('uTime')`, `shader.getImageSampler('uTex')` (`docs/16-RESEARCH-FINDINGS.md` §B;
index drift was the old footgun). All binding lives in this one file, so the uniform names appear beside
the `layout(location = …)` declarations they mirror.

## 9. Scroll scrubbing — one clock, never two

**(a) `SliverPersistentHeader` — `shrinkOffset` is already the scrub signal.** No controller, no
listener, no `setState`, no `Ticker`. The correct tool for #25 and the majlis hero, and it is free.

```dart
@override
Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
  final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);   // t IS the progress
  return Stack(children: [
    Positioned.fill(child: Transform.translate(offset: Offset(0, t * 40), child: _child)),
    Opacity(opacity: t > 0.85 ? (t - 0.85) / 0.15 : 0, child: const _CrimsonHairline()),
  ]);
}
```

**(b) `AnimationController.value = f(scrollOffset)`** — when an animation is authored as a
`Tween`/`CurvedAnimation` and must *also* be scroll-driven, drive its **value**, never its playback.

```dart
// WRONG — two clocks compete: the finger's and the controller's ticker
void _onScroll() {
  if (_pos.pixels > 120) _controller.forward();   // starts a 380 ms animation on its own timeline
  else                   _controller.reverse();   // -> lags the finger by up to a full duration,
}                                                 // -> cannot be interrupted cleanly mid-flight,
                                                  // -> rubber-bands when the user scrolls back up,
                                                  // -> and burns a Ticker for an already-animated signal
// RIGHT — one clock: the finger. No Ticker runs at all.
void _onScroll() => _controller.value = (_pos.pixels / 260.0).clamp(0.0, 1.0);
```

`forward()`/`animateTo()` hand the animation to `SchedulerBinding`'s clock. The scroll position is
already a continuous, interruptible, reversible signal driven by the finger; wrapping it in a second
timeline can only add latency and desync. `.value =` is a pure assignment plus a notification. **Always
pass expensive subtrees as `AnimatedBuilder(child:)`** so they build once and only the transform
rebuilds. Under reduce-motion `t` snaps (`raw < 0.5 ? 0.0 : 1.0`) and the two states cross-fade in 150 ms.

## 10. `Matrix4` perspective — the ranges

`Matrix4..setEntry(3, 2, k)`; `k` is the reciprocal camera distance — larger `k` = closer camera =
stronger foreshortening. Declared as `AGQPerspective.{press, lift, sheet, coverFlow}` in `lib/theme/`.

| Surface | `k` | Rotation |
|---|---|---|
| Card press depth | `0.0005` | `rotateX 1.5°` — perceptible only as weight |
| Gallery tile lift | `0.0006` | none (z translate only) |
| Bottom sheet tip-in (#11) | `0.0008` | `rotateX 5° → 0` — the sheet tips toward the viewer |
| **Cover-flow (#35)** | `0.0011` | `rotateY ≤ 24°` — the strongest perspective in the product |
| **Banned** | `≥ 0.003` | fish-eye: gimmicky, and disrespectful in an azadari context |

Perspective is a **spatial** effect: under reduce-motion every matrix collapses to `Matrix4.identity()`.
It costs 0 KB and no fill-rate, so it is the one 3D technique that runs on **all three tiers**.

## 11. The cover-flow `PageView`

Upcoming majalis on Home. Direction-aware, so RTL needs no second code path.

```dart
final _pc = PageController(viewportFraction: 0.74);
PageView.builder(
  controller: _pc, physics: const PageScrollPhysics(), itemCount: events.length,
  itemBuilder: (context, i) {
    final card = MajlisCoverCard(events[i]);                     // built once per index
    final sign = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    return AnimatedBuilder(
      animation: _pc, child: card,
      builder: (context, child) {
        final page = _pc.hasClients && _pc.position.haveDimensions
            ? (_pc.page ?? _pc.initialPage.toDouble()) : _pc.initialPage.toDouble();
        final d = (page - i).clamp(-1.5, 1.5);                   // signed distance from centre
        final m = Matrix4.identity()
          ..setEntry(3, 2, AGQPerspective.coverFlow)             // 0.0011
          ..rotateY(sign * d * 0.42)                             // 0.42 rad = 24.06 deg max
          ..translate(sign * -d * 18.0, 0.0, -d.abs() * 46.0)
          ..scale(1.0 - d.abs() * 0.10);
        return Transform(
          alignment: d < 0 ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
          transform: m,
          child: RepaintBoundary(
            child: Container(   // a scrim, NOT Opacity — Opacity on a non-layer child forces saveLayer
              foregroundDecoration: BoxDecoration(
                  color: AGQColors.bg.withValues(alpha: (d.abs() * 0.45).clamp(0.0, 0.55))),
              child: child)));
      });
  })
```

`child:` keeps the card out of the per-frame rebuild; the dim is a `foregroundDecoration` scrim, not
`Opacity`; `AlignmentDirectional` makes the hinge side follow the locale; `sign` mirrors the gesture in
RTL. On Tier C and under reduce-motion the matrix is identity, the scrim is 0, and this degrades to a
plain snapping carousel.

## 12. The one real 3D model route

> **Not in Phase 1 until `docs/adr/0016-3d-alam-route.md` is Accepted.** Specified here so that ADR has
> something concrete to approve or reject. Until it is Accepted: `PerfPolicy.model3dRoute` is `false` on
> **every** tier (`docs/03-ARCHITECTURE.md` §7.2), the `MOR` entry does not exist, and no document
> describes the route as delivered. The ADR must cover all four of: the two packages, the leaf-route
> lifecycle, the `config/app` kill-switch, and the religious review of the model itself.

A single dedicated, opaque, full-screen route — **"View the Alam in 3D"**, reached from About. Not a
component, not a card, never inside a list.

| Property | Value |
|---|---|
| Route | `/about/alam-3d`, `opaque: true` — a transparent page route would composite the WebView every frame |
| Implementation | `webview_flutter` hosting Google `<model-viewer>` from a **local** asset; the app must work offline in an imambargah |
| Assets | `assets/3d/alam.glb` (Draco, ≤ 600 KB, ≤ 12 k triangles, one 512² metal-roughness map) + `assets/3d/model-viewer.min.js` (≤ 400 KB) — ≤ 1.0 MB of the 25 MB budget |
| Attributes | `camera-controls`, `auto-rotate` **off**, `interaction-prompt="none"`, `shadow-intensity="0"`, `exposure="0.85"`, `environment-image="neutral"`, `background-color="#0B0B0B"` |
| Tier gate | A and B only. Tier C shows the entry **visibly disabled** — "Not available on this device" — consistent with the app's locked-but-visible philosophy |
| RAM | 60–150 MB while open. **Leaf route**: nothing may be pushed on top; a `WidgetsBindingObserver` pops it on `AppLifecycleState.paused`; the controller is disposed in `dispose()` |
| Restraint | **The Alam never rotates on its own.** `auto-rotate` is off permanently — rotation is finger-driven only. Never a loading indicator, never mirrored, never recoloured (`15-AI-EXECUTION-CONTRACT.md` §7) |
| Loading | Opens on the static silver Alam vector; the WebView cross-fades in over `standard` on `onPageFinished`. If that has not fired in 4 s the route stays on the vector with a one-line explanation |

`webview_flutter` / `model_viewer_plus` is **not** on the approved list; it requires
`docs/adr/0016-3d-alam-route.md` and an amendment to `15-AI-EXECUTION-CONTRACT.md` §4 before any code is
written. A new package is an architectural decision, not an implementation detail (`15 §2.2`).

## 13. The twelve signature moments

| # | Moment | Spec |
|---|---|---|
| **M1** | Alam draws itself, then catches the light (splash) | `PathMetric.extractPath(0, len × t)`, 1100 ms `reversible`, stroke 1.6→2.2 px in `alamMetal`. At t = 0.75 `alam_sheen.frag` sweeps `uSweep −0.30→1.30` over 700 ms, once. Settle scale 1.04→1.00 on `cardSettle`. `ember_bloom.frag` at `uIntensity 0.16` behind. Splash total ≤ 1800 ms **including `warmUp()`**, then `Hero(tag:'alam')` |
| **M2** | The Sanad frame — the only ornament | Four L-shaped hairlines, `strokeWidth 1`, `#C8102E @ 50 %`, inset 10 dp, arm 18 dp; one ~30-line `CustomPainter`. Exactly three surfaces: majlis-detail hero, donation QR plate, member card. It draws itself (`PathMetric`, 600 ms `signature`) **only** during M9; elsewhere it is simply present |
| **M3** | The departure-board countdown | `numeralHero` 44 sp, `tabularFigures()`, `height 0.9`, `#E8E8EA`. Per-digit odometer, shortest modular path ±5, `trend:-1` so columns always roll downward, 900 ms sampled ease-out. `ShaderMask` fades 0.25 em top and bottom so digits roll **out of shadow**. Empty hour column: 450 ms fade + `AnimatedSize` 400 ms |
| **M4** | The scroll-scrubbed majlis hero | `SliverPersistentHeader(pinned: true)`, `maxExtent 260`. `t` drives Alam 1.0→0.58, title 26→18 sp, `letterSpacing` 0.4→1.6 (the type *tightens into a wordmark*), parallax `dy = t × 40`, `#C8102E` hairline in above t = 0.85. `BackdropFilter` engages only above t = 0.5 |
| **M5** | Perspective cover-flow of upcoming majalis | §11. `viewportFraction 0.74`, `k = 0.0011`, `rotateY ≤ 24°`, `dz −46`, scale −10 %, scrim to 55 %. Mirrored in RTL; a plain snapping list on Tier C |
| **M6** | The Noha reader breathes instead of scrolling | Verses sit at `opacity 0.1` — always faintly present, never an empty page — and lerp to 1.0 approaching the vertical centre, 200 ms, driven by `ScrollController`. `ShaderMask(dstIn)` stops `[0, 0.08, 0.90, 1]` at both ends so lines dissolve into black rather than being guillotined. **No ambient layer, no grain, no shader, no entrance animation on the lyrics themselves** |
| **M7** | Urdu ⇄ Roman as a change of voice | Shared-axis-Y, 300 ms `sheet`: the Urdu column exits upward as the Roman enters from below, both cross-fading, **in place** — the reader keeps their line. `Directionality` flips for the verse block only, never the chrome. Stanza rule: 1 px `#262626` with a 4 dp `#C8102E` diamond at centre |
| **M8** | Waiting with dignity | No spinner, no percentage, no fake ETA. **Three** statuses stated honestly — `pending`/`approved`/`rejected` from `users/{uid}.status` (*the brief's eight-value list does not exist in `04-DATA-MODEL.md`*), plus local `otpPending`. Rail = `PathMetric` stroke; completed nodes fill `#C8102E`; future nodes are `#2A2A2A` hollow rings with a `Broken` icon. The card carries the ember — the app's **one** infinite animation |
| **M9** | Approval — and it does not celebrate | One silver sheen across the member card, 900 ms `ceremony`; Sanad corners draw in over 600 ms; status chip scales 0.98→1.0 at ζ 0.75; one `mediumImpact()`. Then locked destinations unlock on a 40 ms stagger as their lock glyphs dissolve. No confetti, no sound, no fanfare. **Plays once, ever** — guarded by a `shared_preferences` flag, not by state |
| **M10** | The gallery is a magazine, not a spreadsheet | Quilted mosaic via a hand-written `SliverGridDelegate` (2×2, 1×1, 1×1, 1×2, inverted repeat) — no new dependency. Tiles reveal by distance-from-centre × 40 ms, scale 0.94→1.0. Tap → `Hero` + `AspectRatio` both ends → `InteractiveViewer`. **The global grain is excluded from the viewer** — grain over a photograph of a real event reads as a dirty lens. Chrome fades after 2.5 s idle over 400 ms |
| **M11** | The donation QR is presented, not displayed | `#F5F5F5` plate, radius 20, padding 24, on full black — never an inverted dark QR. Arrives `{dy +60, scale 1.2} → {0, 1.0}` over 480 ms `easeOutQuart`, so it feels *handed to you*. Sanad frame around it. **One** silver sheen passes, once — a looping shimmer would read as "loading" on the one screen where trust is the product. Wrapped in `Directionality(ltr)`: **the QR must never mirror** |
| **M12** | Muharram mode | 1–10 Muharram, from the Hijri date + `config/calendar.hijriOffsetDays`. Accent desaturates `#E63946 → #B9A7A9` (and the ember's uniforms with it); every decorative duration caps at `quick`; `uIntensity` halves to 0.08; Home opens on the schedule; no banners render. **Things are removed, never added.** Nothing flashes |

Deferred to Phase 2, recorded so no agent builds it: the karaoke active-line highlight and lerped
auto-scroll — `nohas`/`nohaBodies` carry no audio field and `just_audio` is unapproved. Cut from Phase 1:
accelerometer parallax (`sensors_plus` unapproved; gyro tilt is a vestibular trigger with no
reduce-motion equivalent) and all particle work.

## 14. Performance budget and measurement

Frame budget on the target device (Snapdragon 4 Gen 2 / Dimensity 6300 class): **≤ 6 ms UI + ≤ 9 ms
raster**. Targets: **p50 ≤ 10 ms, p95 ≤ 16 ms, p99 ≤ 24 ms, zero frames > 40 ms during scroll,
RSS < 250 MB, cold start < 2.5 s.** A rock-solid 60 beats a stuttering 90.

| Effect | Budget | Measurement |
|---|---|---|
| `alam_sheen.frag` (200×240 dp @ dpr 3 ≈ 432 k px) | ≤ 0.8 ms raster | `flutter drive --profile` splash trace → `TimelineSummary.averageFrameRasterizerTimeMillis` over the sweep window |
| `grain_vignette.frag` (plate ≤ 360 dp tall) | ≤ 1.5 ms raster | majlis-hero scroll trace, Tier A against the Tier B WebP path side by side |
| `ember_bloom.frag` (≤ 320×320 dp) | ≤ 0.9 ms raster | 600-frame steady-state trace on the pending Home screen |
| All shaders on one screen; first-use compile | ≤ **700 000 device px**; **0 ms outside splash** | widget test measuring each rect against `devicePixelRatio`; `warmUp()` inside the 1800 ms splash + a debug assert if a painter touches an unwarmed shader |
| `BackdropFilter` | ≤ 4 ms raster, **exactly one on screen** | DevTools raster track + a debug counter asserting ≤ 1 live filter per frame |
| Cover-flow drag; scroll-scrub hero | ≤ 6 ms UI; ≤ 4 ms UI | `flutter drive` fling → `missed_frame_build_budget_count == 0`; assert `SchedulerBinding.transientCallbackCount == 0` during scroll (**no Ticker**) |
| 60-item Noha list stagger | zero frames > 40 ms | `computePercentileFrameBuildTimeMillis(99)` on the scroll scenario |
| Gallery images | `memCacheWidth` on **every** image; cache cap 60/40/24 MB by tier | `imageCache.currentSizeBytes` sampled by the perf driver |
| 3D Alam route — **deferred to ADR-0016, not measured in Phase 1** | RSS delta ≤ 150 MB, released ≤ 2 s after pop | open and pop 5×, assert RSS returns within 20 MB |
| Cold start to first frame; app size | < 2.5 s; ≤ 25 MB delivery, shaders ≤ 20 KB, 3D ≤ 1.0 MB | `--trace-startup` → `timeToFirstFrameMicros`; `bundletool get-size total` on the release AAB, per release |

Thresholds live in `integration_test/perf_driver_test.dart` — beside the assertions that read them, driven
by `test_driver/perf_driver.dart` (`docs/09-QA-TEST-PLAN.md`) — and are enforced in CI: **numbers not in
CI rot.** All
profiling is `--profile` on a real sub-₹10 000 Android device: never debug, never an emulator, never the
developer's own phone alone.

## Open questions

1. **`webview_flutter` / `model_viewer_plus` is unapproved** (§12). *Recommendation:* approve via
   `docs/adr/0016-3d-alam-route.md` — 0007 is already taken by the year-of-birth ADR — scoped to one
   opaque leaf route, tier-gated off on C, behind a remote kill-switch in `config/app` so it can be
   disabled without a release. Until that ADR is Accepted the route is **not in Phase 1**.
2. **Does an Alam 3D model exist?** §12 assumes `assets/3d/alam.glb`. Authoring one from the vector mark
   is a separate deliverable needing review for religious accuracy. *Recommendation:* confirm Day 0; if
   absent, ship Phase 1 without the route rather than authoring an unreviewed sacred object.
3. **Is `grain_vignette.frag` worth its tier gate?** It may not beat the WebP tile plus a
   `RadialGradient` on a real OLED at 4.5 %. *Recommendation:* A/B it Day 1; if the difference is not
   obvious, **delete it and ship two shaders, not three.**
4. **Muharram mode's trigger** depends on `config/calendar.hijriOffsetDays` being set after the local
   moon sighting; if it is late the mode engages a day late. *Recommendation:* an admin override field
   in `config/app` — add it to `docs/04-DATA-MODEL.md` first.
