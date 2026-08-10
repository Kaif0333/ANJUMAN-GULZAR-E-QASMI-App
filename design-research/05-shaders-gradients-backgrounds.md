# Cluster 05 — Shaders, Gradients, Noise, Grain, Blobs & Particles
### Framework-agnostic extraction with explicit Flutter translation, for Anjuman Gulzar-e-Qasmi (dark / crimson / silver)

---

## Sites covered

| URL | Status | Notes |
|---|---|---|
| https://shadergradient.co/ | **Landing page failed** (JS-only Next.js shell — WebFetch returned metadata only, no body). `https://www.shadergradient.co/customize` likewise returned nothing. **Recovered fully** from the source repo `github.com/ruucm/shadergradient` (README + `packages/shadergradient/src/presets.ts`, `consts.ts`, and the four `.glsl` files). Everything in §1 is read from real source, not the marketing page. |
| https://haikei.app/ | **Partially read.** Landing page gave the generator index. The app (`app.haikei.app`) is a Next.js SPA — control labels came from the rendered app page, and **the complete per-generator default state was recovered** from the JS chunk `_next/static/chunks/c8f7fe3b0e41be846d5687592cf2018ff6e22687.bfa91d76b32153b7be9c.js` (§2). Slider min/max were NOT exposed; only defaults. |
| https://webgradients.com/ | **Read** (index). The full 180-gradient CSS was pulled verbatim from the official repo `itmeo/webgradients` → `webgradients.css`. Dark / red / silver subset transcribed exactly in §3. |
| https://www.fffuel.co/ | **Read fully**, plus 7 sub-pages. Critically, the **actual generator source** was pulled from `/scripts/<tool>.js` for nnnoise, gggrain, ffflux, uuunion, bbblurry, sssurf, hhhorizon — so §4 contains the literal SVG filter markup and every default + slider range, not a paraphrase. |
| https://particles.casberry.in/ | **WebFetch 403** (Cloudflare). **Read via curl with a browser UA**: full `index.html`, `style.css`, and `main.js` (115 KB). §5 has the real `CONFIG` numbers, THREE.js version, shader materials and formation math. |
| https://endlesstools.io/ | **Partially read** — marketing landing page only. The actual editor is behind `app.endlesstools.io/login`; `/explore` 404s. No parameter names, material presets or numeric values are published outside the login. §6 records only what is verifiable. |

Nothing below is invented. Where I derive a brand recipe from a read value, it is labelled **DERIVED**.

---

# 1. ShaderGradient — animated 3-colour mesh gradient (the single richest source here)

Packages: `@shadergradient/react` (renderer), `@shadergradient/ui` (stateless controls).
Peers: `@react-three/fiber`, `three` (>= 0.158.0), `three-stdlib`, `camera-controls`.
Also ships as a **Figma plugin** ("Mesh Gradient", community id 958202093377483021) and a Framer component.

## 1.1 Full property surface (verbatim from source)

**Mesh (`MeshT`)**
| Prop | Type | Meaning |
|---|---|---|
| `type` | `'plane' \| 'sphere' \| 'waterPlane'` | geometry |
| `animate` | `'on' \| 'off'` | |
| `uTime` | number | animation clock seed (also usable as a static "frame") |
| `uSpeed` | number | time multiplier |
| `uStrength` | number | displacement amplitude along the normal |
| `uDensity` | number | noise frequency in object space |
| `uFrequency` | number | sphere-only twist frequency |
| `uAmplitude` | number | sphere-only twist amplitude |
| `color1/2/3` | hex string | the three gradient colours |
| `positionX/Y/Z`, `rotationX/Y/Z` | number | mesh transform (rotation in degrees) |
| `reflection` | number | |
| `wireframe` | boolean | |
| `shader` | string | shader set id (`'defaults'`) |

**Gradient (`GradientT extends MeshT`)**
`cAzimuthAngle`, `cPolarAngle`, `cDistance`, `cameraZoom` (camera) · `lightType: '3d' | 'env'`, `brightness`, `envPreset: 'city' | 'dawn' | 'lobby'` (HDRs served from `https://ruucm.github.io/shadergradient/ui@0.0.0/assets/hdr/`) · `grain: 'on' | 'off'`, `grainBlending` · `range: 'enabled' | 'disabled'`, `rangeStart`, `rangeEnd` · `loop`, `loopDuration` · `control: 'query' | 'props'`, `enableTransition`, `enableCameraUpdate`, `onCameraUpdate`, `zoomOut`, `toggleAxis`, `hoverState` · Canvas-level: `pixelDensity` (dpr — "1 default and fast, 2 detailed and slow"), `fov`.

Canvas is created `linear: true` (no sRGB encoding) and `flat: true` (no ACES tone-mapping) — i.e. **the gradient colours are shown raw, not filmic**. Important: it is why these gradients look flat-saturated rather than cinematic-crushed.

## 1.2 The ten built-in presets — exact values

These are the real numbers. Note how narrow the useful ranges are.

| preset | type | color1 / color2 / color3 | uSpeed | uStrength | uDensity | uFreq | uAmp | bright | reflect | grain | cAz / cPol / cDist / zoom | rotX/Y/Z | posX/Y/Z |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Halo** | plane | `#ff5005` `#dbba95` `#d0bce1` | 0.4 | 4 | 1.3 | 5.5 | 1 | 1.2 | 0.1 | on | 180 / 90 / 3.6 / 1 | 0/10/50 | -1.4/0/0 |
| **Pensive** | sphere | `#809bd6` `#910aff` `#af38ff` | 0.3 | 0.4 | 0.8 | 5.5 | 7 | 1.5 | 0.5 | on | 250 / 140 / 1.5 / 12.5 | 0/0/140 | 0/0/0 |
| **Mint** | waterPlane | `#94ffd1` `#6bf5ff` `#ffffff` | 0.2 | 3.4 | 1.2 | 0 | 0 | 1.2 | 0.1 | off | 170 / 70 / 4.4 / 1 | 45/0/0 | 0/0.9/-0.3 |
| **Interstella** | sphere | `#73bfc4` `#ff810a` `#8da0ce` | 0.3 | 0.3 | 0.8 | 5.5 | 3.2 | 0.8 | 0.4 | on | 270 / 180 / 0.5 / 15.1 | 0/130/70 | -0.1/0/0 |
| **Nighty night** | waterPlane | `#606080` `#8d7dca` `#212121` | 0.3 | 1.5 | 1.5 | 0 | 0 | 1.0 | 0.1 | on | 180 / 80 / 2.8 / 9.1 | 50/0/-60 | 0/0/0 |
| **Viola** | sphere | `#ffffff` `#ffbb00` `#0700ff` | 0.1 | 1 | 1.1 | 5.5 | 1.4 | 1.1 | 0.1 | off | 0 / 140 / 7.1 / 17.3 | 0/0/0 | 0/0/0 |
| **Universe** | waterPlane | `#5606ff` `#fe8989` `#000000` | 0.1 | 2.4 | 1.1 | 5.5 | 0 | 1.1 | 0.1 | off | 180 / 115 / 3.9 / 1 | 0/0/235 | -0.5/0.1/0 |
| **Sunset** | sphere | `#ff7a33` `#33a0ff` `#ffc53d` | 0.1 | 0.4 | 1.1 | 5.5 | 1.4 | 1.5 | 0.1 | off (env `dawn`, bg `#000000`) | 60 / 90 / 7.1 / 15.3 | 0/0/0 | 0/-0.15/0 |
| **Mandarin** | waterPlane | `#ff6a1a` `#c73c00` `#FD4912` | 0.2 | 3 | 1.8 | 5.5 | 0 | 1.2 | 0.1 | off (bg `#000000`) | 180 / 95 / 2.4 / 1 | 0/0/225 | 0/-2.1/0 |
| **Cotton Candy** | waterPlane | `#ebedff` `#f3f2f8` `#dbf8ff` | 0.3 | 3 | 1.0 | 5.5 | 0 | 1.2 | 0.1 | off | 180 / 120 / 2.9 / 1 | 0/0/-90 | 0/1.8/0 |

Common to all: `fov: 45`, `pixelDensity: 1`, `uTime: 0` (except Nighty night `8`, Universe/Mandarin/Cotton Candy `0.2`), `rangeStart: 0`, `rangeEnd: 40`, `frameRate: 10`, `envPreset: 'city'`.

**Observed useful ranges** (from the presets, since the slider bounds are not published): `uSpeed 0.1–0.4` · `uStrength 0.3–4` · `uDensity 0.8–1.8` · `uFrequency 0 or 5.5` · `uAmplitude 0–7` · `brightness 0.8–1.5` · `reflection 0.1–0.5` · `cDistance 0.5–7.1` · `cPolarAngle 70–180` · `cAzimuthAngle 0–270` · `cameraZoom 1–17.3` · `rotationZ −90…+235`.

Presets are serialised to **URL query strings** (`?type=plane&uSpeed=0.4&color1=%23ff5005…`) — the same string format the site's `/customize` page hands you.

## 1.3 The actual shader maths (this is the transferable part)

**Fragment shader — the 3-colour mesh gradient, exactly:**
```glsl
vec3 color1 = vec3(uC1r, uC1g, uC1b);
vec3 color2 = vec3(uC2r, uC2g, uC2b);
vec3 color3 = vec3(uC3r, uC3g, uC3b);

vec4 diffuseColor = vec4(
    mix( mix(color1, color2, smoothstep(-3.0, 3.0, vPos.x)),
         color3,
         vPos.z ),
    1.0);
```
Then `gl_FragColor = vec4(outgoingLight, diffuseColor.a)` where `outgoingLight` is that base colour run through three.js `MeshPhysicalMaterial` lighting with `clearcoat = 1.0; clearcoatRoughness = 0.5;`. The **entire "mesh gradient" look is two nested `mix()` calls** — one along X gated by a `smoothstep(-3,3, x)`, one along the *displaced* Z. The apparent complexity comes from the fact that `vPos` is the **noise-displaced** position, not the flat one.

**Vertex shader — plane / waterPlane displacement:**
```glsl
float t         = uTime * uSpeed;
vec3  noisePos  = 0.43 * position * uNoiseDensity;
float distortion = 0.75 * cnoise(noisePos + t);        // classic 3-D Perlin (glsl-noise/classic/3d)
vec3  pos = position + normal * distortion * uNoiseStrength;   // plane also × uLoadingTime
```
Note the two magic constants: **0.43** (density scale) and **0.75** (distortion scale).

**Vertex shader — sphere:**
```glsl
distortion = pnoise((normal + t) * uNoiseDensity, vec3(10.0)) * uNoiseStrength;
angle      = sin(uv.y * uFrequency + t) * uAmplitude;
vec3 pos   = rotateY(position + normal * distortion, angle);
```
So `uFrequency`/`uAmplitude` are a **vertical twist**, not the noise.

**Seamless loop trick (worth stealing wholesale).** Instead of 4-D noise, they sample 3-D noise at four points on a circle in noise-space and cosine-blend them:
```glsl
float loopProgress = uTime / uLoopDuration;
float angle  = loopProgress * 6.28318530718;   // 2π
float radius = 5.0 * uSpeed;                   // radius scales with speed → constant visual speed
// offset0..3 = four points on that circle
float w0 = (cos(angle             ) + 1.0) * 0.5;
float w1 = (cos(angle + 1.57079633) + 1.0) * 0.5;
float w2 = (cos(angle + 3.14159265) + 1.0) * 0.5;
float w3 = (cos(angle + 4.71238898) + 1.0) * 0.5;
// normalise by (w0+w1+w2+w3), blend the 4 noise samples,
// then compensate the ~30% amplitude loss:
distortion = 0.75 * blendedNoise * 1.5;
```
Result: a background that loops **perfectly** with no visible seam — essential for a screen a user stares at for minutes (noha reader, splash).

## 1.4 Loading choreography (from `consts.ts` — real timings, in seconds)

```
mainLoading = {
  meshDelay: 0,   meshDur: 0,      // mesh appears instantly
  rotDelay: 1.7,  rotDur: 1.0,     // rotation eases in at 1.7s over 1.0s
  posDelay: 1.3,  posDur: 2.2,     // position eases in at 1.3s over 2.2s
  logoTransition: 3.1,             // logo hand-off at 3.1s
  text: 2.5,                       // preset title appears at 2.5s
  to: 1,                           // mesh noise-strength animates 0 → 1
}
```
Camera helpers: `defaultPlanesZoom = 1`, `defaultSphereDistance = 14`, `zoomOutPlanes = {zoom:1, distance:14}`, `zoomOutSphere = {zoom:5, distance:14}`, "about" pose `angles [190, 140]`, `positions [0,10,0]` (mobile `[0,20,0]`), `rotations [0,10,50]`.

**This is a ready-made splash timeline**: background alive at 0s → noise strength ramps 0→1 → position settles 1.3–3.5s → rotation settles 1.7–2.7s → title at 2.5s → logo/route hand-off at 3.1s. Total ≈ 3.1–3.5s. That is a *long* splash by app standards; for us, **compress ×0.55** (see §7).

## 1.5 FLUTTER translation

- **FLUTTER (best fidelity):** a `.frag` fragment shader via `FragmentProgram.fromAsset('shaders/mesh_gradient.frag')`, driven by an `AnimationController` feeding `uTime`, painted by a `CustomPainter` (or `AnimatedSampler` from the `flutter_shaders` package). Impeller compiles GLSL ES; the Perlin `cnoise` above is pure arithmetic (no dynamic loops, no textures) so it ports **verbatim**.
- **CANNOT be done in Flutter:** Flutter has **no custom vertex shader**. ShaderGradient displaces *geometry* and then colours by the displaced `vPos`. In Flutter you must fake it in the fragment shader as **domain warping**: compute `vec2 p = uv; p += vec2(cnoise(vec3(p*uDensity, t)), cnoise(vec3(p*uDensity + 37.0, t))) * uStrength;` then feed `p` into the two `mix()` calls. Visually ~90% there, and it is what every 2-D "mesh gradient" shader does anyway.
- **CANNOT be done in Flutter:** `envPreset` HDR image-based lighting, `reflection`, `clearcoat`. Closest alternative — bake a soft specular streak as a second additive `LinearGradient` with white at 6–10% opacity, or a `SweepGradient` highlight rotating with the same clock.
- **FLUTTER (cheap fallback, use on low-end Android):** three stacked `RadialGradient`s in a `Stack` (one per colour), each inside a `TweenAnimationBuilder`/`AnimationController` that drifts its `center` on a Lissajous path, all under a single `ImageFiltered(filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60))`. Zero shader compile cost. This is the "uuunion/bbblurry" approach (§4.4–4.5).
- **FLUTTER:** `pixelDensity` maps to rendering the shader into a smaller `RepaintBoundary`/`Image` and upscaling — render the background at **0.5× device pixel ratio** and let the `Canvas` scale it; noise hides the softness completely.
- **FLUTTER:** `grain: 'on'` → §4.1/§4.2.
- **FLUTTER:** wrap the whole background in `TickerMode`/`VisibilityDetector` so the shader clock stops when the screen is not on top. Non-negotiable for battery.

---

# 2. Haikei — 15 SVG scene generators (exact default state recovered from the app bundle)

Generators listed on the site: **Blob · Blob Scene · Blob Scatter · Blurry Gradient · Circle Scatter · Polygon Scatter · Symbol Scatter · Low Poly · Low Poly Grid · Wave · Layered Waves · Stacked Waves · Layered Peaks · Stacked Peaks · Layered Steps · Stacked Steps**. Deep-link form: `https://app.haikei.app/?generator=<slug>` (`blob-scene`, `low-poly-grid`, `layered-waves`, `wave`, `circle-scatter`, `low-poly`, `blob-scatter`, `blurry-gradient`). Export: **SVG and PNG**, canvas presets (default seen: 3:2, 900 × 600). A dice button re-rolls the seed.

**Control vocabulary observed in the UI:** Canvas (aspect + px) · Style `solid | outline` · Interpolation `Wave | Peak | Step` · Direction · Color (Background, Fill) · Shape (**Balance**, **Complexity**, **Contrast**).

**Exact default state per generator** (from the Zustand stores in the JS chunk; colours are hex without `#`):

```
Wave (single)            waveVariant:"basis", waveStyle:"solid", overlap:0.5, balance:0.5,
                         lineCount:1, pointCount:8, deviation:0.5, strokeWidth:40,
                         backgroundColor:002233, waveColor:[0066FF],
                         colorDirection:"ltr", colorTransition:"hard", wavesPosition:"bottom"

Layered Waves            overlap:0.5, balance:0.5, lineCount:5, pointCount:8, deviation:0.5,
                         backgroundColor:001220, waveColor:[FA7268, C62368]

Layered Waves (warm)     same, backgroundColor:931C1C, waveColor:[F5730A, 871400]

Stacked Waves            overlap:0.3, balance:0.7, lineCount:3, pointCount:8, deviation:0.5,
                         backgroundColor:140021, waveColor:[9900FF, 560090]

Vertical/side waves      horizontal:false, lineCount:5, pointCount:12, deviation:0.25,
                         waveColor:[FA7268, B0235F]  /  [0066FF]  /  [00CC8E, 038373]
                         gradientColorMode:"single"

Steps / Stacked Steps    blobColor:FBAE3C, backgroundColor:001220, complexity:3, contrast:0.8,
                         ends:"fixed", fixedFactor:[1,1], gap:0.1, steps:1, position:"0",
                         colorTransition:"hard"

Blob                     strokeWidth:6, backgroundColor:FF0066, color:BB004B,
                         complexity:8, contrast:4, variant:"solid",
                         backgroundVisible:true, position:"center", scale:1

Blob Scene               circleCount:6, backgroundColor:6600FF, colors:[00CC99, 6600FF, 00CC99]

Blob Scatter             strokeWidth:20, circleCount:50, circleSize:5, circleContrast:0.5,
                         backgroundColor:931F1F, circleColor:F7760E, circleVariant:"outline",
                         blobComplexity:5, blobContrast:2, contain:false
                         (2nd variant: strokeWidth:2, circleCount:40, bg 001829,
                          circleColor 297EA6, blobComplexity:6, blobContrast:1)

Circle Scatter           strokeWidth:2, circleCount:100, circleSize:5, circleContrast:0.5625,
                         backgroundColor:001220, circleColor:A7233A, circleVariant:"solid",
                         contain:false

Symbol Scatter           circleCount:50, circleSize:4, circleContrast:0.5625, strokeWidth:4,
                         backgroundColor:001829, circleColor:297EA6, symbolName:"star"

Low Poly Grid            contrast:0.6, colors:[297EA6, 00101C], rows:5, columns:10,
                         xDeviation:40, yDeviation:40, resolution:9,
                         colorMode:"random", strokeWidth:0, strokeColor:FFFFFF
```

Two structural facts worth copying:
1. **`addWaveColor()` derives each new layer by `chroma(lastColor).darken(2)`** — the layered-wave palettes are a single hue darkened by a fixed factor per layer. That is exactly the "one brand red, five depths" system we want.
2. **`colorTransition: "hard"` vs a `colorScale`** — Haikei either steps hard between layer colours or interpolates a d3 scale left-to-right. Hard steps read as paper-cut layers; the scale reads as a single body of water.

Note the default palettes are overwhelmingly **very dark navy/maroon backgrounds** (`001220`, `001829`, `00101C`, `002233`, `140021`, `931C1C`, `931F1F`) with one saturated accent. That is structurally the same recipe as our `#0b0b0b` + `#c8102e`.

## FLUTTER translation
- **FLUTTER:** All of these are **static SVG** — the honest answer is *export the SVG from Haikei and render it with `flutter_svg`*, or rasterise to WebP. Zero runtime cost, pixel-identical, and they were never animated to begin with.
- **FLUTTER (if you want them live):** layered waves = a `CustomPainter` drawing N `Path`s built from `Path.cubicTo` through `pointCount` control points with `deviation` jitter; `overlap` is the vertical offset fraction between layers, `balance` the mean height. A `catmull-rom → cubic` spline (Haikei uses d3 `curveBasis` — see `waveVariant:"basis"`) is `Path.quadraticBezierTo` through midpoints. Animate by lerping the control-point Y values with an `AnimationController` — that is the classic Flutter wave header.
- **FLUTTER:** Low Poly Grid = `CustomPainter` + `Canvas.drawVertices(VertexMode.triangles, positions, colors)`. `rows:5, columns:10, xDeviation:40, yDeviation:40` is a 5×10 lattice with ±40 px jitter — cheap and it renders as **faceted metal**, which suits the silver Alam.
- **FLUTTER:** Circle/Symbol scatter = `CustomPainter` + `drawCircle`/`drawPath` in a loop with a seeded `Random(seed)` so the layout is stable across rebuilds. `circleContrast` = size-variance factor; `contain:false` means shapes bleed past the canvas edge (keep this — bleeding shapes read as premium, contained ones read as clip-art).

---

# 3. WebGradients — 180 CSS gradients, verbatim

Source of truth: `itmeo/webgradients` → `webgradients.css`. Every entry is `background-image: linear-gradient(<angle>, <stops>)`. Angles actually used across the set: `to top`, `to right`, `to bottom`, `45deg`, `60deg`, `120deg`, `180deg`, `15deg`, `-20deg`, `-60deg`, `-225deg`. (Note `-225deg ≡ 135deg`; a large late block all uses `-225deg`.)

## 3.1 The dark / metal family (verbatim)

```
076 Premium Dark      linear-gradient(to right, #434343 0%, black 100%)
135 Slick Carbon      linear-gradient(to bottom, #323232 0%, #3F3F3F 40%, #1C1C1C 150%),
                      linear-gradient(to top, rgba(255,255,255,0.40) 0%, rgba(0,0,0,0.25) 200%)
100 Vicious Stance    linear-gradient(60deg, #29323c 0%, #485563 100%)
081 Mountain Rock     linear-gradient(to right, #868f96 0%, #596164 100%)
145 Rich Metal        linear-gradient(to right, #d7d2cc 0%, #304352 100%)
091 Eternal Constance linear-gradient(to top, #09203f 0%, #537895 100%)
132 Solid Stone       linear-gradient(to right, #243949 0%, #517fa4 100%)
103 Midnight Bloom    linear-gradient(-20deg, #2b5876 0%, #4e4376 100%)
123 Night Sky         linear-gradient(to top, #1e3c72 0%, #1e3c72 1%, #2a5298 100%)
140 Mole Hall         linear-gradient(-20deg, #616161 0%, #9bc5c3 100%)
022 Morpheus Den      linear-gradient(to top, #30cfd0 0%, #330867 100%)
```
**`135 Slick Carbon` is the most useful single entry in the whole library for us.** It is a two-layer stack: a near-black body gradient plus an *overlay sheen* gradient that runs white-40% → black-25% and deliberately overshoots to **200%** so only the first half of the sheen is visible. That overshoot is the trick that makes it look like brushed metal rather than a fade.

## 3.2 The red / crimson family (verbatim)

```
063 Soft Cherish      linear-gradient(to top, #dbdcd7 0%, #dddcd7 24%, #e2c9cc 30%, #e7627d 46%,
                                       #b8235a 59%, #801357 71%, #3d1635 84%, #1c1a27 100%)
005 Young Passion     linear-gradient(to right, #ff8177 0%, #ff867a 0%, #ff8c7f 21%, #f99185 52%,
                                       #cf556c 78%, #b12a5b 100%)
073 Love Kiss         linear-gradient(to top, #ff0844 0%, #ffb199 100%)
064 Red Salvation     linear-gradient(to top, #f43b47 0%, #453a94 100%)
097 Amour Amour       linear-gradient(to top, #f77062 0%, #fe5196 100%)
095 Big Mango         linear-gradient(to top, #c71d6f 0%, #d09693 100%)
017 Ripe Malinka      linear-gradient(120deg, #f093fb 0%, #f5576c 100%)
084 Phoenix Start     linear-gradient(to right, #f83600 0%, #f9d423 100%)
176 Teen Party        linear-gradient(-225deg, #FF057C 0%, #8D0B93 50%, #321575 100%)
179 Fabled Sunset     linear-gradient(-225deg, #231557 0%, #44107A 29%, #FF1361 67%, #FFF800 100%)
062 Wide Matrix       linear-gradient(to top, #fcc5e4 0%, #fda34b 15%, #ff7882 35%, #c8699e 52%,
                                       #7046aa 71%, #0c1db8 87%, #020f75 100%)
065 Burning Spring    linear-gradient(to top, #4fb576 0%, #44c489 30%, #28a9ae 46%, #28a2b7 59%,
                                       #4c7788 71%, #6c4f63 86%, #432c39 100%)
```
**`063 Soft Cherish` is the closest thing in the library to our brand arc**: silver-grey → dusty rose → crimson → wine → near-black `#1c1a27`, over 8 stops. Reversed (`to bottom`) it is *exactly* the reverent silver-to-black-through-crimson we want. Its stop **distribution** is the lesson: 0→24% is almost flat silver, the whole colour event happens between 30% and 71%, then a long tail into black. Copy the distribution, swap the hues.

## 3.3 Silver / white metal family (verbatim)

```
089 Premium White     linear-gradient(to top, #d5d4d0 0%, #d5d4d0 1%, #eeeeec 31%,
                                       #efeeec 75%, #e9e9e7 100%)
098 Risky Concrete    linear-gradient(to top, #c4c5c7 0%, #dcdddf 52%, #ebebeb 100%)
050 Snow Again        linear-gradient(to top, #e6e9f0 0%, #eef1f5 100%)
075 Clean Mirror      linear-gradient(45deg, #93a5cf 0%, #e4efe9 100%)
```
`089 Premium White` has the classic metal-foil stop pattern: a repeated stop at 0%/1% to create a **hard edge**, a bright band at 31%, a plateau to 75%, then a slight fall-off. That 0%/1% duplicate-stop trick appears all over the library (`003`, `009`, `094`, `123`) — it is how you get a crisp line inside a gradient.

## 3.4 CSS angle → Flutter `LinearGradient` (do this conversion once, put it in a helper)

CSS `Xdeg` measures **clockwise from "to top"**. Flutter `Alignment` is x→right, y→**down**.

```dart
LinearGradient fromCss(double deg, List<Color> colors, List<double> stops) {
  final a = deg * math.pi / 180.0;
  final dx = math.sin(a), dy = -math.cos(a);
  return LinearGradient(
    begin: Alignment(-dx, -dy),
    end:   Alignment( dx,  dy),
    colors: colors, stops: stops,
  );
}
```
Lookup table for every angle the library uses:

| CSS | begin → end (Alignment) |
|---|---|
| `to top` (0°) | `bottomCenter → topCenter` |
| `to right` (90°) | `centerLeft → centerRight` |
| `to bottom` (180°) | `topCenter → bottomCenter` |
| `15deg` | `(-0.26, 0.97) → (0.26, -0.97)` |
| `45deg` | `bottomLeft → topRight` |
| `60deg` | `(-0.87, 0.50) → (0.87, -0.50)` |
| `120deg` | `(-0.87, -0.50) → (0.87, 0.50)` |
| `135deg` / `-225deg` | `topLeft → bottomRight` |
| `-20deg` | `(0.34, 0.94) → (-0.34, -0.94)` |
| `-60deg` | `(0.87, 0.50) → (-0.87, -0.50)` |

Caveat: `Alignment(±1,±1)` are box corners, so on a non-square box the *visual* angle skews. For an exact angle use `transform: GradientRotation(radians)` with `begin: centerLeft, end: centerRight` instead.
**FLUTTER:** stops beyond 100% (Slick Carbon's `150%` / `200%`) are illegal in Flutter — renormalise: `#1C1C1C @150%` on a 0–150 range becomes stop `1.0` with the 40% stop moved to `0.267`; the sheen layer's `200%` black becomes stop `1.0` with the white at `0.0` and you halve the perceived contrast by hand.

---

# 4. fffuel — the exact SVG-filter recipes (source read, not paraphrased)

Index of all 68 tools is at the end of this section. The five that matter for us, with **literal generated markup, defaults, and slider bounds**:

## 4.1 `nnnoise` — specular noise texture (the best "expensive paper/metal grain")

Defaults: `bgColor: 'transparent'`, `fgColor: '#7957A8'`, `frequency: 0.102`, `type: 'fractalNoise'`, `scale: 15`, `elevation: 100`, `specular: 0.75`, `desaturate: false`. Canvas 700 × 700.

Slider bounds: `frequency 0.05–0.2 step 0.001` · `scale (surfaceScale) 1–40 step 1` · `elevation 1–200 step 1` · `specular 0.1–3 step 0.1` · `opacity 0.1–1 step 0.01`.

```xml
<filter id="nnnoise-filter" x="-20%" y="-20%" width="140%" height="140%"
        filterUnits="objectBoundingBox" primitiveUnits="userSpaceOnUse"
        color-interpolation-filters="linearRGB">
  <feTurbulence type="fractalNoise" baseFrequency="0.102" numOctaves="4" seed="15"
                stitchTiles="stitch" width="100%" height="100%" result="turbulence"/>
  <feSpecularLighting surfaceScale="15" specularConstant="0.75" specularExponent="20"
                      lighting-color="#7957A8" in="turbulence" result="specularLighting">
    <feDistantLight azimuth="3" elevation="100"/>
  </feSpecularLighting>
  <!-- optional: <feColorMatrix type="saturate" values="0" in="specularLighting"/> -->
</filter>
<rect width="700" height="700" fill="transparent"/>
<rect width="700" height="700" fill="#7957A8" filter="url(#nnnoise-filter)"/>
```
Key constants that are **fixed, not exposed**: `numOctaves="4"`, `seed="15"`, `specularExponent="20"`, `azimuth="3"`, and `color-interpolation-filters="linearRGB"` (this one matters — sRGB gives a muddier, flatter grain).

## 4.2 `gggrain` — grainy gradient (three colours + film grain)

Defaults: `color1 hsl(0,100%,60%)`, `color2 hsl(227,100%,50%)`, `color3 hsl(194,83%,49%)`, `frequency 0.55`, `saturate false`, `angle 150`, `seed 2`, `mode 'soft-light'`, `linear true`, `grainOpacity 1`, `radius 0.5`, `granularity 6`. Canvas 700 × 700.

Bounds: `angle 0–360 step 1` · `radius 0.1–2.2 step 0.1` · `granularity 1–10 step 0.5` · `grainOpacity 0.1–1 step 0.01` · `frequency 0.3–1.25 step 0.01`. Blend modes offered: `normal | soft-light | overlay | exclusion`.

Structure (linear mode) is a **three-rect stack**:
```xml
<!-- 1: flat base -->            <rect width="100%" height="100%" fill="{color1}"/>
<!-- 2: colour2 → transparent --><rect width="100%" height="100%" fill="url(#gggrain-gradient3)"/>
<!-- 3: colour3 → transparent --><rect width="100%" height="100%" fill="url(#gggrain-gradient2)"/>
<!-- 4: grain, blended -->       <rect width="100%" height="100%" fill="transparent"
                                    filter="url(#gggrain-filter)" opacity="{grainOpacity}"
                                    style="mix-blend-mode: {mode}"/>
```
with
```xml
<linearGradient gradientTransform="rotate(-150, 0.5, 0.5)" x1="50%" y1="0%" x2="50%" y2="100%" id="gggrain-gradient2">
  <stop stop-color="{color3}" stop-opacity="1" offset="-0%"/>
  <stop stop-color="rgba(255,255,255,0)" stop-opacity="0" offset="100%"/>
</linearGradient>
<linearGradient gradientTransform="rotate(150, 0.5, 0.5)"  x1="50%" y1="0%" x2="50%" y2="100%" id="gggrain-gradient3">
  <stop stop-color="{color2}" stop-opacity="1"/>
  <stop stop-color="rgba(255,255,255,0)" stop-opacity="0" offset="100%"/>
</linearGradient>
```
Note: **the two overlay gradients are rotated by `+angle` and `−angle`** — mirrored, which is what produces the pseudo-mesh crossing. Radial mode instead uses a single `<radialGradient r="{radius}">` with stops at 0% / 50% / 100%.

The grain filter itself:
```xml
<filter id="gggrain-filter" x="-20%" y="-20%" width="140%" height="140%"
        filterUnits="objectBoundingBox" primitiveUnits="userSpaceOnUse"
        color-interpolation-filters="sRGB">
  <feTurbulence type="fractalNoise" baseFrequency="0.55" numOctaves="2" seed="2"
                stitchTiles="stitch" result="turbulence"/>
  <feColorMatrix type="saturate" values="0" in="turbulence" result="colormatrix"/>
  <feComponentTransfer in="colormatrix" result="componentTransfer">
    <feFuncR type="linear" slope="3"/>
    <feFuncG type="linear" slope="3"/>
    <feFuncB type="linear" slope="3"/>
  </feComponentTransfer>
  <feColorMatrix in="componentTransfer" type="matrix" result="colormatrix2"
     values="1 0 0 0 0
             0 1 0 0 0
             0 0 1 0 0
             0 0 0 {granularity1} {granularity2}"/>
</filter>
```
**The granularity maths (exact):** `granularity1 = round(map(g, 10→1, 15→25))`, `granularity2 = round(map(g, 10→1, −7→−17))` — i.e. at the default `g = 6`: alpha-slope ≈ **19**, alpha-offset ≈ **−11**. Those two numbers in the last row of the colour matrix are what turn smooth noise into hard specks: multiply alpha ×19 then subtract 11, clipping everything but the peaks. The optional oversaturate pass is a separate `feColorMatrix type="saturate" values="3"`.

For reference, the canonical CSS-Tricks "Grainy Gradients" version fffuel cites is simpler and also worth knowing:
```xml
<filter id='noiseFilter'>
  <feTurbulence type='fractalNoise' baseFrequency='0.65' numOctaves='3' stitchTiles='stitch'/>
</filter>
<rect width='100%' height='100%' filter='url(#noiseFilter)'/>
```
```css
.noise { background: linear-gradient(to right, blue, transparent), url(noise.svg);
         filter: contrast(170%) brightness(1000%); }
```

## 4.3 `ffflux` — fluid / organic gradient (turbulence + blur + blend)

Defaults: `color1 hsl(315,100%,72%)`, `color2 hsl(227,100%,50%)`, `frequencyX 0.005`, `frequencyY 0.003`, `octaves 2`, `angle 150`, `blurX 20`, `blurY 0`, `seed 2`, `mode 'color-dodge'`, `linear true`.
Bounds: `frequencyX/Y 0.001–0.007 step 0.001` · `blurX/blurY 0–100 step 1` · `angle 0–360`. Blend modes: `color-dodge, color-burn, hard-light, saturation, color, overlay, screen, lighten, exclusion, soft-light`.
```xml
<linearGradient gradientTransform="rotate(150, 0.5, 0.5)" x1="50%" y1="0%" x2="50%" y2="100%" id="ffflux-gradient">
  <stop stop-color="{color1}" offset="0%"/><stop stop-color="{color2}" offset="100%"/>
</linearGradient>
<filter id="ffflux-filter" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB">
  <feTurbulence type="fractalNoise" baseFrequency="0.005 0.003" numOctaves="2" seed="2"
                stitchTiles="stitch" result="turbulence"/>
  <feGaussianBlur stdDeviation="20 0" in="turbulence" edgeMode="duplicate" result="blur"/>
  <feBlend mode="color-dodge" in="SourceGraphic" in2="blur" result="blend"/>
</filter>
<rect width="700" height="700" fill="url(#ffflux-gradient)" filter="url(#ffflux-filter)"/>
```
The **anisotropic** parameters are the whole trick: `baseFrequency="0.005 0.003"` (X ≠ Y) and `stdDeviation="20 0"` (blur X only) stretch the noise into **horizontal silk/marble striations**. Very low base frequencies (0.001–0.007) give large organic blobs, not grain.

## 4.4 `uuunion` — mesh-ish gradient with warp + drop shadow

Defaults: `fills ['hsl(37,99%,67%)','hsl(316,73%,52%)']`, `blurX 7.5`, `blurY 0`, `chaosConstantY 40`, `chaosConstantX 44`, `gradDirection1 0`, `gradDirection2 135`, `gradDirection3 333`, `intensity 22`, `shadowDistance 10`, `shadowIntensity 0.25`. Canvas 800 × 800 (ratios 1:1, 4:5, 16:9 → 16:9 is 1422 wide and takes a special path).
Bounds: `blurX/blurY 0–22 step 0.5` · `gradDirection1/2/3 0–360` · `intensity 0–65` · `shadowIntensity 0–1 step 0.01` · `shadowDistance 0–65`.

Composition: one full-bleed rect at `url(#uuunion-grad)`, plus a top wedge path filled `grad2` and a bottom wedge path filled `grad3`, both blurred + drop-shadowed. Then the **whole SVG is warped** (Warp.js):
```js
warp.interpolate(35);
warp.transform(([x, y]) => {
  const chaosFactorX = map(width/2 - x, 400, -400, 1,  intensity);
  const chaosFactorY = map(height/2 - y, 400, -400, 10, intensity);
  return [ x + chaosFactorX * Math.sin(y / rand1),     // rand1, rand2 ∈ [24, 64]
           y + chaosFactorY * Math.cos(x / rand2) ];
});
warp.extrapolate(35);
```
Filters:
```xml
<filter id="uuunion-blur" x="-100%" y="-100%" width="400%" height="400%" color-interpolation-filters="sRGB">
  <feGaussianBlur in="SourceGraphic" stdDeviation="7.5 0" result="blur"/>
  <feDropShadow stdDeviation="{map(shadowDistance,0,65,0,80)}" in="blur"
                dx="10" dy="10" flood-color="{fills[1]}" flood-opacity="0.25"/>
</filter>
```
Gradient stop offsets are deliberately non-0/100: `grad` 10%→90%, `grad2` 25%→100%, `grad3` 0%→75%. That inset is what stops the wedges reading as flat triangles.

## 4.5 `bbblurry` — blurred blob background (the cheapest premium background there is)

Defaults: 3 ellipses, `size 300 × 300` on an 800 × 800 canvas, `stdDeviation 40`, random positions constrained to `[size/2, canvas − size/2]`, each draggable.
Bounds: `blur-amount 10–130 step 1` (default 40) · `size-x / size-y 55–555` · `opacity 0.1–1`.
```xml
<filter id="bbblurry-filter" x="-100%" y="-100%" width="400%" height="400%"
        filterUnits="objectBoundingBox" primitiveUnits="userSpaceOnUse"
        color-interpolation-filters="sRGB">
  <feGaussianBlur stdDeviation="40" in="SourceGraphic" edgeMode="none" result="blur"/>
</filter>
<g filter="url(#bbblurry-filter)">
  <ellipse rx="150" ry="150" cx="…" cy="…" fill="hsl(38,99%,67%)"/>
  <ellipse rx="150" ry="150" cx="…" cy="…" fill="hsl(316,73%,52%)"/>
  <ellipse rx="150" ry="150" cx="…" cy="…" fill="hsl(185,100%,57%)"/>
</g>
```
Ratio: **blob diameter 300 : blur σ 40 : canvas 800** ≈ 0.375 : 0.05 : 1. Keep that ratio and it always looks right at any size. The filter region is `-100% / 400%` so the blur is never clipped — the Flutter equivalent is giving the `ImageFiltered` widget room, or blurring inside a `ClipRect` that is larger than the visible area.

## 4.6 Two more read in full (useful shapes)

**`sssurf`** (wave generator): canvas 2400 × 800, `baseSize 30`, defaults `frequency 7`, `scaleConstant 35`, `baseStrokeWidth 2`, `numPoints 12`, `maxAmplitude 50`, 4 styles; points are jittered with `random(20, maxAmplitude)` and joined by `spline()` from `generative-utils`.
**`hhhorizon`** (cyberpunk horizon): canvas 800 × 800, `baseSegmentHeight 35`, `circles: 'top-bottom' | 'sides'`. Builds a clip-path of **35 horizontal bars whose heights ramp 1 → 35 px** (`map(i, 35→1, 0→height)`) and clips a two-stop gradient + a full-width circle through it. That produces the retro scan-line horizon in ~20 lines. Gradients: `grad` stops at **25% → 100%**, `grad2` at 0% → 75%.

## 4.7 Full fffuel tool index (name — purpose — slug)

`cccolor` colour picker · `pppalette` palette generator · `hhhue` curated palettes · `ssshape` blob shapes · `llline` SVG lines · `dddepth` AI 3-D shapes · `sssvg` SVG reference · `aaabstract` holographic backgrounds · `rrrepeat` repeating shapes · `wwwatercolor` watercolour · `hhholographic` holographic · **`nnnoise` noise** · **`ffflux` fluid gradients** · `tttexture` grunge/vintage textures · `mmmotif` isometric patterns · **`gggrain` grainy gradients** · `nnneon` glowing shapes · `ccclaymoji` · `iiisometric` · **`sssurf` waves** · `qqquad` Bauhaus · `dddraw` · `pppointed` arrows · **`uuunion` mesh gradients** · **`bbblurry` blurred blobs** · `uuundulate` ripples · `ccchaos` · `oooscillate` curvy lines · `ffflurry` · `cccoil` · `ssspiral` · `cccircular` · `rrreplicate` · `tttwinkle` · `ssscales` gradient patterns · `rrrainbow` · `ttten` 10-PRINT · `ssscribble` · `pppixelate` · `sssquiggly` · `ooorganize` grids · `vvvortex` · `gggyrate` · `cccloud` · `ssstar` · `lllove` · `llleaves` · `ggglitch` · `ppperspective` · `sssurface` · **`hhhorizon` cyberpunk horizon** · `sssplatter` · `ssspill` · `ssspot` · `wwwhirl` · `rrreflection` · `bbburst` · `dddynamite` · `dddivided` · `lllook` · `dddoodle` · `pppsychedelic` · `rrrasterize` SVG→PNG/WebP/AVIF · `eeencode` SVG→base64 · `rrready` support chart.
All tools are built on **SVG.js** + `generative-utils` (georgedoescode, MIT) + Warp.js; output is copy-SVG or download-SVG; the site explicitly warns SVG filters are **CPU-expensive at large sizes** and recommends rasterising via `rrrasterize`. **Take that warning seriously — it is the argument for shipping these as WebP assets in Flutter, not as live filters.**

## 4.8 FLUTTER translation for every filter primitive above

| SVG primitive | Flutter equivalent |
|---|---|
| `feGaussianBlur stdDeviation="S"` | `ImageFilter.blur(sigmaX: S, sigmaY: S)` — **σ maps 1:1**. In logical px, so scale by `canvasWidth / viewBoxWidth` (bbblurry: 40 × (screenW / 800)). |
| `feDropShadow stdDeviation="S" dx dy flood-color flood-opacity` | `BoxShadow(color: c.withOpacity(o), offset: Offset(dx,dy), blurRadius: r)` where Flutter converts `σ = 0.57735·r + 0.5`, so **`r ≈ 1.732 · (S − 0.5)`**. σ 80 → blurRadius ≈ 138. |
| `mix-blend-mode: soft-light / overlay / exclusion / color-dodge / …` | `BlendMode.softLight / overlay / exclusion / colorDodge / colorBurn / hardLight / saturation / color / lighten / screen` — all exist in `dart:ui`. Apply via `Paint()..blendMode` in a `CustomPainter`, or `ColorFiltered` / `BlendMask`. |
| `feColorMatrix type="saturate" values="0"` | `ColorFilter.matrix(<luminance matrix>)` or simply `ColorFilter.mode(Colors.white, BlendMode.saturation)`. |
| `feColorMatrix` alpha row `0 0 0 19 -11` | `ColorFilter.matrix([...,0,0,0,19,-11])` — Flutter's `ColorFilter.matrix` takes the same 20 values (offsets in 0–255 units, so use `-11*255/1`≈ **−2805** if your source is 0–1 normalised; verify empirically). |
| `feTurbulence type="fractalNoise"` | **No equivalent.** Two options: (a) pre-bake the noise once as a **tileable 256×256 PNG/WebP** (export from nnnoise/gggrain, `stitchTiles="stitch"` already makes it tile) and paint it with `DecorationImage(repeat: ImageRepeat.repeat)` or `Paint()..shader = ImageShader(img, TileMode.repeated, TileMode.repeated, Matrix4.identity().storage)`; (b) write fBm in a `.frag` shader (`value noise × 4 octaves`, matching `numOctaves="4"`). **(a) is right for grain, (b) is right for animated flow.** |
| `feSpecularLighting` + `feDistantLight` | **No equivalent.** Pre-bake only. |
| `feDisplacementMap` / Warp.js `warp.transform` | **No equivalent as a filter.** In a `.frag` shader, warp the UV before sampling: `uv += vec2(sin(uv.y*k1), cos(uv.x*k2)) * intensity/resolution;` — this is literally the uuunion transform. |
| SVG `<radialGradient r=…>` | `RadialGradient(radius: r, center: …)` |
| `gradientTransform="rotate(θ, .5, .5)"` | `LinearGradient(transform: GradientRotation(θ * pi/180))` |

**Recommended Flutter grain implementation (use this everywhere):**
```dart
// 1. Ship assets/textures/grain_256.webp exported from nnnoise
//    (fractalNoise, baseFrequency 0.102, numOctaves 4, seed 15, desaturate ON)
// 2. Overlay it on any surface:
Positioned.fill(
  child: IgnorePointer(
    child: Opacity(
      opacity: 0.06,                    // gggrain grainOpacity 0.1–1 is for SVG; on OLED black use 0.04–0.08
      child: Image.asset('assets/textures/grain_256.webp',
        repeat: ImageRepeat.repeat, filterQuality: FilterQuality.none,
        color: Colors.white, colorBlendMode: BlendMode.softLight),
    ),
  ),
)
```
Cost: one 256×256 texture, no shader compile, works on every device. **This single overlay is the highest-value/lowest-cost item in this entire dossier** — it is what separates "flat dark app" from "printed, filmic, expensive dark app", and it also kills OLED gradient banding on `#0b0b0b → #171717` fades.

---

# 5. particles.casberry.in — 20 000-unit 3-D particle swarm (real numbers from `main.js`)

Stack: **three.js 0.160.0** (unpkg import-map), Firebase 10.7.1 (community cloud), MediaPipe Hands (gesture control). No tsParticles anywhere — it is bespoke `InstancedMesh`. Theme: `--accent: #00ff88`, `--bg: #000000`, `--panel: rgba(12,12,12,0.95)`, `--border: rgba(255,255,255,0.15)`.

## 5.1 Core config (verbatim)
```js
const CONFIG = { count: 20000, maxSize: 70, particleSize: 0.25, hoverStrength: 0.05 };
scene.fog   = new THREE.FogExp2(0x000000, 0.01);
camera      = new THREE.PerspectiveCamera(60, aspect, 0.1, 2000);
camera.position.set(0, 0, 100);
```
Per-frame motion is a single **exponential smoothing** step — no velocity, no physics:
```js
positions.current[i].lerp(positions.target[i], 0.1);   // 0.1 normally; 0.5 for snap transitions
```
Plus an idle bob, per-particle phase-offset by a stored seed:
```js
dummy.position.y += Math.sin(time + extras[i].seed) * CONFIG.hoverStrength;  // 0.05 amplitude
```
NaN/Infinity guard on every particle every frame (they run untrusted AI-generated kernels).

## 5.2 Formation maths (verbatim — all four are one-liners)
```js
// Geodesic / Fibonacci sphere, r = 30
phi   = Math.acos(-1 + (2*i)/count);
theta = Math.sqrt(count * Math.PI) * phi;
target.set(r*cos(theta)*sin(phi), r*sin(theta)*sin(phi), r*cos(phi));   // colour 0x00ff88

// Cube: s = ceil(cbrt(count)), separation 2.5, centred                  // colour 0x00aaff
// Helix: r = 15, t = i*0.05, y = i*0.003 − h/2, colour = HSL(i/count, 1, 0.5)
// Torus: R = 25, r = 8, u = (i/count)*2π*40, v = (i/count)*2π           // colour 0xff0055
```

## 5.3 Particle sprite shaders (the "look")
**Glow/ring sprite** — a pulsing halo, entirely procedural, no texture:
```glsl
float dist  = distance(vUv, vec2(0.5));
float ring  = smoothstep(0.4, 0.45, dist) - smoothstep(0.45, 0.5, dist);
float core  = 1.0 - smoothstep(0.0, 0.1, dist);
float alpha = core + ring * (0.5 + 0.5 * sin(uTime * 3.0));   // ring breathes at 3 rad/s
if (alpha < 0.05) discard;
gl_FragColor = vec4(vColor, alpha);
```
**Ink/smoke sprite** — soft, noise-modulated:
```glsl
float rand(vec2 n){ return fract(sin(dot(n, vec2(12.9898,4.1414))) * 43758.5453); }
// value noise via smootherstep u = u*u*(3-2*u), then res*res
float n     = noise(vUv * 5.0 + uTime * 0.5);
float alpha = (1.0 - smoothstep(0.2, 0.5, dist)) * (0.5 + 0.5 * n);
if (alpha < 0.1) discard;
gl_FragColor = vec4(vColor + 0.2, alpha * 0.8);
```
Both: `transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: DoubleSide`.
`depthWrite:false` + additive is *the* recipe for glow that never shows sorting artefacts.

## 5.4 The AI-kernel API (a genuinely good design pattern)
The tool's whole business is a sandboxed per-particle kernel: `(i, count, target, color, time, THREE)` with helpers `addControl(id, label, min, max, initialValue) → float`, `setInfo(title, desc)` and `annotate(id, vec3, label)` (both "call only when `i === 0`"). Hard rules: **zero allocation inside the loop** (no `new Vector3`/`new Color`), **math over branching**, mutate-don't-return, finite values only. Exports to Vanilla JS / React / three.js / PNG-JPEG-WebP wallpaper (1080p / 2K / 4K, aspect 1:1, 16:9, 9:16, 4:3, custom) / PLY (point-cloud or solid mesh) / GLB / OBJ.

## 5.5 FLUTTER translation
- **20 000 particles is not achievable in Flutter's raster path.** Budget **≤ 400–800** sprites at 60 fps on a mid-range Android, using `Canvas.drawRawAtlas(image, rstTransforms, rects, colors, BlendMode.plus, cullRect, paint)` — one draw call for all particles, which is the only approach that scales. `drawPoints(PointMode.points, …)` is faster still but gives no per-particle rotation/size.
- **FLUTTER:** additive glow = `Paint()..blendMode = BlendMode.plus` (equivalent of `AdditiveBlending`); `depthWrite:false` has no analogue and is not needed in 2-D.
- **FLUTTER:** the glow/ink sprite shaders → pre-render **one** 64×64 radial-alpha sprite into a `ui.Image` at startup (`PictureRecorder` + `RadialGradient`), then reuse it in `drawRawAtlas`. Do **not** run a fragment shader per particle.
- **FLUTTER:** `lerp(target, 0.1)` per frame is exactly `Offset.lerp(current, target, 0.1)` — but make it frame-rate independent: `t = 1 - pow(1 - 0.1, dt * 60)`.
- **FLUTTER:** `FogExp2(0x000000, 0.01)` → multiply each particle's alpha by `exp(-0.01 * depth)` before writing it into the atlas `colors` list. Free depth cueing, and it is what makes a flat 2-D swarm read as 3-D.
- **FLUTTER:** the Fibonacci-sphere formula ports unchanged; project with a fixed perspective divide `scale = f / (f + z)` (`f ≈ 100`, matching their `camera.position.z = 100`, `fov 60`).
- **FLUTTER (heavier alternative):** `flutter_gl` / `three_dart` gives real WebGL-class rendering but adds a large native dependency and platform risk. **Not recommended for this app.**
- **Rive** can do particle-ish effects declaratively and is battery-cheap; **Lottie** cannot do 20k particles but is fine for a 30–80-element sparkle loop.

---

# 6. endlesstools.io — recorded honestly

Marketing landing only; the editor is behind `app.endlesstools.io/login` and `/explore` 404s, so **no parameter names, material presets, lighting options or numeric values were readable.** Verified facts: it is a browser real-time 3-D/motion tool — vector→3-D extrude, Noun Project shape library, AI 3-D generation, **AI PBR texture generation**, animated 3-D text with curated fonts, real-time post-processing effects on images/video/3-D scenes, interactive web embeds, **8K render**, USDZ/GLB export, video export. Pricing: 3-day free trial; **PRO $20/month or $249.99/year**, 500 AI credits/month, commercial use, watermark-free.

**Relevance to us:** as an **asset factory**, not a technique source — it is a plausible way to produce the silver-metal Alam (standard) hero render, an 8K still for the splash, and a GLB if we ever want the logo in 3-D. **FLUTTER:** a GLB from it would need `flutter_3d_controller`/`model_viewer_plus`; far simpler is to export a **rendered PNG sequence or a single 8K still** and treat it as an image. Do not build a runtime 3-D dependency for one logo.

---

# 7. Cross-cutting decisions for our build

**Three tiers of background, pick per screen:**

| Tier | Technique | Cost | Where |
|---|---|---|---|
| **A — Static** | `LinearGradient`/`RadialGradient` + tiled grain PNG | ~0 | every list/detail/form screen |
| **B — Cheap animated** | 2–3 blurred `RadialGradient` blobs drifting on Lissajous paths under one `ImageFilter.blur(σ 60–80)` + grain | low | home dashboard, login, gallery |
| **C — Shader** | one `.frag` with domain-warped Perlin + the ShaderGradient `mix(mix(c1,c2,smoothstep),c3,z)` formula + seamless 4-sample loop | high | **splash only**, and noha reader on high-end devices |

**Device gate:** run Tier C only when `MediaQuery.devicePixelRatio * size` is below a threshold *and* the first frame budget holds; otherwise fall back to Tier B. Ship a `BackgroundQuality { shader, blobs, static }` enum in a `Provider` and let a debug setting force it.

**Compress ShaderGradient's splash timeline ×0.55** (it was built for a website): mesh in at 0 ms, noise strength 0→1 over 1200 ms `Curves.easeOutCubic`, position settle delay 700 ms / dur 1200 ms, rotation delay 950 ms / dur 550 ms, title at 1400 ms, route hand-off at **1700 ms**. Never exceed ~2 s to first interactive.

**Brand palette derivation** (DERIVED from `063 Soft Cherish`'s stop distribution + our tokens):
```
// "Azadari" — reverent silver→crimson→black. begin: topCenter, end: bottomCenter
#c9ccd1  0%     (silver, flat)
#b9bcc2  22%    (silver, flat — the long quiet head)
#8e6572  32%    (dusk rose, the turn)
#c8102e  47%    (BRAND primary)
#8f0b20  60%
#4a0912  73%
#1a0508  86%
#0b0b0b 100%    (BRAND base)
```
```
// "Alam" — silver metal sheen for the logo, DERIVED from 089 Premium White + 135 Slick Carbon
base:  LinearGradient(135°, #6e7378 0%, #d8dbdf 31%, #f2f4f6 44%, #9aa0a6 62%, #5b6065 100%)
sheen: LinearGradient(to top, rgba(255,255,255,0.40) 0%, rgba(0,0,0,0.25) 100%)  // Slick Carbon's overlay, renormalised from 200%
```
**FLUTTER:** apply "Alam" with `ShaderMask(shaderCallback: (r) => alamGradient.createShader(r), blendMode: BlendMode.srcATop)` over the white logo SVG; animate the sheen by translating the gradient's `transform` with a `GradientRotation` or a `Matrix4.translationValues(dx,0,0)` driven by an `AnimationController(duration: 2600ms)` on repeat — a slow metal glint, ~1 sweep per 2.6 s, only when the widget is visible.
```
// "Majlis" — near-black card fade, DERIVED from 076 Premium Dark / 135 Slick Carbon
LinearGradient(180°, #171717 0%, #101010 55%, #0b0b0b 100%)
+ 1px top border: LinearGradient(90°, rgba(255,255,255,0.00), rgba(255,255,255,0.10), rgba(255,255,255,0.00))
```

**What we should NOT attempt in Flutter (and the substitute):**
1. Real vertex displacement (ShaderGradient's core) → fragment-shader domain warp.
2. `feSpecularLighting` metal noise → pre-baked WebP.
3. HDR environment reflection / clearcoat → baked sweep highlight.
4. 20 000 live particles → ≤ 800 via `drawRawAtlas`.
5. `mix-blend-mode` on arbitrary *widget trees* → Flutter blends layers, not DOM; use `BlendMode` inside a single `CustomPainter` or `ColorFiltered`, and never nest more than two blended layers (each forces an offscreen buffer).
6. CSS gradient stops > 100% → renormalise by hand.
7. SVG filters at runtime — `flutter_svg` **does not support filter primitives**. Any Haikei/fffuel SVG that uses `<filter>` must be **rasterised before shipping** (their own `rrrasterize` tool → WebP).

---

# Direct applications to Anjuman Gulzar-e-Qasmi

1. **Splash** — Tier C shader background: our "Azadari" three colours (`#0b0b0b`, `#c8102e`, `#3a0a12`) fed into ShaderGradient's exact `mix(mix(c1,c2,smoothstep(-3,3,x)),c3,z)` with `uSpeed 0.12`, `uStrength 1.5`, `uDensity 1.1`, using the **4-sample cosine seamless loop** (`uLoopDuration 12 s`) so it never seams. Timeline compressed ×0.55 from `mainLoading` (§1.4): noise strength 0→1 over 1200 ms, silver Alam `ShaderMask` sheen sweep starting at 900 ms, Urdu wordmark at 1400 ms, route at 1700 ms. **FLUTTER:** `FragmentProgram.fromAsset` + `AnimationController` + `CustomPaint`; fall back to Tier B blobs if shader compile exceeds 120 ms.
2. **Onboarding / language picker (Urdu · Roman Urdu · English)** — Tier B: three blurred ellipses (bbblurry ratio: diameter = 0.375 × screen width, `ImageFilter.blur(σ = 0.05 × width)`) in `#c8102e`, `#5b0f1c`, `#2a2d31`, drifting slowly. Each language card, when selected, **re-targets one blob to sit behind it** with `AnimatedPositioned(700 ms, Curves.easeOutCubic)` — the background acknowledges the choice. Grain overlay at 0.06 on top of everything.
3. **Login / Register** — "Majlis" card gradient (`#171717 → #0b0b0b`) with the 1 px top hairline gradient border from §7; behind the card, one static `RadialGradient` crimson glow at 8% opacity, `radius 0.9`, centred at `Alignment(0, -0.6)`. **FLUTTER:** `DecoratedBox` + `ShaderMask` border, no shader program at all — forms must never drop frames while the keyboard animates.
4. **Application-status screen** — a single-hue **layered-wave** footer, built with Haikei's exact system: `lineCount 5`, `pointCount 8`, `deviation 0.5`, `overlap 0.5`, and each successive layer = previous colour `darken(2)`, starting at `#c8102e` → `#8f0b20` → `#5c0715` → `#3a040d` → `#1c0206`. Wave height animates as the application progresses (submitted → verified → approved) with `TweenAnimationBuilder(900 ms, Curves.easeInOutCubic)` on the layer Y offsets. **FLUTTER:** `CustomPainter` with `Path.quadraticBezierTo` through midpoints (= d3 `curveBasis`).
5. **Home dashboard** — Tier B background, plus each section card gets the **`135 Slick Carbon` two-layer treatment**: body `#323232→#3F3F3F@40%→#1C1C1C` renormalised, with the white-40%/black-25% sheen layer on top at low opacity. On scroll, the sheen's `GradientRotation` shifts by `scrollOffset * 0.0006 rad` — an almost-subliminal metal response to scrolling. **FLUTTER:** `SliverAppBar` + a `ValueListenableBuilder` on the scroll controller feeding the gradient transform.
6. **Majlis list** — no background effects (readability first), but each date-chip uses a **`RadialGradient` ember**: `#c8102e` at centre 0% → `#c8102e` 0.0 alpha at 100%, radius 0.8, sitting under the day number. Today's majlis gets the ember animated between `radius 0.7 ↔ 0.9` over 2400 ms `Curves.easeInOut` — one live element on the page, nothing else.
7. **Majlis detail hero** — Haikei **Low Poly Grid** (`rows 5, columns 10, xDeviation 40, yDeviation 40, resolution 9, strokeWidth 0`) recoloured `#c8102e → #0b0b0b`, rendered as a faceted panel behind the majlis title, with a `SliverAppBar` collapse that parallaxes it at 0.4× scroll speed. **FLUTTER:** `Canvas.drawVertices(VertexMode.triangles, …)` — a 5×10 lattice is 80 triangles, effectively free.
8. **Noha reader (the most important screen)** — pure black `#000000` (OLED power) + **grain at 0.045** + a single very slow Tier-C shader glow: `uSpeed 0.06`, crimson at 6% max alpha, drifting behind the text. Nothing else moves. Grain is doing the heavy lifting: it removes banding on the long vertical fade at the top/bottom scroll masks. Scroll masks = `ShaderMask` with `LinearGradient(begin: topCenter, end: bottomCenter, colors: [transparent, black], stops: [0, 0.08])` mirrored at the bottom, `BlendMode.dstIn`. **FLUTTER:** RTL Urdu is `Directionality(textDirection: TextDirection.rtl)`; the mask is direction-agnostic.
9. **Noha reader — "mournful ember" ambient (optional, high-end only)** — the particles.casberry.in recipe at 1/40 scale: **300** motes via `drawRawAtlas` with `BlendMode.plus`, a 64×64 pre-rendered radial sprite, `lerp` factor `0.1` (frame-rate corrected), idle bob `sin(t + seed) × 0.05`, and `FogExp2`-style alpha `exp(-0.01·z)`. Colours: 80% `#5c0715`, 20% `#c8102e`. Gated behind a "Reduce motion" setting and off by default.
10. **Gallery** — grid tiles on `#0b0b0b`; each photo/video thumbnail gets a **bottom scrim** copied from the gggrain structure (a colour→transparent gradient rotated by `+angle` and a second by `−angle`) so the caption is legible over any image: `LinearGradient(180°, transparent 0%, rgba(0,0,0,0.75) 100%)` plus a `rotate(-150°)` crimson-to-transparent at 10%. Hero transition to full-screen viewer via `Hero` + `FadeTransition`, 320 ms `Curves.easeOutCubic`.
11. **Donation QR screen** — the QR must sit on **flat white with zero gradient/grain** (scannability is non-negotiable). Frame it instead: the card behind it uses the "Alam" silver gradient border, 2 px, with the sheen sweep on a 2600 ms loop. Behind the card, one static bbblurry crimson blob (σ = 0.05 × width) at 12% opacity. **FLUTTER:** `ShaderMask` on a `Container` border only — never on the QR itself.
12. **Committee / contacts** — avatar rings use a `SweepGradient` (`#c8102e → #e63946 → #c8102e`, `startAngle 0`, `endAngle 2π`) rotating once per 6 s only for the currently-expanded contact; all others static silver `#6e7378`. **FLUTTER:** `SweepGradient` inside `ShaderMask` on a `CircleBorder` painter; `RotationTransition` is cheaper than re-creating the shader.
13. **Notifications / empty states** — Haikei **Circle Scatter** recoloured to our brand (`circleCount 100, circleSize 5, circleContrast 0.5625, circleColor #c8102e, background #0b0b0b, contain: false`) exported as a static SVG asset, rendered at 15% opacity behind the "no notifications yet" copy. Static, `flutter_svg`, zero runtime cost. Keep `contain: false` so circles bleed off the edges.
14. **Admin panel** — deliberately flatter and cooler than the public app: `100 Vicious Stance` (`60deg, #29323c → #485563`) at 20% opacity over `#0b0b0b` as the header, no grain, no motion. The visual message is "this is the workshop, not the shrine". Data tables get `081 Mountain Rock` (`#868f96 → #596164`) only on the header row.
15. **Global — the grain layer.** One `assets/textures/grain_256.webp` exported from **nnnoise** (`fractalNoise`, `baseFrequency 0.102`, `numOctaves 4`, `seed 15`, `desaturate ON`, `linearRGB`), tiled with `ImageRepeat.repeat`, `BlendMode.softLight`, opacity **0.045 on pure black surfaces, 0.06 on `#171717` cards**. Put it in a single `GrainOverlay` widget inserted once in the app shell above the page content and below the nav bars. This is the cheapest, highest-impact item in this dossier and it is the difference between "a dark Flutter app" and "a printed, reverent, expensive dark app".
