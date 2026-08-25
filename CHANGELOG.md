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

_Nothing yet._

## [1.1.2] — 2026-08-25

### Changed
- **Registration asks no optional consents.** The three withdrawable purposes (push, gallery
  appearance, directory listing) are gone from the application form (client, 2026-08-25). Push
  consent is recorded when the OS dialog is granted on first entry (`PushHost.onPermissionGranted`
  → `setConsent`); the other two stay in Settings › Consent, defaulted off.
- **Push priority is `high`** (FCM delivery, not presentation) so a Doze'd phone shows the banner
  when the committee publishes rather than at the next maintenance window.

### Added
- **System banners in the foreground** — `flutter_local_notifications` draws the notification in the
  server's own channel when a push arrives with the app open; FCM shows nothing in that state by
  itself. Tap routes exactly as an FCM tap would. Android core-library desugaring enabled for it.
- **Settings › Send a test notification** — `sendTestNotification` pushes one message to the caller's
  own devices through the announcement pipeline (no feed row, nobody else), so the chain can be proved
  on any phone in seconds.

## [1.1.1] — 2026-08-25

### Fixed
- **Every admin upload refused on the new project.** `roles/firebaserules.firestoreServiceAgent` is
  not granted to the Storage service agent on `gulzaar-83b23`, so `storage.rules`' `mirror()`
  fallback — the path a console-promoted admin (no token claim) takes — is refused, and with it
  every photograph and PDF. Two fixes: `syncMyClaims` (functions/src/membership.ts) re-issues the
  token claim from the server-written mirror, and `AuthRepository` calls it once per session whenever
  the mirror is ahead of the token, so Storage authorises on the claim alone. The IAM grant itself is
  still owed (docs/11 §sideload, one console step) for the mirror path to work as designed.
- **Home shows dated event cards** — the same `EventCard` the Events screen draws (date block, time,
  title, venue, thumbnail) replaces the undated cover flow (client, 2026-08-25).

## [1.1.0] — 2026-08-25

The first update to the launched app (0.1.0+1, sideloaded from 2026-08-21). Installs in place over
it (same `applicationId`, same signing key, `versionCode` 1002/2002 with `--split-per-abi`); every
data change is additive, so existing accounts, approvals, tokens and language choices carry through.
Everything below was in `[Unreleased]` during the session that produced it.

### Added (2026-08-25) — liquid glass across the chrome (client request)

- **`lib/core/widgets/glass_sheet.dart`** — `showGlassSheet(...)`, the one door for a modal sheet:
  `backgroundColor: transparent`, `barrierColor: scrimModal`, wrapping
  `GlassSurface(shape: sheet, radius: 28, sigma: 18, tint: 0.10)`. The blur rides the sheet's own
  route animation — sigma 0 → 18 over `AGQDur.glassIn` (260 ms, `AGQCurve.glassIn` = ease-out-cubic),
  back to 0 over `glassOut` (200 ms, ease-in-cubic) — so an interrupted or dragged dismiss reverses
  cleanly. Flat and static under reduce-motion and on tier C; tint on tier B. Routed through it: the
  language sheet, `confirmSignOut`, the locked-feature sheet, the Gallery sort sheet.
- **`GlassSurface`** gains `GlassShape.sheet` (top corners, rim on the top edge only) and `shade`
  (an extra dark under-plate for glass over a bright photograph). **`GlassGlyph`** now presses
  through `PressableScale` (48 dp floor, `semanticLabel`), cross-fades an icon change (06 §12), and
  takes `iconColor` / `iconSize`.
- **Tokens** — `AGQDur.glassIn` / `glassOut`, `AGQCurve.glassIn` / `glassOut`.
- **`test/glass_test.dart`** — tier A renders a `BackdropFilter`, tier B none; reduce-motion and
  tier C collapse to one flat `surface3` `DecoratedBox`; the glyph meets 44 dp and announces its
  label; the sheet opens as glass on tier A, flat under reduce-motion, and dismisses on the barrier.

### Changed (2026-08-25) — where the glass went, and where it deliberately did not

- **Bottom nav** (`app_shell.dart` `_FloatingNav`) — the floating pill is
  `GlassSurface(radius: 28, sigma: 14, tint: 0.06)`, content scrolling under it (`extendBody` was
  already on). The floating-pill geometry is kept rather than a full-width bar; the glass is never
  tinted red — the selected tab carries the accent alone.
- **Home header plates** (`_HomeActions`) → `GlassGlyph` over the shrine imagery. The unread dot
  stays the product's only unread indicator (FR-243); a locked Donation dims the glyph, not the plate.
- **Events** — `EventsSegmentedControl` is a pill `GlassSurface(sigma: 10, tint: 0.08)` and now
  straddles the header band's lower edge (bottom-anchored in a `Stack`, half over the photograph, so
  the parallax carries the picture under it). The band's foot fade is solid only at its edge
  (stops 0 / 0.12 / 1: `bg` → `bg` @ 0.6 → transparent) so the glass has ~40 % of the picture to
  refract. The selected half stays the crimson fill.
- **Gallery** — the search/close control is the same `GlassGlyph` as Home (one component family).
  It sits over plain `bg`, so its blur has nothing to sample; kept for consistency, noted honestly.
  The sort sheet is glass.
- **Photo viewer caption** (`gallery_album_screen.dart` `_ViewerChrome`) —
  `GlassSurface(radius: 0, sigma: 10, tint: 0.12, shade: 0.35)`, with the safe-area inset inside the
  glass so the plate runs to the screen edge. Replaces the flat `navScrimFlat` strip.
- **Left flat on purpose** — the Home application-status card (it carries Nastaliq body copy in the
  Urdu locale and hosts the ember shader; the material's own contract forbids blur under Nastaliq),
  the Noha reader and list rows, committee rows, admin editors and the applications-queue reason
  sheet, profile and settings rows, form fields, the consent sheet, notice chips, and the dev-only
  demo sheet. The splash → welcome full-bleed blur was **not** added: it would blur the Alam, which
  the brief's restraint rules forbid outright.

### Known gaps at the end of this session

- Glass was **not run on a device** before this release. `GlassGlyph` now forces
  `GlassLevel.tint`, so Home carries exactly one live blur (the nav) on tier A — the docs/07 §14
  budget. Still worth eyeballing tier B's tinted nav over the gallery grid on a real mid-range phone.

### Fixed (2026-08-23) — announcements now reach phones (ADR-0021 D1, D2, D5)

- **`functions/src/notify.ts`** — `onAnnouncementPublished` and `onEventPublished` are
  `onDocumentWritten` triggers, no longer `onDocumentUpdated`. The editors' one-tap Publish creates a
  NEW entry with `status: 'published'` in a single `add()`, and an update trigger never fires for a
  create — so no notification ever left the server for an announcement published that way.
  `isPublishTransition` now treats "created already published" as the transition; `archived →
  published` and `cancelled → published` still never notify (FR-301). The wire message is built by a
  pure `buildPushMessage` (notification block + FR-044 data block + FR-043 channel), covered by the new
  emulator-free `functions/test/notify-payload.test.ts`. **Must be redeployed.**
- **Android display chain** — the manifest carried no FCM defaults and nothing created the
  channels the server addresses, so a push would have landed on FCM's "Miscellaneous" fallback
  with the launcher icon drawn as a white square (the SDK refuses adaptive icons — verified against
  firebase-messaging 25.1.1 bytecode, docs/16 §H). Added `@drawable/ic_notification` (the Alam as
  an alpha-only silhouette, all five densities), `@color/notification_accent`, the three
  `default_notification_*` meta-data entries, `NotificationChannels.kt` (creates `majlis_reminders`,
  `announcements`, `application_updates` at IMPORTANCE_DEFAULT on every launch, names in
  `values/strings.xml` + `values-ur/`), and a `MethodChannel` in `MainActivity.kt` that opens the
  app's system notification page. **Kotlin not compile-verified in this session** (no Gradle build
  was run); verify on the next `flutter build`.
- **Foreground messages** — neither platform draws a notification while the app is open. `PushHost`
  now draws a quiet in-app notice (server title/body, tap opens via `pendingPushIntentProvider`,
  swipe up or six seconds dismisses). No new dependency.

### Changed (2026-08-23)

- **Notification permission (D5)** — the custom pre-permission sheet is retired;
  `lib/core/notifications/push_permission_sheet.dart` is a no-op shim until the shell's two call sites
  are removed. `PushHost` asks with the SYSTEM dialog once per install, one route transition after the
  first transition into a signed-in tier, guarded by the `askedNotificationPermission` pref. Never
  re-asked. Settings gains a single "Notifications" row (state + system page; FR-072).
- **Announcements editor (D3)** — Publish is the primary one-tap action, "Save as draft" secondary,
  "Notify members" on by default and disabled once published. Toast says whether members are being
  notified.
- **Committee editor (D1, D2)** — name, designation, one optional phone. WhatsApp and Order fields
  removed; `sortOrder` assigned by the repository (`now.millisecondsSinceEpoch` on create, kept on
  edit); `whatsappE164` never written and deleted on the next edit.
- **Committee roster (member-facing)** — now reads the published `committee` collection through a
  new `lib/features/committee/data/committee_repository.dart` (was an empty placeholder with no-op
  buttons). One `tel:` call button when a number was published; no WhatsApp affordance.
- ARB: 18 keys appended (`push*`, `adminAnnouncement*`, `adminCommittee*`), all three locales.

Work completed on **Day 0 (2026-08-10)** — see [`docs/08-ROADMAP.md`](docs/08-ROADMAP.md) for where
this sits in the plan. **No release has been made. No build has been uploaded to any store track.**

### Added

**The Events screen rebuilt to the client's reference, and the event image — ADR-0021 D11 / D3 (2026-08-23)**

- `lib/features/majalis/presentation/majalis_screen.dart` — rewritten to the reference layout:
  `EventsHeader` (the `majalis_hero.jpg` minbar photograph anchored to the end edge, fading to `bg`
  toward the start edge, the display title "Events" in Gulzar's Latin at 40 sp over the dark half with
  the two-line subtitle beneath; mirrored and photo-flipped for `ur`; 40 % parallax, off under reduced
  motion), `EventsSegmentedControl` (52 dp pill, the crimson pill slides at `AGQDur.standard` on the
  signature curve), the "Upcoming Events / View all ›" section row, and `EventCard` rows — `EventDateBlock`
  (`JUN · 05 · THU`, venue date, Latin digits), red seal + 12-hour venue clock, title, pin + venue, and
  `EventThumbnail` (80 dp, `imageUrl` decoded at tile size, the supplied logo mark as the placeholder —
  never a broken-image box). The Hijri month group headers and the scroll-scrubbed hero are gone; the
  Hijri date stays on the detail screen. "View all" appears only while the server holds more than the
  page and raises the page limit to `MajalisPageLimit.all` (200). At text scale ≥ 1.5 the thumbnail
  yields its column to the text; the header text column widens with the scale.
- `lib/features/majalis/presentation/majlis_widgets.dart` — `CountdownBoard`, `MajlisCoverFlow` and
  `MajlisStateChip` moved here; `majalis_screen.dart` re-exports the first two so the shell is untouched.
- `lib/features/majalis/presentation/majlis_format.dart` — `clock12` / `timeRange(l10n, …)` (the 12-hour
  venue clock the reference shows; the AM/PM marker is an ARB string kept Latin in all three locales),
  `monthShort`, `weekdayShort`, `dayOfMonth`. The detail screen and its share text use the same clock.
- `lib/features/admin/presentation/majalis_editor_screen.dart` — the **Event image** section: 16:9
  preview plate, Choose / Replace / Remove via the Android Photo Picker (`GalleryPhotoPipeline.pick`,
  no permission). On a saved event the image is stored the moment it is chosen; on a new event it is
  held as `MajlisDraft.pendingImagePath` and uploaded after the first save (a failure there says
  `adminEventImageSavedWithoutImage`). **Publish is now the primary action** and "Save as draft" the
  secondary one (D3). No sort-order field existed in this editor (D1 — nothing to remove).
- `lib/features/admin/data/admin_content_repository.dart` — `saveMajlis` returns the document id
  (creates with `doc().set()` instead of `add()`), carries `imageUrl` through `_putOrDelete`, and parses
  it; `setMajlisImage` (prepare → `events/{eventId}/cover_{millis}.jpg` → write `imageUrl` +
  `updatedAt` + `updatedBy` → delete the old object, FR-233's order) and `removeMajlisImage`;
  `AdminImageFailure` / `AdminImageError`. `FirebaseStorage` is resolved lazily.
- `lib/features/admin/data/admin_models.dart` — `MajlisDraft.imageUrl`, `MajlisDraft.pendingImagePath`.
- ARB (all three files, appended): `eventsTitle`, `eventsSubtitle`, `eventsSectionUpcoming`,
  `eventsSectionPast`, `eventsMeridiemAm/Pm`, `eventsMonthShort1…12`, `eventsWeekday1…7`,
  `eventsCoverSemantics`, `eventsViewAllSemantics`, `adminEventImageLabel/Helper/PendingHelper/Choose/
  Replace/Remove/Uploading/Saved/Removed/Unreadable/TooLarge/Failed/SavedWithoutImage`.
  `navMajalis` now reads **Events / تقریبات / Events** (key unchanged).
- `test/majalis_screen_test.dart` — 11 tests: both empty states, the date block and 12-hour clock,
  the offline banner, the segment switch, View all, the cancelled chip, and all three locales at 200 %.

**Admin portal entry and the membership applications queue — `ADA` (docs/02 §6.1, §6.3; docs/14 §4)**

- `lib/features/admin/data/admin_repository.dart` — the applications repository. Streams
  `applications where status == 'pending' orderBy submittedAt asc limit 25` (composite index #25,
  already in `firestore.indexes.json`), counts the queue with a Firestore aggregation `count()`
  (FR-280), loads one applicant from `users/{uid}` + `applications/{uid}`, and calls
  `decideApplication({uid, approve, remarks?})`. Every `FirebaseFunctionsException` is mapped to an
  `AdminDecisionError` enum — `no_self_decision`, `admin_required`, `no_application`,
  `rejection_needs_reason`, `sign_in_required` — so no screen names a Firebase type and the
  wire-code → sentence mapping is testable. **Reads the payload shape from
  `functions/src/membership.ts`, which uses `approve: bool`, not the `decision` string in
  02 §6.3 FR-285; the deployed callable wins and the spec line should be corrected.**
- `lib/features/admin/presentation/admin_portal_screen.dart` — `AdminPortalEntry` (the More-tab row,
  which renders `SizedBox.shrink()` for every tier except `admin`, with the waiting count as a quiet
  pill) and `AdminPortalScreen`.
- `lib/features/admin/presentation/applications_queue_screen.dart` — the queue, the applicant record
  and the rejection-reason sheet. Approve and send-rejection are hold-to-confirm at 3000 ms with
  haptics at 25/50/75 % and a heavy impact on completion (FR-274, docs/14 §4.4). The rejection sheet
  carries the "the applicant reads this word for word" notice **above the field while the admin
  types**, and its send control stays disabled below 10 characters (docs/14 §4.5).
- `lib/features/admin/presentation/admin_widgets.dart` — the portal's chrome: `AdminScaffold`,
  `AdminPanel`, `AdminNotice`, `AdminFieldRow`, `AdminStatePanel`, `AdminSkeletonRows`,
  `AdminHoldToConfirm`. Fade-only entrances, no ambient layers, no shaders (FR-270).
- `test/admin_applications_test.dart` — 14 tests: waiting-time wording, the queue's empty / loaded /
  cached / failed states, the portal row hidden for every non-admin tier, the self-decision and
  offline guards disabling the decision control, and all three locales at 200 % text scale with no
  overflow (`en` LTR, `ur` RTL, `ur_Latn` LTR).
- 39 ARB keys under the `admin*` prefix in `app_en.arb`, `app_ur.arb` and `app_ur_Latn.arb`.

**Admin content CMS — majalis, announcements, committee (`ADE`/`ADN`/`ADC`, docs/02 §6.5, §6.6, §6.9)**

Without this the app ships empty: every demo row was removed on 2026-08-14, so the member-facing
majalis, announcements and committee lists render their designed empty state until a committee
member types the real thing here.

- `lib/features/admin/data/admin_content_repository.dart` — the one place the CMS touches Firestore.
  Streams `events orderBy startAt desc`, `announcements orderBy createdAt desc` and
  `committee orderBy sortOrder`, each with a `limit()` that grows 25 at a time (FR-278). Writes are
  built key-for-key against **`firestore.rules`**: creates use `set()` with every `hasAll` key,
  edits use `update()` so the merged document still satisfies `hasOnly` while `imageUrl`, `geo` and
  `createdAt` survive untouched. `updatedAt` is always `FieldValue.serverTimestamp()` (the rules
  demand `== request.time`), `updatedBy` is the caller's uid, `schemaVersion` is `1`. Cleared
  optional `i18n` fields are removed with `FieldValue.delete()`, never written as `{}`, which the
  `i18n()` rule rejects. Errors map to an `AdminFailure` enum, so no screen names a Firebase type.
- `lib/features/admin/data/admin_search_tokens.dart` — the `02 §9.2` normalisation pipeline and
  `searchTokens` generation (FR-390/391), capped at 120. **The admin client is currently the only
  writer of `searchTokens`, `localDayKey` and `crossesMidnight`**: FR-300/FR-393 give them to a
  write trigger that does not exist in `functions/src` yet, while the deployed rules require valid
  values on every write. Two documented approximations: no NFKC (Dart ships no Unicode
  normalisation) and hamza carriers dropped rather than resolved by position. **This file must be
  lifted to `lib/core/search/tokenizer.dart` when the member-side search lands — the query side has
  to fold identically or recall collapses silently.**
- `lib/features/admin/data/admin_time.dart` — venue wall clock ⇄ UTC instant, the **04:00
  community-day boundary** (`04 §6.2`) and `crossesMidnight`. Phase 1 supports **one** zone,
  `Asia/Kolkata`: the `timezone` package is approved but not installed, and hard-coding other IANA
  offsets from memory is the invented-fact failure contract §2.3 exists to prevent.
- `lib/features/admin/data/localized_draft.dart`, `admin_text.dart`, `admin_models.dart` — the
  `L10n` draft with the `04 §2` fallback chain, bidi-control and Persian/Arabic-digit hygiene on
  every stored string, E.164 normalisation identical to enrolment (FR-331, without the uniqueness
  check), and the three drafts with their own validation.
- `lib/features/admin/presentation/editor_kit.dart` — **the trilingual field group (FR-272)**:
  three tabs `English · اردو · Roman Urdu`, a completeness pip each, the Urdu tab RTL in Nastaliq in
  an unbounded box, the Roman tab forced LTR. English is required; leaving a language empty is
  allowed and the helper says exactly what that member will see instead.
- `lib/features/admin/presentation/majalis_editor_screen.dart`,
  `announcements_editor_screen.dart`, `committee_editor_screen.dart`, `admin_content_screen.dart` —
  the three editors and their hub. Draft-first (FR-276); publish, cancel, archive, unpublish and
  delete are all hold-to-confirm (FR-274) with the consequence stated above the control, including
  that a notification cannot be recalled. A majlis can be deleted only from `draft` or `cancelled`
  (FR-305); cancelling keeps it visible to members (FR-304). Offline, every write control is
  disabled with `adminOfflineNotice` (FR-279) — admin writes are never queued optimistically.
- `test/admin_content_test.dart` (25 tests) — AC-FRM-2 phone normalisation, the Roman and Urdu
  folds, the 120-token cap, the 04:00 boundary, the wall-clock round trip, the fallback chain and
  every draft validation rule. `test/admin_content_widget_test.dart` (7 tests) — empty state,
  offline state, a populated row, the committee consent notice, and the majlis editor at **200 %
  text scale in all three locales** with no overflow (this caught a real overflow in the locale
  tabs, now fixed with `Flexible`).
- 100 ARB keys under the `admin*` and `hijriMonth*` prefixes across all three ARB files.

**Registration and sign-in against the live backend (docs/02 §4.1, §4.3, §4.4)**

- `lib/features/auth/data/auth_form_repository.dart` — the auth feature's repository. It wraps
  `core/auth/auth_repository.dart` and converts every `FirebaseAuthException` and
  `FirebaseFunctionsException` into an `AuthFailure` enum, so no screen names a Firebase type and
  the wire-code → sentence mapping is testable. `invalid-credential`, `wrong-password` and
  `user-not-found` collapse to ONE value (FR-103) so the sign-in form cannot be used as an
  account-existence oracle; `sendPasswordReset` reports success for everything except a malformed
  address, a dead network and Firebase's own throttle (FR-105). It also owns the one call
  `AuthRepository` does not expose alone — `submitRegistration` by itself — which the FR-086
  recovery needs.
- `RegisterScreen` now calls `AuthRepository.register` for real: full name, email, country code +
  phone assembled to E.164 against the callable's own `^\+[1-9][0-9]{7,14}$`, address, **year of
  birth only** (ADR-0007), password + confirm, and the 18+ declaration that gates submit. A year
  implying an age under 18 is refused client-side as well (AC-REG-3). `localePref` is taken from
  `localeControllerProvider`, which already produces exactly `en` / `ur` / `urLatn`.
- **FR-086 made durable.** If `createUserWithEmailAndPassword` succeeds but `submitRegistration`
  does not, the screen keeps the session, shows the persistent notice and switches its button to
  *Send application* — and writes `applicationNotSent` to SharedPreferences, so killing the app at
  that moment does not strand a member in a pending shell waiting on an application the committee
  never received. `_ReturningMember` in `lib/app/app.dart` reads the flag after the splash and
  routes back to `REG` in its recovery state. No personal data is persisted by the flag; the member
  re-enters the form.
- `LoginScreen` — email + password with a visibility toggle, a 5-failures-per-address / 30 s
  client throttle (FR-104), *Forgot password?*, *New here? Apply for membership* (spec §4.3), and
  the *Committee sign-in* entry (FR-101), which is the same form with a different heading and a
  note saying plainly that it grants nothing.
- `ForgotPasswordScreen` (`FPW`) — `sendPasswordResetEmail` with the identical confirmation
  whether or not the address exists (FR-105, AC-FPW-1) and the client-side 60 s / 3-per-hour
  cooldown (FR-106, AC-FPW-2).
- `AsciiDigitsFormatter` — phone, country-code and year inputs accept Eastern (٠-٩) and Extended
  (۰-۹) Arabic-Indic digits and normalise them to ASCII as typed, mirroring `toAsciiDigits()` on
  the server. `FilteringTextInputFormatter.digitsOnly` silently swallowed every keystroke from an
  Urdu numeric keyboard. The caret is carried across the rewrite rather than dropped at the end.
- `test/auth_flow_test.dart` — 15 tests: the formatter (including caret carry), the 18+ gate, the
  under-18 year, password mismatch, the FR-086 recovery state, the login links, and a
  three-locale × 200 %-text-scale × 360 dp-wide render of `REG`/`LOG`/`FPW` asserting the resolved
  text direction (`ur` RTL, `ur_Latn` LTR) with no overflow.

**DPDP consent and the privacy rights (docs/12 §3–§5)**

- `lib/features/consent/` — the unbundled consent experience. `domain/consent_purpose.dart` holds
  the five `purposeId`s together with their Rule 3 notices, because `evidenceText` (title + `\n` +
  notice) is the exact string `setConsent` hashes into `noticeVersionHash`; splitting the id from
  the copy would silently turn that evidence into a claim about text nobody saw.
  `data/consent_repository.dart` reads `users/{uid}/consents` live (bounded `.limit(5)`) and writes
  only through the callable — the rules deny every client write.
  `presentation/consent_screen.dart` runs in two modes from one set of notices: post-registration
  (five unticked checkboxes, none pre-ticked, writes refusals as well as grants) and
  Settings preferences (one-tap withdrawal, `AC-SET-2`). `membership_record` and `age_declaration`
  are never drawn as a switch that does nothing — they carry a `Required` badge and route to
  account deletion.
- `lib/features/settings/` — `settings_screen.dart` (language · consent preferences · download my
  data · delete my account · the privacy-policy and account-deletion addresses from
  `Env.webBaseUrl`), `my_data_screen.dart` (renders `exportMyData` as stored, with
  `{_seconds,_nanoseconds}` timestamps humanised and a copy-everything action),
  `delete_account_screen.dart` (itemised what-goes / what-stays, typed email confirmation, signs
  out afterwards), `data/privacy_repository.dart`, and `presentation/language_sheet.dart` — a
  public `showLanguageSheet` so Settings and the More tab share one control.
- 66 ARB keys across `app_en.arb`, `app_ur.arb` and `app_ur_Latn.arb`.
- `test/consent_purposes_test.dart` — asserts the five client ids equal the `PURPOSES` list parsed
  out of `functions/src/consent.ts`, and that `evidenceText` is exactly title + notice in all three
  locales.

  Verified by `flutter analyze --fatal-infos` (clean for these files), `dart format`, and the tests
  above. **Not** run on a device, and not checked at 200 % text scale on hardware.

**Gallery — album management for admins, real albums for members (`ADG`/`GAL`/`GAI`/`GAV`, docs/02
§5.6 and §6.8; docs/04 §7.4)**

- `lib/features/gallery/data/gallery_repository.dart` — the only place gallery code touches
  Firebase, for both sides of the feature. Member reads are
  `gallery_albums where status == 'published' orderBy createdAt desc limit 24` (FR-545, composite
  index already in `firestore.indexes.json`) and `…/items orderBy sortOrder limit 120`. Admin writes
  cover create/update/publish/delete of an album, per-photograph add/caption/reorder/delete, cover
  selection, and a `count()`-based **Recount** that repairs a drifted `itemCount`.
  `itemCount` moves by `FieldValue.increment(±1)` **in the same `WriteBatch` as the item write**
  (`04 §7.4` — one writer, no triggers).
- `lib/features/gallery/data/gallery_photo_pipeline.dart` — the system photo picker plus FR-277
  compression: 1920 px long edge, JPEG q 82, rejected above 2 MB, and the **480 px** `thumbUrl`
  derivative `04 §7.4` requires. Objects are named after the item document id, which is minted on
  the client before anything is written, so the name satisfies `safeName()` in `storage.rules` by
  construction and the picker file name never reaches Storage.
- `lib/features/admin/presentation/gallery_editor_screen.dart` — `ADG`. Trilingual album title,
  multi-select upload with **one progress row per file and per-file retry** (FR-326), drag to
  reorder persisted in one batch (AC-ADG-4), per-photograph caption, set/clear cover,
  hold-to-confirm publish, unpublish and delete. FR-327 is enforced: an album is only deleted once
  it is empty. The `docs/13` §8 consent rules are on screen — the photograph-consent sentence above
  the picker, the child-photograph rule above **publish**, and the "never a child name beside their
  picture" rule directly above the caption field.
- `lib/features/gallery/presentation/` — `gallery_screen.dart` now reads real published albums
  (FR-180 hides `itemCount == 0`), `gallery_album_screen.dart` adds the album → photographs
  drill-down and the full-screen viewer (`PageView`, `Hero`, `InteractiveViewer`, chrome auto-hiding
  at 2.5 s per AC-GAL-4, LTR-isolated counter per FR-183), and `gallery_photo.dart` holds the shared
  image widget with `cacheWidth` per device tier (FR-181) and drawn loading, empty, failed and
  offline states.
- `pubspec.yaml` — `image_picker`, `image_picker_android`, `image_picker_platform_interface`,
  `flutter_image_compress`. All from the approved list in `docs/15` §4 and named by `02 §6.8`
  itself; the two extra picker packages exist only because
  `ImagePickerAndroid.useAndroidPhotoPicker` still defaults to false and the flag is not reachable
  from `ImagePicker`. `AndroidManifest.xml` already strips `READ_MEDIA_IMAGES` and friends with
  `tools:node="remove"`, so FR-325 / AC-ADG-2 needed no manifest change.
- 49 ARB keys across all three files, and `test/gallery_test.dart` +
  `test/gallery_widget_test.dart` (Storage object-name conformance, FR-180, the title contract, the
  count phrases in all three locales, and the album grid at 200 % text scale in en / ur / ur_Latn).

  Verified by `flutter analyze --fatal-infos` (clean, whole repo), `dart format .`, and
  `flutter test` (191 tests, all passing). **Not** run on a device: no photograph has been uploaded
  through a real picker, no Storage object has been written, and the FR-277 compression numbers have
  not been measured on hardware.

### Removed

- **`OtpScreen` and every route to it (ADR-0020).** `lib/app/app.dart` no longer has `_toOtp`;
  registration goes straight to the shell because the auth stream now drives the tier. The ARB keys
  `otpTitle`, `otpSubtitle`, `actionVerify`, `resendCode` and `resendIn` are gone from all three
  files. `AppAuthState.otpPending` is left in place, already documented as unreachable.

### Fixed

- Form labels and validation errors branched to the Latin type scale in every locale, applying
  negative `letterSpacing` to Urdu — which severs joined Arabic letters (06 §9.3). `_Field` now
  routes Urdu chrome to `urLabel` (Naskh).

### Known gaps at the end of this session

- The auth screens were exercised only in widget tests. **No registration or sign-in has been run
  against the live `anjuman-gulzar-e-qasimi` project from a device**, so the `AuthFailure` mapping
  for `FirebaseFunctionsException` (our `HttpsError` code arriving in `.message`) is reasoned from
  `functions/src/membership.ts`, not observed.
- There is no connectivity plugin on the approved list, so *offline* is inferred from
  `network-request-failed` / `unavailable` after an attempt rather than pre-empted: the submit
  button is live when offline and the failure explains itself. Spec §4.1 wants the button disabled
  with a caption ahead of time; that needs a dependency decision.
- `backendPending` in the ARB files is now dead copy ("accounts open shortly") and left only
  because another session may be mid-edit on those files. It should be deleted.
- **The applications queue has never been run against the live project.** All 14 of its tests use
  overridden Riverpod providers; no `decideApplication` call has been observed returning, so the
  `AdminDecisionError` mapping is reasoned from `functions/src/membership.ts` rather than watched.
  The first live approval is the thing to try before the event.
- `docs/02` §6.3 FR-285 says the callable takes `{uid, decision, remarks}`; the deployed
  `decideApplication` takes `{uid, approve: bool, remarks?}`. The client follows the deployed
  contract. **The spec line should be corrected**, not the code.
- `docs/04` §5 gives `applications/{uid}` a frozen `formData` map plus `history[]` and `locale`;
  the deployed `submitRegistration` writes `uid`, `displayName`, `status`, `submittedAt`,
  `decidedAt`, `decidedBy`, `remarks`, `schemaVersion` and no `formData` at all. The repository
  reads `formData` when present and falls back to the live shape, so it is correct against both —
  but the two shapes must be reconciled in `04 §5` before anything else is built on that document.
  Consequences today: the applicant record is read from `users/{uid}` rather than from a frozen
  snapshot, and the `history[]` timeline in `02 §6.3` cannot be rendered because nothing writes it.
- Riverpod 3 retries a failing provider ten times with backoff and reports `AsyncLoading`
  throughout, which would have hidden every admin error state behind ~30 s of skeleton rows. The
  three admin providers pass `retry: _noAutoRetry`. **Any other provider in the app that has a
  designed error state has the same defect and has not been audited.**
- The admin portal shows only the applications queue. `AdminContentScreen` (the events /
  announcements / committee CMS, written in parallel this session) is not reachable from it yet —
  someone has to add its row to `AdminPortalScreen`.
- The 3000 ms hold in `AdminHoldToConfirm` is a `Duration` literal, not an `AGQDur` token, because
  no token is that long and the value is a specification requirement (FR-274) rather than a motion
  choice. If a second hold-to-confirm control is written, promote it to `lib/theme/tokens/`.
- Rejection remarks are a single free-text field, not the trilingual field group of FR-272, because
  `applications.remarks` is a plain string in `04 §5` and the callable takes one string. If the
  committee wants a trilingual rejection, both the model and the callable have to change first.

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
- **Settings is not reachable from the app yet.** `lib/features/shell/presentation/app_shell.dart`
  has no `Settings` row; it needs one pointing at `SettingsScreen`, and its private
  `_showLanguageSheet` should be replaced by the public `showLanguageSheet` in
  `lib/features/settings/presentation/language_sheet.dart` so the two do not drift.
- **The post-registration consent step is not wired.** `ConsentScreen(onCompleted: …)` is the
  contract for the auth flow to call once `submitRegistration` succeeds. Until it is called, no
  consent record is written at registration and the register reads empty.
- **No browser launcher.** `url_launcher` is approved (contract §4) but absent from `pubspec.yaml`,
  and adding a dependency is an architectural decision, not an implementation detail — so Settings
  shows the privacy-policy and account-deletion addresses in full and copies them on tap rather
  than opening them. `AC-ABT-2` ("both URLs open in an external browser") is **not** met yet.
- **`FR-250` password re-authentication is not implemented on `DEL`.** Deletion is gated on typed
  confirmation of the signed-in email address instead. `AuthRepository` exposes no
  `reauthenticate`, and the `deleteAccount` callable itself requires no recent login; adding the
  re-auth needs a new repository method.
- **`FR-226` side effects are not implemented client-side.** Withdrawing `push_notifications`
  records the consent but does not yet delete `users/{uid}/tokens/{token}` — that belongs with the
  messaging feature that creates the token.
- Fonts and shaders are declared as commented-out blocks in `pubspec.yaml` and are added on Day 1.
- The Day-0 `prodRelease` AAB in `build/` was produced by hand and carries `versionCode 2001`. It
  **must never be uploaded**; nothing has reached Play, so CI starts cleanly at 1001
  (`docs/11-RELEASE-PLAYBOOK.md`).

[Unreleased]: https://github.com/Kaif0333/ANJUMAN-GULZAR-E-QASMI-App/compare/bcc1bcf...HEAD
