# Cluster 08 — AI / Agent Design Tooling

Research dossier for **Anjuman Gulzar-e-Qasmi** (Flutter, premium dark theme).
Scope note: this is the *least* directly relevant cluster. It is deliberately short. Its value is
(a) one genuinely useful design-move taxonomy (Neuform), (b) a reusable **working method** for an
agent building production UI (DESIGN.md / agent-skill / llms.txt pattern), and (c) two SDKs whose
*UX state models* are worth stealing for our async screens. There is almost no extractable visual
design intelligence (hex values, easing curves, spring params) on these sites — they are product
marketing pages and developer docs, not design references. I have not invented any.

## Sites covered

| URL | Status | Notes |
|---|---|---|
| https://manus.im/ | **Read** (landing + `/docs`, `/docs/llms.txt`, `/playbook`, `open.manus.ai/docs`) | Marketing + docs index read successfully. `manus.im/ai-design` returned **404**. No design tokens published anywhere. |
| https://neuform.ai/skills | **Failed → recovered partially** | Site is a client-rendered JS app; WebFetch returns **only the `<title>` tag** for `/`, `/skills`, `/skill/<name>`, `/faq`, `/learn`, `/templates`. Recovered the **complete 71-item skill taxonomy** from `neuform.ai/sitemap.xml` (which *is* static), plus product description from a third-party listing (moge.ai) and search snippets. **Per-skill prompt text, CSS values, timings and easing were NOT readable.** Do not treat any numeric value in this file as coming from Neuform. |
| https://toolfolio.com/ | **Read** (homepage) | Category sub-pages `/category/design` and `/categories/agents` → **404** (unknown URL scheme); `/collections` renders "Showing 0 collections" to a bot. Homepage taxonomy captured. Zero design intelligence — it is a directory. |
| https://isitagentready.com/ | **Read** (homepage + `/llms.txt`). `/about` returned the homepage content again. | Full 5-category / 21-standard checklist captured. Exact per-check weights are **not published**. |
| https://www.domain-sdk.dev/ | **Read fully** — landing, `/docs`, `/llms.txt` (complete page index), `/docs/concepts/domain-lifecycle`, `/docs/concepts/status-model`, `/docs/guides/custom-domain-settings-page` | Best-documented site in the cluster. Full 9-value status enum captured verbatim. |
| https://sandbox-sdk.app/ | **Read fully** — landing, `/docs`, `/docs/agent-skill`, `/llms.txt`, and the agent SKILL.md source | Full API surface + the agent-skill rules captured. |

---

## 1. Neuform — the only site here with real design substance

**What it is.** An AI HTML landing-page / app-screen builder by **Meng To** (Design+Code). Three
mechanics matter to us:

1. **`DESIGN.md`** — every generated template ships a plain-markdown file that captures the *whole
   design system* (layout system, typography direction, color, motion, shadows, component
   treatments) in a format an agent (Claude Code / Codex / Cursor) can read and build from. The
   author's own instruction, publicly: *"download the HTML or DESIGN.md file and prompt in Claude
   Design."* 400+ of these exist and are free.
2. **Prompt Skills** — 71 named, reusable "design moves" you compose onto a base design. Not
   components — *treatments*. You stack e.g. `beautiful-shadows` + `progressive-blur` +
   `masked-reveal` onto a layout skill.
3. **Remix** — take a template, apply a different skill set, and re-target the output type
   (mobile / slides / motion design).

**Export formats:** HTML, Figma, React, PNG. Also image-to-code (drop a screenshot on the canvas).

### 1.1 The reusable method (this is the real takeaway)

> Write the design system down as a **flat markdown file with hard numbers**, keep it in the repo,
> and make it the single source the agent reads before writing any screen. Then treat visual
> effects as a **named, composable vocabulary** rather than ad-hoc CSS.

**FLUTTER:** our equivalent is `DESIGN.md` at repo root + a `lib/theme/` folder that is a literal
1:1 transcription of it — `AnjumanColors` (const Color values), `AnjumanSpacing` (4/8/12/16/24/32/
48/64), `AnjumanRadii`, `AnjumanShadows` (`List<BoxShadow>` consts), `AnjumanMotion` (const
Durations + Curves), `AnjumanType` (TextTheme). Rule: **no raw hex, no raw Duration, no raw
EdgeInsets literal anywhere in `lib/screens/` or `lib/widgets/`** — everything resolves through the
token classes. That is what makes an agent-built UI internally consistent across 15 screens.

### 1.2 The full 71-skill taxonomy (verbatim slugs from sitemap.xml)

Read this as a **checklist of visual moves to consider**, not as instructions we retrieved.
Grouped by me; ✅ = plausible fit for a reverent dark Shia-community app, ⚠️ = wrong mood for us,
🚫 = not reasonably doable in Flutter.

**Dark / atmospheric systems (our lane)**
`atmospheric-meditative-dark-system-wr0bj8` ✅ · `glass-dark-mode-clock` ✅ ·
`dither-laser-dark-mode` ⚠️(too cyber) · `mesh-gradient-dark-blue-clean` ✅(recolor to
#0b0b0b→#c8102e) · `atmospheric-blur-slide-entrance-system-cblgqz` ✅ ·
`atmospheric-grain-webgl-background-y6jnkl` ✅ · `grainy-stepped-gradient-noise-trdra9` ✅ ·
`progressive-blur` ✅ · `atmospheric-ambient-ray-and-particle-system-3yx90f` ✅(restrained)

**Depth / surface**
`beautiful-shadows` ✅ · `skeuomorphic-ui` ⚠️ · `high-contrast-skeuomorphic-clean` ⚠️ ·
`css-border-gradient` ✅ · `premium-gradient-border-system-6skdcm` ✅ ·
`interactive-border-gradient-glow-wnu6m4` ✅ · `cursor-reactive-flashlight-glow-border-xa9a9z`
⚠️(no cursor on mobile — remap to touch/tilt) · `gooey-blob-system` ⚠️

**Layout / structure**
`framed-grid-layout` ✅ · `nested-container-frames` ✅ · `nested-container-clean-agency` ✅ ·
`container-lines` ✅ · `split-layout-technical` ✅ · `image-first-grid-layout` ✅(gallery) ·
`agency-grid-layout-minimal` ✅ · `technical-framed-grid-design-system-tzckhr` ✅ ·
`technical-wireframe-info-layout` ⚠️ · `corner-diagonals` ✅ · `corner-lasers` ✅ ·
`number-details` ✅ (small monospace index numerals as ornament) · `company-logos` ✅

**Typography / editorial**
`editorial-tech` ✅ · `book-serif-index` ✅✅ (strongest single match for the **Noha reader**) ·
`light-mode-paper-technical` ⚠️ · `clean-minimal-beige-light-mode` ⚠️ · `orange-clean-paper-saas` ⚠️ ·
`solar-duotone-bold` ⚠️ · `blue-cloudy-clean-modern` ⚠️

**Motion**
`masked-reveal` ✅✅ · `marquee-loop` ✅ (Urdu ticker) · `gsap` / `gsap-scrolltrigger-storytelling` ✅
(concept only — port to Flutter scroll-driven animation) · `3d-perspective-scroll-dashboard-0hq031` ✅

**WebGL / shader-heavy — mostly 🚫 or expensive in Flutter**
`webgl-laser` · `webgl-3d-object` · `background-grid-webgl` · `globe-particles` ·
`d3-interactive-point-cloud-globe-3zkwpn` · `technical-tactical-globe-ui-3zjv9a` ·
`procedural-mesh-network-background-txudfu` · `technical-webgl-fluid-nebula-background-2zdue1` ·
`atmospheric-procedural-webgl-background-2zumzs` · `atmospheric-topographic-webgl-u55nmy` ·
`atmospheric-webgl-field-system-8lvtag` · `organic-aetherial-webgl-background-316jwq` ·
`technical-shader-surface-webgl-2zrur1` · `chromatic-dispersion-webgl-system-40mkq2` ·
`cyber-trail-webgl-background-system-vdwsx2` · `cyber-kinetic-background-field-3yguj9` ·
`industrial-webgl-minimalist-system-v9b1kp` · `atmospheric-laser-and-webgl-design-system-8ljti2` ·
`aura-3d-network-system-i4oa3n` · `aura-isometric-3d-visualization-system-i4nez9` ·
`isometric-spatial-3d-system-i58999` · `kinetic-radial-sculpture-system-0gv4e7` ·
`magic-rings-telemetry-aesthetic-1nwy1l` · `stepped-neon-v-curve-glass-system-xy0g97` ·
`technical-ascii-particle-field-2zi2vw` · `technical-terminal-and-webgl-grid-system-v9lmbm` ·
`dither-background` · `aura-asset-images`

**FLUTTER translation notes for the moves worth taking:**

- **`masked-reveal`** — text/image revealed through an animated mask.
  **FLUTTER:** `ShaderMask` with a `LinearGradient` whose stops are driven by an
  `AnimationController` (`Curves.easeOutCubic`, 600–800 ms), or `AnimatedBuilder` + `ClipPath` with
  a custom `CustomClipper<Path>` whose edge position is the animation value. For per-line text
  reveal use `flutter_animate`: `.animate().fadeIn(duration: 500.ms).slideY(begin: .25, end: 0,
  curve: Curves.easeOutCubic)` with `.interval` stagger ~60–90 ms.
- **`progressive-blur`** — blur that ramps from 0 → N over a vertical band (used to fade content
  under an app bar). **FLUTTER:** stack 3–4 `BackdropFilter`s each inside a `ShaderMask` with a
  different gradient stop range (true per-pixel variable blur is not a single Flutter primitive);
  or one `BackdropFilter(sigma: 18)` masked by a `LinearGradient` alpha ramp. Cheaper and usually
  indistinguishable on mobile.
- **`beautiful-shadows`** — layered shadows, not one. **FLUTTER:** `List<BoxShadow>` of 3 —
  e.g. ambient `blur 1, y 1, black @ 0.20`; mid `blur 8, y 4, black @ 0.28`; cast `blur 24, y 12,
  black @ 0.35`. On a #0b0b0b ground, black shadow reads as nothing — pair every card shadow with a
  1px top **highlight** border (`Colors.white.withOpacity(0.06)`) so cards separate by *light*, not
  darkness. This is the single most important dark-theme depth rule.
- **`css-border-gradient` / `premium-gradient-border-system`** — gradient stroke.
  **FLUTTER:** outer `Container` with `gradient: LinearGradient([#e63946, #c8102e, transparent])`,
  `padding: EdgeInsets.all(1)`, inner `Container(color: #171717, borderRadius: r - 1)`. For an
  animated sweep, drive the gradient's `transform: GradientRotation(t)` from a repeating
  `AnimationController` (3–6 s, `Curves.linear`).
- **`interactive-border-gradient-glow` / `cursor-reactive-flashlight`** — light follows pointer.
  **FLUTTER:** no cursor on mobile — remap to (a) touch position via `Listener.onPointerMove` →
  `RadialGradient(center: Alignment(dx,dy))`, or (b) device tilt via `sensors_plus`
  accelerometer, giving the silver Alam logo a metallic sheen that shifts as the phone moves.
  This is a high-value, low-cost "premium" tell.
- **`grainy-stepped-gradient-noise` / atmospheric grain** — film grain over gradients.
  **FLUTTER:** a tileable 128×128 PNG noise texture in an `Opacity(0.03–0.05)` +
  `BlendMode.overlay` `DecoratedBox` above the gradient, repeated via
  `DecorationImage(repeat: ImageRepeat.repeat)`. Costs ~nothing and kills gradient banding on
  near-black — **essential** for #0b0b0b→#171717 ramps on cheap Android panels.
- **`marquee-loop`** — infinite horizontal scroll. **FLUTTER:** `AnimationController(repeat)` +
  `Transform.translate` on a doubled `Row`, or `package:marquee`. Use for an Urdu news/majlis
  ticker; set `textDirection: TextDirection.rtl` and reverse the travel direction.
- **`book-serif-index`** — editorial serif, numbered index, generous leading.
  **FLUTTER:** for Noha lyrics. Roman Urdu in a serif (e.g. Lora / Source Serif) at 17–19 sp,
  `height: 1.75`, `letterSpacing: 0.1`; Urdu RTL in **Noto Nastaliq Urdu** at 20–24 sp with
  `height: 2.0–2.2` (Nastaliq needs far more leading than Latin — under-leading is the #1 way Urdu
  apps look broken). Verse numbers in a mono/tabular figure at 11 sp, `#8a8a8a`, in the margin.
- **`corner-lasers` / `corner-diagonals` / `container-lines`** — hairline ornament at frame corners.
  **FLUTTER:** `CustomPainter` drawing 4 L-shaped strokes at `strokeWidth: 1`,
  `#c8102e @ 0.5`, inset 8–12 px, length 16–20 px. Extremely cheap, reads as "dignified frame"
  rather than "card". Good for majlis-detail hero and the donation-QR frame.
- **`number-details`** — small tabular numerals as decoration. **FLUTTER:**
  `fontFeatures: [FontFeature.tabularFigures()]`, 10–11 sp, `letterSpacing: 0.08em`,
  `#6b6b6b` — for Hijri dates, majlis index, "1933" in the splash.
- **WebGL / shader group — CANNOT be done as-is.** Flutter has no WebGL. Closest alternatives, in
  order of cost: (1) pre-render the effect once to a looping **Lottie** or short **mp4/WebP** and
  composite it under content at low opacity; (2) `fragment_shader` (`.frag` GLSL via
  `FragmentProgram`) — genuinely available since Flutter 3.7 and the right answer for a slow-moving
  nebula/mesh behind the splash, but budget for perf testing on low-end Android; (3) a
  `CustomPainter` particle field with ~60–120 points and additive blend. For our mood, option (1) or
  (3) at very low intensity. Do **not** ship a 3D globe or laser grid — wrong register entirely.

### 1.3 Adjacent find: TypeUI "Design Skills"
`typeui.sh/design-skills` (e.g. `/design-skills/neumorphism`) publishes the same idea — downloadable
per-style **skill files for AI agents**. Rate-limited (HTTP 429) during this crawl, so **not read**.
Worth a second look later if we want more named-style markdown to feed our own agent.

---

## 2. Manus — autonomous agent platform

**What it does.** Positions itself as an *autonomous general agent*, not a chatbot: it is given a
task and returns a finished artifact. Tagline "Less structure, more intelligence."

**Architecture (from `/docs`):** each task runs in a **sandbox virtual computer** with internet
access, persistent file storage, and the ability to install software; context is retained across
long task sequences; output is a production artifact, not a chat log.

**Feature set relevant to us:**
- **Design View** — "granular control over every detail" of an AI design workflow (docs page exists
  at `/docs/features/design-view.md`; the marketing page `manus.im/ai-design` is 404).
- **Wide Research** — *parallel multi-agent* system for large-scale research. This is exactly the
  pattern this very research job is using: fan out N agents over N sources, merge.
- **Projects** — persistent workspaces with **shared instructions + files** so every new task starts
  with the right context. This is the DESIGN.md idea again, at platform level.
- **Import from Figma** — share a frame link + describe intent → working app.
- Scheduled Tasks, Collab (real-time multi-user on one task), Slack/Zapier/MCP connectors,
  Browser Operator (extension that turns your logged-in browser into an agent), Cloud Browser.

**API model (`api.manus.ai`, docs at `open.manus.ai/docs`):**
- Entities: **Tasks** (multi-turn agent conversations), **Projects** (shared-instruction
  containers), **Files** (PDF/image/CSV attachments), **Webhooks**, **Skills**, **Agents**.
- Envelope: `{ "ok": true, "request_id": "req_abc123", ... }`; errors carry a code + message.
- Error codes: `invalid_argument`, `not_found`, `permission_denied`, `rate_limited`.
- Credit-based pricing; SSO on team plans.

**Design intelligence extracted: none.** No published palette, type scale, motion spec or brand
tokens. `manus.im/brand-assets` exists in nav but was not crawled (low value for us).

**Method worth stealing:** the **envelope + typed error code** contract. Our Flutter API layer
should mirror it — a sealed `ApiResult<T>` with `Ok(data, requestId)` / `Err(code, message)` where
`code` is an enum, so every screen can map `rate_limited` / `permission_denied` / `not_found` to a
*specific* dark-theme error state instead of a generic red snackbar.

---

## 3. isitagentready.com — the agent-readiness checklist

A single-page scanner. `POST /api/scan` checks **21 standards across 5 categories**; there is also
an MCP server at `https://isitagentready.com/mcp`, and an "agent format" mode that collapses every
recommended fix into **one prompt** you can paste into a coding agent. Scan scope is selectable:
*All / Content Site / API-Application*. **Per-check weights are not published.**

| Category | Checks |
|---|---|
| **Discoverability** | `robots.txt`, `sitemap.xml`, Link response headers, DNS-AID (DNS for AI Discovery) |
| **Content Accessibility** | `llms.txt`, full-content variants, **Markdown content negotiation** |
| **Bot Access Control** | AI-bot rules in robots.txt, Content Signals, Web Bot Auth |
| **Protocol / API & Auth Discovery** | MCP Server Card, **Agent Skills**, WebMCP, API Catalog, OAuth/OIDC discovery, OAuth Protected Resource metadata, auth docs |
| **Commerce** | x402, MPP, UCP, ACP |

Referenced specs: `modelcontextprotocol.io`, `agentskills.io`, `webmcp.org`,
`developers.cloudflare.com/agents/`.

**Relevance to a Flutter mobile app: near zero** — these are web-surface standards. The one
transferable item: **if Anjuman ever publishes a public web presence** (majlis calendar, donation
page), shipping `/llms.txt` + a markdown mirror of the majlis schedule costs an afternoon and makes
the org's content correctly citable by assistants. Worth a line in the backlog, nothing more.

**Also transferable as a UI pattern:** "run a scan → get a *categorised, weighted* score with
per-item pass/fail and a one-click 'fix-it prompt'". That is precisely the shape of our
**application-status** screen (see §6).

---

## 4. Domain SDK (`@opencoredev/domain-sdk`) — steal the status model

TypeScript, MIT, Node 20+/Bun, server-side. Unifies custom-domain management across **Vercel,
Cloudflare for SaaS, Railway, Render, Netlify, bunny.net**, plus a **Testing provider** that runs
with zero network calls. Explicitly *not* in scope: registering domains, hosting DNS, deploying,
proxying traffic, or storing tenant data.

```bash
bun add @opencoredev/domain-sdk
```
```ts
import { createDomainClient } from "@opencoredev/domain-sdk"
import { vercel } from "@opencoredev/domain-sdk/vercel"

const domains = createDomainClient({
  provider: vercel({
    token: process.env.VERCEL_TOKEN!,
    projectId: process.env.VERCEL_PROJECT_ID!,
  }),
})

const domain = await domains.add("app.customer.com")
```

**Lifecycle:** `add` → configure returned DNS → `verify` (where supported) → `refresh` or
`waitUntilActive` → `remove`. `add` is **idempotent** and throws `DOMAIN_CONFLICT` rather than
silently proceeding if the hostname belongs elsewhere; `remove` succeeds even if the hostname is
already gone and never touches anything outside the configured scope.

**The 9-value status enum (verbatim definitions):**

| Status | Meaning |
|---|---|
| `pending` | "Work has started but the provider gives no narrower state." |
| `pending_dns` | "Required routing DNS is incomplete." |
| `pending_verification` | "Ownership verification is incomplete." |
| `pending_certificate` | "DNS and ownership are ready but TLS is not." |
| `active` | "The provider reports the hostname ready." |
| `misconfigured` | "DNS conflicts with provider requirements." |
| `failed` | "A permanent provider-side step failed." |
| `unknown` | "The provider does not expose enough detail." |

Operating rule stated in the docs: **never infer readiness from DNS resolving — only `active`
enables traffic.**

**UI guidance from `/docs/guides/custom-domain-settings-page`** (the most directly reusable page in
this cluster): the flow is *authorize the tenant → add the normalized hostname on the server →
store normalized state → render the DNS records → refresh in a **background job** → enable traffic
only after `active`.* Persist locally: normalized hostname, provider type, provider domain id,
current status. Security copy: "Never let a tenant query or remove another tenant's hostname.
Rate-limit add and verify endpoints, archive or delete local state after provider removal."
There are dedicated pages for a **DNS records table component** and a **one-click DNS setup**
component, plus guides for `poll-until-active`, `troubleshoot-dns`, `troubleshoot-certificates`.

**Why this matters to us — FLUTTER:** our **member enrollment / application-status** screen is the
same problem shape (a long-running, multi-stage, externally-owned process the user must be shown
honestly). Copy the model literally:

```dart
enum ApplicationStatus {
  pending,               // submitted, no detail yet
  pendingDocuments,      // ~ pending_dns   : user action required
  pendingVerification,   // ~ pending_verification : committee reviewing
  pendingApproval,       // ~ pending_certificate  : final sign-off
  active,                // approved — and ONLY this unlocks member features
  misconfigured,         // data conflict, user must fix
  failed,                // rejected
  unknown,               // backend gave nothing
}
```
Three rules to carry over verbatim: (1) **only `active` unlocks anything** — never optimistically
unlock on a partial signal; (2) **each pending sub-state names the blocker** ("Waiting on your ID
proof" vs "With the committee") — a single spinner is a lie; (3) **poll in a background job**
(`WorkManager` / `Timer.periodic` while foregrounded + FCM push on transition), never a blocking
modal. **FLUTTER:** `AnimatedSwitcher(duration: 300ms, switchInCurve: Curves.easeOutCubic)` between
per-status cards; a stepper rail whose completed nodes fill #c8102e and whose active node has a
slow 1.6 s `TweenAnimationBuilder` pulse on a 0.0→0.35 opacity glow ring.

---

## 5. Sandbox SDK (`@opencoredev/sandbox-sdk`) — steal the agent-skill contract

TypeScript, MIT, Node 22+/24 or Bun 1.3+. One typed interface over **Local, E2B, Daytona, Vercel
Sandbox, Upstash Box, Ascii Box, Railway Sandboxes**. Swap providers by changing one line.

```bash
bun add @opencoredev/sandbox-sdk
```
```ts
await using sandbox = await createSandbox({ provider: e2b() });
const result = await sandbox.run("pnpm test");
```

**Surface:** `sandbox.run()` (commands/builds/tests) · `sandbox.files` (read/write/seed/resolve/
remove) · `sandbox.processes` (long-running servers, exit codes, byte streams, abort signals,
cleanup) · `sandbox.ports` (expose ports, preview URLs) · `sandbox.snapshots` (cache setup, restore
workspace) · `sandbox.raw` (typed escape hatch to the native provider SDK) · `sandbox.capabilities`
/ `requireCapability()`. Lifecycle via `await using` or `withSandbox()` callback form.
Integrations documented for AI SDK, Harness, Eve, and Mastra agents.

**The agent skill** — installed with:
```
npx skills add opencoredev/sandbox-sdk --skill sandbox-sdk   # --global for all projects
```
The CLI auto-detects Codex / Claude Code / Cursor and writes into each agent's skills directory.
Its actual rules (from the SKILL.md source):

1. **Fetch `https://sandbox-sdk.app/llms.txt` first**, then read the Quickstart and **exactly one**
   provider page before anything else. Fetch focused pages as
   `https://sandbox-sdk.app/llms.mdx/docs/{path}/content.md`.
2. Always use `await using` (or `withSandbox()`) so cleanup is structural, not remembered.
3. Prefer the normalized API (`files`/`run`/`processes`/`ports`/`snapshots`) over native SDK calls.
4. **Check `sandbox.capabilities` / `requireCapability()` before using optional features**, and
   verify against the compatibility table.
5. Treat preview URLs, env vars, credentials and untrusted commands as security boundaries.

**Why this matters to us — the method, not the product.** This is a near-perfect template for the
skill/instruction file we should write for *ourselves* on this project:

- **"Read the index, then exactly one deep page"** — the antidote to an agent loading 40 files and
  losing the plot. Our version: *read `DESIGN.md`, then exactly one screen spec, then build.*
- **"Structural cleanup, not remembered cleanup"** — the Flutter analogue is: every
  `AnimationController`, `ScrollController`, `PageController`, `TextEditingController`, `StreamSubscription`
  and `Timer` is disposed in `dispose()`. Make it a lint (`flutter_lints` +
  `close_sinks`/`cancel_subscriptions`) rather than a habit. Animation-heavy dark UIs leak
  controllers faster than anything else.
- **"Check the capability before you use it"** — Flutter analogue: gate `ImageFilter.blur` /
  `BackdropFilter` / `FragmentProgram` behind a device-tier check. On low-end Android (very common
  in Allahabad), a full-screen `BackdropFilter` at sigma 20 will drop us to ~30 fps. Ship a
  `PerformanceTier { high, low }` provider; on `low`, substitute a flat `#171717 @ 0.92` scrim for
  every glass surface and disable the grain/particle layers. Do this from day one, not as a
  late optimisation.
- **`raw` escape hatch** — Flutter analogue: keep one documented place for `MethodChannel` /
  platform-specific code so the rest of the codebase stays portable.

---

## 6. Toolfolio — directory, no design intelligence

"A tool discovery platform. All the tools & resources you need, in one place." Nav: **Explore /
Articles / Collections**, plus 19 categories: Plugins & Extensions, Design, AI, No-Code, Business
Operations, Marketing, Video, E-Commerce, Social Media, Coding, Writing, Audio, Photography,
Finance, Education, Security, Productivity, Newsletters, **Agents**. Secondary libraries scoped to
YC Companies, Framer, Figma, Apple, Shopify, Notion, Webflow, Chrome. Features: bookmarks,
boosted-listing submission, curated Collections ("31 Best Icon Libraries", "18 Best Social Media
Schedulers"). Card-grid discovery UI.

Category deep-links 404'd under both `/category/*` and `/categories/*`, and `/collections` served
"Showing 0 collections" to a bot. **Nothing further extractable. Not worth a second crawl.**

---

## Direct applications to Anjuman Gulzar-e-Qasmi

1. **Write `DESIGN.md` before writing screens** *(project-wide)*. One markdown file, hard numbers
   only: `#0b0b0b` base / `#171717` card / `#1f1f1f` raised / `#c8102e` primary / `#e63946` accent /
   `#f5f5f5` fg / `#8a8a8a` muted; spacing 4·8·12·16·24·32·48·64; radii 8/12/16/24; the three-layer
   shadow stack; motion table (see #2). Transcribe it into `lib/theme/` as const classes and forbid
   raw literals outside that folder. This is Neuform's single most valuable idea and it costs one
   afternoon. **FLUTTER:** `ThemeExtension<AnjumanTokens>` so tokens are reachable via
   `Theme.of(context).extension<AnjumanTokens>()!`.

2. **A named motion vocabulary, capped at ~8 moves** *(project-wide)* — Neuform's "prompt skills"
   idea applied to our motion. Define once in `AnjumanMotion`: `revealUp` (400 ms,
   `Curves.easeOutCubic`, slideY 0.25→0 + fadeIn), `staggerList` (70 ms offset, max 6 items then
   flat), `pressDown` (120 ms, scale 1.0→0.97, `Curves.easeOut`), `sheetRise` (320 ms,
   `Curves.easeOutQuart`), `crossFade` (250 ms), `pulseGlow` (1600 ms loop, opacity 0→0.35),
   `heroFlight` (400 ms, `Curves.fastOutSlowIn`), `shimmer` (1200 ms loop). **Every animation in
   the app must be one of these eight.** That single constraint is what will make it feel designed
   rather than assembled.

3. **Splash: masked-reveal on the silver Alam** *(splash)*. `ShaderMask` with a vertical
   `LinearGradient` sweep driven by an `AnimationController` — the metallic logo "lights up" from
   bottom to top over 900 ms `Curves.easeInOutCubic`, then the wordmark and "since 1933"
   (tabular figures, 11 sp, `#6b6b6b` — the `number-details` move) fade in at +250 ms.
   Total splash ≤ 1.8 s. **FLUTTER:** `AnimationController` + `ShaderMask` + `flutter_animate`.

4. **Grain over every gradient** *(splash, home dashboard, majlis detail hero)*. A 128×128 tiled
   noise PNG at `opacity 0.035`, `BlendMode.overlay`. Non-negotiable on near-black gradients — it
   removes the banding that makes cheap Android screens render #0b0b0b→#171717 as visible stripes.
   Costs one asset and zero frame budget.

5. **Corner-line frame as the app's signature ornament** *(majlis detail, donation QR, committee
   cards)*. `CustomPainter`, four L-shaped hairlines, `strokeWidth 1`, `#c8102e @ 0.5`, inset 10,
   arm length 18. Reads as a reverent frame/plaque rather than a SaaS card. Reuse it as the QR
   viewfinder on the donation screen — the QR sits inside the same ornament, which visually says
   "this is sanctioned" without any extra chrome.

6. **Application-status screen = Domain SDK status model** *(login/register → application-status)*.
   Implement the 8-value enum from §4. Only `active` unlocks member-only tabs. Each pending state
   names its blocker in one line of Urdu + English. Vertical stepper: completed nodes filled
   `#c8102e`, active node with a 1.6 s `pulseGlow`, future nodes `#2a2a2a` outline. Poll in the
   background (FCM push on transition, `WorkManager` fallback), never a blocking spinner.
   **FLUTTER:** `AnimatedSwitcher` + `TweenAnimationBuilder` + `flutter_local_notifications`.

7. **Typed error envelope end-to-end** *(all networked screens)* — copy Manus's
   `{ok, request_id, error_code}` shape into a sealed `ApiResult<T>`. Map each code to a designed
   dark-theme state: `rate_limited` → "Please wait a moment"; `permission_denied` → membership
   gate CTA; `not_found` → empty-state illustration; network-off → cached-content banner. Show the
   `request_id` in tiny `#4a4a4a` mono at the bottom of error cards so the committee's admin can
   quote it in support. Never a bare red snackbar.

8. **`PerformanceTier` gate on every expensive effect** *(project-wide, from day one)* — Sandbox
   SDK's `requireCapability()` pattern. Detect low-end devices (RAM / `MediaQuery.devicePixelRatio`
   / a first-frame timing probe) and on `low`: replace `BackdropFilter` with a flat `#171717 @ 0.92`
   scrim, disable grain + particles, cut stagger counts, drop shadow layers from 3 to 1. Ship both
   paths; test on a ₹8,000 Android.

9. **Noha reader = `book-serif-index`** *(noha reader — our most important screen)*. Urdu RTL in
   **Noto Nastaliq Urdu**, 20–24 sp, `height: 2.0–2.2`, `textAlign: TextAlign.right`,
   `textDirection: TextDirection.rtl`. Roman Urdu transliteration in a serif at 17–19 sp,
   `height: 1.75`. Verse numbers in the margin, tabular figures, 11 sp, `#6b6b6b`. Reader controls:
   font-size stepper, RTL/Roman/both toggle, and a **majlis mode** (screen wake-lock, brightness
   nudge, `#0b0b0b` full-bleed, chrome auto-hiding after 3 s). **FLUTTER:** `SliverAppBar` that
   collapses on scroll + `AnimatedOpacity` chrome + `wakelock_plus`.

10. **Progressive-blur under the collapsing app bar** *(home dashboard, majlis list, gallery)* —
    content should dissolve into the header, not slide under a hard edge. Stack 3 `BackdropFilter`s
    (sigma 4 / 10 / 18) each inside a `ShaderMask` covering a different third of a 96 px band, over
    a `#0b0b0b` → transparent gradient. **FLUTTER:** `SliverAppBar(flexibleSpace:)` +
    `BackdropFilter` + `ShaderMask`. Gate on `PerformanceTier` (see #8).

11. **Gradient-border "premium" treatment, used exactly twice** *(donation QR card; featured majlis
    card on home)*. 1 px gradient stroke `#e63946 → #c8102e → transparent` around a `#171717` fill,
    with a slow 5 s `GradientRotation` sweep. Scarcity is the point — if every card has it, nothing
    is premium.

12. **Tilt-reactive sheen on the Alam logo** *(splash, home header, about screen)* — the mobile
    remap of `cursor-reactive-flashlight`. Read the accelerometer via `sensors_plus`, feed
    `RadialGradient(center: Alignment(clamp(x), clamp(y)))` into a `ShaderMask` over the silver
    logo. Damp the input heavily (lerp toward target at ~0.08/frame) so it feels like weighted metal
    catching light, not a jittery gyro toy. One screen-defining detail, ~30 lines.

13. **RTL Urdu marquee for announcements** *(home dashboard, notifications)* — the `marquee-loop`
    move. Doubled `Row` + `Transform.translate` on a repeating controller, ~24 s per cycle,
    `Curves.linear`, travel direction reversed for RTL, with a 24 px `#0b0b0b`→transparent fade mask
    at both ends (`ShaderMask`). Pause on tap; tap-through to the full notice.

14. **Staggered reveal on list mount — but capped** *(majlis list, gallery grid, committee)*.
    `revealUp` with 70 ms stagger over the **first 6 items only**; items 7+ appear instantly.
    Uncapped stagger on a 40-item list makes the app feel slow, not elegant.
    **FLUTTER:** `flutter_animate` `.animate(delay: (index.clamp(0,5) * 70).ms)`.

15. **Hero flight from majlis card → majlis detail, and gallery thumb → lightbox**
    *(majlis list/detail, gallery)*. `Hero` on the image + a second `Hero` on the title text with
    `flightShuttleBuilder` so type scale interpolates cleanly; 400 ms `Curves.fastOutSlowIn`.
    Pair with a `#0b0b0b` scrim that fades 0→0.85 over the same curve so the transition reads as a
    dimming of the room rather than a page swap — the single cheapest way to buy "cinematic".

16. *(Backlog, web only)* **Ship `/llms.txt` + a markdown mirror of the majlis calendar** if a
    public website exists — from §3. Makes the organisation's schedule correctly readable and
    citable by AI assistants. One afternoon; ignore the other 20 checks.
