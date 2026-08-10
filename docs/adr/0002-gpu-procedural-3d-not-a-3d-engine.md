# ADR-0002 — GPU-procedural depth, not a 3D engine

> Governs how every three-dimensional effect in the product is produced — fragment shaders, `Matrix4`
> perspective, `CustomPainter` and `Flow` parallax rather than a real-time 3D renderer — and grants
> the single exception. Binds `docs/07-MOTION-3D-SPEC.md` and the app-size budget.

**Status:** Accepted — 2026-08-10
**Deciders:** Client (decision #4 — "maximum 3D, minimum app size"), lead engineer
**Related:** ADR-0008 (no codegen), `docs/16-RESEARCH-FINDINGS.md` §B

## Context

The client asked for the most three-dimensional interface we can build **and** the smallest possible
download for members on ₹8,000–₹12,000 Android phones and metered data. Those two constraints have
exactly one answer: **compute depth on the GPU at runtime; do not ship it as assets.** Research §B
settles the engine question empirically — every real 3D option is either unshippable or
disproportionate for an app whose whole delivery budget is ≤ 25 MB.

Two engine facts constrain the shader path itself. **Impeller is the only renderer**; on Android it
falls back to Impeller's *OpenGL ES* backend, not to Skia, and that backend **flips Y when sampling
textures** — budget Indian devices land there. And **`--cache-sksl` is dead**: Impeller precompiles
its built-in shaders offline, but our custom `FragmentProgram`s still compile on first use.

## Decision

**Techniques — the whole 3D vocabulary of the app:**

| Technique | Size | Where |
|---|---|---|
| GLSL `FragmentProgram` | **~5–8 KB each** | liquid-metal Alam sweep, film grain + vignette, crimson bloom |
| `Matrix4..setEntry(3, 2, k)` perspective | 0 KB | card tilt, cover-flow carousel, depth transitions |
| `SliverPersistentHeader` `shrinkOffset` scrub | 0 KB | the scroll-scrubbed Majlis hero |
| `CustomPainter` | 0 KB | Alam trim-path draw-on, countdown ring, particles |
| `Flow` + `FlowDelegate` | 0 KB | gallery and list parallax |

**Hard rules, all from research §B:**

1. `k` stays in **0.0005–0.0012**. `0.003+` is fish-eye — unacceptable in an azadari context.
2. **Shaders on small rects only.** Cost is `pixels × instructions`: a non-trivial full-screen shader
   measures **6–12 ms** on a 1080×2400 budget panel (a blown frame), sub-millisecond on a 240×240
   mark. **Never full-screen, never per-list-item.**
3. Every shader guards the GLES path — `#ifdef IMPELLER_TARGET_OPENGLES { uv.y = 1.0 - uv.y; }`.
   Always `FlutterFragCoord()`, never `gl_FragCoord`. Intermediate maths tagged `mediump`.
4. Uniforms bind **by name** (3.44: `shader.getUniformFloat('uTime')`); index drift was the old footgun.
5. **Precache every `FragmentProgram` at splash** (`lib/app/startup/shader_precache.dart`); reuse one
   `FragmentShader` instance for the life of the app.
6. Scroll-linked animation assigns `controller.value = f(scrollOffset)` — **never** `forward()` /
   `animateTo()` (competing clocks lag). Expensive subtrees go through `AnimatedBuilder(child:)`.
7. No vertex shaders, UBO/SSBO, custom varyings, dynamic loops or `TileMode`; GLSL array literals can
   crash at runtime.

**The one exception — deferred, not delivered:** a single dedicated, **opaque, full-screen** "View the
Alam in 3D" route using the WebView `<model-viewer>` path, **tier-gated off on tier C** and disposed on
pop. Never in a list, never behind a transparent route, never on Home.
**This route is out of Phase 1 until `docs/adr/0017-3d-alam-route.md` is Accepted.** This ADR sets the
shape of the exception; it is **not** the approval of the packages it needs. `webview_flutter` +
`model_viewer_plus` are not on the approved dependency list in
`docs/15-AI-EXECUTION-CONTRACT.md` §4, and the model itself is a depiction of the organisation's
identity and needs religious review (`§7`). ADR-0017 must approve all three before the first import;
until then `PerfPolicy.model3dRoute` is `false` on every tier.

## Consequences

**Positive**

- Added binary cost for the entire 3D system is **a few tens of kilobytes** of GLSL, versus +25–60 MB
  (Unity) or +8–20 MB (Filament). The ≤ 25 MB Play delivery budget survives.
- No third-party renderer in the dependency graph, therefore no bus-factor-1 or dead-package risk.
- Effects are parameterised, so the A/B/C tiers scale or drop each one independently and `Motion` can
  zero the spatial component for reduce-motion users.

**Negative — what this costs**

- **There is no real geometry** — no occlusion, no cast shadows, no lighting model. Anything the design
  brief calls "3D" must be reachable with perspective, parallax and procedural shading, and must be
  reviewed against that limit before it is specified.
- **Shaders are hand-written GLSL** with no hot reload, no debugger and a fragile subset. Each must be
  proven on a real budget Android device before it is specified as shipping (Day 1 of the roadmap).
- **First-use compilation** forces a splash-time precache step, charged against the < 2.5 s cold start.
- The GLES Y-flip is invisible on a Vulkan-capable dev device, so two sub-₹10,000 devices are
  mandatory in the test matrix. The 3D-model route costs **60–150 MB RAM while open** and is
  tier-gated, so some members never see the app's most literal 3D feature.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| `flutter_scene` | Requires the Flutter **`master`** channel. Not shippable on a pinned 3.44 stable. |
| `three_js` / `o3d` | Documented Android crashes (RGBELoader) and broken post-processing; `o3d` is dead at ~800 downloads and 20 months stale. |
| `flutter_unity_widget` | **+25–60 MB per ABI**, OOM risk, stable release two years old. Alone it would blow the entire size budget. |
| `thermion_flutter` (Filament) | Best renderer of the set, but **bus factor 1**, arm64-only, +8–20 MB. Unacceptable maintenance risk for a volunteer-run organisation. |
| Pre-rendered image sequences, or scroll-scrubbed video | 36 frames at 480×480 ≈ **33 MB decoded** (longer sequences approach 130 MB RAM); video seeks cost 30–200 ms each on budget Android. |
| `liquid_glass_renderer` | Impeller-only, "computationally intensive on mobile", 16-shape cap, memory spikes. Melts entry-level GPUs. |
| Rive / Lottie | Both technically viable (Rive's runtime is MIT and `.riv` files are tiny; Lottie works with `renderCache: RenderCache.raster` and a capped FPS). Rive's **editor costs ~$9/seat/month** to export for production — an ongoing bill for a donation-funded body — and Lottie is CPU-heavy for complex compositions. Held in reserve, not Phase 1. |
