# Anjuman Gulzar-e-Qasmi — Project Instructions

## What this project is

The official **Phase 1 production mobile app** for **Anjuman Gulzar-e-Qasmi**, a Shia Muslim
community organization in Allahabad, India, established 1933. This is a **real client project**
shipping to Google Play, with the same Flutter codebase staying iOS-ready for an App Store release
shortly after.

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
«انجمن گلزار قاسمی» on a red badge. Identity line: *Allahabad, Est. 1933*.
Tagline: *"Uniting hearts in the love of Ahlulbayt (a.s.) and serving humanity since 1933."*

**Tone is non-negotiable.** This is a religious and mourning context. The app must feel reverent,
dignified, and cinematic — never playful, never celebratory, never gimmicky. Motion should feel
composed and intentional. No confetti, no bouncy overshoot on sacred content, no frivolous easter
eggs. Restraint reads as respect.

The client has stated the supplied reference mockups are **"only 5% good"** — treat them as
directional only. The delivered UI must be dramatically better.

## How to work on this project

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
  design-research/     crawled design-intelligence corpus + 00-MASTER-DESIGN-BRIEF.md
  design-lab/          web sandbox for motion prototyping (NOT shipped)
  .claude/             project skills + hooks (impeccable)
  .mcp.json            project MCP servers (shaders)
```
The Flutter app itself is not scaffolded yet. Target remote:
`https://github.com/Kaif0333/ANJUMAN-GULZAR-E-QASMI-App` (private, currently empty — the scaffold
will be its first commit). Flutter, Dart and the Android SDK are **not yet installed** on this
machine; that is step zero before any build.

## Installed toolkit

Installed 2026-08-10 at the client's explicit request — a very large design/motion/agent toolkit.

- **~800 skills** from 44 skill repositories, installed globally to `~/.agents/skills` and
  symlinked into `~/.claude/skills`.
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

## Open question — resolve before writing auth

The client's stated rules and their newer mockups disagree about the access model:

- **Stated:** register → email OTP → admin approval → *only then* can the user log in or see
  anything.
- **Mockups:** Home is labelled "Free Access" with a "Free Resources (Phase 1)" section — Noha
  Library, YouTube Videos, Gallery, Committee Contact and Donation QR are all marked **(Free)** —
  while a "Restricted Feature" screen gates **Majlis & Events** behind approval. The login screen
  also accepts "Email or Mobile Number" and offers **Google and Apple** sign-in.

Get an explicit ruling on (a) free tier vs. full login wall, (b) exactly which features are
approval-gated, (c) whether Google/Apple sign-in is in Phase 1 — before building the auth state
machine, the router guards, or the Firestore security rules. Note that Apple sign-in becomes
mandatory on iOS if any other social login is offered.
