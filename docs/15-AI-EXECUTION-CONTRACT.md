# 15 — AI Execution Contract

> **Read this before writing a single line of code for this project.**
> It exists because this app is built largely by AI agents across many sessions, and the failure mode
> that ruins such projects is not bad code — it is **invented facts**: a field name that never
> existed, a package that was never approved, an API that was hallucinated, a "done" that was never
> verified. This document makes those failures structurally hard.

---

## 1. Authority order

When two sources disagree, the higher one wins. Never average them, never guess.

1. **`Anjuman_Gulzar_e_Qasmi_Phase_1_Requirements`** — the client's Phase 1 scope. Defines *what* ships.
2. **`docs/16-RESEARCH-FINDINGS.md`** — verified external facts (platform rules, deadlines, API
   behaviour, licences). Defines what is *possible and permitted*.
3. **`docs/02-SPECIFICATION.md`** — the functional spec. Defines *how each screen behaves*.
4. **`docs/04-DATA-MODEL.md`** and **`docs/05-SECURITY.md`** — the contract for data and access.
5. **`docs/06-DESIGN-SYSTEM.md`**, **`docs/07-MOTION-3D-SPEC.md`**,
   `design-research/00-MASTER-DESIGN-BRIEF.md` — visual and motion decisions.
6. **`docs/adr/`** — recorded decisions and their reasons.
7. Everything else.

The client's own words in conversation outrank all documents — but **must be written into the
relevant document in the same session**, or the next agent will not know.

---

## 2. The seven prohibitions

1. **Never invent a Firestore field, collection, or document shape.** If it is not in
   `docs/04-DATA-MODEL.md`, it does not exist. Add it to the document first, then use it.
2. **Never add a dependency that is not on the approved list** (§4). If you believe one is needed,
   stop and ask. A new package is an architectural decision, not an implementation detail.
3. **Never invent an API signature, package version, or platform behaviour.** If you are not certain,
   read `docs/16-RESEARCH-FINDINGS.md`; if it is not there, look it up with the `find-docs` /
   `context7` skills or the official docs. Write what you learn back into the research document.
4. **Never claim work is complete without running the verification for it** (§5). "It should work" is
   not a status. If you did not run it, say you did not run it.
5. **Never weaken a Security Rule to make a feature work.** The rule is the requirement; the feature
   adapts. Any rule change requires a matching rules-unit-test in the same commit.
6. **Never hardcode a colour, duration, curve, radius, spacing value, or user-facing string.**
   Colours/motion resolve through the token classes; strings go through ARB files. No exceptions
   outside `lib/theme/` and `lib/l10n/`.
7. **Never mark a `TODO` and move on silently.** Either do it, or record it in `docs/10-EDGE-CASES.md`
   or the changelog's Unreleased section so it is visible.

---

## 3. When you are uncertain

Say so, explicitly, in these words: **"I am not certain about X."** Then do one of:
- look it up in the docs above,
- verify it with a tool (run it, query the API, read the source),
- or ask the client.

**Do not resolve uncertainty by choosing the most plausible-sounding option.** A wrong field name
that compiles is more expensive than a question.

Anything you could not verify goes into `docs/16-RESEARCH-FINDINGS.md` under
**Unresolved / to verify**, marked `UNVERIFIED`.

---

## 4. Approved dependencies

Anything not on this list requires explicit approval and an ADR.

**Core:** `flutter_riverpod` · `go_router` · `firebase_core` · `firebase_auth` · `cloud_firestore` ·
`firebase_storage` · `firebase_messaging` · `firebase_app_check` · `cloud_functions` ·
`shared_preferences` · `intl` · `flutter_localizations`

**UI / motion:** `animations` (flutter.dev — route transitions) · `flutter_shaders` ·
`skeletonizer` · `cached_network_image` · `flutter_animate` *(leaf entrance polish only — 21 months
stale, must remain deletable in a day)*

**Platform:** `url_launcher` · `share_plus` · `image_picker` · `device_info_plus` ·
`connectivity_plus` · `package_info_plus` · `permission_handler` · `timezone` · `hijri` ·
`flutter_image_compress` · `qr_flutter` *(only if a QR must be generated rather than displayed)* ·
`flutter_local_notifications` *(ADR-0021 D5 — draws the system notification for a push that arrives while the app is in the FOREGROUND, which FCM never does itself; same channel ids as NotificationChannels.kt)* ·
`file_picker` *(ADR-0021 D4 — the Gallery's PDF documents; `FileType.custom` + `pdf` only, which
routes through the Storage Access Framework and adds no storage permission to the merged manifest)*

**The 3D Alam route — conditional approval.** The client approved one real 3D model screen, which
needs a WebView-backed `<model-viewer>` (`flutter_3d_controller` **or** `model_viewer_plus`; pick one
at implementation and record it in an ADR). It is approved **only** under all of these conditions,
because it costs 60–150 MB of RAM while open and is an Android PlatformView:
  - exactly **one** dedicated, full-screen, **opaque** route — never embedded in a list, a card, a
    scrollable, or behind other content;
  - **hard-gated off on device tier C**, which sees a static high-resolution render instead;
  - the model and its textures are **fetched from Storage, never bundled**, so they cost nothing in
    the download budget;
  - disposed on route pop, verified by watching RSS return to baseline.
If any condition cannot be met, drop the route and keep the static render. It is a bonus moment, not
a requirement — nothing else in the app may depend on it.

**Dev/test:** `flutter_test` · `integration_test` · `mocktail` · `fake_cloud_firestore` ·
`firebase_auth_mocks` · `alchemist` · `flutter_lints` · `flutter_launcher_icons` ·
`flutter_native_splash`

**Node side (`functions/` and the rules tests) — a separate list, same discipline:**
`firebase-admin` · `firebase-functions` (v2) · `typescript` · `vitest` (test runner) ·
`@firebase/rules-unit-testing` v5 · `firebase-tools` (CLI, dev dependency) · the chosen email
provider SDK (`resend` **or** `@getbrevo/brevo` — one, decided by ADR, not both).
Node runtime is pinned to **22** in `functions/package.json`.

**Explicitly forbidden** (with reasons in `docs/16-RESEARCH-FINDINGS.md`):
`isar` / `hive` (unmaintained) · `google_fonts` runtime fetch (offline + privacy) ·
`firebase_dynamic_links` (shut down) · `flutter_unity_widget` (+25–60 MB) · `three_js` (Android
crashes) · `o3d` (dead) · `liquid_glass_renderer` (melts budget GPUs) · `flutter_scene` (master
channel only) · `google_mobile_ads` (would break our "not used for tracking" privacy answer) ·
any package that extracts YouTube stream URLs (ToS violation).

---

## 5. Definition of Done

A task is done when **all** of these are true and you have **seen the output**:

- [ ] `flutter analyze` reports **zero** issues
- [ ] `dart format` applied
- [ ] Tests for the changed behaviour exist and pass
- [ ] If Security Rules changed → the matching rules-unit-test passes against the emulator
- [ ] If UI changed → checked in **all three locales** (`en`, `ur`, `ur_Latn`), including RTL layout
- [ ] If UI changed → checked at **200% text scale** with no overflow
- [ ] If a list/image/animation changed → no new jank in `--profile` on the budget device
- [ ] Every new user-facing string is in the ARB files, not the source
- [ ] `CHANGELOG.md` updated under `## [Unreleased]`
- [ ] Nothing on the forbidden list was added

**Say plainly what you did not run.** A partial verification honestly reported is useful; a false
"all tests pass" destroys trust in every future report.

---

## 6. Non-negotiable engineering invariants

- **Every Firebase call goes through a repository.** No `FirebaseFirestore.instance` in a widget,
  ever — it makes the code untestable, which is how bugs reach members.
- **All Material imports go through `lib/ui/ui.dart`** — Material is frozen in the SDK and moving to
  a package; this keeps the migration a one-file change.
- **Authorization is server-side.** Custom claims + `/roles/{uid}` + Security Rules. A client-side
  `if (user.isAdmin)` is a UI convenience, never a security boundary.
- **Server time is the only time.** `FieldValue.serverTimestamp()` on write; a server offset on read.
  Device clocks on budget Android are frequently wrong.
- **Directional layout only** — `EdgeInsetsDirectional`, `AlignmentDirectional`, `TextAlign.start`.
  Raw `left`/`right` is a bug in an RTL app.
- **Nastaliq never goes in a fixed-height box**, never gets `TextOverflow.ellipsis`, never gets
  `letterSpacing`, and never gets a `height` below the measured natural ratio.
- **One `BackdropFilter` on screen, ever.** Shaders on small rects only, never full-screen.
- **Every screen has a designed loading, empty, error and offline state.** A spinner alone is not a
  state.

---

## 7. Cultural and religious care

This app serves a Shia Muslim community in the context of **azadari** — mourning. This is not a
styling preference; it is the product.

- No celebratory motion: no confetti, no bounce/overshoot on sacred content, no playful easing.
- **Never** animate, scramble, particle-ise, or use as a loading skeleton: the names of Allah, the
  Prophet ﷺ, the Ahlulbayt (a.s.), Qur'anic text, or Noha lyrics.
- Honorifics are part of the name — `(a.s.)`, `ﷺ` — never truncate them away.
- **Never machine-translate Noha lyrics.** Transliteration (script change) may be offered as an
  admin *draft*; translation must not.
- The Alam is the organisation's identity, not a decorative widget. It is never mirrored, recoloured,
  stretched, or used as a spinner.
- When unsure whether something is respectful, **ask the client**. This is the one area where
  guessing is never acceptable.

---

## 8. Session start / end ritual

**At the start of a session:** read `CLAUDE.md`, this file, `docs/08-ROADMAP.md` (where are we?), and
`CHANGELOG.md` `## [Unreleased]` (what just changed?). Then read the specific doc for the area you
are touching. Do not start from assumptions carried in from another project.

**At the end of a session:** update `CHANGELOG.md`, update the roadmap's status, and write any newly
discovered fact into `docs/16-RESEARCH-FINDINGS.md`. If you left something half-done, say exactly
where you stopped and what the next action is.
