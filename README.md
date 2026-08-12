# Anjuman Gulzar E Qasimi — Official App

> ## ⛔ Read [`docs/15-AI-EXECUTION-CONTRACT.md`](docs/15-AI-EXECUTION-CONTRACT.md) before you contribute a single line.
>
> This codebase is built largely by AI agents across many sessions. The failure mode that ruins such
> projects is not bad code — it is **invented facts**: a Firestore field that never existed, a package
> that was never approved, an API that was hallucinated, a "done" that was never verified. The
> contract makes those failures structurally hard. It defines the **authority order**, the **seven
> prohibitions**, the **approved dependency list**, the **Definition of Done**, and the cultural rules
> this project is held to. Nothing here overrides it.
>
> **Start of every session:** read `CLAUDE.md`, the contract, [`docs/08-ROADMAP.md`](docs/08-ROADMAP.md)
> (where are we?) and [`CHANGELOG.md`](CHANGELOG.md) `## [Unreleased]` (what just changed?).
> **End of every session:** update the changelog and the roadmap status.

---

## What this is

The **Phase 1 production mobile app** for **Anjuman Gulzar E Qasimi**, a Shia Muslim community
organisation in Allahabad / Prayagraj, India, established **2024**. A real client project, shipping to
**Google Play first**, with the same codebase kept **iOS-ready**.

The app carries the institution's schedule, its noha corpus, its archive, its committee, its
membership roll and its donation details — for a membership that is often older, frequently on a
sub-₹10,000 Android phone, often standing in an imambargah at night with no signal.

| | |
|---|---|
| **Stack** | Flutter 3.44 · Dart 3.12 · Impeller · Firebase (Auth, Firestore, Storage, Messaging, Functions, App Check, Hosting) · Cloud Functions v2 on Node 22 (TypeScript) |
| **State / routing** | Riverpod · `go_router` with auth-state redirect guards · feature-first `lib/`, four layers, every Firebase call behind a repository |
| **Access model** | **Tiered.** Registration *is* the membership application → email OTP → a `pending` member enters the real app shell with the **Noha Library and Gallery fully live**, everything else behind a respectful locked-feature sheet → admin approval opens the whole app. `unauthenticated → otpPending → applicationPending → (rejected \| approved)`, plus an `admin` claim |
| **Languages** | **English** (`en`) · **Urdu** (`ur`, RTL, Nastaliq) · **Roman Urdu** (`ur_Latn`, LTR). One-tap switching from any screen |
| **Design** | **CHIRAGH** — one silver light in near-total darkness, one crimson seal, elevation by light rather than shadow, exactly one infinite animation in the entire product |
| **Tone** | **Azadari — mourning.** Reverent and dignified. Never celebratory, never playful. This is the product, not a styling preference |
| **Targets** | `minSdk` 24 · `compileSdk`/`targetSdk` **36** · iOS deployment target 15.0 · ≤ 25 MB Play delivery · 60 fps on entry-level Android · offline-first |
| **Region** | Firestore Standard edition in **`asia-south1` (Mumbai)** — data residency and latency |
| **Status** | **Pre-release.** Nothing has been uploaded to any store track. See [`docs/08-ROADMAP.md`](docs/08-ROADMAP.md) §1 |

---

## Repository layout

```
C:\Anjuman App\
├── lib/                        the Flutter app
│   ├── main_dev.dart           dev entrypoint  → the anjuman-dev Firebase project
│   ├── main_prod.dart          prod entrypoint → the anjuman-prod Firebase project
│   ├── bootstrap.dart          THE startup sequence — both entrypoints call this and nothing else
│   ├── ui/ui.dart              THE MATERIAL BARREL. The only file that may import
│   │                           package:flutter/material.dart (Material is frozen in the SDK and
│   │                           moving to a package; this keeps the migration a one-file change)
│   ├── theme/                  tokens/ (colors, spacing, radii, type, durations, curves, springs),
│   │                           AGQTokens ThemeExtension, app_theme (dark only),
│   │                           nastaliq_metrics.dart (runtime line-height measurement)
│   ├── core/                   env · perf (device tier A/B/C + jank watchdog) · motion ·
│   │                           l10n (bidi, digits, locale remap) · time (server offset,
│   │                           localDayKey, hijri) · firebase (the only files naming a singleton) ·
│   │                           error · prefs · network · result
│   ├── app/                    MaterialApp.router · router/ (routes, guards, transitions,
│   │                           deep links) · shell/ · startup/ (shader precache, cache warmer)
│   ├── shared/                 design-system widgets and formatters
│   ├── features/<name>/        domain · data · application · presentation — onboarding, auth, home,
│   │                           events, nohas, gallery, announcements, committee, donation,
│   │                           notifications, search, profile, settings, about, legal, admin
│   └── l10n/                   app_en.arb · app_ur.arb · app_ur_Latn.arb · app_qps.arb (pseudo-
│                               locale, dev flavor only, never shipped)
├── docs/                       THE EXECUTION CONTRACT — see the index below. Authoritative.
├── design-research/            the crawled design-intelligence corpus (9 files) plus
│                               00-MASTER-DESIGN-BRIEF.md — the committed visual decisions
├── design-lab/                 ⚠️ Vite + React + Tailwind v4 + shadcn motion sandbox.
│                               **NEVER SHIPPED. NEVER IMPORTED BY THE FLUTTER APP.**
│                               Tune a curve in the browser where iteration is instant, then port
│                               the NUMBERS to Flutter (Curves.*, Cubic(a,b,c,d), AnimationController,
│                               FragmentProgram). Never the code.
├── android/                    flavors dev|prod, targetSdk 36, JVM 17, R8 + resource shrinking
├── ios/                        deployment target 15.0, built on Codemagic (no Mac required)
├── functions/                  Cloud Functions v2, Node 22, TypeScript          [added Day 2]
├── test/                       unit/ widget/ golden/ fixtures/ · rules/ (TypeScript rules tests)
├── integration_test/           E2E scenarios + the performance driver target
├── test_driver/                perf_driver.dart + baselines
├── tool/                       check_layers.dart · check_material_imports.dart ·
│                               check_tokens.dart (CI-enforced from Day 1)
├── config/                     dev.json · prod.json — non-secret --dart-define config, GIT-IGNORED
├── assets/seed/                bundled seed content so a first launch with no network is not a dead end
├── firestore.rules · storage.rules · firestore.indexes.json
├── CLAUDE.md                   agent instructions for this repository
├── CHANGELOG.md                Keep a Changelog — every session appends here
└── README.md                   this file
```

---

## Prerequisites

| Requirement | Version | Notes |
|---|---|---|
| **Flutter SDK** | **3.44.9 stable** (pinned) | Dart **3.12.2** ships with it — do not install Dart separately. **Never build production on a beta channel.** Locally installed at `C:\dev\flutter` |
| **JDK** | **17** | Gradle and AGP require it. Set `JAVA_HOME`; make sure an older JRE earlier on `PATH` does not win |
| **Android SDK** | **platform 36**, build-tools 36, platform-tools, cmdline-tools | `targetSdk 36` is mandatory for all Play uploads from 31 Aug 2026. Set `ANDROID_HOME`, then `flutter doctor --android-licenses` |
| **Node.js** | 22 LTS or newer | Cloud Functions run on the **Node 22** runtime regardless of the local version; the local one is for the CLI, the rules tests and `design-lab` |
| **Firebase CLI** | latest | Needed for the Emulator Suite, and the rules tests will not run without it |
| **Xcode** | 26 / iOS 26 SDK | **Only for iOS.** No Mac is needed — iOS builds run on the Codemagic free macOS tier |
| **Reference device** | a real sub-₹10,000 Android | Not optional. Every performance number in `docs/01-GOALS.md` is quoted against a physical budget phone, never an emulator |

Verify with `flutter doctor -v`. Android must be green before anything can be built or uploaded.

---

## First-time setup

```bash
# 1. Clone
git clone https://github.com/Kaif0333/ANJUMAN-GULZAR-E-QASMI-App.git
cd ANJUMAN-GULZAR-E-QASMI-App

# 2. Confirm the exact SDK. 3.44.9 / Dart 3.12.2 — anything else is a bug.
flutter --version

# 3. Dependencies + generated localisations
flutter pub get
flutter gen-l10n            # lib/l10n/generated/ is git-ignored and rebuilt

# 4. Non-secret build config (git-ignored; ask for the current values)
cp config/dev.example.json  config/dev.json
cp config/prod.example.json config/prod.json

# 5. Firebase client config (git-ignored — the dev and prod files must never be mixed up)
#    android/app/src/dev/google-services.json
#    android/app/src/prod/google-services.json
#    lib/firebase_options_dev.dart · lib/firebase_options_prod.dart

# 6. Cloud Functions
npm --prefix functions ci

# 7. Rules test harness
npm --prefix test/rules ci

# 8. Prove the toolchain end to end
flutter analyze                                   # must be 0 issues
flutter test
flutter build apk --debug --flavor dev -t lib/main_dev.dart
```

`--dart-define` is **not a secret store** — values are recoverable from the binary. Firebase client
configuration is public by design; its security comes from Security Rules and App Check, which is
why `config/*.json` holds only non-secret values.

---

## Running

```bash
# Dev flavor → the anjuman-dev Firebase project
flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=config/dev.json

# Prod flavor → the anjuman-prod Firebase project (use sparingly; it is real data)
flutter run --flavor prod -t lib/main_prod.dart --dart-define-from-file=config/prod.json

# Dev, pointed at the local Firebase Emulator Suite
#   10.0.2.2 from an Android emulator · a LAN IP from a physical device · localhost otherwise
flutter run --flavor dev -t lib/main_dev.dart \
  --dart-define-from-file=config/dev.json \
  --dart-define=AGQ_USE_EMULATORS=true \
  --dart-define=AGQ_EMULATOR_HOST=10.0.2.2

# Pseudo-locale sweep — the single highest-value l10n test.
# Anything on screen NOT wrapped in «» is a hardcoded string.
flutter run --flavor dev -t lib/main_dev.dart --dart-define=AGQ_PSEUDO_LOCALE=true
# (dev flavor only; ignored in prod)

# Profiling. Always on a real budget device — profile mode on an emulator measures nothing.
flutter run --profile --flavor dev -t lib/main_dev.dart
```

The Dart entrypoint and the Gradle product flavor are cross-checked at startup in debug builds
(`Env.init` vs `appFlavor`), so `--flavor prod -t lib/main_dev.dart` fails loudly instead of silently
writing dev data into the production project.

---

## Testing

Ports used by the Emulator Suite: **Auth 9099 · Firestore 8080 · Storage 9199 · Functions 5001 ·
UI 4000.**

```bash
# Contract §5, boxes 1–2 — the gate everything else sits behind
flutter analyze && dart format --set-exit-if-changed .

# Architecture invariants (CI-enforced from Day 1, ~60-line import parsers)
dart run tool/check_layers.dart
dart run tool/check_material_imports.dart
dart run tool/check_tokens.dart

# UT- unit · WT- widget · GT- alchemist goldens
flutter test

# RT- Security Rules — THE HIGHEST-VALUE SUITE IN THIS PROJECT.
# Rules are the only real authorization boundary; a mistake exposes every member's phone number
# and address. Deployment is gated on this passing. A rule change without a matching test is not
# mergeable (contract §2.5).
firebase emulators:exec --only firestore,storage "npm --prefix test/rules test"

# FN- Cloud Functions
firebase emulators:exec --only auth,firestore,storage,functions "npm --prefix functions test"

# E2E- automated end-to-end against the emulators
firebase emulators:exec --only auth,firestore,storage,functions "flutter test integration_test"

# PF- frame timings on a REAL device, thresholds enforced in CI
flutter drive --profile \
  --driver test_driver/perf_driver.dart \
  --target integration_test/perf_driver_test.dart
```

The rules suite proves the allow/deny matrix for all five principals — **unauthenticated**,
**authenticated-but-unverified**, **verified-but-pending** (must read `nohas/**`, `nohaBodies/**`,
`gallery_albums/**` and their own `users/{uid}` subtree; must be denied all **gated** content —
`events`, `announcements`, `committee`, `config/donation`, `config/calendar` — and every other
member's data), **approved member**, and **admin** — across both Firestore and Storage. Full matrix in [`docs/09-QA-TEST-PLAN.md`](docs/09-QA-TEST-PLAN.md) §3.

**The forced-GLES shader pass is mandatory.** Budget Android devices land on Impeller's OpenGL ES
backend, which flips Y when sampling textures; a vertically mirrored silver sweep is the signature
failure. Add to `android/app/src/dev/AndroidManifest.xml` (dev flavor only, never prod):

```xml
<meta-data android:name="io.flutter.embedding.android.ImpellerBackend" android:value="opengles" />
```

---

## Building a release bundle

```bash
flutter build appbundle --release \
  --flavor prod \
  -t lib/main_prod.dart \
  --obfuscate \
  --split-debug-info=build/symbols/$VERSION \
  --dart-define-from-file=config/prod.json
```

Non-negotiable, every time:

1. **Archive `build/symbols/$VERSION` with the release.** Without it, obfuscated crash reports are
   unreadable forever. It is git-ignored, so it must be kept as a CI artefact.
2. **Smoke-test the AAB on a real device before uploading.** R8 shrinking breaks plugins in ways a
   debug build never reveals.
3. **Never commit the keystore.** `android/key.properties` and `*.jks` are git-ignored; the keystore
   is base64'd into CI secrets and backed up **offline, twice**. Losing it means the app can never be
   updated again.
4. **Register the Play App Signing SHA-256** (not just the upload key) with Firebase and App Check —
   the single most common cause of "works only on debug".
5. Expected size: **12–20 MB** download per ABI; the budget is **≤ 25 MB**.

CI: Android on GitHub Actions (Linux runners); iOS on the Codemagic free macOS tier. Full signing,
listing, Data safety, reviewer-notes and rollout procedure in `docs/11-RELEASE-PLAYBOOK.md`.

---

## Documentation index

Authority order when two sources disagree: the client's Phase 1 requirements → `16` → `02` →
`04`/`05` → `06`/`07` → `docs/adr/` → everything else. Never average two sources, never guess.

| Document | What it governs |
|---|---|
| [`docs/00-VISION.md`](docs/00-VISION.md) | Why this exists, who it serves, the one- and five-year picture, and what will not be traded away |
| [`docs/01-GOALS.md`](docs/01-GOALS.md) | Measurable Phase 1 goals **G1–G24** with success criteria, and fifteen explicit **non-goals** recorded as decisions |
| [`docs/02-SPECIFICATION.md`](docs/02-SPECIFICATION.md) | **Authoritative behaviour.** All **47** screens, every loading/empty/error/offline/RTL state, every validation, acceptance criteria per feature |
| [`docs/03-ARCHITECTURE.md`](docs/03-ARCHITECTURE.md) | The `lib/` tree, layer and dependency rules, the repository boundary, the Material barrel, routing and guards, flavors, startup, offline |
| [`docs/04-DATA-MODEL.md`](docs/04-DATA-MODEL.md) | Every Firestore collection field-by-field, the `{en, ur, urLatn}` content shape and fallback chain, indexes, denormalization |
| [`docs/05-SECURITY.md`](docs/05-SECURITY.md) | Threat model, the complete Security Rules spec and its two read tiers, App Check, claim propagation, OWASP MASVS, rate limiting |
| [`docs/06-DESIGN-SYSTEM.md`](docs/06-DESIGN-SYSTEM.md) | The token contract — colour, type, spacing, radii, elevation — distilled from the master design brief |
| [`docs/07-MOTION-3D-SPEC.md`](docs/07-MOTION-3D-SPEC.md) | Duration/curve/spring tokens, the interaction→motion map, every shader with its uniforms and per-tier fallback |
| [`docs/08-ROADMAP.md`](docs/08-ROADMAP.md) | Day-by-day plan with entry/exit gates, the external clocks we do not control, blocked-on-client items, risks, and the Phase 2 backlog |
| [`docs/09-QA-TEST-PLAN.md`](docs/09-QA-TEST-PLAN.md) | Test strategy and suites, the seven-device matrix, the rules allow/deny matrix, RTL and pseudo-locale audits, performance verification |
| [`docs/10-EDGE-CASES.md`](docs/10-EDGE-CASES.md) | The catalogued edge-case register, each with its defined expected behaviour |
| [`docs/11-RELEASE-PLAYBOOK.md`](docs/11-RELEASE-PLAYBOOK.md) | Signing, flavors, build commands, store listing, screenshots, reviewer notes, demo accounts, Data safety answers, staged rollout, credential handover |
| [`docs/12-PRIVACY-COMPLIANCE.md`](docs/12-PRIVACY-COMPLIANCE.md) | DPDP Act obligations, the trilingual privacy notice, consent records, deletion, retention, the GDPR Art. 9(2)(d) posture |
| [`docs/13-CONTENT-GUIDE.md`](docs/13-CONTENT-GUIDE.md) | What an admin enters, in what format, with fill-in templates |
| [`docs/14-ADMIN-GUIDE.md`](docs/14-ADMIN-GUIDE.md) | How committee admins run the portal |
| [`docs/15-AI-EXECUTION-CONTRACT.md`](docs/15-AI-EXECUTION-CONTRACT.md) | **Read first.** Authority order, the seven prohibitions, approved dependencies, Definition of Done, engineering invariants, cultural care, session ritual |
| [`docs/16-RESEARCH-FINDINGS.md`](docs/16-RESEARCH-FINDINGS.md) | **Verified external facts.** Store deadlines and policy, Flutter/Impeller behaviour, Firebase limits, Urdu/RTL rules, Hijri and time, Indian compliance, CI/CD. If anything contradicts this file, this file wins |
| [`docs/adr/`](docs/adr/) | **Sixteen Accepted ADRs**, 0001–0016: tiered access · GPU-procedural 3D · email/password only · own mailer · no second database · roles mirror · year-of-birth + 18+ gate · Riverpod + go_router · repository layer · Material barrel · admin-entered Hijri · 04:00 community day · YouTube thumbnails + external launch · Gulzar + Naskh fonts · personal Play account then transfer · Blaze plan required. The 3D Alam route ADR is **not yet filed**; its number is **0017** (0016 is taken) |
| [`design-research/00-MASTER-DESIGN-BRIEF.md`](design-research/00-MASTER-DESIGN-BRIEF.md) | The committed CHIRAGH design decisions behind `06` and `07` |
| [`CLAUDE.md`](CLAUDE.md) | Repository-level agent instructions |
| [`CHANGELOG.md`](CHANGELOG.md) | Keep a Changelog 1.1.0 — **every session appends to `[Unreleased]`** |

---

## The invariants, in short

The full set is in the contract; these are the ones broken most often.

- **Every Firebase call goes through a repository.** No `FirebaseFirestore.instance` in a widget,
  ever — static access makes the code untestable, and Rules are our only authorization boundary.
- **All Material imports go through `lib/ui/ui.dart`.**
- **Authorization is server-side** — custom claims, `/roles/{uid}`, and Security Rules. A client-side
  `if (user.isAdmin)` is a UI convenience, never a security boundary.
- **Server time is the only time.** `FieldValue.serverTimestamp()` on write, a server offset on read.
  Budget Android clocks are frequently wrong.
- **Directional layout only** — `EdgeInsetsDirectional`, `AlignmentDirectional`, `TextAlign.start`.
  Raw `left`/`right` is a bug in an RTL app.
- **Nastaliq** never sits in a fixed-height box, never gets `TextOverflow.ellipsis`, never gets
  `letterSpacing`, and never gets a `height` below the measured natural ratio.
- **One `BackdropFilter` on screen, ever.** Shaders on small rects only, never full-screen, never
  per-list-item.
- **No hardcoded colour, duration, curve, radius, spacing value or user-facing string** outside
  `lib/theme/` and `lib/l10n/`.
- **Every screen has a designed loading, empty, error and offline state.** A spinner alone is not a
  state.
- **Never weaken a Security Rule to make a feature work.** The rule is the requirement; the feature
  adapts.
- **Cultural care is not optional.** The names of Allah, the Prophet ﷺ, the Ahlulbayt (a.s.),
  Qur'anic text and Noha lyrics are never animated, scrambled, particle-ised, or used as a loading
  skeleton. The Alam is the organisation's identity, never a spinner. Noha lyrics are never
  machine-translated. When unsure whether something is respectful, **ask the client** — this is the
  one area where guessing is never acceptable.

---

## Ownership

This app belongs to **Anjuman Gulzar E Qasimi**, not to a developer and not to one volunteer's Google
account. Every credential, key, account and asset is documented and handed over
(`docs/11-RELEASE-PLAYBOOK.md`). Nothing about this app may depend on one person.

Third-party fonts (**Gulzar**, **Noto Naskh Arabic**, **Noto Nastaliq Urdu**, **Inter Variable**) are
bundled under **SIL OFL 1.1** and registered at runtime via `LicenseRegistry.addLicense()`.
