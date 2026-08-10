# Cluster 03 — Component Libraries B (incl. canvas / WebGL-backed)

Extraction dossier for **Anjuman Gulzar-e-Qasmi** (Flutter, premium dark, #0b0b0b / #171717 / #c8102e / #e63946, silver Alam motif).
Everything below was read from the live sites/registries listed. Values are quoted from the source docs/registry JSON. Anything I inferred is explicitly marked `(inference)`.

---

## Sites covered

| URL | Status | Notes |
|---|---|---|
| https://ui.lukacho.com/ | **Read (good)** | Landing + `/components` index read. Individual component pages **expose full source code** — harvested `background-lights`, `background-grid-beam`, `animated-grid-background`, `marquee`, `image-swiper`, `custom-cursor`, `accordion`. `animated-chart` page did not expose its code (code behind a tab). |
| https://skiper-ui.com/ | **Partial** | Landing + `/docs/quick-start` read. `/components` is client-rendered → returned "Loading…" only. `/llms.txt` and `/r/registry.json` → 404. Got one full component page (`/v1/skiper1`) but its source is behind a "Source Code" button. Component naming scheme confirmed: `/v1/skiperN`, install `npx shadcn add @skiper-ui/skiperN`. |
| https://uiverse.io/ | **Failed (403 Forbidden)** — both `/` and `/elements`. Cloudflare-style block on non-browser agents. **Worked around** via the official GitHub mirror `uiverse-io/galaxy`, which is the same corpus (3,000+ elements, MIT). Directory listing + a real element file read verbatim. |
| https://ui.unlumen.com/ | **Partial → Read via docs host** | `ui.unlumen.com/docs` 307-redirects to `unlumen-ui-docs.vercel.app/docs`. Docs host read fine: full primitive index + per-component prop tables with defaults (`scramble-text`, `progressive-blur`, `shimmering-text`, `text-reveal`, `tilt-card`, `magnetic-button`). Marketing site itself is JS-only. |
| https://pro.beui.dev/ | **Partial** | Landing + `/components` index read (full block inventory + URLs). **No numeric motion values published anywhere public** — it's a paid ($149 lifetime / $24-mo) product; component detail pages are gated. Only qualitative claims ("springs feel native", "transform-only", "reduced-motion states"). |
| https://lightswind.com/ | **Read (excellent)** | Landing + `/components` index read. Key discovery: the **shadcn registry JSON is public at `https://lightswind.com/r/<name>.json` and contains full component source**, including verbatim GLSL. Harvested 15 components incl. a complete fragment shader. |
| https://canvasui.dev/ | **Read (excellent)** | Landing, `/llms.txt`, `/docs`, `/components` (full 33-item registry), and **13 individual component doc pages with complete prop tables and defaults**. This is the highest-value site in the cluster. |

**Access lesson worth reusing:** for shadcn-style libraries, try `<site>/r/<component>.json` before scraping the rendered page. It returned literal source for Lightswind where the HTML page returned marketing copy.

---

# PART 1 — CanvasUI (canvasui.dev)

The single most useful site here. 33 GPU effects, each documented with a full prop table and defaults. **These are effect *recipes*, not just components** — the parameter names are a ready-made vocabulary for a Flutter `FragmentProgram` uniform block.

## 1.1 Architecture (and why it matters to us)

- Renders **real, live DOM inside a `<canvas>`** via the experimental Chrome `html-in-canvas` API (`chrome://flags/#canvas-draw-element`), then runs WebGL shaders that *sample and distort the live UI* — "without screenshots, iframes, or DOM-to-image hacks."
- Runs **outside React's render cycle**; pauses when off-screen; full cleanup on unmount; respects `prefers-reduced-motion`.
- Ships six framework builds (React, Solid, Preact, Vue, Svelte, vanilla TS), MIT + Commons Clause.

> **FLUTTER (structural):** Flutter's equivalent of "shade the live widget tree" is native and *not* experimental. Wrap any subtree in `ShaderMask` (fragment shader gets the child as `sampler2D`), or capture to a texture with `RepaintBoundary`→`toImage()`/`SceneBuilder`, or use `AnimatedSampler` (from the `flutter_shaders` package) which hands you the child as an `ui.Image` every frame without a manual capture. **Flutter is actually the better platform for this whole library.** Drive `uTime` from an `AnimationController(vsync:this)..repeat()`, pointer position from a `Listener`/`MouseRegion` writing to a `ValueNotifier<Offset>`.
>
> Load a `.frag` with `FragmentProgram.fromAsset()`; set uniforms in declaration order via `shader.setFloat(i, v)`; the child image goes in `shader.setImageSampler(0, image)`. Guard everything with `MediaQuery.of(context).disableAnimations` for reduced-motion parity.

## 1.2 The full 33-component registry (verbatim descriptions)

| Component | Effect (verbatim) |
|---|---|
| ASCII Object | "Any GLB/glTF model, SVG, or image floating in a studio scene, redrawn as shape-matched ASCII characters." |
| Asciify | "A soft lens that follows your cursor and redraws the live HTML beneath it as ascii characters." |
| Bend | "Folds the top and bottom of your live HTML over straight virtual edges, like scrolling on the face of a cube." |
| Blaze | "Fire sparks, smoke, and heat distortion rising over your live HTML." |
| Bubble | "A glassy droplet that trails the cursor as blending metaballs and refracts the live page beneath it." |
| Canvas | "Paints your live HTML onto woven artist canvas, with a cursor that drags ridges of wet paint across the weave." |
| Cloth | "Hangs your live HTML on fabric rippling in the wind. Cursor strokes send waves across the cloth." |
| Clouds | "Theme-aware mist that blurs and refracts your live HTML, parted by cursor wind." |
| Decrypt Reveal | "Renders your live HTML as ASCII cipher text that decrypts into the crisp UI around the cursor." |
| Dithered Object | "…rendered through a 1-bit dither." |
| Displacement | "A displacement grid that ripples your live HTML away from the cursor, with color fringing and grain." |
| Droplets | "Rain droplets that run down the screen and refract your live HTML." |
| Flame Wrap | "Wraps any element in a border of fire with molten edges, sparks, and heat shimmer." |
| Force Field | "An energy shield over your live HTML where clicks detonate shockwaves that refract the page." |
| Frost | "A frozen pane of ice over your live HTML that melts under the cursor and refreezes." |
| Glass | "A cursor-following glass lens that refracts your live HTML and zooms in on targets like a crystal ball." |
| Glass Object | "Turns any 3D model, SVG, or image into floating liquid glass with real refraction, dispersion, and frost." |
| Glitch | "Broadcast glitch bursts that tear your live HTML into shifted slices with RGB splits and corrupted blocks." |
| Glyph Rain | "Falling glyph streams that light up your live HTML…" |
| Grid | "3D tiles that ripple in staggered waves around the cursor over your live HTML." |
| Hex Float | "Your live HTML on shiny floating hex tiles with perspective tilt and cursor lift." |
| Laser | "A laser beam near the bottom of the viewport that reveals your live HTML from behind it on scroll." |
| Liquid | "A pointer-driven WebGL fluid simulation that runs over your live HTML." |
| Liquid Object | "Drags any 3D model, SVG, or image through invisible liquid…" |
| Magnify | "A sci-fi scanner lens that magnifies your live HTML inside a HUD reticle, with click ripples that bend the page." |
| Particle Object | "Rebuilds any 3D model, SVG, or image as particles that scatter around the cursor and spring back into shape." |
| Particle Reveal | "Renders your live HTML as fine readable particles that merge into the crisp UI around the cursor." |
| Particle Scroll | "Dissolves your live HTML below a chosen line into fine sand particles that reassemble on scroll." |
| Peel | "Peels your live HTML back from a chosen edge on hover, revealing a second layer underneath." |
| Retro Dither | "A retro dither lens that pixelates your live HTML around the cursor." |
| Ripple | "Water ripples that spread from every click and refract your live HTML like a pond surface." |
| Shatter | "Breaks your live HTML into 3D glass shards that lift, float, and refract around the cursor…" |
| VHS | "Worn tape playback with wave, head-switching noise, chroma bleed, and grain over your live HTML." |

## 1.3 Parameter tables (defaults are the tuned, shipped values — copy them)

### Particle Reveal — *dust that condenses into UI* ★ highest relevance for us
| Prop | Default | Meaning |
|---|---|---|
| `radius` | **500 px** | reveal radius around cursor |
| `softness` | **0.75** | feather of reveal edge as fraction of radius (clamped 0.02–1.0) |
| `size` | **1 px** | particle grain size (clamped min 0.5) |
| `scatter` | **25 px** | how far grains wander from home pixel |
| `drift` | **1** | idle shimmer speed; animation speed = `2.0 + drift*6.0` |
| `aberration` | **40** | chromatic aberration at reveal edge |
| `bend` | **50** | how strongly unrevealed content smears around edge |
| `fade` | **0.85** | how strongly dust specks stand out |
| `threshold` | **0.1** | contrast cut separating UI pixels from empty space (0.6–1.6× grayscale multiplier) |
| `background` | **#000000** | backdrop used to distinguish UI from space |
| `smoothing` | **0.25 s** | damping time for reveal to catch the cursor |

Mechanics documented: WebGL2 fragment shader; hash-based pseudo-random position per pixel cell; distance-based visibility probability; **luminance-driven falloff scaling particle spread**; smoothstep radius feather; RGB channel split at edge.

> **FLUTTER:** `FragmentProgram` + `ShaderMask`/`AnimatedSampler`. Replace "cursor" with **touch point** (`Listener.onPointerMove`) or, better for mobile, an **auto-travelling focus point** driven by a `TweenSequence`. `smoothing: 0.25s` = lerp the uniform toward the target each frame with `t = 1 - exp(-dt/0.25)`. The hash-per-cell is `fract(sin(dot(cell, vec2(12.9898,78.233)))*43758.5453)` in GLSL — Flutter's GLSL ES 1.0 subset supports this fine.

### Particle Scroll — *content below a line is sand; scroll reassembles it* ★★
| Prop | Default |
|---|---|
| `point` | **0.68** (viewport fraction of the formation line) |
| `band` | **420 px** (transition band height) |
| `density` | **2 px** grain spacing (smaller = finer sand) |
| `size` | **1.25 px** scattered grain size |
| `spread` | **220 px** max scatter distance |
| `gravity` | **0.35** (−1…1) downward bias, "like sand settling" |
| `drift` | **0.7** idle float speed |
| `swirl` | **60 px** sideways arc while flying home |
| `stagger` | **0.7** per-particle randomness of reassembly timing |
| `fade` | **0.85** opacity when fully scattered |
| `settle` | **1.2 s** for a row of dust to condense |
| `smoothing` | **0.6 s** damped-scroll catch-up |

> **FLUTTER:** This is a **scroll-linked** shader. Feed `ScrollController.offset` (through a `ScrollNotification` listener) into a `uProgress` uniform. `smoothing 0.6s` → damped follower on the scroll value; this is exactly why it feels expensive — the shader lags the raw scroll. Alternative without shaders: `CustomPainter` drawing `drawRawAtlas` with N sprites (fast path, batched) — good for a few thousand particles at 60 fps on mid Android.

### Decrypt Reveal — *ASCII cipher decoding to real UI* (23 props)
| Prop | Default | | Prop | Default |
|---|---|---|---|---|
| `radius` | **400 px** | | `edgeWidth` | **0.2** (of radius) |
| `softness` | **0.5** | | `edgeFlicker` | **1** |
| `cell` | **10 px** glyph height (4–40) | | `edgeGlow` | **2** (0–3) |
| `aspect` | **0.75** glyph w:h (0.35–1.25) | | `edgeTint` | **0.75** |
| `charset` | printable ASCII | | `aberration` | **10 px** |
| `colored` | **1** (glyph keeps UI colour) | | `passthrough` | **0.15** |
| `color` | **#4ade80** | | `threshold` | **0.025** |
| `brightness` | **1** (0.2–3) | | `background` | **#000000** |
| `legibility` | **1** | | `smoothing` | **0.2 s** |
| `contrast` | **1** (0.3–3) shape-matching | | `scramble` | **0.1** idle mutation fraction |
| `exposure` | **1** (0.2–3) | | `scrambleSpeed` | **6 /s** (0–30) |

> **FLUTTER:** Two routes. (a) True shader: bake the charset into a glyph atlas texture, sample per cell, shape-match by luminance — doable but heavy. (b) **Much cheaper and equally effective on mobile:** do it in Dart at the *string* level — a `Timer.periodic(Duration(milliseconds: 1000~/6))` swapping characters, i.e. the Unlumen `ScrambleText` approach (§4.2) at `scrambleSpeed 6/s`. Use `color #4ade80`→ swap to our **#e63946** or silver `#d8d8d8`.

### Glass — *refracting lens*
`shape` circle | `size` **120 px** | `aspect` **1.7** | `corner` **32 px** | `ior` **1.5** (1–2) | `edge` **0.7** (flat fraction before rim bend) | `bevel` **4** (1–10) | `depth` **250 px** | `aberration` **1** (0–3) | `blur` **0** (0–4) | `reflection` **1** Fresnel rim (0–2) | `shine` **0.01** (0–2) | `zoom` **1.5** (1–3) | `follow` **0.2** (0–1, 1 = instant snap) | `targets` `[data-glass-target]`

### Glass Object — *3D asset as liquid glass*
`ior` **1.75** (1–2.33) | `dispersion` **1.5** (0–2, rainbow fringes) | `roughness` **0.25** (higher = frosted) | `thickness` **4** scene units | `clearcoat` **0.5** | `tint` "" | `tintDensity` **2** | `environmentIntensity` **1** | `highlight` **#066aff** (ring-light accent colour)

> **FLUTTER:** Real IOR refraction of a 3D mesh is out of reach for stock Flutter. Closest: **`flutter_scene` / `three_dart` / a Rive 3D-ish fake**, or — far more practical — **pre-render the Alam in Blender as a 40–60 frame glass loop and play it as a WebP/APNG sequence or Rive**. See §7 "cannot be done".

### Ripple — *water rings from taps* ★★
`amplitude` **0.5** (0–3) | `speed` **0.65** | `wavelength` **80 px** | `rings` **2** crests per train (1–8) | `decay` **1** | `refraction` **100 px** | `dispersion` **0.5** (0–1) | `shine` **0.5** (0–2) | `trigger` `"click"` | `interval` **0** s ambient (0 = off)

> **FLUTTER:** Direct shader port; sum N ring terms `sin(2π*(dist/wavelength) - t*speed)*exp(-decay*age)`. Or fake it entirely with `CustomPainter` drawing 2 concentric `Circle` strokes with `MaskFilter.blur` + `ImageFilter` — cheap and reads well on dark surfaces. Flutter's `InkRipple` is the boring version; this is the cinematic version.

### Displacement — *cell grid shears under a moving pointer*
`grid` **50** cells across (4–100) | `cellAspect` **1** | `radius` **0.1** of grid (0.02–1) | `strength` **0.1** | `threshold` **1000 px/s** min pointer speed | `relaxation` **0.9** per-frame return (0.5–0.99) | `shift` **1** (0–4) | `aberration` **1.5** (0–3) | `grain` **0.1** | `grainSize` **1** | `grainSpeed` **1** | `scramble` **1** on-load scramble that relaxes into place (0–3)

> Note `scramble: 1` — **the component deliberately scrambles on mount and settles**. That's a first-paint idea worth stealing. `relaxation 0.9/frame` ≈ 63% decay in ~10 frames ≈ 165 ms at 60 fps *(inference from the per-frame figure)*.

### Grid — *3D tiles lift in waves*
`tileSize` **150 px** | `gap` **0** | `cornerRadius` **0** | `amplitude` **2.5** | `waveSpeed` **0.5** screen-heights/s | `frequency` **12** | `waveWidth` **0.05** of screen height | `fadeTime` **0.2 s** (to ~⅓ strength) | `maxLift` **1** | `jitter` **0** | `liftHeight` **60 px** | `perspective` **1200 px** | `tilt` **1** | `shading` **0.05** | `tint` **[0, 0.33, 1]** | `tintStrength` **0.1** | `idleRipples` **0 s**

> **FLUTTER:** `perspective: 1200` maps to `Matrix4.identity()..setEntry(3, 2, 1/1200)`. Per-tile lift = `Transform(transform: perspective * translate(0,0,lift))` inside a `GridView`/`Wrap` with a shared `AnimationController` and per-tile phase from distance-to-origin. No shader needed.

### Shatter — *glass shards lift around a focus point*
`radius` **0.4** (of screen height) | `softness` **0.6** | `tileSize` **125 px** | `shards` **1** (0 = square grid, 1 = irregular glass) | `corner` **0** | `lift` **30 px** | `tilt` **2** (0–3) | `scatter` **5 px** | `perspective` **1500 px** | `gapColor` **[0,0,0]** | `shadow` **0.5** (0–2) | `shading` **0.5** | `refraction` **1.5** (0–2) | `dispersion` **0.3** | `floatSpeed` **2** | `strength` **1** | `baseStrength` **0** (lift outside lens) | `followSpeed` **3**

### Frost — *ice pane that melts and refreezes* (29 props)
`frost` **0.05** base coverage | `strength` **0.7** | `contrast` **3** | `crispness` **1** | `highlight` **0.3** sparkle | `highlightStrength` **0.8** | `haze` **0.5** | `tintThin` **[0.82, 0.86, 1.05]** | `tintThick` **[0.92, 0.96, 1.1]** | `tintStrength` **0.3** | `saturation` **1.2** | `brightness` **0.85** | `refraction` **1** | `ior` **1.31** (real ice) | `detail` **2** | `textureScale` **2** | `fresnel` **0.8** | `meltRadius` **0.25** (of height) | `meltNoise` **0.25** | `meltStrength` **0.75** | `refreeze` **2** | `edgeFade` **0.1** | `meltEdges` **true** | **`introDuration` 2.5 s** | `opacity` **0.6** | `shimmer` **0** | `quality` **1** (0.25–1 blur resolution)

> Two transferable ideas: (1) **`quality` as an explicit downscale knob** — render the effect at 0.25–1× and upscale. Do the same in Flutter via `ImageFiltered` on a `FractionallySizedBox`-scaled `RepaintBoundary`, or just render the shader into a smaller `ui.Image`. Essential for cheap Android devices. (2) **`introDuration 2.5 s`** — a slow, once-only settle on mount.

### Clouds — *drifting fog, parted by pointer* ★ (mournful, atmospheric — very on-brief)
`scale` **1** (0.3–3, lower = bigger clouds) | `speed` **0.6** (0–5) | `cover` **0.1** | `density` **2.5** (0–16, how sharply shapes condense out of noise) | `shading` **0.1** | `color` **"auto"** (resolves page background) | `opacity` **0.64** | `shadow` **0.06** | `shadowOffsetX` **200 px** | `shadowOffsetY` **−10 px** | `shadowSoftness` **1** | `wind` **0.6** | `windRadius` **350 px** | `refraction` **0** | `fogBlur` **0** | `quality` **1** (0.2–1)

> **FLUTTER:** Pure procedural FBM noise in a fragment shader — no child sampling needed if `refraction/fogBlur` stay 0. This is the cheapest, most portable canvasui effect to port. `shadowOffsetX 200 / Y −10` gives the fog a **low, raking light direction** — reads as dusk. Perfect over #0b0b0b.

### Glyph Rain — *falling glyphs that light the UI beneath* (21 props)
`charset` katakana+digits | `cell` **15 px** (8–64) | `color` **[0.267, 0.455, 1]** | `headColor` **[0.169, 0.416, 1]** | `speed` **0.2** screen-heights/s (0.05–3) | `speedVariance` **0.5** | `density` **0.15** | `trail` **0.65** | `glow` **1.75** (0–3) | `mutate` **0** | `flicker` **0** | `layers` **2** parallax (1–3) | `dim` **0.5** unlit page dimming | `light` **2.8** drop-light strength | `lightRadius` **240 px** | `lightHeight` **172 px** | `relief` **0.05** emboss | `stir` **0.7** | `stirRadius` **260 px** | `settle` **0.9 s**

> The genuinely clever bit is `dim 0.5` + `light 2.8` + `lightRadius 240`: **the page is darkened and each falling head is a moving light source that re-lights it.** That mechanic, recoloured to warm silver/red, is a beautiful ambient layer for a mourning-themed home screen (falling embers rather than glyphs).

### Laser — *scroll-driven beam that "prints" content into existence* ★★
`speed` **0.3** | `offset` **140 px** from viewport bottom | `color` **[0.05, 0.35, 1]** | `thickness` **6 px** white-hot core | `core` **1** (0–2) | `radius` **20** glow reach | `glow` **2** (0–3) | `wave` **10 px** amplitude of slow waviness | `width` **0.55** of content width, centred + tapered | `flicker` **0.2** | `reveal` **400 px** hot band above the beam | `heat` **1.5** | `shimmer` **12** displacement on revealed content | `sparkle` **0.25** | `reactivity` **1** (scroll amplifies beam)

### Magnify — *HUD scanner lens with tap shockwaves*
`size` **140 px** | `zoom` **1.5** (1–4) | `color` **[0.8, 0.8, 0.8]** | `follow` **0.25** | `hud` **0.8** | booleans: `ring`/`crosshair`/`ticks`/`brackets`/`dot`/`readout` true, `grid` false | `aberration` **0.8** | `haze` **0.2** | `ripples` true | **`rippleSpeed` 900 px/s** | `rippleWidth` **2 px** | `rippleBendWidth` **100 px** | `rippleBend` **20 px** | `rippleGlow` **1** | **`rippleLife` 1.4 s**

> `rippleSpeed 900 px/s` + `rippleLife 1.4 s` = a ring travelling ~1260 px before dying. **These are the two numbers to steal for any tap-shockwave in our app.**

### Peel — *fold a sheet back from an edge*
`side` `"left"` | `mode` `"cursor"` | `reveal` **250 px** | `zone` **200 px** reactive strip | `curl` **300 px** fold cylinder radius | `bow` **75 px** | `shade` **0.25** | `shine` **1** | `shineDistance` **1200 px** | `shineColor` `"auto"` | `bulge` **50 px** | `perspective` **2000 px** | `smoothing` **0.3 s**

### Bend — *page scrolls on the face of a cube*
`zone` **240 px** folded region per edge | `angle` **80°** max (90 = cube edge) | `rounding` **150 px** crease arc | `perspective` **700 px** | `direction` `"in"` | `ease` **240 px** scroll distance over which an edge flattens | `smoothing` **0.1 s** | `top`/`bottom` true | **`tumble` 0.5** (overscroll rubber-band tips the whole face) | **`tilt` 0.5** (face leans toward pointer)

> **FLUTTER:** `Bend` is very achievable — `perspective 700` → `Matrix4..setEntry(3,2,1/700)`, and the top/bottom fold is a `SliverPersistentHeader`/`Transform` pair driven by scroll offset. `tumble 0.5` maps neatly onto Flutter's **`BouncingScrollPhysics` overscroll value** (`ScrollMetrics.extentBefore < 0`) — iOS gives you the rubber band for free; use it to drive the tip angle.

### Blaze — *fire at the bottom of the screen*
`height` **0.97** of screen | `distortion` **0.6** | `distortionScale` **0.5** | `speed` **1** | `sparks` **0.5** | `sparkDensity` **1.5** | `sparkSize` **1** | `layers` **4** (1–10) | `smoke` **0.5** | `glow` **1.5** | **`sparkColor` [1, 0.4, 0.05]** | **`smokeColor` [1, 0.43, 0.1]**

### Flame Wrap — *burning border around any element* (21 props)
`color` **[0.31, 0.54, 1]** | `intensity` **0.5** | `height` **170 px** above top edge | `spread` **8 px** | `radius` **40 px** | `speed` **0.25** | `scale` **0.75** (0 broad licks → 1 fine busy licks) | `turbulence` **0.5** | `turbulenceScale` **0.5** | `turbulenceReach` **25 px** | `sparks` **1.5** | `sparkSize` **0.35** | `sparkDensity` **1** | `sparkSpeed` **1** | `rim` **2.5** molten edge glow | `melt` **4.5** (fire eats into the silhouette) | `distortion` **10 px** heat shimmer | `smoke` **1.5** | `ember` **2** | `scorch` **0**

### Liquid — *pointer-driven Navier-Stokes fluid*
`force` **1.1** | `radius` **0.3** splat | `curl` **1.9** | `intensity` **2** | `distortion` **0.4** | `blend` **5** | **`densityDissipation` 0.96** | **`velocityDissipation` 1** | `pressure` **0.8** | `pressureIterations` **4** | `color` **[0.145, 0.239, 0.867]** | `rainbow` false | **`simResolution` 128** | **`dyeResolution` 512**

> `simResolution 128` / `dyeResolution 512` are the exact quality/perf knobs. **FLUTTER:** a full fluid sim needs ping-pong render targets, which stock `FragmentProgram` cannot do (single-pass, no feedback FBO). See §7.

### Particle Object — *asset rebuilt from particles that scatter and spring back* ★★
`src` GLB/glTF/SVG/PNG/JPEG/WebP/GIF | **`count` 14000** | `size` **2.4 px** | `sizeVariance` **0.6** | `color` "" (blank = keep asset colours) | `radius` **110 px** interaction field | `strength` **1** | `swirl` **0.6** (0–2 tangential) | **`spring` 1** | **`damping` 0.35** (lower = longer wobble) | `drift` **0.6** idle shimmer | `scale` **3** | `xOffset`/`yOffset` **0** | `floatIntensity` **2** | `rotationIntensity` **1** | `floatSpeed` **2** | `orbit` true | `zoom` false | `autoRotate` false | `autoRotateSpeed` **2** | `fov` **65°** | `cameraDistance` **4.2**

> **FLUTTER:** For a 2-D silver Alam this is very doable in a `CustomPainter`: rasterise the logo once to a `ui.Image`, read `byteData` at load, keep every Nth opaque pixel as a particle (14 000 is the reference count; 3 000–6 000 is plenty at phone size), and drive each with `v += (home - p)*spring - v*damping` per frame. Draw with a single `canvas.drawRawAtlas()` call → one draw call, 60 fps. This is the **splash-screen hero**.

---

# PART 2 — Lightswind (lightswind.com)

187 free + 103 pro components + 390 blocks. **Full source is publicly readable at `https://lightswind.com/r/<slug>.json`.** MIT, v3.1.30, React 19 / Next 15 / Tailwind / TS. Claims LCP 0.38 s, CLS 0.00, 60 fps target. Design-system knobs advertised: colour palettes Cyan/Violet/Emerald/Amber; radius variants **Sleek / Max / Square**; universal dark/light with HSL Tailwind tokens; "Glow Intensity" as a design token.

## 2.1 Verbatim GLSL — Smokey Background (the most directly portable asset in this cluster)

```glsl
// vertex
attribute vec4 a_position;
void main() { gl_Position = a_position; }

// fragment
precision mediump float;
uniform vec2 iResolution;
uniform float iTime;
uniform vec2 iMouse;
uniform vec3 u_color;

void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv = fragCoord / iResolution;
    vec2 centeredUV = (2.0 * fragCoord - iResolution.xy) / min(iResolution.x, iResolution.y);
    float time = iTime * 0.5;
    vec2 mouse = iMouse / iResolution;
    vec2 rippleCenter = 2.0 * mouse - 1.0;

    vec2 distortion = centeredUV;
    for (float i = 1.0; i < 8.0; i++) {
        distortion.x += 0.5 / i * cos(i * 2.0 * distortion.y + time + rippleCenter.x * 3.1415);
        distortion.y += 0.5 / i * cos(i * 2.0 * distortion.x + time + rippleCenter.y * 3.1415);
    }
    float wave = abs(sin(distortion.x + distortion.y + time));
    float glow = smoothstep(0.9, 0.2, wave);
    fragColor = vec4(u_color * glow, 1.0);
}
void main() { mainImage(gl_FragColor, gl_FragCoord.xy); }
```
Defaults: `u_color` `#fff`; demo uses `#00fffc`. Time scale **0.5**. 8-iteration harmonic distortion (`0.5/i`). Glow via `smoothstep(0.9, 0.2, wave)` (note the **inverted** range — high wave → 0). Optional Tailwind `backdrop-blur` none→3xl on top.

> **FLUTTER:** Near-1:1 port. Flutter's `FragmentProgram` uses GLSL ES; rewrite the header as
> ```glsl
> #version 460 core
> #include <flutter/runtime_effect.glsl>
> layout(location=0) uniform vec2 iResolution;
> layout(location=1) uniform float iTime;
> layout(location=2) uniform vec2 iMouse;
> layout(location=3) uniform vec3 u_color;
> out vec4 fragColor;
> void main(){ vec2 fragCoord = FlutterFragCoord().xy; /* body unchanged */ }
> ```
> Set `u_color = vec3(0.784, 0.063, 0.180)` for **#c8102e**, keep the whole thing at ~14% opacity over `#0b0b0b`, and drop `time` to `iTime * 0.15` for a slow, mournful drift. Use `CustomPaint` + `Paint()..shader = shader`. This alone gives us a signature living background nobody else's Flutter app has.

## 2.2 Rays Background — rotating conic gradients
Props/defaults: `theme` **"dark"**, `animated` **true**, `animationSpeed` **1**, `opacity` **0.7**, `blurAmount` **6 px**.
Colours: purple `rgba(169,73,207,1)`, yellow `rgba(238,248,86,1)`, pink `rgba(248,72,202,1)`, teal `rgba(119,235,195,1)`, blue `rgba(77,71,214,1)`.
**Durations: clockwise 10 s, counter-clockwise 8 s, slow accent overlay 80 s** (all `/animationSpeed`). Technique: **conic-gradient layers + radial masks, rotated; blur applied to a *static* container for GPU efficiency; blend modes `color-dodge`, `hard-light`, `color-burn`.**

> **FLUTTER:** `SweepGradient` (= conic) inside a `ShaderMask`/`Container.decoration`, wrapped in `RotationTransition` with three controllers at 10 s / 8 s / 80 s. Radial mask = `RadialGradient` in a second `ShaderMask` with `BlendMode.dstIn`. Blend modes: `BlendMode.colorDodge`, `.hardLight`, `.colorBurn` all exist in `dart:ui`. **The "blur the static parent, rotate the child" trick matters** — in Flutter, put `ImageFiltered(imageFilter: ImageFilter.blur(sigmaX:6,sigmaY:6))` *outside* the `RotationTransition` so the blur isn't recomputed per frame.
> Recolour to: `#c8102e`, `#e63946`, `#7a0a1c`, `#d8d8d8` (silver), `#3a3a3a`. Three long, slow rays behind the Alam = exactly the "reverent, cinematic" mood.

## 2.3 Satin Flow — silk/fabric shader ★ (thematically perfect: mourning cloth)
Defaults: `colors` **["#150921", "#371569", "#7822d6"]**, `speed` **1.0**, `scale` **1.0** (×2.2 inside shader), `noiseIntensity` **0.5**, `interactive` **true**, `backdropBlurAmount` "none".
Technique: **3-D gradient noise + FBM at 4 iterations**, domain warping to produce "luxurious silk-like ribbons/folds"; mouse applies radial distortion with **exponential falloff**. Presets: Purple Velvet, Ocean Breeze, Emerald Satin, **Ruby Silk**.

> **FLUTTER:** FBM(4 octaves) + domain warp is ~40 lines of GLSL and runs fine on mobile at 0.5× resolution. **Use the Ruby Silk direction with our palette: `#12060a` → `#5a0d1c` → `#c8102e`.** This is the single best candidate for the majlis-detail or noha-reader background.

## 2.4 Liquid Surface — Three.js + GSAP
Defaults: `speed` **1.2**, `intensity` **1.8**, `grainIntensity` **0.08**, `zoom` **1.0**, `gradientSize` **1.0**, **`gradientCount` 6.0** (up to 12 centres), `color1Weight`/`color2Weight` **1.0**, `darkNavyColor` **#0a0e27**, `scheme` **1**.
Schemes: 1 `#F15A22`/`#0A0E27`/`#F15A22`; 2 `#FF6C50`/`#40DFD0`; 3 `#F15A22`/`#0A0E27`/`#40DFD1`; 4 `#F26633`/`#2C6B6D`/`#D1AF9C`; 5 `#F15A22`/`#004238`/`#000000`.
Shader features: animated gradient centres on sine/cosine paths; multiple radial-gradient influences; ripple/wave distortion from a `TouchTexture` (canvas velocity map); grain overlay; **luminance mixing + gamma correction** at the end.

> Two reusable ideas regardless of platform: **(a)** N moving radial-gradient "centres" summed is a cheap, gorgeous mesh-gradient substitute — in Flutter, 6 `RadialGradient`s composited with `BlendMode.screen`, each centre animated on a Lissajous path, no shader required. **(b)** the `TouchTexture` velocity map: a low-res offscreen buffer where touch stamps decay each frame — in Flutter that's a `ui.Image` you re-render in a `CustomPainter` with an alpha-decay overlay.

## 2.5 Particles Background
`colors` **['#ff223e', '#5d1eb2', '#ff7300']**, `size` **3** (randomised), counts **60 desktop / 50 tablet / 40 mobile**, `speed` **2**, `line_linked` **disabled**, `opacity` **1**, `out_mode: 'out'`, `retina_detect: true`. SVG glow filter `feGaussianBlur stdDeviation="3.5"` + `feMerge`.

> Note the **mobile particle budget of 40**. Also note `#ff223e` is within a hair of our `#e63946` — the palette relationship (hot red + violet + orange) is a validated "ember" triad. **FLUTTER:** 40–80 particles in a `CustomPainter` with `drawCircle` + `MaskFilter.blur(BlurStyle.normal, 3.5)` reproduces this exactly.

## 2.6 UI components with hard numbers

**ShinyText** (metallic sweep — directly relevant to our silver identity)
`speed` **3 s**, `intensity` **1**, `shineWidth` **0**, `delay` **0**, `repeat` infinite, `direction` "left-to-right", `gradientType` "linear".
Base `hsl(var(--foreground)/20)`, shine `hsl(var(--primary)/20)`.
Mechanic: `background-size: 200% 100%`, animate `background-position` **`100% 0%` → `-100% 0%`**, `ease: "linear"`, with `background-clip: text`. Gradient built as
`linear-gradient(90deg, base, transparent (50-w/2-5)%, shine (50-w/2)%, shine (50+w/2)%, transparent (50+w/2+5)%, base)`.
Vertical directions swap to `180deg`/`0deg` with `background-size: 100% 200%`.

> **FLUTTER:** `ShaderMask(blendMode: BlendMode.srcIn, shaderCallback: (r) => LinearGradient(colors:[...], stops:[...], begin/end, transform: GradientTranslation(x)).createShader(r))` driven by an `AnimationController(duration: 3s)..repeat()` with `Curves.linear`. Silver spec for us: base `#8a8a8a`, shine `#ffffff`, stops as above, 3 s linear. Apply to the wordmark "انجمن گلزارِ قاسمی" on splash and to section headers.

**ScrollReveal** (word/line reveal)
`enableBlur` true, **`baseOpacity` 0.1**, `baseRotation` **3°**, **`blurStrength` 4 px**, **`staggerDelay` 0.05 s**, `threshold` 0.5, **`duration` 0.8 s**, **`springConfig` {damping: 25, stiffness: 100, mass: 1}**, size "lg", align "left".
Hidden: `opacity 0.1, blur 4px, y +20px` → Visible: `opacity 1, blur 0, y 0`. Container stagger 0.05 s with a 0.1 s initial delay.

**Unlumen TextReveal** (same family, different tuning — see §4): `opacity 0.1 → 1`, `blur 8px → 0`, `duration 0.5`, `stagger 0.05`, `ease easeOut`, `threshold 0.85`, `splitBy: "words"`.

> **FLUTTER:** `flutter_animate`: `Text(w).animate().fadeIn(begin: 0.1, duration: 800.ms).blurXY(begin: 4, end: 0).moveY(begin: 20, end: 0)` with `.animate(delay: (i*50).ms)`. For the spring version use `SpringSimulation(SpringDescription(mass:1, stiffness:100, damping:25), …)` — that config is **underdamped-ish**, ζ = 25/(2√(100·1)) = **1.25 → slightly overdamped, no visible bounce**. That's the right choice for reverent content: settle, don't bounce.

**Dock** (bottom nav with magnification)
`magnification` **70 px**, `distance` **200 px**, **`spring` {mass: 0.1, stiffness: 150, damping: 12}**, `baseItemSize` **50 px**, `panelHeight` **64 px**, `dockHeight` **256 px**, label transition **0.18 s**, dock height `transition-all duration-300`, `gap-4`, `rounded-full`, `badgeColor bg-red-500`.
ζ = 12/(2√(150·0.1)) = **0.49 → clearly bouncy.** Deliberate: nav should feel springy.

**SlideToConfirm** ★ (perfect for donation / enrollment submit)
Width **320 px**, height **56 px**; track = width − height; thumb = height − 8 px.
**Completion threshold: `x >= trackWidth * 0.9`.** Spring **stiffness 400, damping 30** (ζ = 30/(2√400) = 0.75, mild bounce).
Background fill transition **0.3 s**; text animations 0.3 s with 0.1 s delays; spinner **1.1 s/cycle**; icon scale **0.2 s**. Success `#22c55e`; idle bg `var(--primary)/0.05`; success bg green/0.1.
Label opacity fades 100→0 **across the first 50 % of drag**.

**GlowingCards / GlowingCard**
`glowRadius` **25 rem**, `glowOpacity` **1**, **`animationDuration` 400 ms**, `gap` 2.5 rem, `maxWidth` 75 rem, `padding` 3rem 1.5rem, `borderRadius` 1rem; card: `rounded-2xl`, `minWidth 14rem`, `p-6`, `transition-all duration-400`. Default `glowColor #3b82f6`; demo trio `#10b981` / `#8b5cf6` / `#f59e0b`.

**MagicCard** (pointer spotlight)
Card 300 px wide, **4:3**; spotlight blur `feGaussianBlur stdDeviation="28"`; filter chain **`saturate(5) brightness(1.3) contrast(1.4)`**; effect-layer image `scale 3.4`; translate multipliers `50cqi` / `50cqh`; backdrop `blur-sm saturate-[4.2] brightness-[2.5] contrast-[2.5]`; transitions **300 ms**; active `scale(0.99) translateY(1px)`; border 2 px neutral-200/neutral-800; radius **12 px**.
Pointer normalised to **−1…1** into `--pointer-x/--pointer-y`; reset to **(−10,−10)** on leave.

> The `(-10,-10)` off-canvas reset is a nice trick: no separate "is hovering" boolean, the spotlight just leaves the card. **FLUTTER:** `ValueNotifier<Offset>` set to `Offset(-10,-10)` on `onExit`; feed a `RadialGradient` centre in a `ShaderMask`. `saturate(5)/brightness(1.3)/contrast(1.4)` → `ColorFilter.matrix([...])` (compose a saturation matrix ×5 with a brightness/contrast matrix).

**ScrollTimeline** ★ (majlis / 1933-history timeline)
Defaults: `animationOrder` "sequential", `cardAlignment` "alternating", `lineColor` `bg-primary/30`, `activeColor` `bg-primary`, `progressLineWidth` **2**, `progressLineCap` "round", `dateFormat` "badge", `revealAnimation` "fade", `connectorStyle` "line", `parallaxIntensity` **0.2**, `perspective` false, `smoothScroll` true.
`useScroll` offset `["start start", "end end"]`; **spring smoothing {stiffness: 100, damping: 30, restDelta: 0.001}**; progress height 0 %→100 %.
Progress line: gradient `#22d3ee → #6366f1 → #a855f7`, **dual-layer box-shadow glow at 15 px and 25 px**, plus a **travelling "comet" 5 px diameter with radial gradient, pulsing on a 2 s cycle**.
Card reveal **0.7 s**; base delays — simultaneous **0 ms**, staggered **200 ms × index**, sequential **300 ms × index**.

> **FLUTTER:** `CustomScrollView` + a `CustomPainter` line whose fill fraction comes from a spring-damped `ScrollController.offset`. The comet is a 5 px `drawCircle` with a `RadialGradient` shader at `t = progress`, plus a `TweenAnimationBuilder` 2 s pulse on radius/opacity. Recolour the gradient to `#7a0a1c → #c8102e → #e63946` and reduce the glow to 15 px only (25 px reads neon).

**3D Hover Gallery** ★ (photo gallery)
`perspective` **1000 px**; `rotateY` **±24°** (left/right of the active item); `transformStyle: preserve-3d`; active `flex: 5.8`; hover `scale 1.05`; inactive min-width **60 px**, active min-width **280 px**.
**Layout spring {stiffness: 100, damping: 17}; rotateY spring {stiffness: 90, damping: 15}**; filter transition 0.3 s; scale animation 0.5 s; **ease curve `cubic-bezier(0.1, 0.7, 0, 1)`**.
Content stagger: category **0.05 s**, title **0.1 s**, description **0.15 s**, button **0.2 s**.

> `cubic-bezier(0.1, 0.7, 0, 1)` is a very aggressive "fast out, long glide" — **FLUTTER: `Cubic(0.1, 0.7, 0.0, 1.0)`** (literally the same four numbers). Worth adding to our theme as `AppCurves.glide`.

**LiquidGlassButton** — full shadow specs
Backdrop: `backdrop-blur-md saturate-[220%]`.
Dark-mode shadow (use this one):
`0 20px 40px -6px rgba(0,0,0,0.7), 0 8px 18px -4px rgba(0,0,0,0.5), inset 0 2px 1.5px 0 rgba(255,255,255,0.4), 0 0 0 1px rgba(255,255,255,0.2), inset 0 -4px 8px 0 rgba(0,0,0,0.5)`
Light-mode: `0 16px 35px -6px rgba(15,23,42,0.25), 0 6px 15px -4px rgba(15,23,42,0.15), inset 0 2.5px 1.5px 0 rgba(255,255,255,0.95), 0 0 0 1px rgba(255,255,255,0.85), inset 0 -4px 8px 0 rgba(0,0,0,0.15), inset 3px 0 4px 0 rgba(255,255,255,0.5), inset -3px 0 4px 0 rgba(255,255,255,0.5)`
Radii: buttons `rounded-full`; glossy overlay `border-radius: 100px 100px 45% 45%`; prism ring `0 0 100px 100px`.
Glossy gradient: `linear-gradient(180deg, rgba(255,255,255,0.95) 0%, rgba(255,255,255,0.4) 40%, rgba(255,255,255,0) 100%)`.
Motion: `whileHover {scale: 1.035, y: -2}`, `whileTap {scale: 0.95, y: +3}`, **spring {stiffness: 450, damping: 25}** (ζ = 0.59, snappy with a small overshoot).

> **FLUTTER:** Flutter `BoxShadow` has no spread-negative-offset semantics identical to CSS `-6px` spread, but you get very close with `BoxShadow(color, offset: Offset(0,20), blurRadius: 40, spreadRadius: -6)` — `spreadRadius` accepts negatives. **Inset shadows do not exist in Flutter's `BoxDecoration`.** Reproduce the two inset highlights with a `Stack`: a 1–2 px `Container` with a top-aligned white-opacity `LinearGradient`, and a bottom-aligned black gradient. `0 0 0 1px rgba(255,255,255,0.2)` → `Border.all(color: Colors.white.withOpacity(0.2), width: 1)`. `backdrop-blur-md saturate-220%` → `BackdropFilter(filter: ImageFilter.compose(outer: ColorFilter.matrix(saturation 2.2), inner: ImageFilter.blur(sigmaX: 12, sigmaY: 12)))`.

**ElectroBorder** (neon/electric outline)
`feTurbulence baseFrequency="0.02" numOctaves="8"` primary + a second at `baseFrequency="0.03"`; `feDisplacementMap scale="35"` (× `distortion`); `feBlend mode="lighten"`.
Animate: `dur="6s"` (÷ `animationSpeed`), offsets `dy="600;0"` and `dx="0;-600"`, `repeatCount="indefinite"`.
Border `2px solid #00fffc`; glow layer 1 blur `borderWidth*1.2` px at opacity **0.1**; glow layer 2 blur **30 px** at opacity **0.5**; aura radial gradient blur `30*1.2 = 36 px` at opacity **0.7**.
Props: `distortion` 1, `animationSpeed` 0.8, `radius` "inherit", `glow`/`aura`/`effects` all true.

> **FLUTTER:** No `feTurbulence`. Two options: (a) a small fragment shader doing FBM-warped SDF-of-a-rounded-rect — the honest port; (b) cheap fake: three stacked `Container`s with `BoxShadow` of increasing `blurRadius` (2.4, 30, 36 px) at opacities 0.1 / 0.5 / 0.7 and a `SweepGradient` border rotating on a 6 s controller. Recolour `#00fffc` → **`#e63946`** and drop opacity ~30 % — cyan-neon at full strength violates our brief.

**MorphingNavigation** (pill that collapses on scroll)
`scrollThreshold` **100 px**, `initialTop` **70**, `compactTop` **20**, **`animationDuration` 1 s**, `theme` "glass".
Desktop nav: height **100 → 90 px**, width **500 → 90 px**, `borderRadius: 9999`. Mobile: fixed 70×70 circle.
Link entrance `{opacity: 0, scale: 0.5} → {opacity: 1, scale: 1}` with **`delay: i * 0.1`**; hamburger button 60×60 with **0.2 s** entrance delay; overlay `bg-black/20 backdrop-blur-sm`; menu modal `{opacity:0, scale:0.95} → {1, 1}` over **0.3 s**.
Glass theme = `bg-white/5 border-white/10`. Dark theme = `bg-black/80 border-gray-800`.

> `bg-white/5` + `border-white/10` over near-black is exactly the right glass recipe for our surfaces — 5 % white fill, 10 % white hairline. **Adopt as a token: `AppColors.glassFill = Colors.white.withOpacity(0.05)`, `AppColors.glassStroke = Colors.white.withOpacity(0.10)`.**

**HamburgerMenuOverlay** ★ (circular clip reveal)
`clip-path: circle(0px at <btnX> <btnY>)` → `circle(150% at <btnX> <btnY>)`;
**transition `clip-path <duration>s cubic-bezier(0.25, 0.46, 0.45, 0.94)`** (= CSS `easeOutQuad`), duration configurable 0.5–3 s.
Items: `translateX(-200px) → 0`, `opacity 0 → 1`, **0.3 s ease**, `transitionDelay: index * 0.1s`.
Defaults: button `#6c8cff`, text `#ffffff`; Escape closes; blur backdrop optional.

> **FLUTTER:** `ClipPath` with a custom `CircleClipper(center, radius)` animated 0 → `1.5 * max(w,h)` via `AnimationController` + `CurvedAnimation(curve: Curves.easeOutQuad)` — or literally `Cubic(0.25, 0.46, 0.45, 0.94)`. This is the classic "material reveal from the FAB" and it looks expensive.

**ImageTrailEffect**
`maxTrailImages` **5**; trigger when pointer travel `> window.innerWidth / triggerDistance` with `triggerDistance` **20** (i.e. every ~5 % of width); distance via `Math.hypot`.
Active transition **500 ms** with `ease-out-expo`; fallback **300 ms**; fade timeout **1500 ms**.
State: `scale-0 opacity-0` → `scale-100 opacity-100`; centred via `-translate-x-1/2 -translate-y-1/2`.
**z-index counter increments per image and resets to 1 above 40** — a neat overflow guard.

**CountUp**
`duration` **2 s**, `decimals` 0, separator ",".
Animation presets: `default {type:"tween"}`, `bounce {type:"spring", bounce:0.25}`, `spring {stiffness:100, damping:10}`, `gentle {stiffness:60, damping:15}`, `energetic {stiffness:300, damping:20}`.
Easings as cubic-bezier: linear `[0,0,1,1]`, easeIn `[0.42,0,1,1]`, easeOut `[0,0,0.58,1]`, easeInOut `[0.42,0,0.58,1]`.
Triggered by IntersectionObserver.

> Use **`gentle` {60, 15}** (ζ = 15/(2√60) = 0.97, critically damped) for our stats — no bounce. **FLUTTER:** `TweenAnimationBuilder<double>` + `Curves.easeOutCubic` over 2 s, or `SpringSimulation(SpringDescription(mass:1, stiffness:60, damping:15))`.

**AuroraTextEffect** — four blurred blobs behind text
Layer size **60vw × 60vw**, `blur-lg`, `mix-blend-overlay`, container `mix-blend-lighten` (dark: `mix-blend-darken`).
Organic blob radius keyframes (`aurora-border`, **6 s**, `ease-in-out`, `alternate`):
`37% 29% 27% 27% / 28% 25% 41% 37%` → `47% 29% 39% 49% / 61% 19% 66% 26%` → `57% 23% 47% 72% / 63% 17% 66% 33%` → `28% 49% 29% 100% / 93% 20% 64% 25%` → back.
Path keyframes `aurora-1..4` durations **5 s, 5 s, 3 s, 13 s**, all `ease-in-out`, `alternate`, infinite.
Default colours cyan-400 / yellow-400 / green-400 / primary. `fontSize: clamp(3rem, 8vw, 7rem)`.

> The **13 s outlier duration** among 5/5/3 is what stops it looking like a loop. Steal that principle: give one layer a prime-ish, much longer period. **FLUTTER:** four `AnimatedPositioned`/`Transform.translate` blurred `Container`s inside a `ShaderMask(blendMode: BlendMode.srcATop)` over the text; blob shape via `BorderRadius.only` with animated `Radius.elliptical(x,y)` — CSS's 8-value radius maps to Flutter's four `Radius.elliptical` corners exactly.

**TextParticleAnimation** (text → canvas particles)
`resolution` **4** (sampling density), `pixelSize` **3**, `hoverRadius` **60**, `repelForce` **15**, `clickRadius` **300**, `clickForce` **80**, **`springForce` 0.08**, **`friction` 0.85**.
Pipeline: draw text → read `ImageData` → opaque pixels become particles → `requestAnimationFrame` loop with repulsion + spring-to-origin + friction; draw with `fillRect(x, y, pixelSize, pixelSize)`.

> **This is the single easiest high-impact effect to port.** `springForce 0.08` / `friction 0.85` are the two magic numbers: `v = (v + (home - p) * 0.08) * 0.85`. FLUTTER: paint text to a `ui.Image` via `PictureRecorder`, `toByteData()`, sample every 4th pixel, then `canvas.drawRawAtlas` or `drawPoints(PointMode.points, …, strokeWidth: 3)`.

**TopLoader** (route/progress bar)
`height` **4 px**, `color` `#33C3F0`, `speed` **200 ms**, `minimum` **0.08**, `trickleRate` **0.02**, `trickleSpeed` **800 ms**, `zIndex` 1031, `easing` "ease", `showSpinner` true.
`boxShadow: 0 0 15px <color>, 0 0 8px <color>`; `transform: translate3d(-(100 - progress*100)%, 0, 0)`; `transition: transform 200ms ease`.
Progress increment `(1 - n) * clamp(random()*n, 0.1, 0.95)`; trickle `+= 0.02 * random()`; **clamped at 0.994** so it never completes early. Spinner `rotate(0→360deg)` **400 ms linear infinite**.

> The `0.994` clamp + `minimum 0.08` start + random trickle is the whole "feels like it's working" illusion. Reuse verbatim, recolour to `#c8102e` with `0 0 15px` glow.

**SpectrumLoader** — size 48, strokeWidth 4, duration 2 s; main rotation **−360° over `duration*1.5` = 3 s linear infinite**; stroke-dashoffset animates `[1.05, 2.1, 3.15]` over 2 s `easeInOut`; six radial gradients `["#ff8000","#00ff19","#9900ff","#ffff00","#FF0000","#00CCFF"]`; glow via `feGaussianBlur stdDeviation="1.2"` + saturation-boost colour matrix; background ring at `opacity 0.08`.

> **The `opacity 0.08` background ring is the detail that makes spinners look designed rather than default.** Adopt: every determinate/indeterminate ring in our app gets a 0.08-alpha track.

**StackList** — `{opacity:0, y:20, scale:0.95}` → `{1, 0, 1}`, exit `{opacity:0, y:-20, scale:0.95}`, **duration 0.3 s, delay index × 0.05 s**; chevron `rotate 0↔180` over **0.3 s**; `gap-4`, `p-4`, icon `w-12 h-12 rounded-xl`, card `rounded-2xl shadow-sm`.

> **This is the default list-entrance recipe of the whole cluster** and it recurs almost identically across three libraries: **y +20 px, scale 0.95, opacity 0, 300 ms, 50 ms stagger.** Treat it as the house standard.

## 2.7 Lightswind full component inventory (names only — useful as an idea index)

**3D (23):** 3D Image Ring · Ascii Wave · 3D Image Carousel · 3D Carousel · 3D Glass Coin Carousel · 3D Image Slider · 3D Hover Gallery · 3D Marquee · 3D Model Viewer · 3D Perspective Card · 3D Scroll Trigger · 3D Slider · Angled Slider · Beam Circle · 3D Beam Circle · Chain Carousel · Infinite Drift · Hanging ID Card · Plasma Globe · Stylish Carousel · Cool Slide Gallery · Scroll Carousel · Sparkle Navbar
**Components (47):** Animated Copy Button · Animated Notification · Code Hover Cards · Count Up · Dock · Drag Order List · Draggable Reorder List · Electro Border · Expandable Search Bar · Expandable Speed Dial · Glass Folder · Globe · Glowing Cards · Hamburger Menu Overlay · Image Reveal · Image Trail Effect · Interactive Card · Interactive Gradient Card · iPhone16 Pro · Lens · Magic Card · Magic Loader · Morphing Navigation · Orbit Card · Password Strength Indicator · Scroll Cards · Scroll Paragraph · Scroll List · Scroll Timeline · Seasonal Hover Cards · Slide To Confirm · Sliding Cards · Sliding Logo Marquee · Spectrum Loader · Stack List · Team Carousel · Terminal Card · Top Loader · Top Sticky Bar · Trusted Users · Ripple Loader · Woofy Hover Image · Cinematic Scroll · Marquee Menu · Fluid Action Panel · Knowledge Convergence · Animated Meteors Link
**Backgrounds (33):** Animated Flow · Animated Wave · Animated Bubble Particles · Aurora Shader · Beam Grid · Dot Grid · Fall Beam · Grid Dot · Gradient · Hell · Interactive Grid · Particles · Rays · Reflect · Smokey · Liquid Surface · Shader · Satin Flow · Nebula Flow · Sparkle Particles · Stripes · Wave · Quantum Field · Vector Flow · Neural Link · Magnetic Field · Ether Waves · Fluid Chrome · Cyber Hive · Cosmic Singularity · Holographic Wave · Cosmic Dust · Wavy Ripple
**Text (10):** Aurora Text Effect · Scroll Reveal · Shiny Text · Text Scroll Marquee · Typing Text · Rolling Text 3D · 3D Scroll Paragraph · Video Text · Looping Words · Text Particle Animation
**Buttons (12):** Border Beam · Confetti · Fluid · Glitch · Gradient · Holo · Liquid Glass · Magnetic · Ripple · Shine · Stardust · Trial
Plus: Cursors (5), Liquid Glass suite (15), UI Elements (23), Form Controls (13), Layout (6), Navigation (4).

**BorderBeam** props (from the docs page): `size` **50 px**, `duration` **6 s**, `colorFrom`/`colorTo` (defaults purple shades), `delay`, `speedMultiplier`, `glowIntensity`, `reverse`, `pauseOnHover`, `borderWidth`, `borderRadius`.

---

# PART 3 — Lukacho UI (ui.lukacho.com)

React + Tailwind + Framer Motion, no extra UI lib. 21 free components. **Component pages expose full source** — the most "readable" site of the cluster after the registries.

**Component index:** Accordion · Account · Animated Chart · Animated Grid Background · Animated Pricing · Background Grid Beam · Background Lights · Copy To Clipboard · Custom Cursor · Dropdown Menu · Feedback · Figma Cursor · Image Swiper · Link · Marquee · Maxed Seo · Mock Browser · Pricing · Side Menu Button · Skeleton · Tab List.

### Background Lights — the entire component (verbatim)
```tsx
<div className="w-full h-full relative bottom-[-200px]"
  style={{
    background: 'conic-gradient(from 180deg at 50% 50%, var(--blue-500) 0deg, var(--cyan-400) 180deg, var(--yellow-400) 1turn)',
    filter: 'blur(75px)',
    opacity: '20%'
  }} />
```
Three numbers do all the work: **conic gradient from 180deg at 50% 50%, `blur(75px)`, `opacity 20%`**, pushed **200 px below** the container so only the top glow bleeds in.

> **FLUTTER:** `SweepGradient(center: Alignment.center, startAngle: π, endAngle: 3π, colors: [...])` in a `Container` decoration, wrapped in `ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 75, sigmaY: 75))`, `Opacity(0.20)`, positioned with `Positioned(bottom: -200)`. **Our version:** `#c8102e` 0° → `#e63946` 180° → `#6b6b6b` 360°, opacity 0.16 over `#0b0b0b`. Put it behind the splash Alam and behind the home dashboard header. Cost: one blurred gradient, effectively free.

### Background Grid Beam — animated SVG gradient travelling along paths
```
path d="M31 .5h32M0 .5h32m30 31h32m-1 0h32m-1 31h32M62.5 32V0m62 63V31"  strokeWidth=1.5  stroke="url(#grad1)"
motion.linearGradient:
  initial { x1:'40%', x2:'50%', y1:'160%', y2:'180%' }
  animate { x1:'0%',  x2:'10%', y1:'-40%', y2:'-20%' }
  transition { duration: 1.8, repeat: Infinity, repeatType:'loop', ease:'linear', repeatDelay: 2 }
stops: #18CCFC @0 (opacity 0) → #18CCFC → #6344F5 @0.325 → #AE48FF @1 (opacity 0)
```
> The technique: **don't animate the path — animate the gradient's coordinate space across it.** Duration **1.8 s**, then a **2 s repeatDelay** so it reads as an occasional pulse, not a constant loop.
> **FLUTTER:** `CustomPainter` drawing the same path with `Paint()..shader = LinearGradient(colors, stops).createShader(rect)` where `rect` is animated by a `Tween<Rect>` over 1.8 s, sequenced with a 2 s idle via `TweenSequence` or `Interval(0, 1.8/3.8)` on a 3.8 s controller. Recolour to `#e63946 → #c8102e → transparent` — silver-red circuitry behind the Alam.

### Animated Grid Background (Tiles)
Grid of `md:w-12 sm:h-12 w-9 h-9` cells with `border-l` / `border-r border-t`, `dark:border-neutral-900 border-neutral-200`.
`whileHover: { backgroundColor: 'var(--tile)', transition: { duration: 0 } }` then `animate: { transition: { duration: 2 } }`.
CSS var: `.dark body { --tile: var(--neutral-900) }`.

> **The whole trick is asymmetric timing: hover-in is `duration: 0` (instant), hover-out is `duration: 2` (a 2-second slow fade).** That asymmetry is what makes grid backgrounds feel alive. Default `rows: 100, cols: 10`.
> **FLUTTER:** `AnimatedContainer` can't have different in/out durations, so use an `AnimationController` per cell with `forward(from: 1.0)` on touch (instant set) and `reverse(duration: 2s)` on release — or `TweenAnimationBuilder` keyed on a timestamp. For a touch device, wire it to `onTapDown` and let the 2 s fade trail the finger across the grid. Border colour `#171717` on `#0b0b0b` base.

### Marquee
```js
animation: { marquee: 'marquee var(--duration, 30s) linear infinite' }
keyframes: { marquee: { to: { transform: 'translateX(-50%)' } } }
```
Children rendered **twice**; container `overflow-hidden`, `max-w-[90vw]`, `py-5`; default **30 s linear infinite**.
> **FLUTTER:** two copies in a `Row` inside a `ClipRect`, translated by `-0.5 * width * controller.value` with a 30 s linear `AnimationController..repeat()`. Add edge fade with `ShaderMask` + `LinearGradient([transparent, black, black, transparent], stops:[0, .08, .92, 1])` and `BlendMode.dstIn`.

### Image Swiper
`drag="x"`, `dragConstraints {left:0, right:0}`, **`dragMomentum: false`**;
transition **`{type:'spring', damping: 18, stiffness: 90, duration: 0.2}`** (ζ = 18/(2√90) = 0.95 — critically damped, no bounce);
transform `translateX(-${index * 100}%)`; **drag threshold ±10 px**.
> Threshold of only **10 px** makes it feel eager. `dragMomentum: false` = no flick inertia, deliberate/controlled. **FLUTTER:** `PageView` with `PageController(viewportFraction: 1)` + `ScrollPhysics` override, or a `GestureDetector` + `AnimationController.animateWith(SpringSimulation(SpringDescription(mass:1, stiffness:90, damping:18), …))`.

### Accordion
`initial {height: 0, pointerEvents: 'none'}` → `{height: 'fit-content', pointerEvents: 'auto', marginTop: '1rem'}`, **`transition {duration: 0.2}`**, `layout` prop on `motion.dd`, chevron rotates **180°**, `aria-hidden` toggles.
> **200 ms is notably fast** — most accordions use 300. **FLUTTER:** `AnimatedSize(duration: 200ms, curve: Curves.easeOutCubic)` or `SizeTransition`; `pointerEvents:'none'` → `IgnorePointer`.

### Custom Cursor
Uses `useMotionValue(0)` for x/y; states `initial/animate {scale:1, opacity:1}`, **`exit {scale:0, opacity:0}`**; SVG rotated `-70deg`; `pointerEvents:'none'`. **No custom spring configured** (Framer defaults).
> Not portable to mobile, but the **exit `scale:0` + `opacity:0`** pattern is the right dismissal for any floating affordance (FAB, tooltip, toast) — `ScaleTransition` + `FadeTransition` in an `AnimatedSwitcher`.

---

# PART 4 — Unlumen UI (ui.unlumen.com → unlumen-ui-docs.vercel.app)

Tailwind + **Motion** (motion.dev), shadcn patterns, forked from Animate UI. Repos: `wicki-leonard-emf/unlumen-ui-pv`, `leovvx/unlumen-ui-docs`. Stated philosophy: "Design is one of the first signals a product sends" — polish as a trust signal, premium over feature-count. Docs sections include `/docs/accessibility`, `/docs/mcp`, `/docs/troubleshooting`, `/docs/changelog`.

**Primitives index (26):** Command Menu · Cursor · Floating Tooltip · Glowing Badge · Highlight · Kbd · Magnetic Button · Orbiting Skills · Progressive Blur · Scramble Text · Shimmer Skeleton · Shimmering Text · Slider · Switch · Text Reveal · Theme Switch · Tilt Card · Tilt · Tooltip Preview · Velocity Highlight — plus Buttons (Copy, Glow, Refresh) and Effects (Clipped Circle, Count Up, Math Graph).

### ScrambleText
`scrambleSpeed` **50 ms** per tick · `scrambledLetterCount` **2** (chars shown ahead of the reveal) · `characters` `"abcdefghijklmnopqrstuvwxyz!@#$%^&*()_+"` · `autoStart` true · `delay` 0 · callbacks `onStart`/`onComplete`.
A11y: an `sr-only` span holds the final text; the animated span is `aria-hidden="true"`.
> **Only 2 scrambled characters ahead of the cursor** — that restraint is why it reads as decoding rather than noise. **FLUTTER:** `Timer.periodic(50ms)` incrementing `visibleCount`, building `text.substring(0, n) + randomChars(2)`. Wrap in `Semantics(label: finalText, child: ExcludeSemantics(child: animatedText))` — the exact Flutter analogue of their sr-only/aria-hidden pair.

### ProgressiveBlur ★★ (edge-fade for scrolling lists — huge for us)
`side` **"bottom"** · `strength` **4 px** · `size` **"160px"** · `tint` **true** · `tintStrength` **1**.
Implementation: **one** `backdrop-filter: blur(4px)` div masked by `linear-gradient` from opaque at 50 % to transparent at 100 %; direction per side. Tint via `color-mix(in oklch, var(--background) <tintStrength*100>%, transparent)`.
Explicit perf note: "a single `backdropFilter` div" instead of stacked layers, "minimizing compositing surfaces for GPU efficiency."
> **FLUTTER:** `Stack` → `Positioned(bottom:0, height:160, child: ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX:4, sigmaY:4), child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors:[Color(0x000b0b0b), Color(0xFF0b0b0b)], begin: Alignment.topCenter, end: Alignment.bottomCenter))))))`. **Note the mask goes opaque only at 50 %** — the top half of the band is fully transparent, so the blur ramps in gently. Height 160 px, blur σ 4. Use on every scrolling list (majlis, noha, gallery) so content dissolves into the black chrome instead of being hard-cut.

### ShimmeringText
`duration` **2 s** · `delay` 0 · `repeat` true · **`repeatDelay` 0.5 s** · `startOnView` true · `once` false · **`spread` 2** (multiplied by text length → `dynamicSpread`) · `color`/`shimmerColor` overrides.
Gradient: `linear-gradient(90deg, transparent calc(50% - var(--spread)), var(--shimmer-color), transparent calc(50% + var(--spread)))`; animates `background-position` **100% center → 0% center**.
> Compare with Lightswind ShinyText (3 s, no repeatDelay, 200 % bg-size). Unlumen's version scales the highlight width to the string length — smarter for varying labels. **The 0.5 s `repeatDelay` is what stops it feeling like a loading skeleton.**

### TextReveal
`splitBy` **"words"** · `staggerDelay` **0.05 s** · `duration` **0.5 s** · `once` true · `threshold` **0.85** · `as` "p".
```js
initial={{ opacity: 0.1, filter: "blur(8px)" }}
animate={{ opacity: 1, filter: "blur(0px)" }}
transition={{ duration, delay: i * staggerDelay, ease: "easeOut" }}
```
> **`opacity: 0.1` rather than 0** — the words are always faintly present, so the paragraph never has a jarring empty state. **Critical for the Noha reader:** the text should be *there*, dim, and brighten as you read. `threshold 0.85` = reveal completes when the element is 85 % up the viewport.
> **FLUTTER:** `flutter_animate` `.fadeIn(begin: 0.1, duration: 500.ms, curve: Curves.easeOut).blurXY(begin: 8, end: 0)` per word, `delay: (i*50).ms`. Blur per-word is expensive; for long noha use `ShaderMask` with a moving `LinearGradient` over the whole paragraph instead — same read, one layer.

### MagneticButton
`radius` **100 px** · `strength` **0.5** (0–1) · **`springOptions {stiffness: 150, damping: 15, mass: 0.1}`**.
Displacement = `(1 - dist/radius) * strength`. ζ = 15/(2√(150·0.1)) = **0.61** — noticeable overshoot.
> Pointer-only, so on mobile repurpose it: on `onTapDown`, offset the button 4–6 px **toward the touch point** with that spring, then release. Feels physical. **FLUTTER:** `AnimationController.animateWith(SpringSimulation(SpringDescription(mass: 0.1, stiffness: 150, damping: 15), start, end, velocity))` driving a `Transform.translate`.

### TiltCard / Tilt
`rotationFactor` **11** (degrees max) — perspective/spring/glare not published on the docs page.
> 11° is a good ceiling; most tilt cards overdo it at 20–25°. **FLUTTER:** `Matrix4.identity()..setEntry(3,2,0.001)..rotateX(-dy*11°)..rotateY(dx*11°)` inside `Transform`, driven by `accelerometerEvents` from `sensors_plus` (gyro-tilt is the mobile-native version of mouse-tilt — very premium, and nobody expects it).

---

# PART 5 — Uiverse (via `uiverse-io/galaxy` GitHub mirror)

`uiverse.io` itself returned **403 on every path**. The official mirror is the same corpus: **3,000+ MIT elements**, 12 k stars, 3,977 commits. Contributions flow one-way from the site into the repo.
**Folders:** Buttons · Cards · Checkboxes · Forms · Inputs · Notifications · Patterns · Radio-buttons · Toggle-switches · Tooltips · Loaders.
**File convention:** `<author>_<adjective>-<animal>-<n>.html`, each a self-contained HTML + `<style>` block, either plain CSS or Tailwind. Raw URLs work: `https://raw.githubusercontent.com/uiverse-io/galaxy/main/<folder>/<file>.html` — **that is the way to mine this library programmatically.**

### Example read verbatim: `loaders/Admin12121_black-sheep-17.html` — isometric 3-D box-stacking loader
This is representative of the *craft ceiling* of the collection, so the technique is worth recording.
```css
.loader { --duration: 3s; --primary: rgba(39,94,254,1); --primary-light: #2f71ff;
          width: 200px; height: 320px; transform-style: preserve-3d; }
@media (max-width: 480px) { .loader { zoom: 0.44; } }
/* isometric camera, applied to every cube: */
transform: rotateY(-47deg) rotateX(-15deg) rotateZ(15deg) scale(1);
/* cube faces built from ::before/::after of a 48×48 div: */
::before { --rx:90deg; --ry:0deg;  --x:0;    --y:-24px; --z:24px; filter: brightness(1.2); }
::after  { --rx:0deg;  --ry:90deg; --x:24px; --y:0;     --z:24px; filter: brightness(1.4); }
```
- **8 boxes**, each with its own `box-moveN` + `box-scaleN` keyframes on a shared **3 s linear infinite** timeline.
- Stagger is encoded as **keyframe percentages, not delays**: box0 moves at 12 %, box1 at 16 %, box2 at 20 % … box7 at 40 % — i.e. **4 % apart = 120 ms apart** on a 3 s loop. Scale-in lags the move by exactly 6 %.
- All boxes converge to `translate(0,0)` at **52 %**, rise to `-32px` at **80 %**, then drop to `+188px` at **90–100 %**.
- Ground plane: `scale(0)` until 65 %, `scale(1)` 75–90 %, back to 0 at 100 %. Ground shine `opacity 0 → 0.2` between 75–87 %.
- Cube shading is done purely with `filter: brightness(1.2)` on one face and `1.4` on the other — **no lighting maths, just two brightness multipliers.**

> **FLUTTER:** The isometric camera `rotateY(-47°) rotateX(-15°) rotateZ(15°)` transfers directly to `Matrix4..rotateY(-0.820)..rotateX(-0.262)..rotateZ(0.262)`. Three faces = three `Container`s in a `Stack` with per-face `Transform` and `ColorFilter.mode(Colors.white.withOpacity(...), BlendMode.plus)` (or just three pre-computed shades of the same hue at ×1.0 / ×1.2 / ×1.4 lightness). **The real takeaway is the authoring technique: put the stagger in the keyframes of a single shared controller rather than in N delayed controllers.** In Flutter that's one `AnimationController(duration: 3s)..repeat()` + `Interval(0.12, 0.25)`, `Interval(0.16, 0.29)`, … per box. Far cheaper than 8 controllers.
> Recolour `--primary` to `#c8102e`, `--primary-light` to `#e63946`, ground `#171717`.

---

# PART 6 — Skiper UI & beUI Pro (limited public data)

## Skiper UI (skiper-ui.com)
- Claims **106+ components**; naming is `/v1/skiperN`; install `npx shadcn add @skiper-ui/skiperN`. Pro requires `SKIPER_LICENSE_KEY` in `.env.local` + a Bearer-token registry entry in `components.json`.
- **Dependency set (tells you what techniques they use):** `framer-motion`, `tailwindcss`, `react`, `clsx`, `lucide-react`, **`react-use-measure`**, **`gsap`**. `react-use-measure` = they animate to *measured* sizes (shared-element / auto-height morphs). GSAP alongside Framer = scroll-driven timelines.
- Named components observed: **Dynamic Island** (free), Image Reveal, Hover Members, Things Drag and Scroll, Devouring Details Sign In, Vercel Tooltip, Aave Token Swap, Image Cursor Trail. `skiper1` = "Anime js scrollbar" — a scroll-progress indicator with floating cards that appear during scroll, exporting `Content` + `ScrollBar` with `activeSection` / `showScrollCard` state.
- **No numeric values are published on any public page.** Source is behind a "Source Code" button / paywall. A community clone (`nischayhq/skiper-ui`) lists component files: `ai-input.tsx`, `badge-button.tsx`, `card-carousel.tsx`, `minimal-card.tsx`, `skiper-card.tsx`, `theme-toggle-button.tsx`, `wrap-button.tsx`.

> Transferable ideas without numbers: **(1) Dynamic Island** — a single pill that morphs size/shape/content per app state. FLUTTER: `AnimatedContainer` + `AnimatedSize` + `AnimatedSwitcher`, or `Hero`/`PageRouteBuilder` for the expand-to-sheet case. **(2) `react-use-measure` pattern** — measure target content, animate the container to that exact height instead of `fit-content`. Flutter equivalent: `AnimatedSize` (which does this natively) or a `LayoutBuilder` + `ValueNotifier<double>`. **(3) "Devouring Details Sign In"** — a login form that transforms rather than navigates; ours should do the same between login/register/OTP.

## beUI Pro (pro.beui.dev)
Paid ($149 lifetime / $24 mo). Next + React + Tailwind + Framer Motion.
**Inventory (component + block counts, useful as an IA checklist):** Animated Dropdown · Flip Card · Morphic Tooltip · Morphic Card Modal · Data Table · Auth · Onboarding · Step Form · Empty States · Agent Chat Input · Navbar (4) · Hero (7) · Pricing (8) · Footer (3) · Features (6) · Content (4) · Logo Cloud (4) · Testimonials (5) · Stats (6) · CTA (7) · Trust & Security (3) · Announcement Banners (4) · Use Cases (5) · How It Works (5) · Image Galleries (3) · Newsletter (3) · Contact/Routing Desk (3) · Integrations (4) · Comparison (1) · Team (4) · FAQ (3). Pages: Auth, Onboarding, About, Careers, Changelog, Blog, 404, plus 5 landing templates.
**Motion doctrine (qualitative only, no numbers published):** "the springs feel native"; **transform-only animations** for 60 fps; reduced-motion states shipped; light/dark parity with "no theme bugs"; interactions described as **"quiet, fast."**

> Two principles worth adopting verbatim: **transform-only** (never animate layout properties — in Flutter that means `Transform`/`FractionalTranslation`/`Opacity`, and `RepaintBoundary` around anything that moves) and **"quiet, fast"** — which is exactly the register our mournful-but-warm brief needs. Also note **"Empty States"** and **"Step Form"** are first-class components in a serious library; we need both (empty majlis list, empty gallery, multi-step enrollment).

---

# PART 7 — Flutter translation cheat-sheet

## 7.1 Recurring numbers across all seven libraries (the "house style" of 2026 premium UI)

| Thing | Consensus value | Sources |
|---|---|---|
| List/card entrance | `opacity 0→1`, `y +20→0`, `scale 0.95→1`, **300 ms**, **50 ms stagger** | Lightswind StackList, ScrollReveal, Unlumen TextReveal |
| Text reveal initial opacity | **0.1, not 0** | Lightswind ScrollReveal, Unlumen TextReveal |
| Reveal blur | **4 px** (Lightswind) / **8 px** (Unlumen) → 0 | both |
| Accordion / expand | **200–300 ms** | Lukacho 0.2 s, Lightswind chevron 0.3 s |
| Hover/press feedback | **300 ms**, `scale 0.99`, `translateY 1px` | Lightswind MagicCard |
| Press (button) | `scale 0.95, y +3`; release `scale 1.035, y −2`; spring **{450, 25}** | Lightswind LiquidGlassButton |
| Marquee | **30 s linear infinite**, content duplicated | Lukacho |
| Shine/shimmer sweep | **2–3 s linear**, `bg-size 200%`, `+0.5 s repeatDelay` | Lightswind 3 s, Unlumen 2 s |
| Glass surface on dark | fill `white @ 5 %`, stroke `white @ 10 %`, blur σ ~12 | Lightswind MorphingNavigation |
| Progress track | **8 % opacity** | Lightswind SpectrumLoader |
| Tap shockwave | **900 px/s**, life **1.4 s**, ring 2 px, bend 20 px over 100 px | CanvasUI Magnify |
| Cursor/focus damping | **0.2–0.3 s** exponential follow | CanvasUI (Glass 0.2 follow, Particle Reveal 0.25 s, Decrypt 0.2 s, Peel 0.3 s) |
| Tilt ceiling | **11°** | Unlumen TiltCard |
| Perspective | **700–2000 px** (`Matrix4..setEntry(3,2,1/p)`) | CanvasUI Bend 700, Grid 1200, Shatter 1500, Peel 2000; Lightswind gallery 1000 |
| Signature easing | `cubic-bezier(0.1, 0.7, 0, 1)` fast-out-long-glide; `cubic-bezier(0.25,0.46,0.45,0.94)` easeOutQuad | Lightswind 3D gallery / hamburger overlay |

## 7.2 Damping-ratio decoder for every spring found (ζ = c / 2√(k·m))

| Component | m | k | c | ζ | Character |
|---|---|---|---|---|---|
| Lightswind Dock | 0.1 | 150 | 12 | **0.49** | bouncy — nav only |
| Unlumen MagneticButton | 0.1 | 150 | 15 | **0.61** | slight overshoot |
| Lightswind SlideToConfirm | 1 | 400 | 30 | **0.75** | mild bounce, snappy |
| Lightswind LiquidGlassButton | 1 | 450 | 25 | **0.59** | snappy overshoot |
| Lightswind CountUp "energetic" | 1 | 300 | 20 | **0.58** | bouncy |
| Lukacho ImageSwiper | 1 | 90 | 18 | **0.95** | critically damped |
| Lightswind CountUp "gentle" | 1 | 60 | 15 | **0.97** | critically damped |
| Lightswind ScrollReveal | 1 | 100 | 25 | **1.25** | overdamped, no bounce |
| Lightswind ScrollTimeline | 1 | 100 | 30 | **1.50** | heavily damped scroll follow |
| Lightswind 3D gallery layout | 1 | 100 | 17 | **0.85** | subtle settle |

> **House rule for Anjuman: content uses ζ ≥ 0.95 (no bounce — reverent). Only chrome (bottom nav, FAB, slide-to-confirm) may use ζ 0.5–0.75.**
> Flutter: `SpringDescription(mass: m, stiffness: k, damping: c)` — the constructor takes the **damping coefficient c**, not ζ. Or `SpringDescription.withDampingRatio(mass:, stiffness:, ratio:)`.

## 7.3 What CANNOT reasonably be done in Flutter (and the closest alternative)

1. **CanvasUI's whole premise — a shader sampling the *live, interactive* DOM.** Flutter's `ShaderMask`/`AnimatedSampler` sample a *rasterised snapshot* of the child each frame. In practice this is fine and often better, **but hit-testing goes to the un-distorted widget, not the visually distorted pixels.** Any effect that moves a button 40 px sideways will have its tap target in the old place. **Mitigation: only apply displacement shaders to non-interactive layers** (backgrounds, hero art, read-only text) — never to a live form.
2. **Multi-pass / feedback simulations: CanvasUI `Liquid`, `Cloth`, `Force Field`; Lightswind `Liquid Surface` TouchTexture.** `FragmentProgram` is single-pass with no render-to-texture ping-pong. Alternatives: (a) run the sim in Dart on a small grid (64×64) and upload it as a `ui.Image` uniform each frame; (b) `flutter_gpu` (still experimental); (c) **pre-bake the sim to a 60–120 frame loop and play it as a sprite sheet / Rive / `Lottie`** — for an ambient background nobody can tell.
3. **True 3-D refractive glass / GLB rendering (CanvasUI `Glass Object`, `Liquid Object`, `ASCII Object`; Lightswind `3D Model Viewer`, `Plasma Globe`).** Flutter has no production 3-D pipeline. Alternatives: `flutter_scene` (experimental), `model_viewer_plus` (a WebView — heavy, breaks the dark theme), or **the pragmatic answer: render the silver Alam in Blender/Spline once, export a 2–4 s loop as Rive or a WebP sequence.** 60 frames at 720×720 WebP ≈ 400–700 KB. Ships everywhere, zero GPU risk.
4. **CSS `filter: blur()` on an arbitrary widget subtree is cheap on web, expensive in Flutter.** `ImageFiltered`/`BackdropFilter` force an offscreen render pass. **Budget: at most 2 simultaneous `BackdropFilter`s per screen**, and always wrap in `RepaintBoundary` + `ClipRect` (an unclipped `BackdropFilter` blurs the entire layer tree beneath it).
5. **`feTurbulence` / SVG filters (Lightswind ElectroBorder, particles glow).** No equivalent. Write FBM noise in GLSL, or fake glow with stacked `BoxShadow`s.
6. **CSS `mix-blend-mode` on text (AuroraTextEffect).** Flutter blend modes exist in `BlendMode` but only apply via `ShaderMask`/`ColorFiltered`/`saveLayer`. Achievable, but each `saveLayer` costs — use `BlendMode.srcATop` inside one `ShaderMask` rather than four blended layers.
7. **CSS `zoom` (Uiverse's mobile fallback).** Use `Transform.scale` or, better, a `LayoutBuilder`-driven size token.
8. **Inset `box-shadow`** (LiquidGlassButton). Not in `BoxDecoration`. Emulate with a `Stack` of gradient overlays as described in §2.6.

## 7.4 Package shortlist implied by this research
`flutter_animate` (fade/blur/move/shimmer + `.animate(delay:)` staggers), `flutter_shaders` (`AnimatedSampler`), `rive` (baked 3-D/organic loops), `sensors_plus` (gyro tilt), `shimmer` *(or hand-rolled `ShaderMask` — cheaper)*, `visibility_detector` (the IntersectionObserver equivalent for scroll-triggered reveals at `threshold 0.85`).

---

## Direct applications to Anjuman Gulzar-e-Qasmi

**1. Splash — Alam assembles from silver dust (CanvasUI Particle Object + Lightswind TextParticleAnimation).**
Rasterise the silver Alam SVG to a `ui.Image` at 2× on first frame, sample every 4th opaque pixel (≈4 000 particles at phone size — reference count 14 000 is desktop-scale), start each particle at a random point within `spread: 220 px` with `gravity: 0.35` bias, then integrate `v = (v + (home - p) * 0.08) * 0.85` (springForce/friction from TextParticleAnimation) until settled. Draw with one `canvas.drawRawAtlas()`. Particle colour ramps `#6b6b6b → #d8d8d8` as it converges. Total settle ≈ **1.2 s** (CanvasUI `settle`), then hold 400 ms, then route. Behind it: Lukacho Background Lights — `SweepGradient(#c8102e 0° → #e63946 180° → #6b6b6b 360°)`, `ImageFilter.blur(75)`, `opacity 0.16`, `Positioned(bottom: -200)`.

**2. Splash wordmark — silver sweep (Lightswind ShinyText).** `ShaderMask` + `LinearGradient` with base `#8a8a8a`, shine `#ffffff`, animating gradient translation `100% → -100%` over **3 s linear**, one pass only (`repeat: 1`) so it reads as a metallic glint on the Alam, not a loading skeleton. Apply to "انجمن گلزارِ قاسمی · Est. 1933".

**3. Onboarding pages — Bend + tumble (CanvasUI Bend).** Give the onboarding `PageView` `Matrix4..setEntry(3,2,1/700)` and fold the leading/trailing edge by up to **80°** as pages leave, flattening over the last **240 px** of travel (`ease: 240`). Wire `tumble: 0.5` to Flutter's `BouncingScrollPhysics` overscroll so the last page tips slightly and springs back — a physical "end of the story" cue. Smoothing **0.1 s**.

**4. Language picker (Urdu / Roman Urdu / English) — Decrypt/Scramble transition (Unlumen ScrambleText + CanvasUI Decrypt Reveal).** When a language is selected, run the sample sentence through a **50 ms-tick, 2-chars-ahead** scramble into the new script. It literally dramatises "the text is being decoded for you." Use the CanvasUI `edgeGlow: 2` / `edgeTint: 0.75` idea by tinting the two in-flight characters `#e63946`. Wrap in `Semantics(label: finalText)` + `ExcludeSemantics` (their sr-only/aria-hidden pattern) so screen readers never hear gibberish.

**5. Login / Register / OTP — one morphing card, not three routes (Skiper "Devouring Details Sign In" + beUI Step Form).** A single `AnimatedSize` + `AnimatedSwitcher` container that grows/shrinks to each step's measured height (their `react-use-measure` pattern). Step indicator uses the ScrollTimeline gradient recoloured `#7a0a1c → #c8102e → #e63946`, `progressLineWidth: 2`, `cap: round`. Password field gets Lightswind's **Password Strength Indicator**.

**6. Application-status screen — Laser reveal (CanvasUI Laser) for the "approved" moment.** A `CustomPainter` beam at **140 px from the bottom**, `thickness 6 px` white-hot core, glow `radius 20 / glow 2`, colour `#e63946` (their default is blue `[0.05,0.35,1]`), `wave 10 px` slow waviness, `flicker 0.2`, and a **400 px hot reveal band** above it through which the status card "prints in" on scroll with `heat 1.5` and `shimmer 12`. Reserve this for the single approval moment — it's the app's biggest emotional beat.

**7. Home dashboard background — Satin Flow, Ruby Silk (Lightswind).** FBM(4 octaves) + domain-warp fragment shader, colours `#12060a → #5a0d1c → #c8102e`, `speed 1.0` (drop to 0.4 for reverence), `noiseIntensity 0.5`, rendered at **0.5× resolution** (CanvasUI's `quality` knob) and upscaled. Silk folds read unmistakably as mourning cloth. Alternative if shader budget is tight: Lightswind **Smokey Background** GLSL verbatim (§2.1) with `u_color = vec3(0.784, 0.063, 0.180)`, `time * 0.15`, at 14 % opacity.

**8. Home dashboard bottom nav — Dock with magnification (Lightswind Dock).** `baseItemSize 50`, `magnification 70`, `distance 200`, spring `{mass: 0.1, stiffness: 150, damping: 12}` (ζ 0.49 — the one place bounce is allowed), `panelHeight 64`, `rounded-full`, glass surface `white @5 %` fill + `white @10 %` stroke over `#0b0b0b`, badge `#c8102e` (not `bg-red-500`). Label fade **0.18 s**.

**9. Majlis list — Progressive Blur edges + house-standard entrance.** Every scrolling list gets Unlumen's **single-`BackdropFilter`** bottom fade: 160 px tall, blur σ 4, `LinearGradient` mask opaque only from the 50 % mark, tinted with `#0b0b0b`. Cards enter with the cluster-consensus recipe: `opacity 0→1`, `y +20→0`, `scale 0.95→1`, **300 ms**, **50 ms stagger** (Lightswind StackList), curve `Cubic(0.1, 0.7, 0, 1)`.

**10. Majlis detail — Scroll Timeline for the night-by-night programme (1–10 Muharram).** Lightswind ScrollTimeline mechanics: `useScroll` mapped through a spring `{stiffness: 100, damping: 30, restDelta: 0.001}` (ζ 1.5 — the lag is the luxury), track `#c8102e @30 %`, active `#c8102e`, 2 px round cap, **a 5 px travelling "comet" with a radial gradient pulsing on a 2 s cycle**, single-layer 15 px glow (drop their 25 px second layer — too neon for us), card reveal **0.7 s** with **300 ms × index** sequential delay, alternating alignment.

**11. Noha reader — text that is dim and brightens as you read (Unlumen TextReveal, tuned).** Per-line: `opacity 0.1 → 1`, `blur 8 → 0 px`, **500 ms**, `easeOut`, **50 ms stagger**, trigger at `threshold 0.85` via `visibility_detector`. **`opacity 0.1`, never 0** — the noha must always be present on the page, out of respect. For long Urdu RTL text, use a single `ShaderMask` with a moving `LinearGradient` over the whole stanza rather than per-word blur (per-word `ImageFiltered` will drop frames). Add a slow ambient **CanvasUI Clouds** layer at `speed 0.15`, `opacity 0.3`, `shadowOffsetX 200 / Y −10` for raking dusk light.

**12. Noha reader — floating controls that peel away (CanvasUI Peel).** Font-size / RTL-toggle / autoscroll controls live under a sheet that peels from the **bottom** edge: `zone 200 px` reactive strip, `reveal 250 px`, `curl 300 px`, `bow 75 px`, `shade 0.25`, `shine 1`, `perspective 2000`, `smoothing 0.3 s`. Implement as a `DraggableScrollableSheet` with a `Matrix4` curl on the top 60 px — you get 80 % of the effect for 5 % of the cost.

**13. Gallery — 3D Hover Gallery, converted to touch (Lightswind).** Horizontal strip: `perspective 1000`, side items `rotateY ±24°`, active `flex 5.8` / min-width **280 px**, inactive min-width **60 px**, layout spring `{100, 17}`, rotateY spring `{90, 15}`, ease `Cubic(0.1, 0.7, 0, 1)`, content stagger **50/100/150/200 ms** for caption/title/date/CTA. On tap-through to full-screen, use a Flutter `Hero` and add CanvasUI **Shatter** on dismiss (`tileSize 125`, `lift 30`, `tilt 2`, `shards 1`, `perspective 1500`, `shadow 0.5`) — the photo breaks into glass and falls away.

**14. Donation QR — Slide-to-Confirm plus a single tap shockwave (Lightswind SlideToConfirm + CanvasUI Magnify ripples).** Track **320×56**, thumb = 48 px, completion at **90 % of track width**, spring `{stiffness: 400, damping: 30}`, label opacity fades to 0 across the **first 50 %** of the drag, fill transition **0.3 s**, spinner **1.1 s/cycle**. Success colour: use `#c8102e` deepening to a warm gold rather than their `#22c55e` (green is off-brand here). On success, emit **one** ripple at the thumb position: **900 px/s**, ring 2 px, `rippleBend 20 px` over a 100 px band, life **1.4 s**.

**15. Committee contacts — Magic Card spotlight, gyro-driven (Lightswind MagicCard + Unlumen Tilt).** Portrait cards 300 px wide at 4:3, radius 12 px, 2 px `#171717` border, `RadialGradient` spotlight from a `ValueNotifier<Offset>` fed by **`sensors_plus` gyro** instead of a mouse (reset to `Offset(-10,-10)` when flat), tilt capped at **11°** with `Matrix4..setEntry(3,2,0.001)`. Filter chain `saturate(5) brightness(1.3) contrast(1.4)` → a `ColorFilter.matrix`; press state `scale(0.99) translateY(1px)` over **300 ms**.

**16. Notifications / new-majlis announcement — Dynamic Island (Skiper) + Flame Wrap accent (CanvasUI).** A pill at the top that morphs between collapsed (badge count) and expanded (full announcement) via `AnimatedSize` + `AnimatedSwitcher`. For a *majlis starting now* alert, wrap the pill in a restrained Flame Wrap: `radius 40 px`, `height 60` (not their 170), `intensity 0.25`, `rim 2.5`, `ember 2`, `distortion 4 px`, `sparkColor` `#e63946`, `smokeColor` `#7a0a1c` — candle-lit, not on fire.

**17. Global loading — TopLoader recoloured (Lightswind).** 4 px bar, `#c8102e`, `boxShadow 0 0 15px #c8102e, 0 0 8px #c8102e`, start at **8 %**, trickle `+0.02 × random()` every **800 ms**, **clamp at 0.994**, `transform` transition **200 ms ease**. Any spinner/ring in the app gets a **0.08-alpha track** (SpectrumLoader's detail).

**18. Admin panel — Displacement's on-mount scramble + Grid waves.** Data tables and stat tiles mount with CanvasUI Displacement's `scramble: 1` idea: cells start offset with `relaxation 0.9`/frame and settle into place (~165 ms). Stat numbers use CountUp `gentle {stiffness: 60, damping: 15}` (ζ 0.97, no bounce) over **2 s**, triggered by `visibility_detector`. The admin grid background uses Lukacho's **asymmetric-timing tiles**: touch sets a cell to `#171717` instantly (`duration: 0`) and it fades back over **2 s** — a trail follows the finger. Cell size 48 px, borders `#171717` on `#0b0b0b`.
