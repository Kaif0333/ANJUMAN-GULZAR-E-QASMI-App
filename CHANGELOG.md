# Changelog

All notable changes to the Anjuman Gulzar E Qasimi app are recorded in this file.

The format is based on [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## How this file is used — standing instruction

**Every session appends to `## [Unreleased]` before it ends.** This is not optional housekeeping: it
is item 9 of the Definition of Done in [`docs/15-AI-EXECUTION-CONTRACT.md`](docs/15-AI-EXECUTION-CONTRACT.md)
§5, and part of the session-end ritual in §8. The next agent reads `[Unreleased]` to find out what
just changed; an empty section is a lie about a session that did work.

| Rule | Detail |
|---|---|
| **Sections** | Only the six Keep a Changelog headings, in this order: `Added`, `Changed`, `Deprecated`, `Removed`, `Fixed`, `Security` — plus one permitted extra, `### Known gaps at the end of this session`, which exists to satisfy [`docs/15-AI-EXECUTION-CONTRACT.md`](docs/15-AI-EXECUTION-CONTRACT.md) §2.7. Omit a heading rather than leaving it empty. |
| **Audience** | Write for a senior engineer joining cold, not for a marketing page. Name the file, the field, the collection, the rule or the number that changed. |
| **Security** | Any change to `firestore.rules`, `storage.rules`, custom claims, App Check, `/roles/{uid}`, or authentication goes under `Security` — **and** must arrive with a matching rules-unit test in the same commit (contract §2.5). |
| **Unfinished work** | A `TODO` left in the code must appear here or in [`docs/10-EDGE-CASES.md`](docs/10-EDGE-CASES.md). Silently marking a `TODO` and moving on is prohibited (contract §2.7). |
| **Honesty** | If a change is unverified, say so in the entry. "Implemented, not yet run on a device" is a useful entry; a false claim of completion destroys trust in every later report. |
| **Docs are changes** | Editing a document in `docs/` is a change to the execution contract and is recorded here like any other. |

### Versioning

`MAJOR.MINOR.PATCH+BUILD`, mirrored in `pubspec.yaml` (`version:`), where `BUILD` is the Android
`versionCode` / iOS `CFBundleVersion` and is **overridden by CI from the run number** — it always
increases, never repeats, and is never edited by hand to a lower value.

| Stage | Version |
|---|---|
| Pre-release build (now) | `0.x.y` — the API of the app is still moving; nothing is promised |
| First closed-testing upload (Day 3) | `0.2.0+n` |
| First production release | **`1.0.0`** |
| Content-only or copy-only fix | `PATCH` |
| New screen or capability inside Phase 1 scope | `MINOR` |
| Anything that invalidates stored data, a Security Rule contract, or the Firestore schema | `MAJOR` — and needs an ADR in `docs/adr/` first |

Each released version gets its own `## [x.y.z] — YYYY-MM-DD` section, newest first, directly below
`[Unreleased]`.

---

## [Unreleased]

Work completed on **Day 0 (2026-08-10)** — see [`docs/08-ROADMAP.md`](docs/08-ROADMAP.md) for where
this sits in the plan. **No release has been made. No build has been uploaded to any store track.**

### Added

**Research corpus — the factual foundation**

- `docs/16-RESEARCH-FINDINGS.md` — verified external facts from three parallel investigations
  (platform and store rules; Flutter 3D, shaders and performance; Urdu/RTL, Hijri and Indian
  compliance), compiled 2026-08-10. Sections A–J plus a live `Unresolved / to verify` list.
  Marked authoritative: where any other document, agent or assumption disagrees, this file
  wins. Load-bearing facts recorded include the Play `targetSdk 36` deadline (31 Aug 2026), Android
  developer verification (30 Sep 2026), the 12-testers × 14-continuous-days closed-testing
  requirement for personal accounts, the Firebase Extensions shutdown (31 Mar 2027), the Impeller
  GLES Y-flip, the Material/Cupertino SDK freeze, the tax-exempt-donations carve-out, custom-claim
  propagation latency, and the DPDP Act commencement date (14 May 2027).
- `design-research/` — a nine-file design-intelligence corpus (motion engines, component libraries,
  dark-design inspiration, shaders and gradients, icons and assets, micro-interactions, AI design
  tooling, Flutter ecosystem).

**Design**

- `design-research/00-MASTER-DESIGN-BRIEF.md` — the committed design decisions: the **CHIRAGH**
  direction (one silver light in near-total darkness, one crimson seal, elevation by light rather
  than shadow, exactly one infinite animation in the whole product), the colour tokens
  (`#0B0B0B` ground, `#C8102E` primary for fills and graphics only, `#E63946` as the text red,
  `#ACAFBC → #FFFFFF` silver reserved for the Alam), the Gulzar + Noto Naskh Arabic type system, and
  the restraint rules that follow from an azadari context.
- `design-lab/` — a Vite + React + Tailwind v4 + shadcn web sandbox for prototyping motion curves
  where iteration is instant. **Never shipped, never imported by the Flutter app**; only the numbers
  are ported.

**Documentation set — the anti-hallucination contract**

- `docs/00-VISION.md` — the institution, the problems, who it serves, the one- and five-year picture,
  the Phase 1 → longer-arc mapping, and what will not be traded away.
- `docs/01-GOALS.md` — measurable goals **G1–G24** with success criteria and measurement method, plus
  fifteen explicit non-goals (N1–N15) recorded as decisions rather than omissions.
- `docs/02-SPECIFICATION.md` — authoritative screen-by-screen behaviour: 47 screens (35
  member-facing, 12 admin), every loading/empty/error/offline/RTL state, every validation, and
  acceptance criteria per feature.
- `docs/03-ARCHITECTURE.md` — the `lib/` tree, the four-layer dependency rule
  (`presentation → application → domain ← data`), the mandatory repository boundary around every
  Firebase call, the `lib/ui/ui.dart` Material barrel, the `go_router` table and redirect guard, the
  `Perf` and `Motion` scopes, flavors, the startup sequence, offline and cache warming, and
  localisation.
- `docs/04-DATA-MODEL.md` — every collection field-by-field, the `{en, ur, urLatn}` content shape
  with its fallback chain (`en→urLatn→ur`, `ur→urLatn→en`, `urLatn→en→ur`), indexes, and
  denormalization rules.
- `docs/05-SECURITY.md` — threat model, the complete Security Rules specification with its two read
  tiers, App Check rollout, custom-claim propagation via `users/{uid}/private/meta.refreshTime` plus
  the `/roles/{uid}` mirror, OWASP MASVS checklist, and abuse/rate limiting.
- `docs/06-DESIGN-SYSTEM.md` — the token contract distilled from the master brief.
- `docs/07-MOTION-3D-SPEC.md` — duration, curve and spring tokens; the interaction→motion map; every
  shader with its uniforms and per-tier fallback.
- `docs/08-ROADMAP.md` — day-by-day plan with entry and exit gates, the external clocks we do not
  control (X1–X11), the blocked-on-client table (B1–B11), the risk register, and the Phase 2 backlog
  (P2-1 … P2-16). Code-complete Day 7; production release targeted Day 18–21.
- `docs/09-QA-TEST-PLAN.md` — the barbell test strategy, the `RT-`/`FN-`/`UT-`/`WT-`/`GT-`/`E2E-`/
  `L10N-`/`A11Y-`/`PF-` suites, the seven-device matrix, the Security Rules allow/deny matrix for
  five principals, and the pseudo-locale audit.
- `docs/10-EDGE-CASES.md` — the catalogued edge-case register, each entry with defined expected
  behaviour.
- `docs/15-AI-EXECUTION-CONTRACT.md` — the authority order, the seven prohibitions, the approved
  dependency list, the Definition of Done, the non-negotiable engineering invariants, the cultural
  and religious care rules, and the session start/end ritual.
- `CHANGELOG.md` (this file) and `README.md`.

**Toolchain**

- Flutter **3.44.9** stable / Dart **3.12.2** installed at `C:\dev\flutter` (pinned; production is
  never started on a beta channel).
- JDK **17** (Microsoft OpenJDK) present.
- Node **24.13.1** locally for CLI and test tooling; the Cloud Functions runtime is separately pinned
  to **Node 22** (v2 / 2nd gen).
- Agent tooling: ~800 skills from 44 repositories, 18 plugins across three marketplaces, and the
  project-scoped `shaders` MCP server in `.mcp.json`.
- `.github/workflows/ci.yml` — Linux runners, Flutter pinned to **3.44.9**, JDK 17;
  `dart format --set-exit-if-changed`, `flutter analyze`, `flutter test`, an inline Material-barrel
  grep, and a signed prod AAB build with `--obfuscate --split-debug-info` and symbol upload.

**Flutter scaffold**

- `pubspec.yaml` — `sdk: ^3.12.2`, `flutter: >=3.44.0`, version `0.1.0+1`; dependencies restricted to
  the approved list (`flutter_riverpod`, `go_router`, `intl`, `shared_preferences`,
  `flutter_localizations`) with `mocktail` and `integration_test` for tests.
- `android/app/build.gradle.kts` — `compileSdk` and `targetSdk` pinned to **36** explicitly rather
  than inherited from the Flutter tool, `namespace`/`applicationId` `org.anjumangulzareqasmi.app`,
  Java and Kotlin JVM target 17, R8 with resource shrinking on release, and a release signing config
  that falls back to the debug keystore when `android/key.properties` is absent so a fresh clone
  still builds.
- Two product flavors on an `env` dimension: `dev` (`.dev` suffix, "AGQ Dev") and `prod`, one
  Firebase project each.
- `lib/main_dev.dart`, `lib/main_prod.dart`, `lib/bootstrap.dart` — a single ordered startup sequence
  with `deferFirstFrame`, early error handlers inside `runZonedGuarded`, and numbered placeholders
  for the Firebase, shader-precache and server-time steps added on Days 1–2.
- `lib/core/env/flavor.dart` — `Flavor` enum and `Env`, including a debug-time cross-check of the
  Dart entrypoint against the Gradle product flavor (`appFlavor`) so a mismatched build fails loudly
  instead of silently pointing at the wrong Firebase project, plus the non-secret
  `--dart-define-from-file` surface (`AGQ_WEB_BASE_URL`, `AGQ_USE_EMULATORS`, `AGQ_EMULATOR_HOST`)
  and the dev-only pseudo-locale switch.
- `lib/app/app.dart` — the `MaterialApp` root wired to the localisation delegates and the dark theme.
- `config/dev.example.json` and `config/prod.example.json` — the committed, non-secret templates for
  the git-ignored `config/dev.json` / `config/prod.json`.
- `test/widget_test.dart` — the first widget test, covering the scaffold boot path.
- `lib/ui/ui.dart` — the Material barrel, the only file permitted to import
  `package:flutter/material.dart`, hiding `Colors`, `Theme`, `Card`, `Chip`, `ListTile` and `Divider`
  so the palette cannot be bypassed and so Nastaliq cannot land in a fixed-height widget.
- `lib/theme/tokens/colors.dart` — the first token file.
- `l10n.yaml` plus `app_en.arb`, `app_ur.arb`, `app_ur_Latn.arb`; generated localisations are
  git-ignored and rebuilt.
- `analysis_options.yaml` (`flutter_lints`), `.gitignore` covering keystores, service-account keys,
  `google-services.json`, `firebase_options*.dart`, `config/*.json`, `build/symbols/` and the
  `design-lab` / Functions Node trees.
- Git repository initialised; two commits (`bcc1bcf`, `fd44d10`), `origin` configured to
  `github.com/Kaif0333/ANJUMAN-GULZAR-E-QASMI-App` and pushed.

### Changed

- **Access model: from a full login wall to tiered access.** Client ruling recorded in
  `docs/00-VISION.md`, `docs/01-GOALS.md` (G6) and `docs/02-SPECIFICATION.md`: registration *is* the
  membership application, and a member in `applicationPending` (or `rejected`) enters the **real app
  shell** with the **Noha Library and Gallery fully live** — searchable, readable offline,
  favouritable — while every other destination stays visible in the navigation behind a respectful
  locked-feature bottom sheet. `applicationPending` is a first-class browsing state, not a wall. The
  auth state machine is `unauthenticated → otpPending → applicationPending → (rejected | approved)`,
  plus an `admin` claim.
- **Security Rules gained two read tiers** as a direct consequence: `nohas/**` and
  `gallery_albums/**` require only `request.auth != null && request.auth.token.email_verified == true`;
  everything else requires `approved == true`. Storage mirrors it. All content stays behind an
  authenticated account in every case, which is also what keeps the GDPR Art. 9(2)(d) position intact
  for a religious-membership body.
- **`CLAUDE.md` reduced to a pointer file.** It had gone stale and contradicted the documentation
  set — it carried the "Open question — resolve before writing auth" block (resolved by the ruling
  above and by ADR-0001/ADR-0003), a colour ramp superseded by `docs/06-DESIGN-SYSTEM.md`, and a
  toolchain status claiming Flutter was not installed and the app not scaffolded. It now states what
  the project is, the tone paragraph, and a directive to read
  `docs/15-AI-EXECUTION-CONTRACT.md` first and then the docs index in `README.md`. It carries no
  brand token, no access-model claim, no toolchain status and no open question: each of those lives
  in a numbered document that is kept current.

### Security

- Threat model and the complete Security Rules specification recorded in `docs/05-SECURITY.md`
  ahead of any rules being written, so the rules implement a specification rather than the
  specification being back-filled from whatever the rules happened to allow.
- Server-only collections declared and closed to every client principal: `otp_verifications/{email}`
  and `mail/{id}`.
- Uniqueness sentinels declared: `phoneIndex/{e164} = {uid, createdAt}` and
  `emailIndex/{emailLower} = {uid, createdAt}`.
- Custom-claim propagation pattern fixed: a Function writes the claim **and**
  `users/{uid}/private/meta.refreshTime` **and** the `/roles/{uid}` mirror; the client listens on
  `refreshTime` and calls `getIdToken(true)`. Authorization is therefore immediate rather than up to
  an hour late, and Security Rules never read a client-writable field.
- App Check is planned in **monitoring** mode first, with enforcement flipped only after 1–2 clean
  weeks; `onCall` handlers must set `enforceAppCheck: true` explicitly because enforcement in
  Functions is not automatic.
- Dependency policy fixed in `docs/15-AI-EXECUTION-CONTRACT.md` §4, including an explicit forbidden
  list (`isar`, `hive`, `google_fonts` runtime fetch, `firebase_dynamic_links`,
  `flutter_unity_widget`, `three_js`, `o3d`, `liquid_glass_renderer`, `flutter_scene`,
  `google_mobile_ads`, and any package that extracts YouTube stream URLs).

### Fixed

**Cross-document consistency audit and remediation.** The freshly written documentation set was
audited across five dimensions (access model, design/motion, code-vs-docs, data-model-vs-rules,
build config) before any feature code was written against it. The audit found **118 contradictions**
— the kind of defect that does not fail a build, but silently produces wrong code months later.
Deduplicated to **105 distinct conflicts (28 blocker · 48 major · 29 minor)**, each adjudicated
against the authority order in `docs/15-AI-EXECUTION-CONTRACT.md` §1 and applied. **All 105 are
resolved in the documents themselves**, so the documents — not a side file — carry the answer.

The blockers below are the subset that would have produced working code with wrong behaviour.

- **`announcements.priority` was an `int` in the data model and a `string` (`'high'`) in the rules,
  the specification and the QA plan.** The int is load-bearing: composite index #11 sorts
  `priority DESC`, and with strings `"urgent"` sorts *below* `"normal"` alphabetically, so the
  ordering would have been silently wrong in production. Unified on `int` `0|1|2`
  (normal/important/urgent) everywhere.
- **Member avatars pointed at `users/{uid}/avatar/{nanoid}_512.jpg`, which matched no Storage rule
  at all** — two segments after the uid cannot match a single-segment `{fileName}` wildcard. Every
  avatar upload would have been denied, *and* `deleteAccount` would have erased no photographs at
  all — a DPDP erasure failure. Unified on `profile_photos/{uid}/avatar_{millis}.jpg`.
- **Every admin content write was rejected by the rules as written.** Each `hasOnly()` in
  `05-SECURITY.md` §5 omitted fields the data model marks required (`status`, `missingLocales`,
  `createdAt`, `updatedAt`, `updatedBy`, `schemaVersion`). `nohaBodies` was the starkest:
  `hasOnly(['lyricsUrdu','lyricsRoman'])` against a model requiring `updatedAt` and `schemaVersion`.
  All shape validators now reproduce `04-DATA-MODEL.md` §7 exactly.
- **Two mutually contradictory `firestore.indexes.json` specifications** existed (19 entries in
  `04` §9, 14 in `02` §12.3, overlapping on four). Two indexes required by shipped queries were
  missing from both: `announcements (status, publishedAt DESC)` — `04`'s existing index has
  `priority` in the prefix and cannot serve the plain reverse-chronological list — and the `items`
  **collection-group** index the Videos screen depends on. `04` §9 is now the sole specification
  (30 composite indexes); `02` §12.3 points at it instead of restating it.
- `events.reminderSentAt` was used by the scheduled reminder sweep and by three edge cases but
  existed in no collection definition, so the deduplication marker could never be written and the
  24-hour reminder could double-send. Added to the model, the rules and its own index.
- The OTP hash was `sha256(otp + uid + PEPPER)` in one document and `sha256(code + PEPPER +
  emailLower)` in another. A `verifyOtp` written from one and a mailer from the other would have
  matched **never** — every OTP failing, with a test suite that still passed. Unified on `05`'s
  composition (`emailLower` is the document ID, so verification needs no extra lookup).
- `mail.status` was `'error'` in the edge-case register and `'failed'` in the model; `mail.template`
  named four values in one document and six different ones in another;
  `admin_notifications.type` and `users/{uid}/notifications.type` each disagreed across documents.
  All enums now have exactly one definition.
- `lib/ui/ui.dart` **did not actually carry the `hide` clause** that ADR-0010, `03-ARCHITECTURE.md`
  and this changelog all claimed was already in place — so `Colors.red` and `ListTile` compiled
  everywhere, and every later agent would have believed otherwise. Now
  `hide Card, Chip, ListTile, Divider, Colors, Theme`; `flutter analyze` is clean with it.
- Shader asset keys disagreed three ways across `07-MOTION-3D-SPEC.md`, `03-ARCHITECTURE.md` and
  `pubspec.yaml` (`silver_sweep` / `alam_sheen`, `crimson_bloom` / `bloom` / `ember_bloom`). Since
  `FragmentProgram.fromAsset()` takes the key verbatim, a mismatch is a runtime *Unable to load
  asset*, never a compile error. Unified on `07`'s names under `assets/shaders/`.
- `minSdk` was documented as 23 in five places while the build resolves to 24 (from
  `flutter.minSdkVersion`), and the QA matrix nominated an API 23 device that could never install
  the APK. Documents now say 24.
- `CLAUDE.md` — the file every agent reads first — still carried the superseded full-login-wall
  access model as an *unresolved open question*, contradicting two Accepted ADRs. Replaced with the
  settled tiered-access table.

### Security

- **Tier-1 read rules had no `status` predicate**, so a verified-but-unapproved account could read
  **unpublished gallery albums** — unreviewed photographs of identifiable community members,
  including children. That is precisely the GDPR Art. 9(2)(d) exposure the tiering exists to
  prevent. `nohas`, `gallery_albums` and `committee` now filter to `status == 'published'` for every
  non-admin principal. `nohaBodies` and `items` keep an unfiltered read as a **deliberate, recorded**
  residual — neither carries a `status`, both are reachable only via the unguessable auto-ID of a
  parent that is itself listed only when published, and a rules `get()` on the parent would double
  the Noha reader's read cost.
- **The `YTL` Videos screen issues a `collectionGroup('items')` query that no rule authorised.**
  Firestore matches a collection-group query only against a recursive-wildcard rule; the nested
  `items` rule does not apply to it. Added `match /{path=**}/items/{itemId} { allow read: if t1(); }`.
- **DPDP consent records were client-writable.** `users/{uid}/consents/{purposeId}` allowed a client
  create/update whose `hasOnly()` omitted the append-only `history[]` — so a client rewrite would
  have silently destroyed the legal evidence of consent. Now `create, update, delete: if false`;
  the `setConsent` callable is the only writer.
- `users/{uid}/notifications` was server-write-only while the specification defines "mark as read"
  as a feature, so FR-241 would have written 500 documents that every rule denied. The client may
  now update `['read','readAt']` and nothing else.
- `users/{uid}/favorites/{nohaId}` required an **empty** document in the rules while the model
  requires `createdAt` (and an optional `titleSnapshot` so the favourites list renders offline). The
  app's own optimistic write would have been rejected. Rules now match the model.

**These are specifications, not deployed rules.** `firestore.rules` and `storage.rules` do not exist
yet; they are written on Day 2 and must be byte-identical to `05-SECURITY.md` §5–6, with the `RT-`
rules-unit tests in the same commit (contract §2.5).

### Fixed (2026-08-12) — organisation identity corrected across the repository

The client supplied the verified identity on 2026-08-12: **Anjuman Gulzar E Qasimi** (romanisation
explicitly confirmed), **Allahabad / Prayagraj**, established **2024** — not 1933, which the initial
research had wrongly assumed from a different organisation. The city was already correct; the year
was wrong in 33 places across 13 files, all corrected in one commit: the three ARB files (with
localisations regenerated), the splash/welcome/about copy in the specification, the store listing
text in the release playbook, the vision document's heritage framing (a 2024 organisation must never
imply decades of institutional history), and both example society-registration numbers (still
placeholders). The two Urdu strings that carried Urdu-script digits (۱۹۳۳) now use Latin digits per
the committed l10n policy. `16-RESEARCH-FINDINGS.md` §K records the confirmed facts and one open
copy recommendation for the client: drop the year from the tagline (*"…serving humanity since
2024"* reads thinner than no year; the identity line already carries "Est. 2024" honestly).

### Changed (2026-08-12) — backend decision deferred to Day 3; launch is APK-first at an event

- **The client cannot yet complete the Blaze autopay mandate** (the client read the ₹15,000 RBI
  e-mandate ceiling as an upfront charge; the actual charge is ₹2, expected monthly ₹0 — see
  ADR-0016). Decision made with the client: **build Days 1–2 (design system, UI, onboarding — all
  backend-free) now; retry the mandate with a different card meanwhile; if still blocked by Day 3,
  migrate to the Supabase free plan** (verified 2026-08-12: no card, Edge Functions 500K/mo, email
  OTP, ~1GB storage, 50K MAU — but offline must be hand-built, free projects pause after 7 idle
  days, no backups, and outgrowing it costs $25/mo where Blaze stays ₹0). Firebase remains the
  default; nothing Firebase-specific may be written into `lib/` before Day 3's decision.
- **Launch plan changed: the app launches at a community event in ~10 days via QR-code APK
  download** (sideload), with the Play release following after the mandatory 14-day closed test.
  Consequences now binding: the release keystore must be generated before the event APK and later
  uploaded as the Play app-signing key so sideloaded installs update in place from Play; App Check
  stays in monitoring mode until the Play migration completes (sideloads fail Play Integrity); the
  force-update gate is the migration lever. Event attendees double as the 12+ closed-test cohort.

### Known gaps at the end of this session

Recorded here rather than left as silent `TODO`s (contract §2.7). Full detail in
`docs/08-ROADMAP.md` §1 and §5.

- **No external clock has been started.** Play Console account, 12 testers, Firebase projects and
  Blaze billing, email sender DNS, and the Firebase Hosting site are all outstanding — and they, not
  the code, set the release date.
- **The Blaze plan is now a hard Day-0 blocker, not a Day-1 convenience** ([ADR-0016](docs/adr/0016-blaze-plan-is-required-not-optional.md)).
  Verified 2026-08-10: Cloud Functions are unavailable on Spark at any volume, and since 3 Feb 2026 a
  new Storage bucket requires a linked billing account. On Spark there is no registration, no OTP, no
  approval, no email, no push, no photographs and no account deletion — the last of which makes the
  app Play-ineligible outright. Blaze retains the same free allowances; expected cost is ₹0.
- ~~The organisation's identity is wrong throughout the repository~~ — **resolved 2026-08-12**; see
  the Fixed entry above. Established **2024**, Allahabad/Prayagraj; display name **"Anjuman Gulzar
  E Qasimi"** (capital E, spaces, Qasimi-with-i — confirmed by the client after a contradictory
  first answer; internal package identifiers deliberately keep the old romanisation, see `16` §K).
- The three `tool/check_*.dart` CI guards specified by the audit (layer boundaries, Material imports,
  token usage) are **not written**. The Material guard currently runs as a `grep` step in CI, which
  catches the common case but not an aliased import.
- `firestore.rules`, `storage.rules` and `firestore.indexes.json` **do not exist yet** — they are
  Day 2 work. `05-SECURITY.md` §5–6 and `04-DATA-MODEL.md` §9 now specify them completely enough
  that writing them is transcription, not design.
- **Five genuine product and legal questions remain open** and must not be resolved by guessing
  (contract §3): whether the 3D Alam route ships at all and who confirms the model is religiously
  accurate; which two physical handsets are the reference budget devices that every performance
  number is quoted against; whether the committee will commit to the 48-hour approval SLA; the
  18-plus gate and recording minors on a parent's record (needs legal review); and a controlled
  vocabulary for `hijri.label`, agreed **before** content entry begins rather than after.
- The Firebase CLI is not installed, so no emulator suite and no `RT-` rules tests can run yet.
- `lib/bootstrap.dart` carries one explicit `TODO(day-2)` — forward `FlutterError.onError` to the
  logger and Crashlytics.
- Fonts and shaders are declared as commented-out blocks in `pubspec.yaml` and are added on Day 1.
- The Day-0 `prodRelease` AAB in `build/` was produced by hand and carries `versionCode 2001`. It
  **must never be uploaded**; nothing has reached Play, so CI starts cleanly at 1001
  (`docs/11-RELEASE-PLAYBOOK.md`).

[Unreleased]: https://github.com/Kaif0333/ANJUMAN-GULZAR-E-QASMI-App/compare/bcc1bcf...HEAD
