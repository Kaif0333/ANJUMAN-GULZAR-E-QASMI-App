# Anjuman Gulzar E Qasimi — Project Instructions

## What this project is

The official **Phase 1 production mobile app** for **Anjuman Gulzar E Qasimi**, a Shia Muslim
community organisation in **Allahabad (Prayagraj), India, established 2024**. This is a **real
client project** shipping to Google Play, with the same Flutter codebase staying iOS-ready for an
App Store release shortly after.

> **Identity facts — client-confirmed 2026-08-12** (`docs/16-RESEARCH-FINDINGS.md` §K):
> name **Anjuman Gulzar E Qasimi** (that romanisation, confirmed), city **Allahabad / Prayagraj**
> (both accepted; brand copy uses Allahabad), established **2024** — *not* 1933, which earlier
> research wrongly assumed. If a `1933` survives anywhere, it is a bug; fix it, do not propagate it.
> The organisation is new; never imply decades of institutional history in copy.

**Stack:** Flutter (Dart) · Firebase (Auth, Cloud Firestore, Storage, Cloud Messaging, Functions) ·
Google Maps deep links · YouTube embeds · email service for enrollment status.

**Authority:** `Anjuman_Gulzar_e_Qasmi_Phase_1_Requirements` is the primary specification. Where the
Technical Requirements, Flutter/Firebase Requirements, or Digital Platform Vision documents conflict
with it, **Phase 1 wins**. In particular:
- Donations are **QR code + UPI details + instructions only**. No Razorpay, no payment gateway, no
  in-app payment processing.
- Excluded from Phase 1: Duas/Islamic resources module, live Juloos tracking, digital membership
  cards, QR attendance, live streaming, multi-Anjuman support, in-app chat, advanced analytics.

## Brand

| Token | Value | Use |
|---|---|---|
| `bg-0` | `#0b0b0b` | app background |
| `bg-1` | `#121212` | raised surface |
| `bg-2` | `#171717` | card |
| `bg-3` | `#1f1f1f` | sheet / elevated |
| `line` | `#2c2c2c` | hairline border |
| `primary` | `#c8102e` | brand red |
| `accent` | `#e63946` | accent red |
| `silver` | `#d9d9d9` | logo metal |
| `fg` / `fg-muted` | `#ffffff` / `#bfbfbf` | text |

Logo: a silver metallic **Alam** (battle standard) monogram on black, with the Urdu name
«انجمن گلزار قاسمی» on a red badge. Identity line: *Allahabad, Est. 2024*.
Tagline: *"Uniting hearts in the love of Ahlulbayt (a.s.) and serving humanity since 2024."*

**Tone is non-negotiable.** This is a religious and mourning context. The app must feel reverent,
dignified, and cinematic — never playful, never celebratory, never gimmicky. Motion should feel
composed and intentional. No confetti, no bouncy overshoot on sacred content, no frivolous easter
eggs. Restraint reads as respect.

The client has stated the supplied reference mockups are **"only 5% good"** — treat them as
directional only. The delivered UI must be dramatically better.

## How to work on this project

0. **Read [docs/15-AI-EXECUTION-CONTRACT.md](docs/15-AI-EXECUTION-CONTRACT.md) first — every
   session, before anything else.** It defines the authority order, the seven prohibitions, the
   approved dependency list, the definition of done, and the cultural-care rules. Then read the
   document that owns the area you are touching:

   | Need | Document |
   |---|---|
   | What a screen must do | [02-SPECIFICATION.md](docs/02-SPECIFICATION.md) — numbered FR-IDs, every state |
   | Where code goes | [03-ARCHITECTURE.md](docs/03-ARCHITECTURE.md) |
   | A collection or field | [04-DATA-MODEL.md](docs/04-DATA-MODEL.md) — canonical; never invent a field |
   | Rules, auth, threats | [05-SECURITY.md](docs/05-SECURITY.md) |
   | Colour, type, spacing | [06-DESIGN-SYSTEM.md](docs/06-DESIGN-SYSTEM.md) |
   | Motion, shaders, 3D | [07-MOTION-3D-SPEC.md](docs/07-MOTION-3D-SPEC.md) |
   | What to build next | [08-ROADMAP.md](docs/08-ROADMAP.md) |
   | How to test it | [09-QA-TEST-PLAN.md](docs/09-QA-TEST-PLAN.md) · [10-EDGE-CASES.md](docs/10-EDGE-CASES.md) |
   | Shipping | [11-RELEASE-PLAYBOOK.md](docs/11-RELEASE-PLAYBOOK.md) · [12-PRIVACY-COMPLIANCE.md](docs/12-PRIVACY-COMPLIANCE.md) |
   | An external fact | [16-RESEARCH-FINDINGS.md](docs/16-RESEARCH-FINDINGS.md) — sourced; if it is not there, verify it, do not assume it |
   | Why a decision was made | [docs/adr/](docs/adr/) — 15 records |

   **Never state an external fact from memory.** Platform rules, package versions, store policies and
   API behaviour all change; `16-RESEARCH-FINDINGS.md` is the only trusted source, and anything it
   marks `UNVERIFIED` must be re-checked before you rely on it.

1. **Read `design-research/00-MASTER-DESIGN-BRIEF.md` before building any screen.** It holds the
   committed colour, type, spacing, and motion tokens, plus the signature moments and restraint
   rules, all derived from the research corpus in the same folder.
2. **Use the installed skills — they are here to be used, not decorated with.** Before UI work,
   load the relevant design/motion skills (see the toolkit section). Before writing Flutter, check
   `dart-flutter-patterns`, `flutter-dart-code-review`, `mobile-android-design`, `mobile-ios-design`.
3. **Everything must work in Flutter.** The installed toolkit is overwhelmingly React/web (GSAP,
   Motion, shadcn, R3F, sonner, number-flow, react-bits). None of it ships in this app. What
   transfers is the *design and motion intelligence*: durations, easing curves, spring constants,
   stagger offsets, colour ramps, type scales, component anatomy. Port the numbers, not the code.
4. **Prototype motion in `design-lab/`, then port.** That folder is a Vite + React + Tailwind v4 +
   shadcn sandbox holding motion, gsap, sonner, react-bits and skiper-ui. Tune a curve in the
   browser where iteration is instant, then translate to Flutter (`Curves.*`, hand-written
   `Cubic(a,b,c,d)`, `flutter_animate`, `AnimationController`, `FragmentProgram` for shaders).
   **`design-lab/` is never shipped and never imported by the Flutter app.**
5. **Trilingual from day one.** English, Urdu (اردو, RTL, Noto Nastaliq Urdu), and Roman Urdu, with
   one-tap switching anywhere in the app. Note the trap: Flutter treats locale `ur` as RTL, so Roman
   Urdu must be forced LTR via explicit `Directionality` driven by our own language setting, not the
   raw locale code. Every user-facing string goes through ARB files; no hardcoded copy.
6. **Low-end Android is a first-class target.** Effects must degrade gracefully. Profile before
   shipping shaders or blur-heavy surfaces.

## Repository layout

```
c:\Anjuman App\
  docs/                17 numbered documents + adr/ (15 records) — the execution contract
  lib/                 the Flutter app
    ui/ui.dart         THE Material barrel — the only file importing material.dart
    theme/tokens/      the only place a raw hex literal may appear
    core/env/          Flavor + Env
    l10n/              app_en.arb · app_ur.arb · app_ur_Latn.arb
  android/ ios/        platform projects (flavors: dev, prod)
  config/              *.example.json — real config is git-ignored
  test/                widget + ARB-parity tests
  .github/workflows/   CI: analyze, format, test, barrel guard, prod bundle
  design-research/     crawled design-intelligence corpus + 00-MASTER-DESIGN-BRIEF.md
  design-lab/          web sandbox for motion prototyping (NOT shipped, NEVER imported)
  .claude/ .mcp.json   agent tooling (git-ignored where machine-local)
```

Remote: `https://github.com/Kaif0333/ANJUMAN-GULZAR-E-QASMI-App` (private).

**Toolchain (installed, `flutter doctor` green):** Flutter 3.44.9 at `C:\dev\flutter`, Dart 3.12.2,
JDK 17, Android SDK 36 at `C:\dev\Android\Sdk`.

**Build commands**
```bash
flutter run   --flavor dev  -t lib/main_dev.dart  --dart-define-from-file=config/dev.json
flutter build appbundle --release --flavor prod -t lib/main_prod.dart \
  --dart-define-from-file=config/prod.json \
  --obfuscate --split-debug-info=build/symbols/$VERSION
```
Verify a release build by checking the **`.aab` exists** — a Gradle failure has been seen surfacing
as exit code 0 through the Flutter wrapper.

**Size budget: ≤25 MB Play download.** Baseline today is 15 MB (arm64) with no content, fonts or
shaders yet. Re-measure with `flutter build apk --split-per-abi` whenever assets are added.

## Installed toolkit

Installed 2026-08-10 at the client's explicit request — a very large design/motion/agent toolkit.

- **~1,230 skills** from 54+ skill repositories, installed globally to `~/.agents/skills` and
  mirrored into `~/.claude/skills`. 2026-08-12 additions: zakariaf/Flutter-Skills (32 — the
  Flutter architecture doctrine set), android/skills (22 official, incl. `android-intent-security`
  and `play-policy-insights`), every-app/open-seo (14), alibaba/page-agent, expo, appwrite,
  scroll-world, no-ai-slop, i-have-adhd. Already present, skipped: strix (4 security skills),
  claude-mem, superpowers, ponytail, awesome-design-md, remotion. twostraws/swift-agent-skills
  contains no skills yet (README-only repo).
- **18 plugins** across three marketplaces: `claude-plugins-official`, `claude-design-skillstack`
  (freshtechbro), `obsidian-skills` (kepano).
- **MCP servers:** `shaders` (project-level), plus `magic` (21st), `motionsites`, `higgsfield`,
  `context7`, `21st` registered with codex.
- **claude-mem** for passive memory; **impeccable** design skills + hooks at project scope.

Highest-value skills for *this* project specifically:

| Need | Skills |
|---|---|
| Flutter / mobile | `dart-flutter-patterns`, `flutter-dart-code-review`, `mobile-android-design`, `mobile-ios-design`, `android-clean-architecture`, `responsive-design`, `accessibility-compliance` |
| Motion | `motion-foundations`, `motion-patterns`, `motion-ui`, `motion-advanced`, `motion-anything`, `animate`, `improve-animations`, `review-animations`, `find-animation-opportunities`, `animation-vocabulary`, `motion-primitives`, `number-flow` |
| Visual design | `impeccable`, `design-md-corpus`, `frontend-design`, `high-end-visual-design`, `design-taste-frontend`, `apple-design`, `emil-design-eng`, `make-interfaces-feel-better`, `userinterface-wiki`, `oklch-skill`, `extract-design-system` |
| Effects | `liquid-logo-shader`, `liquid-glass-ui`, `shadergradient`, `webgradients`, `canvas-ui`, `lottie-animations`, `rive-interactive` |
| Engineering | `test-driven-development`, `systematic-debugging`, `verification-before-completion`, `security-review`, `auth-implementation-patterns`, `e2e-testing` |
| Assets | `higgsfield-*` (imagery, brand kit, video), `canvas-design`, `brandkit` |

## Access model — DECIDED, do not re-open

The client ruled on this on 2026-08-10. It is **settled**; the earlier "full login wall" framing is
superseded and any surviving trace of it elsewhere is a defect to be corrected, not a question to be
asked.

| State | Sees |
|---|---|
| unauthenticated | onboarding, register, login |
| `otpPending` | the OTP verification screen only |
| `applicationPending` **or** `rejected` | the real app shell — **Noha Library and Gallery fully usable** — plus Home, status, More, Videos, Notifications, Profile, Search, Settings, About. Everything else opens a respectful locked-feature sheet. |
| `approved` | the full app |
| `admin` claim | plus the admin portal |

Approval takes effect **immediately** via the `roles/{uid}` mirror plus a forced
`getIdToken(true)` — never "up to an hour later".

Auth is **email/password only** in v1. That is what keeps Sign in with Apple out of scope
(Guideline 4.8 requires it the moment any third-party login is offered), so do not add Google
sign-in without reopening that decision.

Authority: [docs/adr/0001-tiered-access-not-full-login-wall.md](docs/adr/0001-tiered-access-not-full-login-wall.md)
and [docs/02-SPECIFICATION.md](docs/02-SPECIFICATION.md) §1.1 (FR-003 lists the exact
non-gated routes). The 15-screen mockups are **directional only** — where they disagree with the
specification, the specification wins.
