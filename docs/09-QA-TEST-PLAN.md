# 09 — QA and Test Plan

> **Status:** Authoritative for *what must be tested, how, on what, and what blocks a release*. It sits
> below `02-SPECIFICATION.md` (behaviour) and `05-SECURITY.md` (access) and never redefines either:
> every test here asserts something that already exists as an `FR-nnn`, an `AC-CODE-n`, a rule line in
> `05-SECURITY.md` §5/§6, or a numeric budget in `16-RESEARCH-FINDINGS.md` §B. Where this document and
> a higher one disagree, the higher one is right and this file is the defect. Test IDs (`RT- FN- UT-
> WT- GT- E2E- PF- L10N- A11Y-`) are stable and are cited in commit messages and bug reports.

---

## 1. Strategy — a barbell, not a pyramid

`firestore.rules` and `storage.rules` are the **only** authorization boundary in the product — no API
tier sits behind them, and one mistake exposes 500 members' names, phone numbers and street addresses
(`05-SECURITY.md` §1.2, T1/T2); and a bad Play build reaches elderly users on ₹8,000 phones and takes
hours to roll back. Effort therefore concentrates at the **cheapest exhaustive end** (rules, pure
Dart) and the **most expensive irreplaceable end** (real budget hardware, in three scripts).

| Layer | ID | Count | Runtime | Where | Gate |
|---|---|---|---|---|---|
| **Security Rules** (Firestore + Storage) | `RT-` | ~180 assertions | ~50 s | emulator, CI + local | **Blocking — deploy does not run if red** |
| Cloud Functions invariants | `FN-` | ~55 | ~90 s | emulator, CI | Blocking |
| Dart unit (pure logic) | `UT-` | ~140 | < 15 s | CI + local | Blocking |
| Widget (5 states × 3 locales) | `WT-` | ~70 | ~60 s | CI + local | Blocking |
| Goldens (`alchemist`, CI font) | `GT-` | 5–8 | ~10 s | CI + local | Blocking |
| Integration (`integration_test` + emulators) | `E2E-` | 20 scenarios, 11 automated | ~6 min | CI nightly + pre-release | Blocking pre-release |
| Manual on-device | `E2E-`/`L10N-`/`A11Y-` | matrix §8–§10 | ~4 h | 5 devices | **Blocking pre-release** |
| Frame timings | `PF-` | 6 traces | ~4 min | CI (relative) + D1 (absolute) | Blocking on regression |

**Explicitly not done** (`16-RESEARCH-FINDINGS.md` §I): coverage gates (they reward testing getters),
mutation testing, Firebase Test Lab matrices (two real devices beat twenty virtual ones), Patrol or
Maestro (a second E2E runtime for one app), whole-screen snapshot tests (they break on every copy edit and teach the team to `--update-goldens` reflexively).

Per `15-AI-EXECUTION-CONTRACT.md` prohibition #5, **a Security Rules change without a matching `RT-`
test in the same commit is not reviewable and must be rejected.**

## 2. Tooling and layout

| Purpose | Tool | Note |
|---|---|---|
| Dart unit + widget | `flutter_test` | Flutter **3.44.x** pinned in CI |
| Mocks | `mocktail` | no codegen, no `build_runner` in the test path |
| Firebase doubles | `fake_cloud_firestore`, `firebase_auth_mocks` | only work because every Firebase call is injected (`03-ARCHITECTURE.md` §4) |
| Goldens | `alchemist` | replaces the discontinued `golden_toolkit`; CI goldens use the blocky test font ⇒ byte-identical across OSes |
| Device E2E | `integration_test`, `flutter drive` | one runtime, no third-party driver |
| Rules | `@firebase/rules-unit-testing` **v5** | Node 22, ESM, against the emulators |
| Functions | `firebase-functions-test` + Firestore emulator | in `functions/` |
| Emulators | Firebase CLI | Auth 9099 · Firestore 8080 · Storage 9199 · Functions 5001 · UI 4000 |

```
test/            unit/ widget/ golden/ fixtures/ flutter_test_config.dart
test/rules/      firestore.rules.test.ts  storage.rules.test.ts  personas.ts
integration_test/ app_test.dart  perf_driver_test.dart  scenarios/E2E_*.dart
test_driver/     perf_driver.dart  baselines/emulator.json
functions/test/  invariants.test.ts  otp.test.ts  cascade.test.ts
```

| Command | Runs |
|---|---|
| `flutter analyze && dart format --set-exit-if-changed .` | contract §5, boxes 1–2 |
| `flutter test` | `UT- WT- GT-` |
| `firebase emulators:exec --only firestore,storage "npm --prefix test/rules test"` | `RT-` |
| `firebase emulators:exec --only auth,firestore,storage,functions "npm --prefix functions test"` | `FN-` |
| `firebase emulators:exec --only auth,firestore,storage,functions "flutter test integration_test"` | automated `E2E-` |
| `flutter drive --profile --driver test_driver/perf_driver.dart --target integration_test/perf_driver_test.dart` | `PF-` |
| `flutter run --flavor dev --dart-define=AGQ_PSEUDO_LOCALE=true` | `L10N-` pseudo-locale sweep |

## 3. `RT-` — Security Rules tests (the highest-value suite we write)

`05-SECURITY.md` §14 is the normative summary; this is the **executable enumeration**, finer-grained
because it is per *operation*, not per *path*. If the two diverge, the deployable rule text in §5/§6 wins.

### 3.1 Personas

| Persona | Construction | Represents |
|---|---|---|
| `an` | `unauthenticatedContext()` | scraper with no account |
| `un` | `authenticatedContext('u1', { email_verified: false })` | `otpPending` |
| `pn` | `authenticatedContext('u2', { email_verified: true })` + seeded `roles/u2 = {approved:false, admin:false}` | `applicationPending` / `rejected` |
| `ac` | `authenticatedContext('u3', { email_verified: true, approved: true })` | `approved`, token already refreshed |
| `am` | `authenticatedContext('u4', { email_verified: true })` + seeded `roles/u4 = {approved:true}` | `approved` **before** the claim lands — the only proof of C7 / FR-009 |
| `ad` | `authenticatedContext('u5', { email_verified: true, approved: true, admin: true })` | `admin` |

`am` must never be deleted or skipped: without it a regression in the `roles/{uid}` mirror ships silently and every approved member waits an hour for access.

### 3.2 Harness rules

- `clearFirestore()` + `clearStorage()` in `beforeEach`; no test depends on another. Assert only
  `assertSucceeds` / `assertFails`, never on an error message.
- All seeding goes through `withSecurityRulesDisabled()`. **A test that seeds through the rules is
  testing the seed, not the rule.**
- Storage rules call `firestore.get(/databases/(default)/documents/roles/$(uid))`, so the **Firestore
  emulator must run in the same `emulators:exec` invocation** and `roles/*` must be seeded, or every
  tier-2 Storage test fails for the wrong reason.

### 3.3 Firestore matrix

`A` = must allow, `D` = must deny; `R` = get/list, `W` = create/update/delete. Every cell is an assertion.

| # | Path · operation | an | un | pn | ac | am | ad |
|---|---|---|---|---|---|---|---|
| RT-010 | `config/app` · R / W | A/D | A/D | A/D | A/D | A/D | A/**A** |
| RT-020 | `nohas/{id}` · get published / get draft / list `where status=='published'` / list **unconstrained** / W | D/D/D/D/D | **D**/D/D/D/D | **A**/**D**/**A**/**D**/D | A/D/A/D/D | A/D/A/D/D | A/**A**/A/**A**/**A** |
| RT-030 | `nohaBodies/{id}` · get / W | D/D | **D**/D | **A**/D | A/D | A/D | A/**A** |
| RT-040 | `gallery_albums/{id}` · get published / get draft / list `where status=='published'` / list **unconstrained** / W | D/D/D/D/D | **D**/D/D/D/D | **A**/**D**/**A**/**D**/D | A/D/A/D/D | A/D/A/D/D | A/**A**/A/**A**/**A** |
| RT-041 | `collectionGroup('items') where type=='youtube' order by sortOrder` · list — the `YTL` query, authorised only by `match /{path=**}/items/{itemId}` | D | **D** | **A** | **A** | **A** | **A** |
| RT-042 | `gallery_albums/{id}/items/{i}` · get / list / W | D/D/D | **D**/D/D | **A**/**A**/D | A/A/D | A/A/D | A/A/**A** |
| RT-050 | `events/{id}` `status:'published'` or `'cancelled'` · get | D | D | **D** | **A** | **A** | A |
| RT-051 | `events/{id}` `status:'draft'` · get | D | D | D | **D** | **D** | **A** |
| RT-052 | `events` · list **unconstrained** / list `where status in ['published','cancelled']` | D/D | D/D | D/D | **D**/**A** | D/A | A/A |
| RT-053 | `events/{id}` · create/update/delete | D | D | D | D | D | **A** |
| RT-060 | `announcements/{id}` published · get / draft or archived · get | D/D | D/D | **D**/D | **A**/**D** | A/D | A/**A** |
| RT-061 | `announcements` · list unconstrained / `where status=='published'` / W | D | D | D | **D**/**A**/D | D/A/D | A/A/**A** |
| RT-070 | `committee/{id}` · get published / get draft / list `where status=='published'` / list **unconstrained** / W | D/D/D/D/D | D/D/D/D/D | **D**/**D**/**D**/**D**/D | **A**/**D**/**A**/**D**/D | A/D/A/D/D | A/**A**/A/**A**/**A** |
| RT-080 | `config/donation` and `config/calendar` · get / W ; `config/{anyOtherDoc}` · R and W deny for all six | D/D | D/D | **D**/D | **A**/**D** | A/D | A/**A** |
| RT-090 | `users/{self}` · get | D | **A** | A | A | A | A |
| RT-091 | `users/{other}` · get · `users` · **list** | D | D | **D** | **D** | **D** | **A** |
| RT-092 | `users/{self}` · update whitelist `{displayName,address,photoUrl,localePref,updatedAt}` | D | A | A | A | A | A |
| RT-093 | `users/{self}` · update `role`/`status`/`email`/`phoneE164`/`yearOfBirth`/`isAdult`/`deceased`/`createdAt` | D | D | **D** | **D** | **D** | **D** |
| RT-094 | `users/{self}` · whitelisted field **+ smuggled `role`** in one write · `updatedAt` ≠ `request.time` · create · delete | D | D | **D** | D | D | **D** |
| RT-100 | `users/{self}/private/meta` · R / W · `users/{other}/private/**` · R | D | **A**/D | A/**D** | A/D | A/D | A/**D** |
| RT-110 | `users/{self}/tokens/{t}` · R · valid create/update / invalid shape / `{other}` | D | **A**/D/D | A/D/D | A/D/D | A/D/D | A/D/D |
| RT-120 | `users/{self}/favorites/{realNohaId}` · create `{createdAt}` / create `{createdAt,titleSnapshot}` / delete / list | D | **D** | **A** | A | A | A |
| RT-121 | `…/favorites/{unknownNohaId}` · create · create carrying an **unlisted** field · create with `createdAt` ≠ `request.time` · **update** | D | D | **D** | D | D | D |
| RT-130 | `users/{self}/notifications/{id}` · R / update `{read,readAt}` / update any other field / create / delete — **no persona, `ad` included, may touch another member's feed** | D/D/D/D/D | **A**/**A**/D/D/D | A/**A**/D/D/D | A/A/D/D/D | A/A/D/D/D | A/A/D/D/D |
| RT-140 | `users/{self}/consents/{p}` · R / create / update / delete — **callable-only**: `setConsent` writes state **and** `history[]` through the Admin SDK, so no client write is ever allowed | D/D/D/D | **A**/**D**/**D**/D | A/**D**/**D**/D | A/D/D/D | A/D/D/D | A/D/D/D |
| RT-141 | `users/{other}/consents/{p}` · get / any write | D/D | D/D | D/D | D/D | D/D | **A**/**D** |
| RT-150 | `roles/{self}` · get / write `{admin:true}` · `roles/{other}` · get · `roles` list | D | **A**/D/D | A/**D**/**D** | A/D/D | A/D/D | A/**D**/**A** |
| RT-160 | `applications/{self}` · get / W · `applications` · list | D | **A**/D/D | A/**D**/**D** | A/D/D | A/D/D | A/**D**/**A** |
| RT-170 | `admin_notifications/{id}` · R / update `{readBy}` only / any other update · create · delete | D | D | D | **D** | D | **A**/**A**/**D** |
| RT-180 | `otp_verifications/{email}` · `mail/{id}` · `phoneIndex/{e164}` · `emailIndex/{email}` · R / W | **D** | **D** | **D** | **D** | **D** | **D** |

**The rows that define the product.** RT-020/030/040/041/042 — a pending member **can** read Nohas,
Noha bodies, the Gallery and the `YTL` collection-group query. RT-050/060/070/080 — the same member
**cannot** read events, announcements, committee, `config/donation` or `config/calendar`. RT-091 — no
member, approved or not, ever enumerates the roster; approval buys content, never the register.
RT-050 under `am` — the mirror grants access with no claim present. RT-180 — the server-only zone is
closed to admins too. And RT-020/040/070's draft rows — an unpublished noha, album or committee entry
is invisible to every non-admin principal. None may be weakened or `skip`-ped; each carries a comment
naming the threat from `05-SECURITY.md` §1.2.

RT-030 and RT-042 are the two deliberate carve-outs: `nohaBodies` and `items` carry no `status` field
and are read at an unfiltered `t1()`, because each is reachable only through the unguessable auto-ID of
a parent that is itself listed only when published, and a rules `get()` on that parent would double
every Noha reader's read cost (`05-SECURITY.md` §5, recorded residual). Do not "tighten" them into a
status predicate that has nothing to read.

RT-052 and RT-061 encode a subtlety: because those reads are `t3() || (t2() && resource.data.status …)`,
an **unconstrained list fails even for an approved member**. `MJL` and `ANL` must always query
`where('status', …)`; the test is what stops someone "fixing" the resulting `permission-denied` by
loosening the rule.

### 3.4 Admin-authenticated shape denials (`RT-2xx`, persona `ad`, all must **deny**)

`events` write with an unknown key · `title` as a plain string · a fourth locale key `hi` in any
`{en,ur,urLatn}` map · a content map with zero locale keys · `localDayKey = '2026-8-9'` ·
`status = 'live'` · `updatedAt` ≠ `request.time` · `updatedBy` ≠ caller · missing `schemaVersion` ·
`searchTokens` with 121 entries · `nohas.sortOrder` as a string · `lyricsUrdu` at 20 001 characters ·
`announcements.priority = 'urgent'` (a string) · `priority = 3` · `priority = -1` ·
`committee.phoneE164 = '9876543210'` · `whatsappE164 =
'+91 98765 43210'` · `hijriOffsetDays = 3` · `config/donation` omitting `upiId` · `items.type = 'video'`.

**Required-field denials** — every `hasAll()` in `05-SECURITY.md` §5 gets an assertion that the write
fails when the field is absent: a `nohas` write missing `status` · a `committee` write missing
`searchTokens` · a `gallery_albums` write missing `schemaVersion` · a `nohaBodies` write missing
`updatedAt`. These exist because the first draft of the rules omitted exactly these keys and every
admin CMS write was rejected in consequence.

### 3.5 Storage matrix (`RT-3xx`)

| # | Object · operation | an | un | pn | ac / am | ad |
|---|---|---|---|---|---|---|
| RT-300 | `/gallery/{albumId}/{file}` · read / write · delete | D/D | **D**/D | **A**/D | A/D | A/**A** |
| RT-310 | `/events/**` · `/committee/**` · `/config/**` · read / write | D/D | D/D | **D**/D | **A**/D | A/**A** |
| RT-320 | `/profile_photos/{self}/avatar_{millis}.jpg` at **2 MiB − 1 byte**, `image/jpeg` · write | D | **A** | A | A | A |
| RT-321 | same path at **2 MiB + 1 byte** / `application/pdf`, `image/gif`, `image/svg+xml` | D | D | **D** | **D** | **D** |
| RT-322 | filename `../../etc/passwd` or `a b.jpg` (fails `safeName`) | D | D | D | D | D |
| RT-323 | `/profile_photos/{other}/**` · read / write ; `/anything/else/**` · read and write | D | D | **D**/D | **D**/D | **A**/**D** |
| RT-324 | `/gallery/{albumId}/{file}` · write at **8 MiB − 1 byte** / write at **8 MiB + 1 byte** | D/D | D/D | D/D | D/D | **A**/**D** |

Sizes are asserted at exactly `limit + 1` and `limit − 1` bytes, never a round number, so an off-by-one
between `<` and `<=` surfaces: `2 * 1024 * 1024 ± 1` for `profile_photos/**`, `committee/**` and
`config/**`, `8 * 1024 * 1024 ± 1` for `gallery/**` and `events/**` (`05-SECURITY.md` §6). CI gate:
both `deploy_rules` and `release` declare `needs: [rules_tests]`, with no manual override — a red rules
suite blocks even a hotfix.

## 4. `FN-` — Cloud Functions tests

Rules cannot express counts, ordering or rate limits, so these invariants live in Functions and are tested there (`05-SECURITY.md` §10) against the Auth + Firestore emulators.

| ID | Function | Asserts | Refs |
|---|---|---|---|
| FN-01x | `submitRegistration` | idempotent by uid (two calls → one `users/{uid}`); server writes `status`/`role`/`isAdult`; `phoneIndex`+`emailIndex` claimed in the **same transaction**; duplicate phone → `already-exists` with no partial doc; identical response **and latency** for an existing vs new email; second submission inside 24 h → `resource-exhausted` | FR-083..087, FR-113 |
| FN-02x | `verifyOtp`, `resendOtp` | correct code → `emailVerified`, `otp_verifications` deleted, claim + `roles` + `refreshTime` all written; 5 wrong codes invalidate; expired → `deadline-exceeded`; the stored value is a hash, never the code; 60 s resend cooldown; 5 sends per 24 h; each send enqueues exactly one `mail/{id}` | FR-090..095 |
| FN-04x | `decideApplication` | approve writes claim → `roles` → `refreshTime` → `users.status` in one batch; reject writes `remarks`, appends `history[]` and calls `revokeRefreshTokens`; self-decision denied; non-admin → `permission-denied` | FR-006, I4 |
| FN-05x | `setAdminRole` | min-2-admins demotion blocked (I1); self-demotion (I2) and self-promotion (I3) blocked; unapproved target blocked (I5); every removal revokes refresh tokens (I6) | `05` §10 |
| FN-06x | `deleteAccount` | cascade clears `users/{uid}` + all five subcollections, `applications`, `roles`, both indexes, `profile_photos/{uid}/**` and the Auth user; a `deceased` record is never deleted here; last-but-one admin blocked | FR-250..255 |
| FN-07x | publish triggers | fan-out only on `draft→published` with `notifyOnPublish`, never on re-save; writes `users/{uid}/notifications/{id}`; **no** gated-content push to pending members; server re-derives `localDayKey` on the 04:00 boundary, overwriting the client hint | FR-044, FR-045, FR-047 |
| FN-08x | schedulers, App Check | `scheduledEventReminders` fires once per event, idempotent across two runs in a window; `scheduledJanitor` performs its whole remit — see `04-DATA-MODEL.md` §11; every callable rejects a call with no App Check token when `enforceAppCheck: true` | FR-150, `04` §11, `05` §7 |
| FN-09x | `setConsent` | appends to `history[]` in the **same transaction** as the state change; caps `history[]` at 50; never deletes a consent document; rejects a `noticeVersionHash` that is not 64 hex characters; rejects a `purposeId` outside the five in `02` §4.1 | FR-081, FR-082, `12` §4 |

## 5. `UT-` — Dart unit tests (pure, no widgets, no Firebase)

| ID | Unit | Cases that must exist |
|---|---|---|
| UT-01 | `appRedirect` | every cell of the FR-003 table — 6 states × **6 route classes** = 36 assertions, plus `FUG` overriding all of them. The six classes: auth/onboarding · otp · open-content · pending-allowed non-content (`/status`, `/more`, `/videos`, `/search`, `/notifications`, `/profile`, `/settings`, `/about`, `/legal/**`) · gated · admin |
| UT-02 | `LocalizedText.resolve` | all three fallback chains; empty string treated as missing; never returns a raw key or a blank |
| UT-03 | `communityDayKey` | 03:59 vs 04:01 venue-local; a 20:00–23:00 majlis is still "today" at 22:30; a 23:00→04:00 programme files under the evening; `Asia/Kolkata` plus one diaspora tz |
| UT-04 | `toAsciiDigits` and the bidi helper | `U+06F0–06F9` and `U+0660–0669` → ASCII, idempotent; isolates `U+2066/2067/2068/2069` emitted, never LRE/RLE/PDF; `strip(wrap(x)) == x` |
| UT-06 | phone normalisation | `98765 43210` and `+91-98765-43210` → `+919876543210`; rejects 9 digits and a leading `0`; strips bidi controls first |
| UT-07 | `hijriLabel` + `hijriOffsetDays` | offsets −2..+2 applied; `source == 'admin'` never adjusted; `'calculated'` always marked approx.; cross-checked against the `hijridate` oracle for 1 and 10 Muharram and 20 Safar |
| UT-08 | `FUG` version compare | `1.9.0 < 1.10.0`; equal → no gate; **malformed `minSupportedVersion` → no gate** (FR-060) |
| UT-09 | `DeviceTier` | boundaries at `sdkInt 31` + 8 cores + `physicalRamSize 6144` MB (A) and `sdkInt 26` + `physicalRamSize 3072` MB (B), each probed either side (`03` §7.2, `07` §7); `tierFloor` only lowers; the watchdog demotes at >25 % janky frames in a 120-frame window × 2 strikes and never promotes |
| UT-10 | `searchTokens` builder | the same phrase tokenises across all three scripts; `ئے` as `U+0626 U+06D2` and precomposed `U+06D3` yield the **same** token; i'raab stripped before tokenising; 120-token cap |
| UT-11 | `AppFailure` mapper and `AppLanguage` | every Firebase code maps to a taxonomy entry; `permission-denied` for a non-approved user routes to `LFS`, never an error panel (FR-116); `intlLocale` for `urLatn` is `en_IN`; direction LTR for `urLatn`, RTL for `ur`; `code` matches the `users.localePref` enum exactly |

## 6. `WT-` widget tests and `GT-` goldens

Every screen asserts its five mandatory states (`02-SPECIFICATION.md` §0.2) at least once, pumped in
all three locales, with `firestoreProvider` overridden by `FakeFirebaseFirestore()` and
`firebaseAuthProvider` by `MockFirebaseAuth`. Recurring assertions: no bare `CircularProgressIndicator`
in the tree; an error never blanks loaded content; the offline chip appears when
`metadata.isFromCache`; `LFS` opens without changing `GoRouter`'s location (FR-115); no gated row is hidden (FR-260).

Goldens: **5–8 maximum**, primitives only (`06-DESIGN-SYSTEM.md`) — the surface ladder with hairline
and edge light, the Latin type scale, the Urdu scale at the probed Nastaliq ratio, the status colour map, the `SanadFrame`, the locked-row treatment.

```dart
// test/flutter_test_config.dart
Future<void> testExecutable(FutureOr<void> Function() run) => AlchemistConfig.runWithConfig(
  config: AlchemistConfig(theme: agqDarkTheme,
    platformGoldensConfig: PlatformGoldensConfig(enabled: !Platform.environment.containsKey('CI')),
    ciGoldensConfig: const CiGoldensConfig(enabled: true)),   // test font ⇒ identical on every OS
  run: run);
```

Two consequences. CI goldens render text in the blocky test font, so they verify layout, spacing and
colour and **can never verify Nastaliq shaping** — ye-hamza, i'raab and `U+FDFA` are provable only on
a device, by eye (§9.5). And golden fixtures use neutral placeholders: no Noha lyric and no name of
Allah, the Prophet ﷺ or the Ahlulbayt (a.s.) is ever rendered as blocks (contract §7).

## 7. `E2E-` — end-to-end scenario matrix

`A` = automated in `integration_test` against the emulators; `M` = manual on the device matrix.

| ID | Scenario | Must prove | Refs | Mode |
|---|---|---|---|---|
| E2E-01 | **First launch, no network** (airplane mode from install) | Splash 1400–1800 ms, no network block, `assets/seed/seed_v1.json` renders About + committee + 10 nohas, no error state | FR-038, 061, 062 | A+M |
| E2E-02 | **Onboarding + language** — choose each of the three scripts on `LNG` | Applies immediately and visibly; survives cold restart and sign-out; `ur_Latn` renders **LTR** | FR-020..026, 065, 066, 069 | A+M |
| E2E-03 | **Registration** — full form, then a second account reusing the phone, then the email | One application per uid; both duplicates refused in plain language; no orphan Auth account without `users/{uid}` | FR-083..087, 013 | A+M |
| E2E-04 | **OTP** — 5 wrong codes, resend before/after 60 s, expiry at 10 min, then the correct code | Lockout, live cooldown, `deadline-exceeded`, auto-submit on the sixth digit, paste fills all six | FR-090..096 | A+M |
| E2E-05 | **Notification permission** — reach `NPM`, tap *Not now*, later grant from `SET` | The OS dialog fires **only** from *Allow notifications*; a consent record is written either way; `NPM` never re-appears; permanent denial deep-links to settings | FR-041, 070..073 | M |
| E2E-06 | **Pending browsing** — 10 minutes in Nohas and Gallery as `applicationPending` | Search, Urdu⇄Roman cross-fade reader, favourites, album viewer and the YouTube hand-off all work; nothing reads as degraded | FR-004, 160..164, 170..175, 180..186 | A+M |
| E2E-07 | **Pending locks** — tap Majalis, Announcements, Donation, Committee | `LFS` opens each time; the tab does not change; no route is pushed; the words *denied/forbidden/error/restricted* appear nowhere; every `MOR` row stays visible | FR-005, 114..117, 260 | A+M |
| E2E-08 | **Pending issues no gated query** — read the emulator request log while on `HOM` | Zero reads attempted against `events` or `announcements`, and zero reads against `committee`, `config/donation`, `config/calendar`; zero `permission-denied` — the client must not try and fail | FR-037, FR-133 | A |
| E2E-09 | **Approval → immediate access** (flagship): admin approves from a second session, member app foregrounded | UI unlocks in **≤ 10 s**, measured; no sign-out, no restart, no hour's wait; rules-side access is correct *before* the token refreshes; the reveal plays **once, ever**, with no confetti, sound or badge | FR-006..009, 118..121, C7 | A+M |
| E2E-10 | **Approval while backgrounded** | Push arrives; the reveal plays once on next foreground and never replays on a later cold start | FR-120 | M |
| E2E-11 | **Rejection → re-apply** | `APS` renders `remarks` verbatim inside `FSI…PDI`; **Re-apply** pre-fills from `applications/{uid}.formData`; a resubmission inside 24 h is throttled; re-approval reaches the full app | FR-110..113, 087 | A+M |
| E2E-12 | **Admin CRUD, every type** — create/edit/publish/unpublish/delete for `events`, `announcements`, `nohas`+`nohaBodies`, `gallery_albums`+`items`, `committee`, `config/donation`, `config/app` | Drafts invisible to members; publish fires exactly one fan-out; every write is shape-valid; uploads respect size and MIME caps; `updatedBy` is the caller | ADE ADN ADO ADG ADC ADD ADB, FR-195 | A+M |
| E2E-13 | **Admin roles** | Promote a second admin; self-demotion blocked; demotion below two admins blocked with the exact message; a demoted admin loses `/admin/**` within 10 s | I1–I6, FR-252 | A+M |
| E2E-14 | **Account deletion cascade** | Recent-auth challenge; every document, index and Storage object plus the Auth user gone; the same phone and email can register again; the public web deletion URL works | FR-250..255, A3 | A+M |
| E2E-15 | **Force-update gate** | Raising `config/app.minSupportedVersion` blocks every route; not dismissible by back, scrim or close; a malformed or unreadable value does **not** gate | FR-058..060 | A+M |
| E2E-16 | **Offline lifecycle** | Warm cache → airplane mode: read Nohas and Gallery, toggle a favourite (queued, `hasPendingWrites` chip), reconnect → sync; stale content marked, never blanked | FR-036..040, 161 | M |
| E2E-17 | **Push tap-through** | From **terminated** and from **backgrounded**, an event and an announcement each route to the right detail; the `NTC` entry exists even when the OS notification was suppressed | FR-044, 045, 240 | M |
| E2E-18 | **Calendar edges** | Two events on one Gregorian date in different Hijri days; a `crossesMidnight` 23:00→04:00 programme; Muharram mode engaging and only *removing* things; a device clock set 3 days wrong changes nothing | FR-047..050, 140..142 | M |
| E2E-19 | **Donation compliance** | Static QR asset + copyable UPI ID only; no `upi://` link, no SDK, no WebView; nothing unlocks; *Buy/Purchase/Membership fee/Subscription* appear nowhere; QR **not mirrored** in `ur`; share sheet, never a device write | FR-200..205 | M |
| E2E-20 | **Committee contact** | WhatsApp probed via the `whatsapp://` scheme (button hidden when absent, never broken); `tel:` built with `Uri(scheme:'tel', path:)`; `share_plus` given a non-zero `sharePositionOrigin` on iOS | FR-210..213 | M |

E2E-09 is instrumented, not eyeballed: record `DateTime.now()` when `decideApplication` returns and
again on the first frame in which the lock glyph is absent; assert the delta < 10 000 ms; run three
times, report the worst.

## 8. Device matrix

| ID | Device | API | Panel | Renderer | Tier | Exists to catch |
|---|---|---|---|---|---|---|
| **D1** | Real sub-₹10,000 Android (Redmi A-series / Galaxy M0x class, 4 GB) | 34/35 | 720×1600 | Impeller **Vulkan** + a forced **GLES** pass | **C** | The truth about jank, RSS, cold start, image decode and Nastaliq at 720p. **The release oracle — no build ships unprofiled on it** |
| **D2** | Real mid-range Android (SD 4 Gen 2 / Dimensity 6300, 8 GB) | **36** | 1080×2400 | Vulkan | A/B | `targetSdk 36` runtime behaviour, predictive back, photo picker, notification channels |
| **D3** | Emulator x86_64 | **24** | 720×1280 | Impeller **GLES** | C | `minSdk` boot and smoke only — install-time permissions, no `POST_NOTIFICATIONS` |
| **D4** | Emulator | **29** | 1080×1920 | Vulkan-default boundary | B | The exact API where Vulkan becomes default; Y-flip regressions on either side |
| **D5** | Emulator | **33** | 1080×2340 | Vulkan | B | `POST_NOTIFICATIONS` dialog and the never-re-prompt path after refusal |
| **D6** | iPhone (SE 3rd gen / 11 class), iOS 26 | — | 750×1334 | **Metal** | A | Metal-only defects, the `share_plus` `sharePositionOrigin` crash, iOS diacritic substitution (#54529), safe area under Nastaliq |
| **D7** | iOS Simulator 15.0 | — | — | Metal | A | The declared deployment target still launches |

Forcing the GLES path on a Vulkan-capable device — mandatory for the shader pass (C12):

```xml
<!-- android/app/src/dev/AndroidManifest.xml — dev flavor only, never prod -->
<meta-data android:name="io.flutter.embedding.android.ImpellerBackend" android:value="opengles" />
```

Confirm the backend from the device log (`Using the Impeller rendering backend (OpenGLES)`) before the
pass counts — the meta-data key is **unverified** against the 3.44 engine (`16-RESEARCH-FINDINGS.md`
§B). A silent fall-through to Vulkan makes this gate pass while the Y-flip bug ships.

Under GLES each custom `FragmentProgram` is re-checked for its Y-flip guard
(`#ifdef IMPELLER_TARGET_OPENGLES { uv.y = 1.0 - uv.y; }`): the Alam sheen, grain+vignette and crimson
bloom are screenshotted on D1-Vulkan and D1-GLES and compared — a vertically mirrored sheen is the
signature failure.

## 9. `L10N-` — trilingual audit

### 9.1 Coverage grid

**47 screens** (`02-SPECIFICATION.md` §0.1: 35 member-facing + 12 admin) × **3 locales** = **141
screen-locale passes**, each recorded pass/fail in the release record. A screen passes only when *all*
hold: nothing clipped or overlapping; no Latin string surviving in `ur`/`ur_Latn`; no `ur_Latn` string
rendered RTL; every date, time, phone and UPI ID isolated and in Latin digits; Nastaliq ≥ 20 sp for
body and verse with Naskh for anything under 16 sp; no `TextOverflow.ellipsis` anywhere.

### 9.2 Pseudo-locale — the single highest-value l10n test

`l10n/app_qps.arb` is **generated** from `app_en.arb` by `tool/l10n_audit.dart`: every value padded to
**+40 %** and wrapped in `«…»`, compiled into the dev flavor only. Walk all 47 screens — **anything
visible that is not inside `«»` is a hardcoded string**, a defect against prohibition #6, filed S2. The
padding simultaneously flushes out every fixed-width container. One further pass at +100 % runs on D1
before the closed-test upload.

### 9.3 RTL mirroring checklist

| Must mirror in `ur` | Must **NOT** mirror in `ur` |
|---|---|
| Back/forward arrows, disclosure chevrons | **The Alam** — never mirrored, recoloured or stretched |
| Drawer and sheet entry side | **The donation QR** — mirroring destroys it (explicit `Directionality.ltr`) |
| Steppers, progress, list stagger (`from: last`) | **Photographs** — `GAV`, committee portraits, event heroes |
| Card entry `dx: +28`, swipe-to-dismiss direction | Media transport controls and scrubbers |
| `TextAlign.start`, `EdgeInsetsDirectional` padding | Checkmarks, clocks, countdown digit order |
| Gallery `PageView` swipe direction | The image **inside** that `PageView` (FR-183) |

CI already fails the build on any `EdgeInsets.only(left:/right:)`, `Alignment.centerLeft/Right`,
`TextOverflow.ellipsis` or `TextAlign.justify` under `lib/` (`06-DESIGN-SYSTEM.md`).

### 9.4 Text scale

Every screen at **1.0 / 1.3 / 2.0** text scale, in all three locales, on **D1** — 720p is the worst
case because it has the least room. Pass = no clipping, no overflow stripes, no truncated honorific,
no unreachable action. Bottom-nav labels and the app-bar language switch break first at 200 % and are
checked specifically (FR-053, FR-032).

### 9.5 Urdu rendering probes — the fixture strings

Rendered in the shipped Gulzar face at 20 sp and 26 sp on **D1-Vulkan, D1-GLES, D2 and D6**, and
photographed for the release record. None of this is verifiable by a golden (§6).

| ID | Fixture | Code points | Correct means |
|---|---|---|---|
| L10N-U1 | i'raab / harakat | `U+064E` zabar, `U+064F` pesh, `U+0650` zer, `U+0651` tashdeed, `U+0652` jazm, `U+0670` khari zabar | Marks sit on the right base glyph, do not collide with the Nastaliq slope, and do **not** grow the line box |
| L10N-U2 | **ye-hamza, decomposed** | `U+0626` ئ + `U+06D2` ے — e.g. `ہوئے` = `U+06C1 U+0648 U+0626 U+06D2` | The hamza sits above the joined form and the barree ye keeps its final sweep. The most commonly broken Urdu combination there is |
| L10N-U3 | **ye-hamza, precomposed** | `U+06D3` ۓ | Identical shape to U2. **NFC does not compose `U+0626 U+06D2` into `U+06D3`**, so admin-entered content will contain both byte sequences: both must render, and `searchTokens` must fold them to one token (UT-10) |
| L10N-U4 | `ﷺ` | `U+FDFA` | Full ligature, on one line, never tofu, never truncated away by a `maxLines` fade (contract §7) |
| L10N-U5 | `ﷻ` and combining honorifics | `U+FDFB`, `U+0611` ALAYHE ASSALLAM ؑ, `U+0613` RADI ALLAHOU ANHU ؓ | Marks attach to the preceding name; the fallback chain to Noto Nastaliq Urdu / Noto Naskh Arabic covers anything Gulzar lacks |
| L10N-U6 | Urdu-specific letters | `U+0679` ٹ, `U+0688` ڈ, `U+0691` ڑ, `U+06BA` ں, `U+06BE` ھ, `U+06C1` ہ, `U+06C3` ۃ | Retroflex letters and do-chashmi he present and correctly joined — the fastest detector of a bad font subset |
| L10N-U7 | Joiners | `U+200C` ZWNJ, `U+200D` ZWJ | Preserved through Play Asset Pack delivery; a subset that drops them breaks compound words |
| L10N-U8 | Punctuation and digits | `U+06D4` ۔, `U+060C` ، and ASCII `0–9` | Urdu stop and comma render; **no** Extended Arabic-Indic digits (`U+06F0–06F9`) appear anywhere |
| L10N-U9 | Mixed run | `مجلس 8:00 PM +91 98765 43210` in `ur` | Latin and numeric runs isolated (`U+2066…U+2069`); the phone reads left-to-right in the right order and does not reorder when copied |
| L10N-U10 | Long verse | A real 6-line stanza with i'raab in `NHR` at 26 sp and 200 % scale | No clipping top or bottom (the runtime-measured natural `height` ratio, never below), no justification, no letter-spacing, even line boxes |

Also verified once per release: switching to `ur` **while offline**, before the Nastaliq asset pack has downloaded, degrades to Noto Naskh Arabic with a quiet notice and never blocks the switch.

## 10. `A11Y-` — accessibility pass

TalkBack on D1 and VoiceOver on D6 over five flows: register, OTP, pending home, noha reader, donation.
Every interactive element announces a label; Urdu labels carry the `ur` locale so the engine does not
read Urdu as Arabic (FR-054). Tap targets ≥ 48 dp / 44 pt, no gesture-only affordance (FR-057). No
information by colour alone — the lock glyph carries a label, status carries text (FR-055). With
**Remove animations** on, every transform, parallax, scrub and the ambient ember are zeroed while
cross-fades and colour remain, and the approval moment degrades to a 150 ms lock-glyph cross-fade
(FR-056, FR-121). Contrast is read off the tokens: `#C8102E` is 3.34:1 and is **never** text below 24 sp; `#E63946` (4.72:1) is the text red.

## 11. `PF-` — performance verification

| Metric (`TimelineSummary` key) | Tier A (D2) | Tier B | Tier C (**D1**, the gate) |
|---|---|---|---|
| `average_frame_build_time_millis` | ≤ 4 | ≤ 5 | **≤ 6** |
| `90th_percentile_frame_build_time_millis` | ≤ 8 | ≤ 10 | **≤ 12** |
| `99th_percentile_frame_build_time_millis` | ≤ 14 | ≤ 18 | **≤ 24** |
| `average_frame_rasterizer_time_millis` | ≤ 6 | ≤ 8 | **≤ 9** |
| `missed_frame_build_budget_count` | 0 | ≤ 1 % of `frame_count` | **≤ 2 %** |
| `worst_frame_build_time_millis` | ≤ 32 | ≤ 40 | **≤ 40 — zero frames > 40 ms while scrolling** |
| Cold start → first meaningful frame | ≤ 1.6 s | ≤ 2.0 s | **≤ 2.5 s** |
| Steady-state RSS | ≤ 250 MB | ≤ 250 MB | **≤ 250 MB** |
| Play download size (AAB, per-ABI) | — | — | **≤ 25 MB** |

Traces: `PF-01` Noha library fling (200 items) · `PF-02` gallery grid fling with images · `PF-03`
`MJL` cover-flow swipe · `PF-04` `MJD` scroll-scrubbed hero (the shader path) · `PF-05` splash → home
cold start · `PF-06` `en→ur→ur_Latn` switch round trip. Each is a `flutter drive --profile` run
writing `build/perf/<trace>.timeline_summary.json` via
`TimelineSummary.summarize(await driver.traceAction(…)).writeTimelineToFile(name, includeSummary: true)`.

**What CI can and cannot enforce.** A GitHub Actions Linux runner renders through a software GPU: its
raster numbers are meaningless and its build numbers are not comparable to a phone. CI therefore
enforces a **relative** gate only — `average_frame_build_time_millis` and
`missed_frame_build_budget_count` on the emulator against a committed baseline in
`test_driver/baselines/emulator.json`, failing on a **> 20 % regression**, absolute values ignored;
without a committed baseline the numbers rot within a fortnight. **Absolute targets are enforced by
hand on D1** in `--profile` before every release upload, the six summary JSONs archived under
`docs/perf/<version>/` beside `build/symbols/` — a release without them is not releasable. One
`--release` smoke of the signed AAB on D1 is mandatory: R8 breaks plugins debug builds never reveal.

## 12. Test data and reviewer accounts

Seeded by `tool/seed_dev.dart` against the emulator and a one-off Admin SDK script against prod:
`reviewer@…` (`approved`, `emailVerified`, never expires, **bypasses OTP** — both stores require
reusable credentials that survive 2FA); `reviewer.pending@…` (`status: 'pending'`, so the reviewer
sees the tiered state and does not report the lock as a bug, explained in the reviewer notes);
`admin1@…` + `admin2@…` (two admins must exist before launch or invariant I1 is unsatisfiable);
`member.rejected@…` with `remarks`. Content fixtures are **respectful placeholders** (client decision
#8): no invented Noha titles, and no religious name in a skeleton, golden or scramble animation.

## 13. Manual pre-release checklist

Run in order; every line is initialled and dated in the release record.

**Build** — `flutter analyze` zero issues · `dart format` clean · `tool/check_layers.dart`,
`tool/check_material_imports.dart` and `tool/check_tokens.dart` (token and banned-API greps) pass
**(from Day 1 — before then, the inline `ci.yml` grep is the only Material check)** · `flutter test`
green · rules and functions suites green · signed AAB builds with `--obfuscate --split-debug-info` ·
`build/symbols/` archived · AAB ≤ 25 MB · release build installed and smoke-tested on D1.

**Manifest** — merged `AndroidManifest.xml` audited: **zero** media permissions, no
`QUERY_ALL_PACKAGES`, `<queries>` present as a sibling of `<application>` for `https`, `tel`,
`mailto`, `geo`, `smsto` plus `com.whatsapp`, `usesCleartextTraffic="false"`, `allowBackup="false"`,
`compileSdk`/`targetSdk` 36, **`minSdk` 24**.

**Security** — deployed rules byte-identical to the repo · App Check ≥ 98 % verified requests for 7
consecutive days before enforcement is flipped · no secret in `--dart-define` ·
`firestore.rules.lockdown` present in the repo · billing alerts live at \$5 and \$20.

**Content** — `minSupportedVersion` correct for this build · `privacyPolicyUrl` and `deletionUrl`
resolve on the live host · the bundled QR asset matches `config/donation.upiId` · registration number and payee name shown on `DON` · seed JSON regenerated.

**Store** — Data safety answers match actual behaviour item by item · IARC complete, audience 18+ ·
financial features declared **none** · reviewer notes for both stores citing the tax-exempt-donation
carve-out and Guideline 3.2.2(iv) · both reviewer accounts verified from a fresh install · screenshots in all three languages.

**Quality** — 141 screen-locale passes recorded · pseudo-locale sweep clean · 200 % scale pass ·
L10N-U1…U10 photographed · six `PF-` summaries archived · E2E-01…E2E-20 signed off · zero open S0/S1.

## 14. Bug severity

| Sev | Definition | Examples | Response | Gate |
|---|---|---|---|---|
| **S0 Blocker** | Data exposure, authorization bypass, unrecoverable state, or unusable for everyone | A pending member reads `committee` or another member's `users` doc; a client writes `roles/**`; crash on launch; registration impossible; deletion fails to cascade | Stop work; fix and add the `RT-`/`FN-` test that would have caught it **in the same PR**; halt any rollout | Never ships |
| **S1 Critical** | A primary journey broken for a whole class of users, or a store policy violated | Approval takes an hour (C7 regression); OTP never arrives; `ur` unreadable at 720p; a `upi://` link on `DON`; a media permission in the merged manifest | Fix before release; regression test required | Never ships |
| **S2 Major** | Feature wrong or unusable but with a workaround; visible correctness defect | Wrong `localDayKey` on a cross-midnight event; a hardcoded string found by the pseudo-locale build; favourites not syncing after reconnect; overflow at 200 % | Fix before release unless the client accepts it in writing | ≤ 3 open, each owned |
| **S3 Minor** | Cosmetic or edge-case defect not affecting comprehension | 1–2 dp misalignment; a stagger 40 ms late; a weak empty-state line | Next release | None |
| **S4 Trivial** | Copy polish, internal naming, a `TODO` that must become a docs entry | Wording, log noise | Backlog | None |

Anything touching **member PII, the `admin` role, the donation UPI ID, or Noha lyrics integrity is S0
or S1 by default** — the four assets in `05-SECURITY.md` §1.1 with no cheap recovery. Severity is assigned by consequence, never by how hard the fix looks.

## Open questions

1. **No Node test runner is named anywhere.** `15-AI-EXECUTION-CONTRACT.md` §4 lists Dart dev
   dependencies only, yet `test/rules/` and `functions/` need one. *Recommendation:* add a §4b for Node
   dev dependencies and adopt **Vitest** — v5 of the rules library is ESM-first and Vitest needs no
   transpile step on Node 22. Decide before the first rules test is written.
2. **`missed_frame_rasterizer_budget_count` has no CI home** — the best predictor of perceived jank is
   exactly the number a software-rendered runner cannot produce. *Recommendation:* keep it a D1-manual
   gate (§11); revisit only if a self-hosted runner with a real device exists. Do not fake it.
3. **iOS 15.0 is the declared deployment target but no iOS 15 hardware exists here** — D7 is a
   simulator and does not exercise Metal on A-series silicon of that vintage. *Recommendation:* accept
   for Phase 1, disclose the gap in the release record, raise the target to 16.0 if no iOS 15 installs
   appear in the first 60 days.
