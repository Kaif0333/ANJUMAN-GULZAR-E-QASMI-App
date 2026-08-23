# 02 — Functional Specification

> **Status:** Authoritative for behaviour. This document defines *what every screen does, for whom,
> in every state*. It sits at **authority level 3** in `15-AI-EXECUTION-CONTRACT.md` §1: it is
> outranked only by the client's Phase 1 requirements and by `16-RESEARCH-FINDINGS.md`, and it
> outranks `04-DATA-MODEL.md` / `05-SECURITY.md` on *behaviour* while those two own *shape and
> access*. Field names, collection names and function names used here are the canonical ones; if a
> name here is not in `04-DATA-MODEL.md`, that is a defect in one of the two documents and must be
> reconciled before code is written — never by inventing a third name. Every requirement carries an
> ID (`FR-nnn`); every screen **section** carries numbered acceptance criteria (`AC-CODE-n`); a
> sub-screen shares its parent section's prefix (`GAI`/`GAV` under `AC-GAL-*`, `AND` under
> `AC-ANL-*`). Tests in `09-QA-TEST-PLAN.md` and edge cases in `10-EDGE-CASES.md` reference these IDs
> directly.

---

## 0. Conventions

### 0.1 Screen codes and routes

`go_router` paths. The five-tab shell is a `StatefulShellRoute.indexedStack`; everything else is a
push onto the root navigator unless marked *(sheet)*.

| Code | Screen | Route | Shell tab |
|---|---|---|---|
| `SPL` | Splash | `/` (transient) | — |
| `WEL` | Welcome | `/welcome` | — |
| `LNG` | Language chooser | `/welcome/language` | — |
| `ONB` | Onboarding (3 slides) | `/welcome/onboarding` | — |
| `NPM` | Notification permission | `/permissions/notifications` | — |
| `REG` | Register (enrollment) | `/register` | — |
| `OTP` | OTP verification | `/register/verify` | — |
| `LOG` | Login | `/login` | — |
| `FPW` | Forgot password | `/login/forgot` | — |
| `APS` | Application status | `/status` | — |
| `LFS` | Locked-feature sheet | *(sheet)* | any |
| `HOM` | Home | `/home` | 1 |
| `MJL` | Majlis & events list | `/majalis` | 2 |
| `MJD` | Majlis detail | `/majalis/:eventId` | 2 |
| `NHL` | Noha library | `/nohas` | 3 |
| `NHR` | Noha reader | `/nohas/:nohaId` | 3 |
| `GAL` | Gallery albums | `/gallery` | 4 |
| `GAI` | Album items grid | `/gallery/:albumId` | 4 |
| `GAV` | Gallery viewer | `/gallery/:albumId/:itemId` | 4 (fullscreen) |
| `YTL` | YouTube list | `/videos` | 4 |
| `ANL` | Announcements list | `/announcements` | 5 |
| `AND` | Announcement detail | `/announcements/:id` | 5 |
| `DON` | Donation | `/donate` | 5 |
| `CMT` | Committee | `/committee` | 5 |
| `ABT` | About | `/about` | 5 |
| `SET` | Settings | `/settings` | 5 |
| `PRF` | Profile | `/profile` | 5 |
| ~~`EPF`~~ | ~~Edit profile~~ | — | **Withdrawn 2026-08-15.** Editing is inline on `PRF`; see §5.13 |
| `NTC` | Notifications centre | `/notifications` | 5 |
| `DEL` | Account deletion | `/settings/delete-account` | 5 |
| `MOR` | More (tab root) | `/more` | 5 |
| `SRC` | Global search | `/search` | overlay route |
| `FUG` | Force-update gate | `/update` *(blocking)* | — |
| `LGP` | Privacy notice | `/legal/privacy` | — |
| `LGN` | Legal notices and licences | `/legal/notice` | — |
| `ADH` | Admin dashboard | `/admin` | — |
| `ADA` | Applications review | `/admin/applications`, `/admin/applications/:uid` | — |
| `ADM` | Members directory | `/admin/members`, `/admin/members/:uid` | — |
| `ADE` | Events CRUD | `/admin/events`, `/admin/events/:id` | — |
| `ADN` | Announcements CRUD | `/admin/announcements`, `/admin/announcements/:id` | — |
| `ADO` | Nohas CRUD | `/admin/nohas`, `/admin/nohas/:id` | — |
| `ADG` | Gallery CRUD | `/admin/gallery`, `/admin/gallery/:albumId` | — |
| `ADC` | Committee CRUD | `/admin/committee`, `/admin/committee/:id` | — |
| `ADD` | Donation config | `/admin/donation` | — |
| `ADB` | App config / About editor | `/admin/config` | — |
| `ADX` | Broadcast composer | `/admin/broadcast` | — |
| `ADL` | Admin roles | `/admin/roles` | — |

**47 screens — 35 member-facing, 12 admin.** The count is restated in exactly three places outside
this table (`09-QA-TEST-PLAN.md`, `README.md`, `CHANGELOG.md`) and must not be restated in a fourth.

**Cross-cutting AC prefixes** (not screens): `AC-FRM-*` the registration form (§10) · `AC-SHR-*`
sharing (§11) · `AC-DPL-*` deep links (§12.1).

### 0.2 The five mandatory states

Every screen specification below names all five. These are the *defaults*; a screen section only
restates a state when it deviates.

| State | Default treatment |
|---|---|
| **Loading** | `skeletonizer` **pulse** (never shimmer — shimmer reads commercial), matching the real layout's geometry. Never a bare `CircularProgressIndicator`. Skeletons never stand in for religious names or Noha lyrics (`15-AI-EXECUTION-CONTRACT.md` §7). Max 400 ms before skeleton appears (avoid flash on warm cache). |
| **Empty** | Centred `Broken`-style icon at 32 dp in `fgTertiary #8E8886`, one heading line, one explanatory line, and — only where an action exists — one text button. Never an illustration, never an exclamation mark. |
| **Error** | Inline panel on `surface2 #141415` with `hairline`: icon, one-line cause from the error taxonomy (§2.7), **Retry** button. Content already on screen is **kept** and marked stale; an error never blanks loaded content. |
| **Offline** | If cached data exists → render it plus a persistent `Showing saved content` chip in the app bar region (`fgTertiary`, no colour alarm). If no cached data exists → the offline empty state: `You are offline. This will load when you reconnect.` plus **Retry**. Writes queue via Firestore persistence and show a `Will sync when online` chip (`hasPendingWrites`). |
| **RTL** | Whole subtree mirrors under `Directionality.rtl`. All padding is `EdgeInsetsDirectional`, all alignment `AlignmentDirectional`, all text `TextAlign.start`. **Do not mirror:** the Alam, the donation QR, photographs, media transport controls, checkmarks, clocks (`16-RESEARCH-FINDINGS.md` §E). Each is wrapped in an explicit `Directionality(textDirection: TextDirection.ltr)`. List staggers reverse (`from: last`), cards enter from `dx: +28`. |

### 0.3 Terminology

- **Verified** — Firebase Auth `emailVerified == true`, achieved only via `verifyOtp`.
- **Open content** — `nohas/**`, `nohaBodies/**`, `gallery_albums/**` (including `items`) and
  `config/app`. Readable by any **verified** account regardless of approval.
- **Gated content** — everything else. Requires `users/{uid}.status == 'approved'`, enforced by
  `roles/{uid}.approved` in Security Rules.
- **Community day** — the venue-local day beginning at **04:00**, stored denormalized as
  `localDayKey` (`YYYY-MM-DD`). This is what makes a 20:00–23:00 majlis still count as "today" at
  22:30, and files an all-night Shab-e-Ashur programme under the correct evening.
- **Localised string** — a `{en, ur, urLatn}` map. Resolution is always via the fallback chain
  `en→urLatn→ur`, `ur→urLatn→en`, `urLatn→en→ur`. Never render an empty string; never render the raw
  map key. Field name is `urLatn` — no hyphen, no underscore, no `ur_Latn` in Firestore.

---

## 1. Access model and auth state machine

### 1.1 States

```
unauthenticated ──register──▶ otpPending ──verifyOtp──▶ applicationPending
       ▲                          │                          │
       │                          │ signOut                   ├──approve──▶ approved
       └──────────signOut─────────┴───────────────────────────┤
                                                              └──reject───▶ rejected ──reapply──▶ applicationPending
```

| App state | Precise condition | Sees |
|---|---|---|
| `unauthenticated` | `FirebaseAuth.currentUser == null` | `SPL`, `WEL`, `LNG`, `ONB`, `REG`, `LOG`, `FPW`, `FUG` |
| `otpPending` | signed in **and** (`emailVerified == false` **or** `users/{uid}` missing) | `OTP` only, plus `FUG` and sign-out |
| `applicationPending` | verified **and** `users/{uid}.status == 'pending'` | Full app shell. **Nohas, Gallery, Videos, About, Settings, Profile, Notifications fully usable.** Everything else → `LFS` |
| `rejected` | verified **and** `status == 'rejected'` | Identical to `applicationPending`, except `APS` shows the rejection reason and a **Re-apply** action |
| `approved` | verified **and** `status == 'approved'` | Everything except `/admin/**` |
| `admin` | `approved` **and** ID-token claim `admin == true` | Everything, plus `/admin/**` |

**FR-001** The app derives its auth state from exactly three inputs: the `FirebaseAuth`
`authStateChanges()` + `idTokenChanges()` streams, the `users/{uid}` document snapshot, and the ID
token's `admin` claim. No other source may influence routing.

**FR-002** `users/{uid}.status` is the single source of truth for approval in the **UI**;
`roles/{uid}.approved` is the single source of truth for approval in **Security Rules**. Both are
written only by `decideApplication`. A client write to either is denied by rules.

**FR-003** The router redirect guard runs on every navigation and on every auth-state emission. Its
decision table is exhaustive and total — there is no "fall through to home":

| Current state | Target route class | Result |
|---|---|---|
| any | `FUG` required (§2.9) | force `/update`, block all other routes |
| `unauthenticated` | onboarding/auth route | allow |
| `unauthenticated` | anything else | redirect to `/welcome` (first run) or `/login` |
| `otpPending` | `/register/verify` | allow |
| `otpPending` | `/legal/**` | allow — the DPDP Rule 3 notice stays reachable in every state |
| `otpPending` | anything else | redirect to `/register/verify` |
| `applicationPending` / `rejected` | open-content route, `/home`, `/status`, `/more/**` non-gated | allow |
| `applicationPending` / `rejected` | gated route | **do not navigate**; open `LFS` over the current route |
| `approved` | `/admin/**` | redirect to `/home` and show a toast (`E-PERM`) |
| `admin` | anything | allow |

**FR-004** A user in `applicationPending` or `rejected` **enters the real app shell**. There is no
holding page, no full-screen wall, and no route that reads as an error. This is a first-class
browsing state.

**FR-005** Gated destinations remain **visible** in the navigation with a `Broken`-style lock glyph
at 20 dp in `fgTertiary`, never hidden. Tapping one opens `LFS` and **does not change the selected
tab or push a route**.

### 1.2 Claim propagation (the one-hour trap)

**FR-006** Every server-side authorization change (`verifyOtp`, `decideApplication`, `setAdminRole`)
must, in the same transaction batch: (a) write the custom claim, (b) write `roles/{uid}`, and (c)
write `users/{uid}/private/meta.refreshTime = FieldValue.serverTimestamp()`.

**FR-007** The client holds a `snapshots()` listener on `users/{uid}/private/meta` for the whole
authenticated session. On any change to `refreshTime` it calls
`FirebaseAuth.instance.currentUser!.getIdToken(true)` and republishes the auth state.

**FR-008** Round-trip from admin decision to the member's UI unlocking must be **≤ 10 s** with the
app foregrounded and online. It must never require a sign-out, an app restart, or an hour's wait.

**FR-009** Security Rules read `roles/{uid}` (not the claim) for `approved`, so authorization is
correct **immediately** even if the member's device never refreshes its token.

**FR-010** The client never authorizes from a client-writable field. `if (isAdmin)` in Dart is a UI
convenience only; the server refuses the operation regardless.

### 1.3 Session and sign-out

**FR-011** Sessions persist across restarts (Firebase default). There is no idle timeout in Phase 1.

**FR-012** Sign-out clears: the FCM token document `users/{uid}/tokens/{token}`, all Riverpod
providers, and the in-memory notification badge. It **retains** the `localePref` and
`onboardingSeen` flags in `shared_preferences` so the returning user is not re-onboarded.

**FR-013** If `users/{uid}` is missing while signed in and verified (an interrupted registration),
the app routes to `REG` pre-filled from Auth (`email`, `displayName` if present) and treats the
submission as a first submission.

**FR-014** If the Auth account is disabled or deleted server-side, the next token refresh throws
`user-disabled` / `user-token-expired`; the app signs out silently and shows `LOG` with
`Your account is no longer active. Please contact the committee.` (`E-AUTH-DISABLED`).

---

## 2. Global systems

### 2.1 Localisation and script switching

**FR-020** Three locales ship: `en`, `ur` (RTL), `ur_Latn` (LTR). `supportedLocales` lists **`en`
first** so a Hindi-speaking device falls back to English, not Urdu script.

**FR-021** A custom `WidgetsLocalizations` delegate returning `TextDirection.ltr` for `ur_Latn` is
registered **before** `GlobalWidgetsLocalizations.delegate` (first supporting delegate wins). A
`RemapLocale` shim maps `ur_Latn → en_IN` for Material, Cupertino and `intl`, because **CLDR has no
`ur_Latn` data and `DateFormat('…','ur_Latn')` throws**.

**FR-022** A language switch is present in the app bar of **every** screen, including `WEL`, `REG`,
`OTP`, `LOG` and the admin portal. It is an icon button showing the current script's own glyph
(`A` / `ا` / `R`) that opens a three-row menu; each row is set in its own typeface and direction.

**FR-023** Switching language: writes `shared_preferences['localePref']` immediately, rebuilds the
app, and — if authenticated — writes `users/{uid}.localePref` fire-and-forget. A failed Firestore
write never blocks or reverts the UI change.

**FR-024** Every user-facing string lives in an ARB file. A **pseudo-locale build** (`app_qps.arb`,
40 % longer, bracketed) is the acceptance test: any glyph on screen not wrapped in `«»` is a
hardcoded string and a defect.

**FR-025** In `ur_Latn` ARB files only `=0` / `=1` / `other` plural cases are used — never
`one`/`few`/`many`.

**FR-026** **Latin digits (0–9) everywhere**, in all three locales. A `toAsciiDigits()` helper runs
before every URI, `tel:`, query, search key and Firestore write.

**FR-027** Bidi isolation uses **isolates** (U+2066 LRI / U+2067 RLI / U+2068 FSI / U+2069 PDI) via
our own helper — never `intl`'s `BidiFormatter.wrapWithUnicode`, which emits deprecated Unicode-6.2
embeddings. Isolate: Latin runs inside Urdu, phone numbers (with an LRM before a leading `+`), URLs,
time ranges, UPI IDs, and any user-supplied string of unknown script (`FSI`).

**FR-028** Bidi control characters are **never persisted**. They are applied at the render boundary
only, and `strip()` runs before any `Uri.parse`, document ID, search token or Firestore write.

**FR-029** Typography: **Gulzar** (Nastaliq) for Urdu verse, titles and body at ≥ 16 sp and for
Roman-Urdu verse; **Noto Naskh Arabic** for Urdu UI chrome below 16 sp; **Inter Variable** for Latin
UI chrome and every numeral (`tnum`); `Noto Nastaliq Urdu` as `fontFamilyFallback`.
The natural line-height ratio is **measured at runtime** via
`TextPainter.preferredLineHeight / fontSize` and `TextStyle.height` is never set below it. Nastaliq
never appears in `ListTile`, `Chip`, `Tab`, `AppBar.title` or button labels, never receives
`letterSpacing`, never receives `TextOverflow.ellipsis` (use `TextOverflow.fade` + `maxLines`), and
never `TextAlign.justify`.
*(Note: this supersedes the Inter / Source Serif 4 pairing in
`design-research/00-MASTER-DESIGN-BRIEF.md` — Source Serif 4 does not ship, and Inter survives only
as the Latin UI and numeral face. `16-RESEARCH-FINDINGS.md` §E is the higher authority for the Urdu
faces; `06-DESIGN-SYSTEM.md` §9.1 carries the reconciled four-family table and the delivery split.)*

### 2.2 Navigation

**FR-030** Bottom navigation, five tabs, in this order: **Home · Majalis · Nohas · Gallery · More**.
Nohas and Gallery hold permanent slots because they are the two destinations every signed-in member
can always use.

**FR-031** Exactly **one** `BackdropFilter` exists in the product and it is the bottom navigation
bar, downsampled, inside a `ClipRRect`. On performance tier C it is replaced by a flat
`#171717 @ 92 %` scrim.

**FR-032** Tab labels always show (never icon-only) because much of the audience is older; labels are
Naskh at 12–14 sp. Tap targets are ≥ 48 dp.

**FR-033** Detail, filters and actions are **bottom-sheet-first** where the content fits in ≤ 60 % of
the viewport; only genuine destinations push a route.

**FR-034** Android hardware back: pops the current route; at a tab root it switches to the Home tab;
at Home it shows a `Press back again to exit` snackbar with a 2 s window. Back never signs the user
out and never re-enters onboarding.

**FR-035** Route transitions come from the `animations` package: `OpenContainer` for card→detail,
`SharedAxisTransition` for drill-downs, `FadeThroughTransition` for tab switches. Defaults **must**
be overridden (`closedColor #171717`, `openColor #0B0B0B`, `middleColor #121212`, all elevations 0)
or the transition flashes white.

### 2.3 Offline behaviour

**FR-036** Firestore persistence is enabled with `CACHE_SIZE_UNLIMITED` at startup, before any query.

**FR-037** **Cache warming is deliberate and tier-scoped.** On reaching the shell the app issues,
once per cold start (and at most once per 6 h, `cacheWarmedAt`), limited primer queries **for the
tier the account is actually in**. Every verified account warms: `config/app`, 200 `nohas` by
`sortOrder`, 24 `gallery_albums` by `createdAt` (+ the first album's 30 `items`), and that member's
own documents (`users/{uid}`, `private/meta`, 200 `favorites`). An `approved` account **additionally**
warms: 30 `events` (`status in ['published','cancelled']`, `startAt >= now`, `orderBy startAt`), 20
`announcements` (`status == 'published'`, `orderBy publishedAt desc`), 40 `committee`
(`status == 'published'`, `orderBy sortOrder`), `config/donation` and `config/calendar`. A
non-approved account issues **none** of the tier-2 queries — not even a failing one. Offline queries
return **only** cached documents, so a collection never queried while online is empty offline.

**FR-038** A **bundled seed** at `assets/seed/seed_v1.json` (About text, committee list, 10 nohas, the
donation instructions, three onboarding strings) renders on a first launch with no network, marked
with the `Showing saved content` chip. It is never written to Firestore and is superseded by the
first successful live read.

**FR-039** Every stream-backed widget reads `snapshot.metadata.isFromCache` and
`hasPendingWrites` and surfaces them honestly. Stale content is shown, not hidden.

**FR-040** `connectivity_plus` drives only the *chip*, never authorization or retry logic. A
connection that exists but cannot reach Firebase is still treated as offline by the query result,
not by the connectivity plugin.

### 2.4 Notifications

**FR-041** The `POST_NOTIFICATIONS` runtime dialog is requested **only** at `NPM` (after successful
OTP verification) or from Settings — never at first launch. After a refusal Android never shows the
dialog again, so Settings deep-links to the system app-settings page instead.

**FR-042** On permission grant, and on cold start **at most once per 24 h** (guarded in
`shared_preferences` — never on every launch), the app upserts `users/{uid}/tokens/{token}` with
`createdAt` (server), `lastSeenAt` (server), `platform` (`android`/`ios`), `appVersion`. Multi-device
is supported; `scheduledJanitor` (`04 §11`) deletes tokens whose `lastSeenAt` is older than 270 days.

**FR-043** Notification categories are Android channels — `majlis_reminders`, `announcements`,
`application_updates`, `broadcasts` — and are **not** the same set as the five consent purposes
(§4.1); only `push_notifications` is a consent purpose. `application_updates` is non-optional while
the user is `pending` or `rejected` (it is transactional, not marketing).

**FR-044** Every notification carries a data payload `{type, refId}`; `type ∈ {event, announcement,
application, system}`. The Android channel is a separate axis (`majlis_reminders`, `announcements`,
`application_updates`, `broadcasts`): a broadcast is a published announcement, so it carries
`type: 'announcement'` on the `broadcasts` channel. Tapping routes to the matching screen from both
**backgrounded** and **terminated** states. If the target is gated and the user is not approved, the
app lands on `HOM` and opens `LFS`.

**FR-045** Every push also writes `users/{uid}/notifications/{id}` so `NTC` is complete even for
devices that had notifications disabled.

### 2.5 Search

The `SRC` screen is specified in §8; the tokenisation and matching algorithm in §9.

### 2.6 Time, calendar and Muharram mode

**FR-046** All timestamps are stored UTC. Display uses the **venue** timezone (`tzId`) with the label
`8:00 PM IST`; the viewer's local time appears as an optional secondary line only when
`tzId` differs from the device zone. Times are never silently converted.

**FR-047** "Today" always means the **community day** (`localDayKey`, 04:00 venue-local boundary),
never `DateTime.now()`. Device clocks on budget Android are frequently wrong; ordering, "is it live"
and expiry are computed from server time plus a measured offset, never from the raw device clock.

**FR-048** Hijri: `events.hijri.source == 'admin'` renders the date plainly; `'calculated'` renders
it with a trailing `approx.` marker in `fgTertiary`. `config/calendar.hijriOffsetDays` (−2…+2)
applies to every calculated date app-wide. `hijri.label` (e.g. `Shab-e-Ashur`, `Chehlum`) is shown
above the numeric date when present, because the label is what people search for.

**FR-049** **Azadari season** is `config/calendar.seasonStart … seasonEnd` (1 Muharram → 8
Rabi-ul-Awwal). Inside it, `HOM` promotes the day-by-day schedule above everything except the
application status card.

**FR-050** **Muharram mode** engages automatically for Hijri 1–10 Muharram. It only *removes*:
accent desaturates `#E63946 → #B9A7A9`, the single ambient loop halves its amplitude, decorative
motion is capped at the `quick` (180 ms) token, non-majlis announcement banners do not render, and
`HOM` opens directly on the schedule. Nothing is added, nothing flashes, no festive copy exists
anywhere in the product at any time.

### 2.7 Error taxonomy

Every failure resolves to one of these before reaching the UI. The message column is the English ARB
value; `ur` and `urLatn` are translations of the same key.

| Code | Trigger | User-facing message | Recovery |
|---|---|---|---|
| `E-NET` | `unavailable`, `deadline-exceeded`, socket failure | `Could not reach the server. Check your connection.` | Retry button |
| `E-PERM` | `permission-denied` from Firestore/Storage | *(non-approved)* `This is available after your membership is approved.` | Opens `LFS` **when the user is not approved**; for an `approved` member a permission error is a bug and resolves to **`E-SRV`** (FR-116) |
| `E-AUTH` | `unauthenticated`, expired token | `Please sign in again.` | Sign out → `LOG` |
| `E-AUTH-DISABLED` | `user-disabled` | `Your account is no longer active. Please contact the committee.` | Sign out |
| `E-VAL` | client or server field validation | field-specific (see §10) | Focus the field |
| `E-RATE` | `resource-exhausted`, OTP/reset throttles | `Too many attempts. Try again in {n} minutes.` | Countdown, button disabled |
| `E-APPCHECK` | App Check rejection | `This device could not be verified. Reinstall from Google Play.` | Link to store |
| `E-SRV` | `internal`, unhandled | `Something went wrong on our side. Please try again.` | Retry + `Report a problem` |
| `E-VER` | version below `minSupportedVersion` | see `FUG` | Store link |

**FR-051** A raw Firebase exception string, error code, or stack trace is never shown to a member.
**FR-052** `E-PERM` is never rendered in red and never worded as a refusal; it is routed to the
respectful `LFS` sheet. Red is the organisation's brand, not its alarm colour.

### 2.8 Accessibility

**FR-053** Text scale is honoured to **200 %** with no clipping or overflow on every screen. Fixed
heights are forbidden on any container holding Nastaliq.
**FR-054** Every interactive element has a `Semantics` label; Urdu labels carry the correct locale so
TalkBack switches TTS voice; animated text has a static `Semantics` sibling and is wrapped in
`ExcludeSemantics`.
**FR-055** No information is conveyed by colour alone: locks pair a glyph with a label, status pairs
a colour with an icon and a word.
**FR-056** `MediaQuery.disableAnimationsOf(context) == true` zeroes every transform, parallax,
scroll-linked and ambient animation; opacity and colour fades remain at 150 ms. The one infinite
animation stops. Shaders fall back to static gradients.
**FR-057** Minimum tap target 48 × 48 dp on Android, 44 × 44 pt on iOS. No gesture-only affordance
exists anywhere: every swipe has a visible button equivalent.

### 2.9 Force-update gate — `FUG`

**Purpose.** Prevent a client too old to satisfy a Security Rule or data-shape change from running.

**Visible to.** Every state including `unauthenticated`. This is why `config/app` is readable
publicly (see §12.2).

**FR-058** At startup and on every app resume, the app compares `package_info_plus`'s `version`
against `config/app.minSupportedVersion` using **semver** ordering (`1.10.0 > 1.9.0`). If the
installed version is lower, `/update` replaces the entire navigator stack.

**FR-059** `FUG` is **not dismissible**: no back, no scrim tap, no close. Its only action is
`Update now`, which opens `market://details?id=<applicationId>` with an `https://play.google.com/…`
fallback.

**FR-060** If `config/app` cannot be read (offline, first run, rules error) the gate **does not
engage**. Failing open here is deliberate: a bad config read must never brick the app.

**Layout.** `bgMarketing #050506`, the static Alam at 96 dp (never animated here), one heading, one
body line, one filled `#C8102E` button. No app bar. Language switch present as a bare text row.

**States.** Loading: nothing — the gate only appears after a resolved comparison. Empty: n/a. Error:
n/a (fails open, FR-060). Offline: n/a (fails open). RTL: text mirrors; the Alam does not.

**Acceptance criteria**
1. `AC-FUG-1` With `minSupportedVersion` above the installed version, no other route is reachable,
   including deep links and notification taps.
2. `AC-FUG-2` Back button and scrim taps do nothing.
3. `AC-FUG-3` With Firestore unreachable at cold start, the app proceeds normally and never shows
   `FUG`.
4. `AC-FUG-4` `1.9.0` vs `1.10.0` compares correctly (string comparison would fail this).

---

## 3. Onboarding and entry screens

> **Amended by [ADR-0021](adr/0021-client-simplifications-after-first-device-round.md) D6, D9 (2026-08-19):** the splash and welcome screens render the client's supplied logo artwork (`assets/brand/logo_mark.png`), not the procedural Alam. The separate Nastaliq wordmark text renders only for language `ur`.


### 3.1 `SPL` — Splash

**Purpose.** Cover Firebase init, locale resolution, remote-config read, shader precompilation and
the auth-state decision, with the app's identity rather than a loading bar.

**Visible to.** Everyone, always, for a bounded time.

**Layout.** Full-bleed `bgMarketing #050506` with the *Azadari* vertical gradient. Centred: the Alam
draws itself along its own path over 1100 ms with a single silver sheen at t = 0.75, then settles
scale 1.04 → 1.00. Wordmark and `Allahabad · Est. 2024` fade up at +900 ms. No progress indicator, no
percentage, no text other than the wordmark.

**Work performed.** `Firebase.initializeApp` → App Check activate → Firestore persistence settings →
read `shared_preferences` (`localePref`, `onboardingSeen`) → `config/app` read (cached-first) →
precompile all `FragmentProgram`s once and hold the `FragmentShader` instances for the app's lifetime
(Impeller does **not** precompile our custom shaders; first-use compilation is the jank source) →
resolve auth state.

**FR-061** Splash is a **minimum of 1400 ms and a maximum of 1800 ms**. If work finishes early it
waits for the animation; if work is still pending at 1800 ms it hands off anyway and the destination
screen shows its own loading state.
**FR-062** Splash never blocks on a network call. All reads are cache-first with a 1200 ms budget.
**FR-063** The handoff to `HOM`/`WEL` is a `Hero(tag: 'alam')` flight into the header, 420 ms.

**States.** Loading: *is* the state. Empty: n/a. Error (init failure, e.g. `Firebase.initializeApp`
throws): a static Alam, `The app could not start.` and a **Retry** button; no crash screen, no red.
Offline: identical to normal — everything is cache-first. RTL: layout is centred and symmetric; the
Alam is never mirrored; only the wordmark and tagline swap script.

**Navigation out.** `onboardingSeen == false` → `WEL`. Otherwise by auth state per FR-003.

**Acceptance criteria**
1. `AC-SPL-1` Cold start to first interactive frame < 2.5 s on the reference budget device.
2. `AC-SPL-2` The Alam never spins, never loops, and is never used as a progress indicator.
3. `AC-SPL-3` With airplane mode on and a warm cache, splash completes in the same time envelope.
4. `AC-SPL-4` Shaders are compiled here; no shader compiles later in the session (verified in
   `--profile` by the absence of a first-use spike).

### 3.2 `WEL` — Welcome

**Purpose.** State who this is, in one sentence, before asking for anything.

**Visible to.** `unauthenticated`, first run only (`onboardingSeen == false`).

**Layout.** Alam at 120 dp (arrived via Hero). Wordmark. Tagline: *"Uniting hearts in the love of
Ahlulbayt (a.s.) and serving humanity since 2024."* Below: primary filled button **Continue**, and a
bare text button **I already have an account** → `LOG`. Bottom: the year `2024` in
`numeralOrnament`, `fgQuaternary`.

**Interactive elements.** Continue → `LNG`. I already have an account → `LOG`. Language switch
(app bar).

**FR-064** The tagline renders in the active locale, from ARB, including the `(a.s.)` honorific which
is **never truncated** by an ellipsis; it wraps instead.

**States.** Loading: none (fully static + bundled assets). Empty: n/a. Error: n/a. Offline: fully
functional. RTL: buttons and text mirror; the Alam does not.

**AC:** 1. `AC-WEL-1` Renders identically with no network. 2. `AC-WEL-2` At 200 % text scale nothing
clips and the honorific is intact. 3. `AC-WEL-3` Appears only once per install unless app data is
cleared.

### 3.3 `LNG` — Language chooser

**Purpose.** Let a reader identify their language **without reading a word of a language they do not
know**.

**Visible to.** `unauthenticated` (first run), and reachable any time from `SET`.

**Layout.** A vertical stack of three full-width 72 dp cards on `surface2`, each with `hairline`:

| Card | Rendered as | Direction | Font |
|---|---|---|---|
| `English` | `English` | LTR | Inter |
| `اردو` | `اردو` | **RTL** | Gulzar Nastaliq, 24 sp |
| `Roman Urdu` | `Roman Urdu` | LTR | Gulzar Latin |

Each card shows the language's own name in its own script and direction **simultaneously on one
screen** — three different typographic treatments visible at once. The currently active choice
carries a `hairlineEmphasis` border and a `Bold`-style check at 20 dp in `#E63946`.

**FR-065** Selection applies **immediately and visibly** — the app bar title, the button label and
the layout direction change under the user's finger — before any navigation. There is no
`Apply`/`Save` button.
**FR-066** The default preselection is the device locale mapped: `ur` → `ur`, anything else → `en`.
`ur_Latn` is never auto-selected because no device reports it.

**Interactive elements.** Three cards (radio semantics, `Semantics(selected:)`). **Continue** →
`ONB` (first run) or pop (from Settings).

**States.** Loading/Empty/Error/Offline: n/a — the list is a compile-time constant. RTL: when `ur` is
selected the whole screen flips live; the check mark stays on the trailing edge.

**AC:** 1. `AC-LNG-1` Tapping `اردو` mirrors the screen within 260 ms without a route change.
2. `AC-LNG-2` Choosing `Roman Urdu` leaves the layout **LTR** (the `ur` RTL trap, FR-021).
3. `AC-LNG-3` The choice survives an app kill. 4. `AC-LNG-4` Each of the three labels is set in the
correct font and direction, verified by golden test.

### 3.4 `ONB` — Onboarding, three slides

**Purpose.** Set expectations about the three things the app is for, and about the approval step, so
that the pending state is never a surprise.

**Visible to.** `unauthenticated`, first run.

**Content (fixed at three slides — not configurable in Phase 1):**

| # | Title (en) | Body (en) | Visual |
|---|---|---|---|
| 1 | `Majalis and events` | `Every majlis, its date, time, speaker and venue — with directions and a reminder before it begins.` | Departure-board countdown motif, static |
| 2 | `Nohas and gallery` | `Read the noha collection in Urdu or Roman script, and look back at the gallery — available to you as soon as you verify your email.` | Verse block + quilted grid motif |
| 3 | `A membership, reviewed by the committee` | `Registering sends your details to the committee. While they review, the noha library and gallery stay open to you.` | Sanad-frame status card motif |

**FR-067** Slide 3 states the approval step in plain language in all three locales. The pending state
must never be discovered for the first time after registering.
**FR-068** Slides are swipeable **and** have `Next` / `Skip`; no gesture-only progression (FR-057).
Page indicators are three 6 dp dots, active `#C8102E`.
**FR-069** `Skip` and finishing slide 3 both set `onboardingSeen = true` and route to `REG`.

**States.** Loading/Error/Offline: n/a (all assets bundled). Empty: n/a. RTL: the pager reverses
direction (swipe left→right advances), dots reverse order, the `Next` chevron mirrors.

**AC:** 1. `AC-ONB-1` Three slides, no more, no fewer. 2. `AC-ONB-2` In `ur` the pager advances in the
mirrored direction and the indicator order matches. 3. `AC-ONB-3` `Skip` from slide 1 lands on `REG`.
4. `AC-ONB-4` Re-launch does not show `ONB` again.

### 3.5 `NPM` — Notification permission

**Purpose.** Ask for notifications at a moment of value, once, in our own words before the OS dialog.

**Visible to.** `otpPending → applicationPending` transition, immediately after `verifyOtp` succeeds,
once per install. Also reachable from `SET`.

**Layout.** Sheet-style full screen on `surface1`. Icon (bell, `Two-tone`, 32 dp). Heading:
`Get reminders for majalis?`. Body: `We will let you know when a majlis is announced, when it is
about to begin, and when the committee reviews your membership. Nothing else.` Two buttons:
**Allow notifications** (filled `#C8102E`) and **Not now** (bare text, `fgSecondary`).

**FR-070** The OS dialog is triggered only by **Allow notifications**. `Not now` never triggers it.
**FR-071** After the OS dialog resolves, the result is recorded as a consent record
`users/{uid}/consents/push_notifications` with `granted`, `version`, `grantedAt`, `locale`,
`noticeVersionHash`.
**FR-072** If the OS reports permanently denied, `SET` replaces the toggle with
`Open notification settings`, which deep-links to the system settings page via `permission_handler`.
**FR-073** `NPM` is shown at most once automatically. It never re-appears on later launches.

**States.** Loading: brief disabled state while the platform call is in flight. Empty/Error: if the
platform call throws, treat as denied and continue — never block enrollment. Offline: fully
functional (permission is local); the token upsert queues. RTL: mirrors; the bell icon does not
mirror.

**AC:** 1. `AC-NPM-1` No permission dialog appears anywhere before this screen. 2. `AC-NPM-2` `Not
now` proceeds to the shell with no dialog and no repeat prompt. 3. `AC-NPM-3` Denying then visiting
`SET` offers the settings deep link, not a dead toggle. 4. `AC-NPM-4` Granting writes both the token
document and the consent record.

---

## 4. Authentication and enrollment screens

### 4.1 `REG` — Register (the membership application)

**Purpose.** Registration **is** the membership application. One form, one submission, one record in
`applications/{uid}`.

**Visible to.** `unauthenticated`; also re-entered by `rejected` users via **Re-apply**, and by
`FR-013` recovery.

**Layout.** Scrollable single-column form, gutter 20, on `bg`. Header: `Apply for membership`, with
the subtitle `The committee reviews every application. You can read the noha library and gallery as
soon as you verify your email.` Sanad-frame plate around the optional photo picker. Fields in this
order (full rules in §10): photo (optional) · full name · email · password · confirm password ·
phone · address · year of birth · the 18+ declaration checkbox · the consent block · submit.

**Consent block (DPDP Rule 3).** **Five** purposes, each a separate checkbox with its own one-line
purpose, plus a link opening the full trilingual notice. `age_declaration` is the 18+ checkbox listed
in the field order above — it is a distinct processing purpose with its own record, not free-standing
UI:

| `purposeId` | Copy (en) | Required |
|---|---|---|
| `membership_record` | `Store my name, email, phone, address and year of birth as my membership record.` | **Yes** — submit disabled without it |
| `age_declaration` | `I confirm I am 18 years of age or older.` | **Yes** — submit is blocked without it (FR-506, `adr/0007`) |
| `directory_listing` | `Show my name and photo in the members directory to other approved members.` | No |
| `gallery_appearance` | `I may appear in photographs published in the gallery.` | No |
| `push_notifications` | `Send me notifications about majalis and announcements.` | No (asked again at `NPM`) |

**FR-080** Consent is **unbundled**: one checkbox per purpose, none pre-ticked except none. A single
"I agree to everything" control is forbidden (DPDP has no legitimate-interests basis).
**FR-081** Granting a consent calls **`setConsent({purposeId, granted, locale, noticeVersionHash})`**,
a callable with `enforceAppCheck: true`, which writes `users/{uid}/consents/{purposeId}` — `granted`,
`version`, `grantedAt` (server), `locale`, `noticeVersionHash` (SHA-256 of the notice text actually
displayed) — and appends to `history[]` in the same transaction. **No client writes
`users/{uid}/consents/**` directly**; the rules deny it, because a client rewrite would destroy the
append-only DPDP evidence.
**FR-082** Withdrawal in `SET` is exactly as easy as granting: the same five rows, one tap each, and
it calls the same `setConsent` callable with `granted: false`.

**Submission sequence.**
1. Client-side validation of every field (§10). First failing field is focused and shaken
   (`[+6,−5,+3,−2,0]` px over 320 ms linear, `HapticFeedback.mediumImpact()` — never `elasticOut`).
2. `createUserWithEmailAndPassword(email, password)`. On `email-already-in-use` → §10 FR-506.
3. Optional photo: compressed with `flutter_image_compress` to ≤ 1024 px long edge, JPEG q 80,
   ≤ 300 KB, uploaded to Storage `profile_photos/{uid}/avatar_{millis}.jpg`; the **object path**
   becomes `photoUrl`.
4. `submitRegistration({displayName, email, phoneE164, phoneRaw, address, yearOfBirth, photoUrl,
   localePref, consents[]})` — a callable with `enforceAppCheck: true`.
5. On success → `OTP`.

**FR-083** `submitRegistration` is **idempotent by uid**. Calling it twice creates one `users/{uid}`
and one `applications/{uid}`; the second call is treated as a re-submission and appends to
`history[]`.
**FR-084** The server, not the client, writes `status: 'pending'`, `role: 'member'`, `isAdult`,
`createdAt`, `updatedAt`, `deceased: false`, `roles/{uid} = {admin: false, approved: false}`,
`applications/{uid}` (with `formData`, `status: 'pending'`, `submittedAt`, `history: [...]`), the
sentinels `phoneIndex/{e164} = {uid, createdAt}` and `emailIndex/{emailLower} = {uid, createdAt}`, the
`otp_verifications/{email}` record, one `mail/{id}` OTP message, and one `admin_notifications/{id}`
with `type: 'new_application'`, `refId: uid`.
**FR-085** All of the above happens in **one Firestore transaction**. If the sentinel write fails
because another uid already holds it, the whole transaction aborts and the client receives
`already-exists` with a `field` payload naming `email` or `phone`.
**FR-086** If the Auth account was created but `submitRegistration` fails, the app keeps the session
and shows `REG` with a persistent banner `Your account was created but the application was not sent.`
and a **Send application** button — it never orphans the user (see also FR-013).
**FR-087** A member may submit at most **one application per 24 h**. A further attempt returns
`resource-exhausted` → `E-RATE` with the remaining minutes.

**States.**
- *Loading:* on submit, the button collapses to a 24 dp determinate-free indicator and the whole form
  becomes non-interactive but stays visible (never a full-screen spinner over the user's typing).
- *Empty:* n/a.
- *Error:* field errors inline in `#F994A5` at 13 sp under the field. Non-field errors in a dismissible
  panel above the submit button, from the taxonomy in §2.7. The form's contents are **never** cleared
  by an error.
- *Offline:* submit is disabled with the caption `You need a connection to send your application.`
  Registration is a callable and cannot be queued. Typed values persist through a rebuild.
- *RTL:* labels, helper text, errors and the photo tile mirror. The phone field's `+91` prefix stays
  **LTR-isolated** and the number itself is entered left-to-right in every locale.

**Navigation.** In: `ONB`, `LOG` ("Create an account"), `APS` ("Re-apply"). Out: `OTP` on success;
`LOG` via "I already have an account".

**AC**
1. `AC-REG-1` Submitting with every field valid produces exactly one `users/{uid}`, one
   `applications/{uid}`, one `emailIndex`, one `phoneIndex` and one `mail` document.
2. `AC-REG-2` A phone already held by another uid fails with the phone field focused and the message
   in §10, and creates **no** partial documents.
3. `AC-REG-3` Year of birth giving an age below 18 blocks submission client-side **and** server-side.
4. `AC-REG-4` Killing the app after the Auth account is created but before submission, then
   relaunching, lands on `REG` pre-filled — not on a broken shell.
5. `AC-REG-5` Every string, including all validation messages, renders in `ur` and `ur_Latn` with no
   clipping at 200 % text scale.
6. `AC-REG-6` Submit is disabled until `membership_record` consent is ticked.

### 4.2 `OTP` — Email OTP verification

**Purpose.** Prove control of the email address. This is our own OTP, delivered by our own mailer —
**not** a Firebase Auth verification link.

**Visible to.** `otpPending` only. It is the *only* reachable route in that state **apart from
`/legal/**` and `FUG`**.

**Layout.** Heading `Enter the code we emailed you`. The email address, LTR-isolated, in
`fgSecondary`, with an `Edit` text button. Six single-character boxes, 48 × 56 dp, `surface2`,
`hairline`, focused border `#C8102E` in 100 ms. Below: a live countdown `Resend in 0:47` that becomes
a **Resend code** text button at zero. At the bottom: `Wrong email? Sign out and start again.`

**FR-090** The code is **6 digits, ASCII**, valid for **10 minutes** (`otp_verifications/{email}
.expiresAt`).
**FR-091** The client stores nothing about the code. `otp_verifications/{email}` holds only a hash
(salted SHA-256), `expiresAt`, `attempts`, `lastSentAt`, and is readable and writable by **server
only** — no client rule grants any access to it.
**FR-092** Auto-submit fires when the sixth character is entered. Paste of a 6-digit string fills all
boxes. `toAsciiDigits()` runs on every input so Eastern digits typed on an Urdu keyboard are accepted.
**FR-093** **Attempts:** 5 wrong codes for a given `otp_verifications` document locks verification for
15 minutes (`E-RATE`) and requires a resend. `attempts` resets on a successful resend.
**FR-094** **Resend:** `resendOtp` enforces a 60 s cooldown (`lastSentAt`) and a maximum of **5 sends
per email per 24 h**. Exceeding either returns `resource-exhausted`.
**FR-095** On success, `verifyOtp` (server) sets Auth `emailVerified = true`, deletes
`otp_verifications/{email}`, and writes `users/{uid}/private/meta.refreshTime`. The client's
`refreshTime` listener forces `getIdToken(true)`, after which the `email_verified` claim is true and
**open content becomes readable**.
**FR-096** The transition plays no celebratory motion. One 300 ms cross-fade to `NPM`.

**States.**
- *Loading:* boxes become non-editable, a 2 dp `#C8102E` progress line sits under the row.
- *Empty:* n/a.
- *Error:* boxes shake once, clear, and refocus box 1; message under the row:
  `That code is not correct. {n} attempts left.` / `That code has expired. Ask for a new one.` /
  `Too many attempts. Try again in {n} minutes.`
- *Offline:* verification is disabled with `You need a connection to verify.`; the countdown keeps
  running.
- *RTL:* the **box row does not mirror** — digits are entered left-to-right in every locale, so the
  row is wrapped in `Directionality.ltr`. All surrounding text mirrors.

**Navigation.** In: `REG`. Out: `NPM` → shell. `Edit` → `REG` with the email focused (this signs out
and deletes the just-created Auth account only if the application was never submitted; otherwise it
is a support case, see `10-EDGE-CASES.md`). `Sign out` → `LOG`.

**AC**
1. `AC-OTP-1` A correct code within 10 minutes verifies and the member can open a noha **within 10 s**
   without restarting the app.
2. `AC-OTP-2` A 6th wrong attempt is refused with a countdown, not a generic error.
3. `AC-OTP-3` Tapping resend twice inside 60 s is refused client-side with the remaining seconds and
   never reaches the server.
4. `AC-OTP-4` No route other than `/register/verify` and `/update` is reachable in `otpPending`,
   including via deep link.
5. `AC-OTP-5` The OTP row renders left-to-right in `ur`.
6. `AC-OTP-6` No client can read `otp_verifications/**` (rules unit test, allow/deny pair).

### 4.3 `LOG` — Login

**Purpose.** Return an existing member to their correct state. Also the documented entry point to the
admin portal.

**Visible to.** `unauthenticated`.

**Layout.** Alam at 88 dp. Email field, password field with a visibility toggle, **Sign in** filled
button, `Forgot password?` text button, a hairline divider, `New here? Apply for membership` →
`REG`. At the very bottom, in `fgTertiary` at 13 sp: **`Committee sign-in`**.

**FR-100** Authentication is **email + password only**. No Google, no Apple, no phone-SMS sign-in in
Phase 1. This is what keeps Sign in with Apple out of scope under Guideline 4.8 ("exclusively uses
your company's own account setup") and keeps the approval flow free of private-relay addresses.
**FR-101** `Committee sign-in` opens the **same** form with the heading changed and a note that
committee accounts use the same credentials. It grants nothing: the `admin` claim is server-issued,
and a non-admin who uses this entry lands on `HOM` exactly as normal. It exists because the client
requires a visible admin entry on the login screen.
**FR-102** After sign-in the router applies FR-003. An unverified account lands on `OTP`, a pending
account lands in the shell, an admin lands on `HOM` with the admin entry present in `MOR`.
**FR-103** Failed-login handling maps Firebase codes to messages without disclosing whether the email
exists: `invalid-credential`, `wrong-password`, `user-not-found` all render
`Email or password is not correct.`
**FR-104** After 5 consecutive failures for one email in the session, the button is disabled for 30 s
with a countdown (client-side throttle in addition to Firebase's own).

**States.** *Loading:* button spinner, fields disabled. *Empty:* n/a. *Error:* inline under the
password field. *Offline:* button disabled, `You need a connection to sign in.` *RTL:* mirrors; the
password visibility icon sits on the trailing edge; typed email/password remain LTR-isolated.

**AC:** 1. `AC-LOG-1` Wrong password never reveals account existence. 2. `AC-LOG-2` An unverified
account is routed to `OTP` and a new code is **not** sent automatically. 3. `AC-LOG-3` The reviewer's
pre-approved demo account (`11-RELEASE-PLAYBOOK.md`) signs straight into the full app with no OTP
step. 4. `AC-LOG-4` `Committee sign-in` used by a member grants nothing.

### 4.4 `FPW` — Forgot password

**Purpose.** Recover access without contacting the committee.

**Visible to.** `unauthenticated`.

**Layout.** One email field, one **Send reset link** button, and the standing note
`If an account exists for this address, a reset link will be sent.`

**FR-105** Phase 1 uses `FirebaseAuth.sendPasswordResetEmail` directly. The response is **always** the
same success message regardless of whether the account exists (no enumeration).
**FR-106** Client-side cooldown: one request per email per 60 s, and 3 per email per hour.
**FR-107** On our Blaze plan the password-reset quota is **10,000/day** (`16 §D`) and is not a
constraint. The limitation is **deliverability**: Firebase Auth's default `firebaseapp.com` sender has
materially worse inbox placement in India than our own verified sending subdomain. See Open Question
OQ-3.

**States.** *Loading:* button spinner. *Empty:* n/a. *Error:* `invalid-email` inline; every other
error resolves to the same neutral success message and is logged. *Offline:* disabled with
`You need a connection.` *RTL:* mirrors.

**AC:** 1. `AC-FPW-1` A non-existent email produces the identical success message and no error.
2. `AC-FPW-2` The cooldown is enforced without a server round-trip. 3. `AC-FPW-3` The reset email
arrives in the member's chosen language if Firebase locale is set from `localePref`.

### 4.5 `APS` — Application status

**Purpose.** Tell a pending or rejected member exactly where they stand, with dignity, and give the
rejected member a way forward.

**Visible to.** `applicationPending`, `rejected`. An `approved` member reaching `/status` is
redirected to `PRF`.

**Layout.** A card on `surface3` with the four-corner **Sanad frame** (one of only three places it
appears). Inside:
- A three-node rail drawn by `CustomPainter` with `PathMetric.extractPath(0, len × progress)`:
  `Submitted` → `Email verified` → `Committee review`. Completed nodes fill `#C8102E`; the active node
  breathes opacity 0.45 ↔ 0.85 over 1800 ms; the future node is a `#2A2A2A` hollow ring with a
  `Broken`-style icon.
- The pending card carries the product's **one infinite animation**: a `SweepGradient` 1.5 px border,
  `[transparent, #C8102E @ 30 %, transparent]`, one revolution per **6 s**. Paused when the app is
  backgrounded and under reduced motion.
- `Submitted on {date}` in `fgTertiary`.
- One line of plain-language reassurance per locale. **No spinner. No percentage. No estimated time.**

**Rejected variant.** The rail's third node becomes a `Broken` icon in `fgTertiary` — **not red**
(colouring a refusal in the organisation's own brand colour reads as celebration). Below: the heading
`The committee could not approve this application`, then `applications/{uid}.remarks` verbatim if
present, then a **Re-apply** filled button and a `Contact the committee` text button that opens the
committee phone/WhatsApp from `config/app.contact`.

**FR-110** `APS` never shows a progress percentage, an ETA, or a countdown.
**FR-111** `remarks` is rendered verbatim, wrapped in `FSI…PDI` because the admin may have written it
in any script. It is never truncated with an ellipsis.
**FR-112** **Re-apply** opens `REG` pre-filled from `applications/{uid}.formData`, and resubmission
sets both `applications/{uid}.status` and `users/{uid}.status` back to `'pending'`, appends to
`history[]`, and raises a fresh `admin_notifications` document. It never creates a second Auth account.
**FR-113** The 24 h submission throttle (FR-087) applies to re-application.

**States.** *Loading:* skeleton of the card outline only — **never** a skeleton over the status words.
*Empty:* if `applications/{uid}` is missing while `users/{uid}.status == 'pending'`, show
`We could not find your application.` plus **Send it again** → `REG` (FR-086 path). *Error:*
inline panel + Retry; the last known status stays on screen. *Offline:* the cached status renders
with the `Showing saved content` chip; **Re-apply** is disabled. *RTL:* the rail draws from the
trailing edge; node order mirrors; the breathing node is unaffected.

**Navigation.** In: `HOM` status card, `MOR`, the `application` notification tap. Out: `REG`
(re-apply), `CMT` (contact — which is itself gated, so for a pending user it opens the phone dialer
directly from `config/app.contact` rather than the gated committee list).

**AC**
1. `AC-APS-1` A pending member sees the submission date and a breathing node, and no spinner exists
   anywhere on the screen.
2. `AC-APS-2` A rejected member sees the admin's remarks verbatim, in `fgTertiary`, with no red.
3. `AC-APS-3` Re-apply produces a `history[]` entry and a new admin notification, and does not create
   a second account.
4. `AC-APS-4` When the admin approves while this screen is open, it transitions to the approval
   moment within 10 s without a restart.

### 4.6 `LFS` — Locked-feature sheet

**Purpose.** Explain, respectfully, why a destination is not open yet — and make it feel like an
invitation, never a wall.

**Visible to.** `applicationPending`, `rejected`. Never shown to an `approved` member (a permission
error for an approved member is a bug, reported as `E-SRV`).

**Layout.** `showModalBottomSheet(isScrollControlled: true)`, `surface2`, top corners radius 28,
`shadowSheet`, entering over 360 ms with a 5° `rotateX` so it tips toward the viewer. Content:
- A 32 dp `Broken`-style glyph for the feature, in `fgTertiary`.
- The feature's name and a one-sentence description of what it contains.
- A status line: `Your application is with the committee.` / `Your application was not approved.`
- Primary text button **View my application status** → `APS`.
- Secondary text button **Read the noha library** → `NHL` (for `rejected`, the primary is
  **Re-apply**).
- Dismiss by swipe or scrim tap; there is no `X`.

**Per-feature copy (ARB keys `locked.{key}.title` / `.body`):**

| key | Title (en) | Body (en) |
|---|---|---|
| `majalis` | `Majalis and events` | `The full schedule, venues, directions and reminders open when your membership is approved.` |
| `announcements` | `Announcements` | `Notices from the committee open when your membership is approved.` |
| `donation` | `Donation` | `Contribution details are shared with approved members.` |
| `committee` | `Committee` | `Contact details for committee members open when your membership is approved.` |
| `search` | `Search` | `Search covers majalis and announcements once your membership is approved. Nohas and the gallery are searchable now.` |
| `members` | `Members directory` | `The directory opens when your membership is approved.` |

**FR-114** `LFS` never uses the word *denied*, *forbidden*, *error* or *restricted*, and never renders
in `#C8102E` or the error palette.
**FR-115** Opening `LFS` never changes the selected tab and never pushes a route (FR-005).
**FR-116** Every `permission-denied` from Firestore or Storage for a non-approved user is translated
into `LFS` for the corresponding feature key, never into a snackbar.
**FR-117** `LFS` is dismissible by every normal means; the member is never trapped.

**States.** *Loading:* n/a (all copy is local). *Empty:* n/a. *Error:* n/a. *Offline:* fully
functional. *RTL:* mirrors; the glyph does not mirror.

**AC:** 1. `AC-LFS-1` Tapping the Majalis tab as a pending member opens the sheet and leaves the tab
selection on the previous tab. 2. `AC-LFS-2` The sheet contains a working route to open content.
3. `AC-LFS-3` No red, no error iconography, no `X` button. 4. `AC-LFS-4` A rejected member sees
**Re-apply** as the primary action.

### 4.7 The approval moment

**FR-118** When `users/{uid}.status` transitions `pending → approved` while the app is **foregrounded**,
the app plays the approval moment exactly **once, ever** (guarded by
`shared_preferences['approvalMomentPlayed']`):
one silver sheen wipes across the member card over 900 ms `Curves.easeOutExpo`; the Sanad frame draws
itself at the corners over 600 ms; the status chip scales 0.98 → 1.00 at ζ 0.75; one
`HapticFeedback.mediumImpact()`; then the locked destinations unlock in a staggered reveal (40 ms
step, capped at 320 ms) as their lock glyphs cross-fade out over 180 ms.
**FR-119** There is **no** confetti, no sound, no fanfare, no badge, and no share prompt.
**FR-120** If the transition happens while backgrounded, the member receives the push; on next
foreground the moment plays once, then never again.
**FR-121** Under reduced motion the moment degrades to a single 150 ms cross-fade of the lock glyphs
and the haptic, with no transforms.

---

## 5. Main application screens

### 5.1 `HOM` — Home

> **Amended by ADR-0021 D7, D8:** the header eyebrow becomes the wordmark *Gulzar E Qasimi*; the line under *Assalamu Alaikum* is the member's own `displayName`, nothing while unknown.


**Purpose.** Answer "what is happening, and where do I stand" in one screen, differently for each
access tier.

**Visible to.** `applicationPending`, `rejected`, `approved`, `admin` — with three distinct
compositions.

**Composition A — pending / rejected**

| Order | Block |
|---|---|
| 1 | Collapsing header: Alam (Hero from splash) scaling 1.0 → 0.58, title `Anjuman Gulzar E Qasimi` 26 → 18 sp, `letterSpacing` 0.4 → 1.6, a 1 px `#C8102E` hairline fading in only above `t > 0.85` |
| 2 | **Application status card** (the `APS` card in compact form, tappable → `APS`) |
| 3 | Section `Open to you now` — two large tiles: **Noha library** (count) and **Gallery** (album count) |
| 4 | `Recently added nohas` — horizontal row of 5 |
| 5 | Section `Opens when approved` — four rows with lock glyphs: Majalis, Announcements, Donation, Committee. Each row → `LFS` |

**Composition B — approved, outside the azadari season**

| Order | Block |
|---|---|
| 1 | Collapsing header (as above) |
| 2 | **Next majlis card**: title, Hijri label + date, venue, and the departure-board countdown at 44 sp `tabularFigures` — per-digit odometer, shortest modular path, always rolling downward. Tap → `MJD`. |
| 3 | `Announcements` — the newest `priority: 2` (urgent) announcement, else the newest `priority: 1` (important), else the newest published |
| 4 | `Upcoming majalis` — perspective cover-flow carousel of the next 5 events (`Matrix4..setEntry(3,2,0.0010)`) |
| 5 | `Latest nohas` · `From the gallery` — horizontal rows of 5 |
| 6 | Quick actions row: Donate · Committee · Videos |

**Composition C — approved, inside the azadari season** (`config/calendar.seasonStart…seasonEnd`)
Block 2 is replaced by the **day-by-day schedule**: today's community day first (all events sharing
`localDayKey == todayKey`), then tomorrow, then the next three days, each under a sticky Hijri-month
header (pinned, height 64, `#CC0B0B0B` + blur σ 18 + bottom hairline). During **Muharram mode** the
schedule is the first block after the header and no announcement banner renders (FR-050).

**Interactive elements.** Language switch (app bar) · Search icon → `SRC` · Notifications bell with an
unread dot → `NTC` · every card → its detail · pull-to-refresh (custom trim-path arc in `#C8102E`
driven by overscroll) · lock rows → `LFS`.

**Queries.**
- next majlis: `events where status in ['published','cancelled'] and startAt >= now order by startAt limit 1`
- today: `events where status in ['published','cancelled'] and localDayKey == todayKey order by startAt`
- upcoming: `events where status in ['published','cancelled'] and startAt >= now order by startAt limit 5`
- announcements: `announcements where status=='published' order by publishedAt desc limit 1`
- nohas: `nohas where status=='published' order by sortOrder limit 5` (and `and featured==true` for the featured strip)
- gallery: `gallery_albums where status=='published' order by createdAt desc limit 6` (empty albums hidden client-side, FR-545)

**FR-130** Every list uses `.builder`, `addAutomaticKeepAlives: false` on media rows, and an explicit
`memCacheWidth` on every image. No unbounded `snapshots()` — every stream carries a `limit()`.
**FR-131** Countdown digits use `FontFeature.tabularFigures()`. When the hours column empties it fades
over 450 ms and the row width settles with `AnimatedSize(400 ms)`.
**FR-132** "Live now" is computed from server time (`startAt ≤ serverNow ≤ endAt`), never from the
device clock.
**FR-133** For pending members, `HOM` issues **no** query against `events` or `announcements` — not
even a failing one — so the console is free of `permission-denied` noise and no read is billed.

**States.**
- *Loading:* header renders immediately (it is local); each section skeletons independently, so the
  screen is never blank. Section skeletons match final geometry.
- *Empty:* per section — `No majlis is scheduled yet.` / `No announcements yet.` /
  `The gallery is empty for now.` Sections with no content and no action are **omitted entirely**
  rather than rendered empty, except the next-majlis card which always renders with its empty copy.
- *Error:* per section, not per screen. One section failing never blanks the others.
- *Offline:* cached sections render with the `Showing saved content` chip in the header; the countdown
  continues from server-offset time.
- *RTL:* the cover-flow carousel scrolls from the trailing edge, list staggers reverse, the countdown
  digit row stays LTR (`Directionality.ltr`), the Alam does not mirror.

**AC**
1. `AC-HOM-1` A pending member sees the status card, both open destinations, and four lock rows, and
   the app makes zero reads against `events`/`announcements`.
2. `AC-HOM-2` An approved member sees a countdown that matches the event's venue time to the second
   after a 2-minute soak.
3. `AC-HOM-3` With `seasonStart ≤ today ≤ seasonEnd` the schedule composition renders automatically
   with no user action.
4. `AC-HOM-4` One failing section shows its own error panel while other sections keep rendering.
5. `AC-HOM-5` In `ur`, the carousel, staggers and headers mirror; the digits do not.
6. `AC-HOM-6` Scrolling the full screen on the reference budget device records zero frames > 40 ms.

### 5.2 `MJL` — Majlis and events list

> **Amended by ADR-0021 D11:** the member-facing label for this tab and screen is **Events** (`تقریبات`); the layout follows the client's reference — title left over the hero image right, Upcoming/Past segmented control, date-block rows with a venue thumbnail. `events.imageUrl` is set from the Majlis editor. Code identifiers stay `majalis`.


**Purpose.** The complete schedule, past and future, browsable by community day.

**Visible to.** `approved`, `admin`. Pending/rejected see the tab with a lock glyph → `LFS`.

**Layout.** `CustomScrollView`. Segmented control at the top: **Upcoming · Past**. Sticky pinned
headers per Hijri month, height 64. Rows are cards on `surface3`, 76 dp two-line minimum:
leading date block (Gregorian day number + Hijri day in `numeralOrnament`), title (Gulzar, 20 sp,
`maxLines: 2`, `TextOverflow.fade`), then venue · time · speaker in `caption` `fgTertiary`. A
`Live now` chip (`#C8102E` fill, white label) appears when `startAt ≤ serverNow ≤ endAt`. Past events
render at `fgQuaternary` with a `Broken`-style clock — never red, never struck through.

**Interactive elements.** Segment toggle · row → `MJD` via `OpenContainer` · filter sheet (by month,
by `hijri.label`) · search icon → `SRC` scoped to events · pull-to-refresh.

**Queries.** Upcoming: `where status in ['published','cancelled'] and startAt >= todayStart order by
startAt asc`, paged 20 with cursors. Past: `where status in ['published','cancelled'] and startAt <
todayStart order by startAt desc`, paged 20. Cursors only — never `offset` (offsets bill for skipped
documents).

**FR-140** Two Gregorian-adjacent events may belong to **different Hijri days**, and one Gregorian
date may hold two Hijri days. Grouping is by `localDayKey` for day sections and by `hijri.y`/`hijri.m`
for month headers — never by `startAt.toLocal().month`.
**FR-141** `crossesMidnight == true` events render their time as `23:00 → 04:00 (next morning)` and
appear **once**, under their `localDayKey`.
**FR-142** `status == 'cancelled'` events remain visible in Upcoming with a `Cancelled` chip in
`fgTertiary` and their content struck from the reminder job. They are never silently removed.

**States.** *Loading:* 6 skeleton rows with the correct 76 dp geometry. *Empty:* upcoming —
`No majlis is scheduled yet. You will be notified when one is announced.`; past —
`Nothing here yet.` *Error:* inline panel above the list; already-loaded pages stay. *Offline:*
cached pages render, the chip shows, pagination past the cache shows
`Reconnect to load older majalis.` *RTL:* the date block moves to the trailing edge, chevrons mirror,
staggers reverse, the segmented control's indicator animates in the mirrored direction.

**AC:** 1. `AC-MJL-1` A pending member tapping the tab gets `LFS` and no navigation. 2. `AC-MJL-2`
A 20:00–23:00 event still appears under "today" at 22:30 local. 3. `AC-MJL-3` An all-night
23:00 → 04:00 programme appears exactly once. 4. `AC-MJL-4` Paging to page 5 and back retains scroll
position on tab switch. 5. `AC-MJL-5` No `offset()` appears in the query implementation.

### 5.3 `MJD` — Majlis detail

**Purpose.** Everything needed to attend: when, where, who, how to get there, and a reminder.

**Visible to.** `approved`, `admin`.

**Layout.** `SliverAppBar(expandedHeight: 260, pinned: true, stretch: true, stretchTriggerOffset:
100)` with `imageUrl` behind the *Azadari* scrim (solid for the first 20 %, never a flat dim), the
Sanad frame at the corners, and a **scroll-scrubbed** hero: `shrinkOffset/maxExtent → t` drives image
parallax `dy = t × 40`, title 26 → 18 sp, and a `#C8102E` hairline appearing above `t > 0.85`. Blur is
applied only above `t = 0.5` as a performance guard. Body, in order:

1. Title (Gulzar 24 sp) with a masked line-by-line wipe, 80 ms between lines.
2. `hijri.label` (if present) then the Hijri date, then the Gregorian date.
3. Time row: `8:00 PM – 10:30 PM IST`, LTR-isolated; a secondary `10:30 PM your time` line only when
   `tzId` ≠ device zone.
4. Speaker row (`speaker` localised).
5. Venue block: `venueName` + address; a **Directions** button opening `mapUrl` if present, else a
   `geo:` URI built from `geo`.
6. Description (localised, `bodyLg`, delayed 100 ms after the shell settles).
7. Action row: **Remind me** · **Share** · **Add to calendar** *(deferred, see §13)*.

**FR-150** **Remind me** schedules a local notification 60 minutes before `startAt` using the
`timezone` package with `tzId`, in addition to the server-side reminder. It is idempotent per event
and reflects an on/off state read from local storage.
**FR-151** **Directions** prefers `mapUrl` verbatim. If absent and `geo` exists, it builds
`geo:{lat},{lng}?q={lat},{lng}({venueName})` with the name percent-encoded and bidi controls stripped.
If neither exists the button is **hidden**, never shown disabled.
**FR-152** Share text is built per §11.
**FR-153** The hero image is loaded with `memCacheWidth` set to the device width in physical pixels;
a 3000 × 2000 JPEG would otherwise occupy 24 MB of the decoded image cache.
**FR-154** No shader runs on this screen at full-screen size; the hero treatment is a gradient plus
parallax only.

**States.** *Loading:* hero skeleton block + three text skeleton lines; the title never skeletons if
it arrived from the list (it is passed through the `OpenContainer` transition). *Empty:* an event
document missing its `description` renders the rest without an empty block. *Error:* if the document
is missing (deleted while open) → `This majlis is no longer listed.` with a **Back** button.
*Offline:* renders from cache; **Directions** still works (it is a URI), **Remind me** still works
(local), **Share** still works. *RTL:* everything mirrors except the map pin glyph and the photograph.

**AC:** 1. `AC-MJD-1` Scroll-scrubbing the hero from 0 → 260 px produces no frame over 16 ms in
profile mode. 2. `AC-MJD-2` `mapUrl` opens Google Maps; with `mapUrl` absent and `geo` present the
`geo:` URI opens the default maps app; with neither, no button is rendered. 3. `AC-MJD-3` A reminder
fires at `startAt − 60 min` in the venue timezone with the device in a different zone.
4. `AC-MJD-4` `endAt` on the following day renders the `(next morning)` qualifier. 5. `AC-MJD-5` In
`ur` the venue address and the Latin time string are correctly isolated with no reordered punctuation.

### 5.4 `NHL` — Noha library

**Purpose.** The single most-used screen for a pending member: the full noha collection, searchable
and readable offline.

**Visible to.** **Every verified account**, including `applicationPending` and `rejected`. This is
open content.

**Layout.** Search field pinned at the top (in-place, not a route) · filter chips row
(`All · Popular · New · Saved`) · list of rows on `surface2`, 76 dp: a leading crimson play seal,
title in the active script, `reciter` in `bodySm` `fgTertiary`, and a trailing favourite heart
(filled `#F1A7B0` when favourited).

> **Amended 2026-08-13 (ADR-0017).** The chip set was `All · Featured · Favourites · By poet ·
> By reciter` and the trailing glyph a bookmark. The client's own mockup sheet shows
> `All · Popular · New · Saved`, a leading play seal and a heart, and directed that the app match
> the mockups. `popular` and `recent` therefore join `nohas/{id}` as booleans (04 §7.1). The play
> seal is an affordance for **opening the text**, not audio — audio remains out of Phase 1
> (FR-175).

**FR-160** `nohas` documents carry only metadata; the lyrics live in `nohaBodies/{id}`. The list
screen **never** reads `nohaBodies` — that split is what keeps the list cheap and the cache small.
**FR-161** Favourites are stored at `users/{uid}/favorites/{nohaId}` and toggle **optimistically**;
the glyph fills instantly, the write queues offline, and a failure reverts with a quiet snackbar.
**FR-162** Sorting is `sortOrder asc, title.en asc`. `featured == true` items appear in the Featured
chip only, never pinned above the list by default.
**FR-163** Search is in-place, debounced 250 ms, and follows §9. It never navigates.
**FR-164** The list is fully usable offline once warmed (FR-037), including favourites toggling and
opening any noha whose body has been opened at least once.

**States.** *Loading:* 8 pulse skeleton rows. *Empty:* no nohas at all →
`The noha collection is being prepared.`; a filter with no results →
`No noha matches "{query}".` with a **Clear** button; Favourites empty →
`Nothing saved yet. Tap the bookmark on any noha.` *Error:* inline panel + Retry, list retained.
*Offline:* cached rows render with the chip; the search still works against the cache and says
`Searching saved nohas only.` *RTL:* the bookmark and badge move to the trailing edge; the title is
Nastaliq at 20 sp with a measured `height`, never in a fixed-height `ListTile`.

**AC:** 1. `AC-NHL-1` A member whose `users/{uid}.status == 'pending'` can open this screen, search
it, favourite an item and read a noha — verified both in the app and by a rules unit test.
2. `AC-NHL-2` Opening the list issues no read against `nohaBodies`. 3. `AC-NHL-3` Favouriting in
airplane mode shows the filled glyph immediately and syncs on reconnect. 4. `AC-NHL-4` Urdu titles
render without vertical clipping at 200 % text scale. 5. `AC-NHL-5` Typing a Roman query returns
Urdu-titled nohas (§9).

### 5.5 `NHR` — Noha reader

**Purpose.** Read a noha with the reverence the text deserves.

**Visible to.** Every verified account.

**Layout.** A minimal app bar (title, script toggle, overflow). No ambient layer, no grain, no
shader, and **no entrance animation on the lyrics themselves** (`00-MASTER-DESIGN-BRIEF.md` restraint
rule 10). Body: the verse block, centred column, max width 640, Nastaliq 24 sp with the measured
natural `height` (≈ 2.05) and `TextLeadingDistribution.even`; Roman Urdu at 17–19 sp. Stanza
separator: a 1 px `#262626` rule with a 4 dp `#C8102E` diamond at its centre. Top and bottom carry a
`ShaderMask(dstIn)` gradient (`stops [0, 0.08, 0.90, 1]`) so lines dissolve into the black.

**Script toggle.** A segmented control offering **only the positions the noha actually carries** —
Urdu, Roman (when `hasRoman == true`) and English (when `lyricsEn` is present); the control is
hidden entirely below two positions. It opens on the position matching the member's app language and
degrades to whatever exists. Switching is an **in-place cross-fade** (`AnimatedSwitcher`,
shared-axis-Y ±0.15, 300 ms `Cubic(0.32,0.72,0,1)`) — never a page swap — so the reader keeps their
line. The Urdu column is wrapped in `Directionality.rtl` even when the app chrome is English, and
the Roman and English columns in `Directionality.ltr` even when the chrome is Urdu.

> **Amended 2026-08-13 (ADR-0017).** This was a two-position **Urdu ⇄ Roman** control. The client
> directed a third English position. English appears only where the committee authored it — see
> 04 §7.1 `lyricsEn`; nothing is machine-translated.

**Lyrics pending.** A noha whose body has not been entered yet shows a dignified panel — the title,
the reciter, and one line stating the text arrives when the committee adds it. Never a skeleton over
scripture, never a lookalike verse, never an error.

**FR-170** Verses sit at **opacity 0.10** and brighten to 1.0 as they approach the vertical centre,
driven by the `ScrollController` with a 200 ms colour lerp. Base opacity is 0.10 and never 0 — the
text is always faintly present.
**FR-171** **Text selection is not offered.** RTL Nastaliq selection is the least-tested path in the
engine; instead the overflow menu offers **Copy full text** and **Share**, and a long-press on a
stanza offers **Copy stanza**.
**FR-172** Lyrics are **never** animated as material: no scramble, no particles, no per-character
split, no blur reveal, no skeleton over them. While loading, the area is simply empty with the title
present.
**FR-173** Lyrics are never machine-translated. Transliteration between scripts is admin-authored
content in `lyricsRoman`, never generated at runtime.
**FR-174** Keep-awake is **on** while the reader is open and reverts on pop.
**FR-175** Audio playback and karaoke line-sync are **out of scope for Phase 1**: `nohaBodies` carries
no audio field and no audio package is on the approved dependency list (§13, OQ-1).

**States.** *Loading:* the app bar and title render immediately; the verse area is blank (never
skeletoned). If `nohaBodies/{id}` takes > 600 ms, a single 2 dp `#C8102E` progress line appears under
the app bar. *Empty:* `hasRoman == false` disables the toggle with the caption
`Roman script is not available for this noha.`; a missing `nohaBodies` document →
`The text of this noha is not available yet.` + Retry. *Error:* inline panel + Retry, title retained.
*Offline:* if the body is cached it renders normally; if not, the offline empty state. *RTL:* the
verse block is RTL regardless of app locale when Urdu is selected, and LTR when Roman is selected —
the toggle controls the block's direction independently of the app.

**AC:** 1. `AC-NHR-1` Switching Urdu ⇄ Roman preserves the scroll position within ±1 line.
2. `AC-NHR-2` No skeleton, blur, scramble or particle effect ever touches the lyrics.
3. `AC-NHR-3` Copy places the full text on the clipboard with **no** bidi control characters.
4. `AC-NHR-4` Reading a 40-stanza noha scrolls with zero frames > 40 ms on the reference device.
5. `AC-NHR-5` Nastaliq descenders are not clipped at any text scale from 100 % to 200 %.

### 5.6 `GAL` / `GAI` / `GAV` — Gallery

> **Amended by ADR-0021 D3, D4, D11:** layout follows the client's reference (By Events scroller over an All Albums list); a fourth item kind `document` (PDF ≤20 MB) with a `name`; the admin editor publishes in one action — *Add photographs* creates the album published, with *Keep private for now* as the secondary path. No visible sort-order field (D1).


**Visible to.** Every verified account. Open content.

#### `GAL` — Albums

Grid of album cards, 2 columns, gap 16, each with `coverUrl` (scrim solid for the first 20 %), the
localised title, and `itemCount` in `numeralOrnament`. Reveal animation: scale 0.94 → 1.0 + fade,
380 ms, delay = distance from the centre cell × 40 ms.

**FR-180** Albums with `itemCount == 0` are hidden from members (an album is created before its items
are uploaded).
**FR-181** Every image sets `memCacheWidth`; `PaintingBinding.instance.imageCache.maximumSizeBytes`
is capped per performance tier.

#### `GAI` — Album items grid

A quilted mosaic (4-column pattern `[2×2, 1×1, 1×1, 1×2]`, inverted repeat) built with a custom
`SliverGridDelegate` on framework primitives. Photo items show the image; `youtube` items show
`https://img.youtube.com/vi/{id}/hqdefault.jpg` with a play glyph; `link` items show a link glyph
tile.

#### `GAV` — Viewer

Full-screen, `#000000` ground, `Hero` from the tapped tile with `AspectRatio` at **both** ends so the
flight does not distort. Horizontal `PageView` across the album's photo items. Pinch/pan via
`InteractiveViewer` (`minScale 1.0`, `maxScale 4.0`, critically-damped release). Chrome (caption,
counter `3 / 24`, share, close) fades out after **2.5 s** idle over 400 ms and returns on tap.

**FR-182** The **global grain layer is excluded** from `GAV` — grain over a photograph of a real event
reads as a dirty lens.
**FR-183** Photographs are **never mirrored** in RTL; the `PageView` direction **does** mirror (swipe
from the trailing edge advances), and the counter is LTR-isolated.
**FR-184** Photographs receive no hover-tilt, no face parallax and no duotone crush.
**FR-185** Downloading an image to the device is **not** offered; **Share** is, which lets the user
choose "Save to Photos" themselves and keeps our media permission count at **zero** on both
platforms.
**FR-186** Tapping a `youtube` item leaves the viewer and opens the YouTube app (§5.7). Tapping a
`link` item opens an external browser after a confirmation sheet naming the destination host.

**States (all three).** *Loading:* pulse skeleton tiles at the exact mosaic geometry; in `GAV`, the
low-resolution thumbnail is shown scaled while the full image loads. *Empty:* `GAL` —
`The gallery is empty for now.`; `GAI` — cannot occur (FR-180) but is handled as
`This album has no photographs yet.` *Error:* a failed image renders a `surface2` tile with a
`Broken` glyph, never a red X, and retries on tap. *Offline:* cached thumbnails render; uncached tiles
show the broken-glyph placeholder with `Reconnect to load` on tap; `GAV` refuses to open an uncached
image with `This photograph is not saved on your device.` *RTL:* grids fill from the trailing edge,
staggers reverse, images and the counter do not mirror.

**AC:** 1. `AC-GAL-1` A pending member can browse albums, open the viewer and share — verified by
rules unit test for `gallery_albums/**` and `gallery_albums/*/items/**`. 2. `AC-GAL-2` Scrolling a
120-item album records RSS below 250 MB. 3. `AC-GAL-3` The Hero flight does not distort at any aspect
ratio. 4. `AC-GAL-4` Chrome auto-hides at 2.5 s and returns on a single tap. 5. `AC-GAL-5` No media
permission is declared in the merged Android manifest.

### 5.7 `YTL` — Videos

> **Amended by ADR-0021 D1, D3:** no Order field in the editor; Publish is the primary action.


**Purpose.** Recorded majalis and recitations, without a WebView and without a ToS surface.

**Visible to.** Every verified account (the items live under `gallery_albums`, which is open content).

**Layout.** A 2-column grid of 16:9 thumbnails from `img.youtube.com/vi/{id}/hqdefault.jpg` (no API
key required), each with a play glyph, the localised caption, and the source album's name in
`caption`.

**Query.** `collectionGroup('items') where type == 'youtube' order by sortOrder asc` — requires the
collection-group composite index declared in `firestore.indexes.json`.

**FR-190** Tapping opens the YouTube app via `url_launcher` with
`https://www.youtube.com/watch?v={id}`, `LaunchMode.externalApplication`. **No embedded player, no
WebView, and never any package that extracts stream URLs** (a ToS violation and an explicitly
forbidden dependency).
**FR-191** The video ID is parsed from `items.url` at write time by the admin editor and stored in
`url`; the reader never parses a URL at render time.
**FR-192** If no YouTube app or browser can handle the URL, show
`No app on this device can open YouTube.` rather than failing silently.

**States.** *Loading:* skeleton 16:9 tiles. *Empty:* `No videos have been added yet.` *Error:* inline
panel + Retry. *Offline:* cached thumbnails render; tapping shows `You need a connection to watch.`
*RTL:* the grid mirrors; thumbnails and the play glyph do not.

**AC:** 1. `AC-YTL-1` No `webview_flutter` or YouTube player package appears in `pubspec.yaml`.
2. `AC-YTL-2` A tap opens the YouTube app when installed and the browser otherwise. 3. `AC-YTL-3`
Thumbnails load without an API key. 4. `AC-YTL-4` A pending member can browse and play videos.

### 5.8 `ANL` / `AND` — Announcements

**Visible to.** `approved`, `admin`. Pending → `LFS` (`announcements`).

**`ANL` layout.** List of cards, newest first, on `surface3`. `priority >= 1` carries a 3 dp
leading `#C8102E` bar and the title at `h3`; `priority == 0` has no bar. Each card: title, first two
lines of the body (`TextOverflow.fade`), relative time (`2 days ago`) — exactly **one** metadata item
per row.

**`AND` layout.** Title (Gulzar 24 sp), published date, body (`bodyLg`, 17 sp, `height 1.6`), then a
**Share** action. No comments, no reactions, no view counter.

**Query.** `announcements where status=='published' order by publishedAt desc`, paged 20 with cursors.

**FR-195** Only `status == 'published'` documents are read by members; `draft` and `archived` are
invisible and are denied by rules, not filtered on the client.
**FR-196** Relative time is computed from server-offset time and refreshes on rebuild, never with a
per-second ticker.
**FR-197** During Muharram mode, announcements not linked to a majlis do not render as banners on
`HOM`; they remain fully readable in `ANL`.

**States.** *Loading:* 5 skeleton cards. *Empty:* `No announcements yet.` *Error:* inline + Retry.
*Offline:* cached list + chip; opening an uncached detail shows the offline empty state.
*RTL:* the priority bar moves to the trailing edge; the chevron mirrors.

**AC:** 1. `AC-ANL-1` A draft announcement is invisible to a member and denied at the rules layer.
2. `AC-ANL-2` A high-priority item is distinguishable without relying on colour alone. 3. `AC-ANL-3`
Deep-linking to an announcement as a pending member lands on `HOM` with `LFS` open.

### 5.9 `DON` — Donation

> **Amended by ADR-0021 D10:** no *Sample* badge beside the UPI ID.


**Purpose.** Present the organisation's UPI details for a **tax-exempt donation**, collected entirely
outside the app.

**Visible to.** `approved`, `admin`. Pending → `LFS` (`donation`).

**Layout.** Full black ground. A `#F5F5F5` plate, radius 20, padding 24, surrounded by the Sanad
frame, holding the QR image. It arrives from `{dy +60, scale 1.2} → {0, 1.0}` over 480 ms
`Curves.easeOutQuart` — handed to you, not displayed. One silver sheen passes across it **once**;
a looping shimmer would read as "loading" on the one screen where trust is the product. Below:
- `upiId` in a monospaced LTR-isolated row with **Copy UPI ID**, which morphs per glyph to `Copied`
  over a 30 ms cascade and resets after 2000 ms.
- `payeeName`.
- `instructions` (localised).
- The legal entity name, `registrationNumber`, and one line on how funds are used.
- A **Share** action (share sheet only — see FR-203).

**FR-200** The donation screen unlocks **nothing**: no badge, no tier, no ad-free state, no premium
content, no receipt record, no leaderboard, no thank-you animation. Donation confirmation is not a
feature of this app.
**FR-201** Wording is **Donate** / **Support** only. The words *Buy*, *Purchase*, *Membership fee*,
*Subscription*, *Checkout* and *Payment* never appear.
**FR-202** **Static QR image plus copyable UPI ID text only.** No payment SDK, no WebView checkout,
and **no `upi://pay` deep link** — with or without a prefilled amount.
**FR-203** The QR is **never saved to the device by the app**. **Share** hands the image to the OS
share sheet so the user chooses "Save to Photos" themselves, keeping media permissions at zero.
`share_plus` is called as `SharePlus.instance.share(ShareParams(...))` with a non-zero
`sharePositionOrigin` — omitting it crashes on iOS 26.
**FR-204** The QR loads from the bundled asset `config/donation.qrAssetPath` so it works offline;
`qrRemoteUrl`, when present and successfully fetched, overrides it. A failed remote fetch silently
falls back to the asset.
**FR-205** The QR plate is **never** rendered dark-on-light-inverted and is **never mirrored in RTL**
(mirroring breaks the code). It is wrapped in an explicit `Directionality.ltr`.

**States.** *Loading:* the plate renders as a `#F5F5F5` rectangle with a pulse; text skeletons below.
*Empty:* if `config/donation` is missing, show `Contribution details are not published yet.` and the
committee contact. *Error:* inline + Retry, with the bundled asset QR still shown if available.
*Offline:* fully functional from the bundled asset and cached config; the chip shows. *RTL:* all text
mirrors; the QR, the UPI ID and the registration number do not.

**AC:** 1. `AC-DON-1` No `upi://` URI is constructed anywhere in the codebase (grep-verifiable).
2. `AC-DON-2` Airplane mode still shows a scannable QR. 3. `AC-DON-3` The screen renders the entity
name and registration number in the same viewport as the QR. 4. `AC-DON-4` In `ur` the QR is not
mirrored and still scans. 5. `AC-DON-5` Nothing on this screen changes any user state.

### 5.10 `CMT` — Committee

> **Amended by ADR-0021 D1, D2:** a committee entry is name, designation, optional phone, optional photograph. `whatsappE164` and the Order field are withdrawn from the editor and the card; `sortOrder` is assigned automatically.


**Purpose.** Reach the right person.

**Visible to.** `approved`, `admin`. Pending → `LFS` (`committee`). This members-only posture is what
keeps the GDPR Art. 9(2)(d) position intact for a religious-membership body.

**Layout.** Ordered by `sortOrder`. Each row: 56 dp circular `photoUrl` (or initials on `surface4`),
`name` (localised), `designation` (localised, `caption` `fgTertiary`), and trailing actions: **Call**
and **WhatsApp**.

**FR-210** **Call** builds the URI with `Uri(scheme: 'tel', path: phoneE164)` — never
`Uri.parse('tel:+91 98765 43210')`, which breaks on spaces.
**FR-211** **WhatsApp availability is probed with the `whatsapp://` custom scheme**, never with
`canLaunchUrl('https://wa.me/…')` — a browser always claims `https`, so that check always returns
true. If the probe fails, the WhatsApp button is **hidden**, not shown broken.
**FR-212** `AndroidManifest.xml` declares `<queries>` as a sibling of `<application>` for `https`,
`tel`, `mailto`, `geo`, Custom Tabs, and `<package android:name="com.whatsapp"/>` plus
`com.whatsapp.w4b`. iOS declares `LSApplicationQueriesSchemes`.
**FR-213** The committee list is never exported, never shared as a whole, and has no "share all"
action. Individual contact sharing is not offered in Phase 1.
**FR-214** Committee portraits may carry the desaturate + 12 % crimson overlay treatment **at
thumbnail size only**, never at full size and never on majlis photography.

**States.** *Loading:* 6 skeleton rows with a circle leading. *Empty:*
`Committee details are being prepared.` *Error:* inline + Retry. *Offline:* cached list renders and
**Call** still works (`tel:` is a URI, not a network call). *RTL:* avatar moves to the trailing edge;
phone numbers stay LTR-isolated with an LRM before the leading `+`.

**AC:** 1. `AC-CMT-1` With WhatsApp uninstalled, no WhatsApp button is visible. 2. `AC-CMT-2`
`tel:+919876543210` dials correctly from the `ur` locale. 3. `AC-CMT-3` A pending member cannot read
`committee/**` (rules unit test). 4. `AC-CMT-4` No screen offers a bulk export of the directory.

### 5.11 `ABT` — About

**Purpose.** Who the Anjuman is, since 2024.

**Visible to.** **Every authenticated state, including `otpPending`**, because it reads `config/app`
(§12.2). Also reachable from `WEL` in Phase 1.5 if the client asks; not linked pre-auth today.

**Layout.** Alam at 96 dp, wordmark, `Allahabad · Est. 2024`, then `config/app.aboutUs` (localised,
`bodyLg`), then a contact block from `config/app.contact` (phone, WhatsApp, email, address), then
links: **Privacy policy** (`privacyPolicyUrl`), **Delete my account** (`deletionUrl`, the public web
URL required by Play), **Open-source licences** (`showLicensePage`, which lists the OFL fonts
registered via `LicenseRegistry.addLicense`).

**FR-220** Font licences (**SIL OFL 1.1 for Gulzar, Noto Naskh Arabic, Noto Nastaliq Urdu and
Inter**) are registered at startup via `LicenseRegistry.addLicense()`, are visible in the licences
page and are rendered on `LGN`. This is a licence obligation, not a nicety.

**States.** *Loading:* skeleton paragraphs. *Empty:* falls back to the bundled seed text.
*Error:* bundled seed text + a quiet retry. *Offline:* identical (seed + cache). *RTL:* mirrors;
the Alam does not.

**AC:** 1. `AC-ABT-1` Renders on a first launch with no network from the bundled seed. 2. `AC-ABT-2`
Both the privacy policy and the account-deletion URLs open in an external browser. 3. `AC-ABT-3` The
licences page lists all four bundled font families.

### 5.12 `SET` — Settings

**Visible to.** Every authenticated state (contents vary).

**Sections and rows.**

| Section | Row | Behaviour |
|---|---|---|
| Language | Three radio rows | Opens the same control as `LNG`; applies instantly (FR-065) |
| Notifications | Master state | If granted: four category switches. If denied: a single `Open notification settings` row (FR-072) |
| Notifications | `majlis_reminders`, `announcements`, `broadcasts` | Per-category topic/preference toggles; `application_updates` is shown as always-on with the caption `Required while your membership is under review` |
| Privacy | Five consent rows | The same five purposes as `REG` (§4.1); withdrawal is one tap and calls `setConsent` with `granted: false`, which appends to `history[]` in the same transaction (FR-081) — the client never writes `users/{uid}/consents/**` directly |
| Privacy | `Privacy notice` | Opens the trilingual notice with its `noticeVersionHash` |
| Account | `Profile` | → `PRF` |
| Account | `My application` | → `APS` (hidden when `approved`) |
| Account | `Sign out` | Confirmation dialog, then FR-012 |
| Account | `Delete my account` | → `DEL` |
| Data | `Clear cached images` | Clears the `cached_network_image` store; never clears Firestore persistence |
| About | `About the Anjuman` | → `ABT` |
| About | `App version` | `1.4.0 (128)` from `package_info_plus`, LTR-isolated |
| Committee | `Admin portal` | **Visible only when the ID token carries `admin == true`** → `ADH` |

**FR-225** There is **no theme setting**. The app is dark-only by design; a light theme is not in
Phase 1 and no toggle is shown.
**FR-226** Withdrawing `directory_listing` removes the member from `ADM`'s member-visible directory
within one snapshot cycle. Withdrawing `push_notifications` deletes the device's token document.
**FR-227** No destructive action occurs without an explicit confirmation (`15-AI-EXECUTION-CONTRACT.md`).

**States.** *Loading:* rows render with their labels immediately; only values skeleton. *Empty:* n/a.
*Error:* a failed toggle reverts with a snackbar naming the cause. *Offline:* language and cache rows
work; consent toggles queue and show `Will sync when online`. *RTL:* switches move to the trailing
edge; chevrons mirror.

**AC:** 1. `AC-SET-1` The admin row is absent for a member and present for an admin, and forging it
client-side still cannot reach `/admin/**` data (rules unit test). 2. `AC-SET-2` Consent withdrawal is
exactly one tap. 3. `AC-SET-3` With notifications permanently denied, the settings deep link opens the
system page.

### 5.13 `PRF` — Profile (editing is inline; there is no separate `EPF` route)

**Amended 2026-08-15 — what shipped.** Editing happens **in place on `PRF`**, not on a second
route. The section swaps its read-only rows for a two-field form and back. `EPF` as a pushed screen
is withdrawn: a member editing two fields does not need a route transition, and one screen means one
place where the editable/read-only split is decided.

**`PRF` layout.** The member card: Sanad frame, name, `photoUrl` at 88 dp, member since `createdAt`,
status chip (`Approved member` `#C8102E` fill / `Under review` `surface3` / `Not approved`
`surface3`), `Committee admin` beneath it when the account carries the role. Then the held fields as
rows: full name, email, phone (LTR-isolated), address, year of birth (LTR-isolated). Actions:
**Change photograph**, **Remove photograph** (only when one is set), **Edit profile**, and — last on
the screen — **Sign out**.

**FR-229** **Sign out lives here, and it is the app's only exit.** It renders whenever anyone is
signed in, **independently of whether `users/{uid}` could be read** — a refused, slow or absent
record must never be able to trap a session on a device. One confirmation sheet precedes it, saying
in plain words that the membership record is unchanged. `SET` §5.12 repeats the same row and calls
the same shared sheet.
**FR-230** `email` is **not editable** in Phase 1: it is the sign-in identity and an `emailIndex`
key. The row shows `Contact the committee to change your email address.`
**FR-231** *Deferred past Phase 1.* `phoneE164` is **not** member-editable — the uniqueness move is
a server transaction and no callable exists for it. `firestore.rules` refuses any client write
naming the field, and the row shows `Contact the committee to change this.` Reinstating member
editing requires a `changePhone` callable plus the `phoneIndex` transaction, and this FR rewritten.
**FR-232** *Deferred past Phase 1*, on the same terms: `yearOfBirth` is server-owned and shows the
same line. The 18+ floor is therefore enforced only at registration, where it is declared.
**FR-233** Changing `photoUrl` uploads a new `profile_photos/{uid}/avatar_{millis}.jpg` (re-encoded
to a 480 px JPEG by `GalleryPhotoPipeline`, well inside the 2 MB storage rule), writes `photoUrl`,
**then** deletes the previous object (EC-076). A failure leaves at most one orphan. Removing a
photograph writes `photoUrl: ''` rather than deleting the key, because `chg().hasOnly([...])`
permits the field and `opt()` accepts an empty string.
**FR-234** `status`, `role`, `email`, `phoneE164`, `phoneRaw`, `yearOfBirth`, `deceased`,
`createdAt` and `isAdult` are **not** client-writable; rules deny any client write touching them.
The owner-writable set is exactly `displayName`, `address`, `photoUrl`, `localePref` (+ `updatedAt`).
**FR-235** A profile edit **does not** re-open the application or change `status`.
**FR-236** Rows the member cannot change are **shown, not hidden**, each with one line naming who to
ask. A member is entitled to see everything held about them (docs/12 §5); hiding the immutable
fields would defeat that while looking tidier.

**States.** *Loading:* skeleton card at the card's own height, so nothing jumps. *Unreadable
record:* `Your record could not be loaded…` in a panel — **with sign out still beneath it**.
*Empty:* a missing `photoUrl` renders initials on `surface4`; a missing value renders an em dash
rather than collapsing the row. *Error:* one snackbar per outcome, distinguishing offline, refused
by the committee's rules, and an unusable image. *Offline:* `PRF` renders from cache; a save reports
`You need a connection to save changes.` after 20 s rather than hanging on a future that never
completes. *RTL:* mirrors; email, phone and year stay LTR-isolated.

**AC:** 1. `AC-PRF-1` A member cannot change their own `status` or `role` by any client path (rules
unit test). 2. `AC-PRF-2` Sign out is reachable when the `users/{uid}` read yields nothing
(`test/profile_test.dart`). 3. `AC-PRF-3` Every screen reachable from More offers a way back, and
Profile offers a way out (`test/navigation_smoke_test.dart`).

### 5.14 `NTC` — Notifications centre

> **Amended by ADR-0021 D5:** the OS notification-permission dialog is shown once, on first entry to the shell after sign-in — not deferred to a moment of value. No storage permission is ever requested.


**Purpose.** A complete history, independent of whether the OS ever displayed a notification.

**Visible to.** Every verified account. Pending members receive `application_updates` here.

**Layout.** `SliverAnimatedList` of rows from `users/{uid}/notifications` ordered by `createdAt desc`,
paged 30. Each row: category glyph, title, one body line, relative time. Unread rows carry a 6 dp
`#C8102E` dot on the leading edge and a `surface3` fill; read rows are `surface2`.

**FR-240** Tapping a row marks it read locally and in Firestore, then routes by `{type, refId}`
(FR-044). A gated target for a non-approved member lands on `HOM` with `LFS` open — the row is still
marked read.
**FR-241** `Mark all as read` is in the app bar overflow, batched at 500 writes per commit.
**FR-242** Insertion animates at 320 ms with `SizeTransition` + fade + `dy 16 → 0`, ζ 1.07, no bounce.
**FR-243** There is no badge count anywhere except a single dot on the `HOM` bell.

**States.** *Loading:* 6 skeleton rows. *Empty:* `Nothing yet. Notices from the committee will appear
here.` *Error:* inline + Retry. *Offline:* cached list + chip; marking read queues. *RTL:* the dot and
glyph move to the trailing edge; the insert animation slides from the mirrored side.

**AC:** 1. `AC-NTC-1` A push received while the app was killed appears here after next launch.
2. `AC-NTC-2` Tapping an event notification as a pending member opens `LFS`, not an error.
3. `AC-NTC-3` `Mark all as read` on 400 items completes without an ANR.

### 5.15 `DEL` — Account deletion

**Purpose.** Satisfy the in-app deletion path required by Play policy (a public web URL also exists
at `config/app.deletionUrl`) and the DPDP erasure right.

**Visible to.** Every authenticated state.

**Layout.** Heading `Delete your account`. An itemised list of exactly what is deleted and what is
retained:

| Deleted | Retained |
|---|---|
| `users/{uid}` and all subcollections (tokens, favourites, notifications, consents, private/meta) | Photographs already published in the gallery, which are organisational records and not linked to your account |
| `applications/{uid}` including `formData` and `history[]` | Aggregate, non-identifying counts |
| `roles/{uid}`, `phoneIndex/{e164}`, `emailIndex/{emailLower}` | — |
| Storage `profile_photos/{uid}/**` | — |
| The Firebase Auth account | — |

Then a password re-entry field, then a **hold-to-confirm** control: a 3000 ms linear fill with haptics
at 25 / 50 / 75 % and `heavyImpact()` on completion.

**FR-250** Deletion requires **recent authentication**. The password field re-authenticates via
`reauthenticateWithCredential` immediately before the callable is invoked.
**FR-251** `deleteAccount` performs the cascade server-side in one function invocation, deleting
subcollections in batches of 500, and finally `admin.auth().deleteUser(uid)`.
**FR-252** **An admin who is one of only two admins cannot delete their account.** The callable
returns `failed-precondition` and the UI shows `Promote another committee member to admin before
deleting your account.` (mirrors the `setAdminRole` min-2-admins rule).
**FR-253** Deletion is **immediate**, not a scheduled soft-delete, and there is no undo. The screen
says so before the hold-to-confirm.
**FR-254** On success the app signs out, clears `shared_preferences` except `localePref`, and lands on
`WEL` with a single confirmation snackbar. A confirmation email is enqueued to `mail/{id}` with the
`account_deleted` template.
**FR-255** A `deceased` member's record is **never** deleted by this path; `deceased` is an
administrative flag set in `ADM` and does not remove the record.

**States.** *Loading:* the hold control becomes a determinate progress bar; the screen is
non-interactive but visible. *Empty:* n/a. *Error:* `wrong-password` inline on the field; other
failures via the taxonomy with the account untouched. *Offline:* the hold control is disabled with
`You need a connection to delete your account.` *RTL:* the hold fill animates from the trailing edge.

**AC:** 1. `AC-DEL-1` After deletion, signing in with the same credentials fails with
`user-not-found`. 2. `AC-DEL-2` `phoneIndex` and `emailIndex` entries are gone, so the same phone and
email can register again. 3. `AC-DEL-3` The last-but-one admin is blocked with the exact message.
4. `AC-DEL-4` A single tap on the hold control does nothing.

### 5.16 `MOR` — More (tab 5)

A plain list, each row 64 dp, with lock glyphs where applicable:
`Announcements`* · `Videos` · `Donation`* · `Committee`* · `Notifications` · `Profile` ·
`Settings` · `About` · `Admin portal` (admins only).
`*` = gated; the row stays visible with a lock glyph and opens `LFS`.

**FR-260** `MOR` never hides a gated row. Visibility of what membership brings is deliberate.

**States.** *Loading/Empty/Error:* n/a (static). *Offline:* fully functional. *RTL:* chevrons mirror.

**AC:** 1. `AC-MOR-1` A pending member sees all rows, three with lock glyphs. 2. `AC-MOR-2` The admin
row appears only with the `admin` claim.

---

## 6. Admin portal

### 6.1 Shared admin patterns

**Visible to.** ID-token claim `admin == true` **and** `roles/{uid}.admin == true`. Every admin write
is additionally enforced by Security Rules reading `roles/{uid}`; the client check is cosmetic.

**FR-270** The admin portal uses a **different motion register**: 250 ms, fade only, no translate, no
spring, stagger ≤ 30 ms. The grain overlay and all ambient layers are **excluded** from admin tables.
**FR-271** Every admin surface is trilingual for *chrome* and always shows content fields in all three
scripts, never only the admin's current locale.
**FR-272** **The trilingual field group** is the portal's central component. Three tabs
`EN · اردو · Roman`, each holding the same field. A completeness pip per tab: filled `#C8102E` when
non-empty, hollow `#2A2A2A` when empty. Saving with `en` empty is blocked; saving with `ur` or
`urLatn` empty is allowed with a one-time confirmation `Members using this language will see the
English text.` (the fallback chain, §0.3).
**FR-273** **No machine translation and no machine transliteration is performed at runtime.** An
admin-side transliteration *draft* helper is out of scope for Phase 1 (OQ-4). Noha lyrics may never be
machine-translated under any circumstance.
**FR-274** Every destructive admin action (delete, unpublish, reject, demote) uses **hold-to-confirm**
(3000 ms, haptics at 25/50/75 %, `heavyImpact()` on completion) — never a plain dialog with a red
button.
**FR-275** Every content write sets `updatedAt` (server) and `updatedBy` (the admin's uid), and
`schemaVersion` where the collection defines it. `createdAt` is written once and never modified.
**FR-276** Editors are **draft-first**: a new document is created with `status: 'draft'` on first save.
Publishing is a separate, explicit action with its own confirmation.
**FR-277** Image uploads are compressed client-side with `flutter_image_compress` to a maximum 1920 px
long edge, JPEG q 82, and rejected above 2 MB post-compression. Uncompressed 12 MP uploads are the
single largest bill-shock source at this scale.
**FR-278** All admin lists paginate with cursors, 25 per page, and every stream carries a `limit()`.
**FR-279** An admin acting on their own record is blocked where it would break an invariant
(self-demotion below two admins, self-rejection, self-deletion as one of two admins).

**Shared states for every admin list.** *Loading:* 8 skeleton rows. *Empty:* the collection's own
empty copy plus a **Create** button. *Error:* inline panel + Retry; loaded rows retained.
*Offline:* cached rows render with the chip and **every write control is disabled** with
`Admin changes need a connection.` — optimistic admin writes are deliberately not offered, because a
queued approval that silently applies hours later is worse than a blocked button. *RTL:* the portal
mirrors fully; numeric columns, timestamps and IDs stay LTR-isolated.

### 6.2 `ADH` — Admin dashboard

**Layout.** A 2-column tile grid of live counts, then a recent-activity feed.

| Tile | Query | Tap target |
|---|---|---|
| `Applications waiting` | `applications where status=='pending'` count | `ADA` filtered to pending |
| `Members` | `roles where approved==true` count | `ADM` |
| `Published majalis` | `events where status=='published'` count | `ADE` |
| `Drafts` | `events where status=='draft'` + `announcements where status=='draft'` | `ADE` / `ADN` |
| `Nohas` | `nohas` count | `ADO` |
| `Albums` | `gallery_albums` count | `ADG` |

Below: `admin_notifications` ordered `createdAt desc`, limit 25, each row showing `type`, a resolved
label, and relative time. A row is dimmed once the current admin's uid is in `readBy[]`.

**FR-280** Counts use Firestore **aggregation `count()`** queries, not full document reads — Firestore
bills per document read and a naive count of a 3,000-member collection costs 3,000 reads per refresh.
**FR-281** Quick actions row: `New majlis` · `New announcement` · `Broadcast`.
**FR-282** Tapping a notification adds the admin's uid to `readBy[]` (`arrayUnion`) and routes to the
referenced document.

**AC:** 1. `AC-ADH-1` Counts refresh within 10 s of a change made in another session. 2. `AC-ADH-2` A
non-admin who reaches `/admin` by URL is redirected to `/home` and reads nothing. 3. `AC-ADH-3` The
dashboard costs fewer than 40 document reads per load.

### 6.3 `ADA` — Applications review

**List.** Segments `Pending · Approved · Rejected`. Rows: photo, `displayName`, `phoneE164`
(LTR-isolated), `submittedAt` relative, and a resubmission counter when `history.length > 1`.
Sorted `submittedAt asc` for Pending (oldest first — nobody should wait longest by accident) and
`decidedAt desc` for the other two.

**Detail (`/admin/applications/:uid`).** The full `formData` in a labelled table:
`displayName`, `email`, `phoneE164` + `phoneRaw`, `address`, `yearOfBirth` with the derived age,
`photoUrl` (tap to view full size), `localePref`, `submittedAt`. Below: `history[]` rendered as a
timeline (`{status, by, at, remarks}` per entry). Then the decision block:
- **Approve** — filled `#C8102E`, hold-to-confirm.
- **Reject** — bare button; opens a sheet with a **required** `remarks` field (trilingual field group,
  `en` required), min 10 characters, max 500; then hold-to-confirm.
- **Request changes** is **not** in Phase 1; rejection with remarks plus the member's Re-apply path
  covers it.

**FR-285** Both decisions go through the callable `decideApplication({uid, decision, remarks})` with
`enforceAppCheck: true`. The admin client never writes `users/{uid}.status`, `roles/{uid}` or
`applications/{uid}` directly; rules deny it.
**FR-286** `decideApplication` is **idempotent**: deciding an already-decided application with the same
decision is a no-op returning success; deciding it differently appends a new `history[]` entry and
applies the new decision.
**FR-287** An admin cannot decide their **own** application (`failed-precondition`).
**FR-288** Rejection **requires** non-empty remarks. Approval remarks are optional.
**FR-289** Duplicate-detection banner: if another `users` document shares this `phoneE164` or
`emailLower`, the detail screen shows an amber-free (`fgTertiary`, `Broken` glyph) warning row linking
to the other record. The index sentinels make true duplicates impossible, but near-duplicates (same
person, second phone) are flagged for judgement.
**FR-290** The full effect of `decideApplication` is specified in §7.

**States.** *Loading:* skeleton table. *Empty:* `No applications are waiting.` *Error:* the decision
buttons re-enable and the failure is shown with its code; nothing is applied partially. *Offline:*
decision controls disabled (FR-279 shared state). *RTL:* the table mirrors; phone, email, year and
timestamps stay LTR-isolated; the photo is not mirrored.

**AC:** 1. `AC-ADA-1` Approving updates `users`, `roles`, `applications`, `private/meta.refreshTime`,
enqueues one email and one push, and creates one member notification — all or nothing. 2. `AC-ADA-2`
Rejecting without remarks is impossible from the UI **and** refused by the callable. 3. `AC-ADA-3` Two
admins approving the same application concurrently produce one approval and one no-op. 4. `AC-ADA-4`
The member's app unlocks within 10 s (FR-008). 5. `AC-ADA-5` An admin cannot decide their own
application.

### 6.4 `ADM` — Members directory (admin)

**List.** Search field (exact phone, exact email, or same-script name prefix — see FR-399; `users`
carries no `searchTokens`, so this search is **not** cross-script), filter chips `All · Approved · Pending · Rejected · Admins · Deceased`. Rows: photo, name,
designation-free, status chip, phone.

**Detail.** All `users/{uid}` fields read-only except:
- **Mark as deceased** — toggles `deceased`. A deceased member's record is retained, hidden from the
  member-facing directory, excluded from all notification fan-outs, and shown in `ADM` with a
  `Broken`-style marker and no colour treatment. It is never auto-deleted (FR-255).
- **Make admin / Remove admin** — routes to `ADL`'s confirmation flow (`setAdminRole`).
- **View application** → `ADA` detail.

**FR-295** The admin members directory is the **only** place a full member list exists in the product.
There is no member-facing directory in Phase 1 beyond the committee list; `directory_listing` consent
is captured now for a Phase 2 feature and is honoured by excluding non-consenting members from any
future member-facing list. State this plainly in the consent copy.
**FR-296** There is **no export, no CSV, no bulk share** of member data anywhere in the app. Sharing
the member list outside the organisation would break the GDPR Art. 9(2)(d) position.
**FR-297** Admins cannot edit another member's `formData`; corrections are made by the member on `PRF`
or by rejection + re-apply.

**AC:** 1. `AC-ADM-1` No export control exists (grep-verifiable: no CSV/share-all path).
2. `AC-ADM-2` Marking a member deceased removes them from the next notification fan-out.
3. `AC-ADM-3` Searching a full phone number in any accepted format resolves to exactly one member via
   the `phoneIndex` sentinel; searching a name matches only the script it was stored in, and the UI
   states that limitation (FR-399, OQ-6).

### 6.5 `ADE` — Events CRUD

**Editor fields.**

| Field | Control | Rules |
|---|---|---|
| `title` | trilingual group | `en` required, 3–120 chars per script |
| `description` | trilingual multiline | optional, ≤ 4000 chars per script |
| `speaker` | trilingual group | optional, ≤ 120 chars per script |
| `venueName` | trilingual group | `en` required, ≤ 160 chars per script |
| `startAt` | date + time picker | required |
| `endAt` | date + time picker | required, must be `> startAt`, max +18 h |
| `tzId` | IANA zone picker | default `Asia/Kolkata`, required |
| `hijri` | day/month/year + free-text `label` | admin-entered is truth; `source: 'admin'`. A **Calculate** button fills it from `startAt` + `config/calendar.hijriOffsetDays` and sets `source: 'calculated'` |
| `mapUrl` | URL field | optional, must parse and be `https` |
| `geo` | lat/lng or "pick on map" | optional; both or neither |
| `imageUrl` | image picker + upload | optional, FR-277 |
| `notifyOnPublish` | switch | default **on** |
| `status` | `draft` / `published` / `cancelled` | draft-first (FR-276) |

Every length cap in this table — and in §6.6, §6.7 and §6.9 — is **owned by `04-DATA-MODEL.md`
§6/§7** and reproduced here for the editor. Where a number here and a number there disagree, `04`
wins and this table is the defect.

**FR-300** `localDayKey`, `crossesMidnight` and `searchTokens` are **computed server-side** by the
`events/{id}` write trigger (`onEventPublished`), which runs on every write, not only on publish:
`localDayKey` from `startAt` in `tzId` on the **04:00 community-day boundary**; `crossesMidnight` from
`startAt`/`endAt` in `tzId`; `searchTokens` from all three scripts of `title`, `speaker`, `venueName`
and `hijri.label` per §9. Any client-supplied value for these three fields is advisory and is
overwritten.
**FR-301** Push notifications are sent **only** on a `draft → published` transition with
`notifyOnPublish == true`. Re-publishing an already-published event never re-notifies. Editing a
published event never notifies.
**FR-302** The Hijri block always shows which source is in force, and members see the `approx.` marker
for `calculated` (FR-048).
**FR-303** Two events on the same Gregorian date may carry different `hijri` values, and the model must
accept it without warning.
**FR-304** Setting `status: 'cancelled'` keeps the document visible to members with a `Cancelled` chip
(FR-142) and removes it from the reminder job. It never deletes.
**FR-305** Deleting an event is possible only from `draft` or `cancelled`, with hold-to-confirm, and
also deletes its Storage image.

**AC:** 1. `AC-ADE-1` A 20:00 IST event created from a device set to UTC still gets the correct
`localDayKey`. 2. `AC-ADE-2` A 23:00 → 04:00 event has `crossesMidnight == true` and one
`localDayKey`. 3. `AC-ADE-3` Publishing with `notifyOnPublish` on sends exactly one push per approved
member device. 4. `AC-ADE-4` Editing a published title does not send a push. 5. `AC-ADE-5` A title
entered only in `en` saves after the fallback confirmation and renders in all three locales.

### 6.6 `ADN` — Announcements CRUD

Fields: `title` (trilingual, `en` required, ≤ 120), `body` (trilingual multiline, `en` required,
≤ 4000), `priority` (**int**: `0` normal · `1` important · `2` urgent — see `04-DATA-MODEL.md` §7.3), `status` (`draft` / `published` / `archived`),
`publishedAt` (server-set on publish).

**FR-310** `onAnnouncementPublished` fans out on the `draft → published` transition only.
**FR-311** `priority >= 1` changes presentation only (a 3 dp leading bar and `HOM` placement); it
never changes the notification channel, never plays a sound, and never bypasses a user's category
preference.
**FR-312** `archived` hides the announcement from members without deleting it.

**AC:** 1. `AC-ADN-1` A draft is invisible to members at the rules layer. 2. `AC-ADN-2` Publishing
sends exactly one push wave. 3. `AC-ADN-3` Archiving removes it from `ANL` within one snapshot cycle.

### 6.7 `ADO` — Nohas CRUD

Two documents are edited together: `nohas/{id}` (metadata) and `nohaBodies/{id}` (lyrics).

| Field | Control | Rules |
|---|---|---|
| `title` | trilingual group | `en` required, ≤ 120 |
| `poet` | single text | optional, ≤ 80 |
| `reciter` | single text | optional, ≤ 80 |
| `tags[]` | chip input | ≤ 10 tags, each ≤ 24 chars, lower-cased on write |
| `featured` | switch | default off |
| `sortOrder` | integer | default = max + 10 |
| `lyricsUrdu` | large RTL Nastaliq editor | required, ≤ 20,000 chars — refused **in the editor** above the cap, never at save time |
| `lyricsRoman` | large LTR editor | optional, ≤ 20,000 chars, same refusal |
| `hasRoman` | **derived, not a control** | `lyricsRoman.trim().isNotEmpty` |

**FR-315** The editor writes `nohas/{id}` and `nohaBodies/{id}` in **one batch**; a body without
metadata, or metadata without a body, must never exist.
**FR-316** `hasRoman` is computed on write and is never set by hand.
**FR-317** `searchTokens` for a noha are computed from all three scripts of `title`, plus `poet`,
`reciter` and `tags[]` — never from the lyrics (a 20,000-character body would blow the **120**-token
cap and the 1 MiB document limit).
**FR-318** The Urdu editor renders in Nastaliq at 22 sp in an **unbounded-height** container, never
clipped, with `TextAlign.start` and no `letterSpacing`.
**FR-319** A live **preview** action opens the real `NHR` in a modal so the admin sees exactly what a
member sees, in both scripts.
**FR-320** Deleting a noha deletes both documents and every `users/*/favorites/{nohaId}` reference is
tolerated as a dangling key: `NHL` filters favourites whose noha no longer resolves rather than
attempting a fan-out delete.

**AC:** 1. `AC-ADO-1` Saving creates exactly two documents in one batch. 2. `AC-ADO-2` Clearing the
Roman field sets `hasRoman: false` and disables the toggle in `NHR`. 3. `AC-ADO-3` A 20,000-character
Urdu body saves and renders without clipping. 4. `AC-ADO-4` `searchTokens` never contains lyric words.

### 6.8 `ADG` — Gallery CRUD

**Albums.** Fields: `title` (trilingual, `en` required), `coverUrl` (chosen from the album's items or
uploaded), `eventId` (optional link to an event), `createdAt`. `itemCount` is **maintained by the
editor on every item add/remove in the same batch** — it is a denormalized counter, and its only
consumers are `GAL`'s hidden-if-zero rule and the album card.

**Items.** Add sheet with three types:
- `photo` — multi-select via the **Android Photo Picker** (`image_picker`), compressed per FR-277,
  uploaded to `gallery/{albumId}/{itemId}.jpg`, `thumbUrl` generated client-side at 480 px.
- `youtube` — paste a URL; the editor extracts and stores the 11-character video ID in `url`
  (FR-191) and derives `thumbUrl` from `img.youtube.com`.
- `link` — a URL plus a caption.
Each item has `caption` (trilingual, optional) and `sortOrder` (drag to reorder).

**FR-325** **Zero media permissions are declared.** The system photo picker is used, and the merged
manifest is audited so any plugin-injected `READ_MEDIA_IMAGES` is stripped with `tools:node="remove"`.
**FR-326** Upload is resumable per file with a visible per-file progress row; a failed file is retried
individually, never restarting the batch.
**FR-327** Deleting an item deletes the Storage object and decrements `itemCount` in the same batch.
Deleting an album requires the album to be empty.

**AC:** 1. `AC-ADG-1` Uploading 20 photos produces 20 items, `itemCount == 20`, and no orphaned Storage
objects. 2. `AC-ADG-2` No media permission appears in the merged manifest. 3. `AC-ADG-3` A cancelled
upload leaves neither a document nor an object. 4. `AC-ADG-4` Reordering persists `sortOrder` for every
affected item in one batch.

### 6.9 `ADC` — Committee CRUD

Fields: `name` (trilingual, `en` required, ≤ 80 per script), `designation` (trilingual, `en` required,
≤ 80 per script), `phoneE164` (normalised per §10), `whatsappE164` (optional, defaults to
`phoneE164`), `photoUrl`, `sortOrder` (drag to reorder), `status` (`draft` / `published`, draft-first
per FR-276). Caps are owned by `04-DATA-MODEL.md` §7.5.

**FR-330** Committee entries are **content, not accounts**. Creating one does not create a user, does
not grant admin, and does not appear in `ADM`.
**FR-331** `phoneE164` and `whatsappE164` are validated and normalised identically to the enrollment
phone, but **without** the `phoneIndex` uniqueness check (a shared office number is legitimate).

**AC:** 1. `AC-ADC-1` A committee entry never appears in the members directory. 2. `AC-ADC-2` An
invalid phone is refused with the same message as registration. 3. `AC-ADC-3` Reordering persists.

### 6.10 `ADD` — Donation configuration

Edits the single document `config/donation`: `qrAssetPath` (a picker over the bundled asset list),
`qrRemoteUrl` (optional upload), `upiId`, `payeeName`, `instructions` (trilingual), and
`registrationNumber`.

**FR-335** `upiId` must match `^[A-Za-z0-9._-]{2,64}@[A-Za-z]{2,32}$` and is stored lower-cased with
all bidi controls stripped.
**FR-336** The editor shows a **live preview of `DON` exactly as a member sees it**, including the QR
plate, before saving.
**FR-337** The editor never constructs a `upi://` URI, and there is no field for an amount.
**FR-338** `registrationNumber` and `payeeName` are required; the screen cannot be saved without them
(store policy requires the legal entity and registration to appear alongside the QR).

**AC:** 1. `AC-ADD-1` Saving without `registrationNumber` is refused. 2. `AC-ADD-2` A malformed UPI ID
is refused with an inline message. 3. `AC-ADD-3` The preview matches `DON` pixel-for-pixel in all three
locales.

### 6.11 `ADB` — App configuration

Edits `config/app` (`minSupportedVersion`, `aboutUs` trilingual, `contact`, `privacyPolicyUrl`,
`deletionUrl`) and `config/calendar` (`hijriOffsetDays`, `seasonStart`, `seasonEnd`).

**FR-340** Raising `minSupportedVersion` is presented as what it is: a **hard gate that will lock every
member below that version out of the app**. It requires typing the version string to confirm, in
addition to hold-to-confirm.
**FR-341** `hijriOffsetDays` is constrained to `-2 … +2` and its help text explains that it applies to
**calculated** dates only, after the local moon-sighting announcement, and that admin-entered event
dates are unaffected.
**FR-342** `privacyPolicyUrl` and `deletionUrl` must both be non-empty `https` URLs; the screen cannot
be saved with either blank, because both are Play policy requirements.
**FR-343** Setting `seasonStart`/`seasonEnd` changes `HOM`'s composition for every member; the editor
says so and previews the resulting date range in the Gregorian and Hijri calendars.

**AC:** 1. `AC-ADB-1` Saving an empty `deletionUrl` is refused. 2. `AC-ADB-2` Raising
`minSupportedVersion` requires the typed confirmation. 3. `AC-ADB-3` Changing `hijriOffsetDays` shifts
every *calculated* date in the app and no *admin-entered* date.

### 6.12 `ADX` — Broadcast composer

**Purpose.** Send one message to the membership quickly, and leave a permanent record.

**Design decision.** A broadcast **is a published announcement**. There is no separate broadcast
collection and no separate fan-out function: the composer writes an `announcements` document with
`status: 'published'` and `onAnnouncementPublished` performs the delivery. This guarantees that every
push a member receives is also readable later in `ANL` — no message can exist only as a transient
notification.

**Layout.** Trilingual title (≤ 120) and body (≤ 500 for a broadcast — the composer enforces a shorter
limit than `ADN` so the push text is not truncated by the OS), priority selector, an estimated
recipient count from `roles where approved == true`, a **preview of the notification exactly as it
will appear on Android and iOS**, and a hold-to-confirm **Send**.

**FR-345** Audience is **approved members only**, because `announcements` is gated content. Pending
members cannot be reached by broadcast in Phase 1; the only pushes they receive are their own
`application_updates`. This is a stated limitation (OQ-5).
**FR-346** Delivery respects each member's `announcements` category preference and skips `deceased`
members and members with no tokens.
**FR-347** A broadcast cannot be recalled. The composer says so above the send control.
**FR-348** Rate limit: at most **5 broadcasts per calendar day** across all admins, enforced in the
composer and again in the trigger.

**States.** *Loading:* the recipient count skeletons; Send is disabled until it resolves. *Empty:*
recipient count 0 → Send disabled with `There are no approved members to notify yet.` *Error:* a
partial fan-out reports `Sent to {n} of {m} devices` and lists the failure classes; it never silently
succeeds. *Offline:* Send disabled. *RTL:* the notification preview renders in the composer's chosen
script, correctly directioned.

**AC:** 1. `AC-ADX-1` A broadcast appears in every approved member's `ANL` and `NTC`. 2. `AC-ADX-2` A
member who disabled the `announcements` category receives no push but still sees the announcement in
`ANL`. 3. `AC-ADX-3` The 6th broadcast in a day is refused. 4. `AC-ADX-4` The preview matches the
delivered notification text exactly.

### 6.13 `ADL` — Admin roles

**Layout.** A list of current admins (name, email, `since`), each with **Remove admin**; below, a
search over approved members with **Make admin**.

**FR-350** Both actions go through the callable `setAdminRole({uid, admin})`, which:
1. requires the caller to hold `admin == true` in `roles/{uid}`;
2. requires the target to have `users/{uid}.status == 'approved'` when promoting;
3. **refuses any change that would leave fewer than two admins**, returning `failed-precondition` with
   `Two committee admins must exist at all times.`;
4. sets the custom claim, writes `roles/{uid}.admin`, writes `users/{uid}.role`
   (`'admin'` / `'member'`), and writes the target's `private/meta.refreshTime`;
5. writes an `admin_notifications` document of `type: 'role_changed'`.
**FR-351** Self-demotion is permitted only when three or more admins exist.
**FR-352** A demoted admin loses `/admin/**` within 10 s via the `refreshTime` listener, and
immediately at the rules layer via `roles/{uid}` (FR-009).
**FR-353** Promotion requires hold-to-confirm and shows the target's full record first — an admin
promotion is the highest-privilege action in the product.

**States.** *Loading:* skeleton rows. *Empty:* cannot occur (minimum two). *Error:* the min-2 refusal
is shown as an explanatory panel, not a red error. *Offline:* controls disabled. *RTL:* mirrors.

**AC:** 1. `AC-ADL-1` With exactly two admins, either one attempting to demote the other or themselves
is refused with the exact message. 2. `AC-ADL-2` Promoting a `pending` member is refused. 3. `AC-ADL-3`
A demoted admin's `/admin/**` reads fail immediately at the rules layer, before any token refresh.
4. `AC-ADL-4` A promoted admin sees the portal within 10 s without restarting.

---

## 7. The approval workflow, end to end

### 7.1 Sequence

| # | Actor | Action | Writes | Sends |
|---|---|---|---|---|
| 1 | Member | Completes `REG` | Auth account; Storage photo | — |
| 2 | Server | `submitRegistration` (one transaction) | `users/{uid}` (`status:'pending'`, `role:'member'`, `isAdult`, `createdAt`, `updatedAt`, `deceased:false`) · `roles/{uid}` `{admin:false, approved:false}` · `applications/{uid}` (`formData`, `status:'pending'`, `submittedAt`, `history:[{at, action:'submitted', by:null}]`) · `users/{uid}/consents/*` (via `setConsent`) · `phoneIndex/{e164}` · `emailIndex/{emailLower}` · `otp_verifications/{email}` · `admin_notifications/{id}` (`type:'new_application'`, `refId:uid`) | `mail/{id}` template **`otp`** |
| 3 | Member | Enters the code | — | — |
| 4 | Server | `verifyOtp` | Auth `emailVerified = true` · delete `otp_verifications/{email}` · `users/{uid}/private/meta.refreshTime` | `mail/{id}` template **`welcome_pending`** |
| 5 | Client | `refreshTime` listener → `getIdToken(true)` | — | — |
| 6 | Member | Uses Nohas + Gallery | `users/{uid}/favorites/*` | — |
| 7 | Server | `sendMail` (queue worker on `mail/{id}` create) | `mail/{id}.status` `queued → sent` / `failed` | Provider REST call (Brevo or Resend) |
| 8 | Admin | Opens `ADA`, reviews | `admin_notifications/{id}.readBy` | — |
| 9 | Server | `decideApplication({uid, decision:'approve'})` | `users/{uid}.status='approved'`, `updatedAt` · `roles/{uid}.approved=true` · `applications/{uid}` (`status`, `decidedAt`, `decidedBy`, `remarks`, `history[]+`) · `users/{uid}/private/meta.refreshTime` · `users/{uid}/notifications/{id}` | `mail/{id}` template **`application_approved`** · FCM to every `users/{uid}/tokens/*` |
| 9′ | Server | `decideApplication({uid, decision:'reject', remarks})` | as above with `status='rejected'` and `remarks` required | `mail/{id}` template **`application_rejected`** · FCM |
| 10 | Client | `refreshTime` → token refresh → approval moment plays once | `shared_preferences['approvalMomentPlayed']` | — |
| 11 | Member (rejected) | **Re-apply** from `APS` | `submitRegistration` again → `status='pending'`, `history[]+` (`action:'reapplied'`), one `admin_notifications/{id}` with `type: 'reapplication'` — **never** a second `new_application` | — |

**FR-360** Every step above is server-authoritative. There is no client path that sets `status`,
`approved`, `admin`, `isAdult`, `role`, `createdAt` or any index sentinel.
**FR-361** The whole of step 2 and the whole of step 9 are single transactions. A partial application
or a partial approval must be impossible.
**FR-362** `mail/{id}` is written by Functions only. No client rule grants any access to `mail/**`.
**FR-363** `sendMail` retries a failed provider call 3 times with exponential backoff, then sets
`status: 'failed'` and writes an `admin_notifications` document of `type: 'mail_failed'` so a failed
OTP is visible to a human rather than silently lost.
**FR-364** Email is sent from a **subdomain** with SPF, DKIM and DMARC configured. Firebase Auth's
default `firebaseapp.com` sender is used only for password reset in Phase 1 (FR-105/FR-107).
**FR-365** **No SMS is sent by this product**, at any point, for any reason (India DLT/TRAI
registration is out of scope).

**The complete callable list.** Phase 1 ships exactly seven callables, every one with
`enforceAppCheck: true`: `submitRegistration` · `verifyOtp` · `resendOtp` · **`setConsent`** ·
`decideApplication` · `setAdminRole` · `deleteAccount`. `setConsent({purposeId, granted, locale,
noticeVersionHash})` is the **only** write path to `users/{uid}/consents/**` (FR-081); the rules deny
client writes there so the append-only DPDP ledger cannot be rewritten. Adding an eighth callable is
an architectural decision and needs an ADR.

### 7.2 What the admin sees, in order

1. A push (`type: 'application'`, `refId: uid`) if the admin has notifications enabled.
2. A row in `ADH`'s activity feed and an incremented `Applications waiting` tile.
3. `ADA` → the pending segment, oldest first.
4. The detail screen with the full `formData`, the derived age, the photograph, the resubmission
   history and any near-duplicate warning.
5. Two decisions, each behind hold-to-confirm; rejection additionally requires remarks.
6. Immediate optimistic-free feedback: the row moves to its new segment only after the callable
   returns.

### 7.3 Email templates (`mail/{id}.template`, `params`)

| Template | Trigger | `params` | Subject (en) |
|---|---|---|---|
| `otp` | registration, resend | `{displayName, code, expiresMinutes, locale}` | `Your verification code` |
| `welcome_pending` | OTP verified | `{displayName, locale}` | `We have received your membership application` |
| `application_approved` | approve | `{displayName, locale}` | `Your membership has been approved` |
| `application_rejected` | reject | `{displayName, remarks, locale, contactPhone}` | `About your membership application` |
| `account_deleted` | `deleteAccount` | `{displayName, locale}` | `Your account has been deleted` |

A failed send raises an `admin_notifications` document of `type: 'mail_failed'` (FR-363); it is **not**
an email template. `mail/{id}.template` has exactly the five values above (`04-DATA-MODEL.md` §7.8).

**FR-366** Every template renders in the recipient's `localePref`, with the Urdu body set in a web-safe
Nastaliq-capable stack and a plain-text alternative always present.
**FR-367** The `application_rejected` email includes the remarks verbatim and a committee contact. It
never uses the words *rejected* or *denied* in its subject line.
**FR-368** No email contains the member's password, phone number or address.

### 7.4 Push notification catalogue

| `type` | Trigger | Audience | Channel | Routes to |
|---|---|---|---|---|
| `application` | `decideApplication` | the one member | `application_updates` | `APS` (or the approval moment) |
| `event` | `onEventPublished`, draft→published, `notifyOnPublish` | approved members | `majlis_reminders` | `MJD` |
| `event` (reminder) | `scheduledEventReminders`, 60 min before `startAt` | approved members | `majlis_reminders` | `MJD` |
| `announcement` | `onAnnouncementPublished` | approved members | `announcements` | `AND` |
| `announcement` (broadcast) | `ADX` (an announcement) | approved members | `broadcasts` | `AND` |

**FR-370** `scheduledEventReminders` runs every **15 minutes** and selects `events` where
`status == 'published'` and `startAt ∈ [serverNow, serverNow + 75 min]` and `reminderSentAt == null`,
then sets the marker in the same batch. A late run still catches the event; an event whose `startAt`
has passed is skipped.
**FR-371** Fan-out reads `roles where approved == true`, then each member's `tokens` subcollection, and
calls `sendEachForMulticast` in chunks of **500**. Tokens returning
`messaging/registration-token-not-registered` are deleted immediately.
**FR-372** Notification text is composed in **each recipient's `localePref`**, not in a single language.
**FR-373** Notification payloads carry no personal data beyond the member's own name in their own
notification.

---

## 8. `SRC` — Global search

**Purpose.** One search box that reaches every kind of content the member is allowed to see, in
whichever of the three scripts they type.

**Visible to.** Every verified account. **Scope differs by tier** and this is stated on screen:

| Tier | Searches |
|---|---|
| `applicationPending`, `rejected` | `nohas`, `gallery_albums` |
| `approved`, `admin` | `nohas`, `gallery_albums`, `events`, `announcements`, `committee` |

**Layout.** A full-screen route (not a sheet) opened from the `HOM`/`MJL`/`NHL` app-bar search icon.
The field is auto-focused with the keyboard raised, direction following the active locale but
accepting any script. Below, until a query is entered: **Recent searches** (last 8, stored in
`shared_preferences`, each with a clear-one affordance and a `Clear all` row). With results: sections
in fixed order — **Majalis · Nohas · Announcements · Gallery · Committee** — each capped at 5 rows with
a `See all {n}` row, and each section omitted entirely when it has no results.

For a pending member a single quiet row sits below the results:
`Majalis and announcements become searchable when your membership is approved.` → `LFS` (`search`).

**FR-380** Minimum query length is **2 characters** after normalisation. Below that, only recent
searches are shown.
**FR-381** Queries are debounced **250 ms** and cancelled on the next keystroke; at most one in-flight
query per section.
**FR-382** Each section issues one Firestore query with `array-contains` on the leading normalised
token plus `limit(20)`, then filters the remaining tokens client-side (§9.4).
**FR-383** Results highlight the matched substring using the **original** stored text, never the
normalised form, and never by splitting an Arabic-script string below word level (splitting per rune
destroys contextual shaping and visibly disconnects the letters).
**FR-384** Tapping a result routes to its detail; a gated result cannot be returned at all for a
pending member because the query is never issued (FR-133).
**FR-385** Search never writes to Firestore. Recent searches are local only, and are cleared by
sign-out.

**States.** *Loading:* per-section 3-row skeletons; sections resolve independently. *Empty:*
`No results for "{query}".` with, beneath it, `Try a different spelling — you can search in English,
Urdu or Roman Urdu.` *Error:* per-section inline retry; one failing section never blanks the others.
*Offline:* the header reads `Searching saved content only.` and results come from the Firestore cache
(offline queries return only cached documents). *RTL:* the field, the clear button and the result rows
mirror; the typed query is `FSI`-isolated so a Roman query inside an RTL field does not reorder.

**AC:** 1. `AC-SRC-1` Typing `hussain` returns nohas whose title is stored only in Urdu script.
2. `AC-SRC-2` Typing `حسین` returns the same records. 3. `AC-SRC-3` A pending member's search issues
zero reads against `events` and `announcements`. 4. `AC-SRC-4` Results appear within 400 ms of the
debounce on a warm cache. 5. `AC-SRC-5` Highlighting an Urdu match does not break letter joining.

---

## 9. Search behaviour across three scripts

### 9.1 The core idea

Each searchable document carries **one** `searchTokens[]` array containing tokens derived from **all
three scripts of every searchable field**. Because the English, Urdu and Roman Urdu forms of a title
all contribute to the same array, a Roman query finds an Urdu-titled record without any runtime
transliteration, translation or cross-script index.

### 9.2 Normalisation pipeline

Run identically in Dart (`lib/core/search/tokenizer.dart`) and TypeScript
(`functions/src/search/tokenizer.ts`). **The two implementations share a golden fixture file** so
drift is caught by a test, not by a user.

**Common (all scripts), in order**
1. Strip every bidi control character (U+200E, U+200F, U+2066–U+2069, U+202A–U+202E).
2. Strip ZWNJ (U+200C) and ZWJ (U+200D).
3. `toAsciiDigits()` — map U+06F0–U+06F9 and U+0660–U+0669 to ASCII `0-9`.
4. Unicode NFKC, then lower-case.
5. Replace every character in `[\p{P}\p{S}]` with a space; collapse runs of whitespace.

**Arabic-script (Urdu) folding**

| From | To | Reason |
|---|---|---|
| U+064B–U+065F, U+0670 (tashkeel, superscript alef) | removed | i'raab is optional in typed input |
| `ـ` U+0640 (tatweel) | removed | decorative elongation, never semantic |
| `ي` U+064A, `ى` U+0649 | `ی` U+06CC | Arabic vs Urdu yeh |
| `ك` U+0643 | `ک` U+06A9 | Arabic vs Urdu kaf |
| `ه` U+0647, `ھ` U+06BE, `ۃ` U+06C3, `ة` U+0629 | `ہ` U+06C1 | heh variants |
| `أ إ آ ٱ` | `ا` U+0627 | alef variants |
| `ؤ ئ ء` | removed when medial, else `ی`/`و` per position | hamza carriers vary by typist |
| `ں` U+06BA | `ن` U+0646 | noon ghunna is inconsistently typed |

**Roman folding**

| Rule | Example |
|---|---|
| NFD, drop combining marks | `Hussāin` → `Hussain` |
| keep only `[a-z0-9]` per word (punctuation already became a space in the common pipeline) | `Sham-e-Ghareeban` → three words `sham`, `e`, `ghareeban`; the 1-char `e` is dropped by the length ≥ 2 rule |
| collapse repeated identical letters to one | `hussain` → `husain`, `azaa` → `aza` |
| `w → v` | `Wilayat` → `vilayat` |
| `q → k` | `Qasmi` → `kasmi` |
| `x → ks` | — |

The folds are applied to the **query and the stored tokens identically**, so `Qasmi`, `Kasmi`,
`Qaasmi` and `Kaasmi` all reach the same key. This starter set is deliberately small; it is tuned
against the real corpus with a fixture test before launch (`09-QA-TEST-PLAN.md`).

### 9.3 Token generation (write side)

**FR-390** For each searchable field, for each of `{en, ur, urLatn}`, split the normalised value on
whitespace to words and emit every **whole word** of length ≥ 2. **No prefix expansion** — prefix
matching is done client-side (FR-396); storing prefixes would multiply index entries ~6× for no recall
gain (`adr/0005`, `04 §6.4`).
**FR-391** The resulting set is de-duplicated and **capped at 120 tokens** per document, prioritising
(a) earlier fields, (b) shorter words. The cap protects the 1 MiB document limit and the Firestore
array-index cost.
**FR-392** Fields contributing tokens:

| Collection | Fields |
|---|---|
| `events` | `title{3}`, `speaker{3}`, `venueName{3}`, `hijri.label` |
| `nohas` | `title{3}`, `poet`, `reciter`, `tags[]` |
| `announcements` | `title{3}` only — bodies are too long and would exhaust the cap |
| `committee` | `name{3}`, `designation{3}` |
| `gallery_albums` | `title{3}` |

**FR-393** Tokens are computed **server-side** on every write by the collection's write trigger and
overwrite any client-supplied value (FR-300). Lyrics never contribute tokens (FR-317).

### 9.4 Query (read side)

**FR-394** Normalise the query with the same pipeline, split to terms, drop terms shorter than 2.
**FR-395** Issue `where('searchTokens', arrayContains: terms.first).limit(20)` — Firestore supports
only one `array-contains` per query.
**FR-396** Filter the returned documents client-side so that **every** remaining term is a prefix of
some token in the document. This is an AND across terms.
**FR-397** Rank client-side: exact whole-word match on `title` > prefix match on `title` > match on
any other field; ties break by the collection's natural order (`events`: `startAt desc` — a search must
surface the most recent majlis first; `nohas`: `sortOrder asc`; `announcements`: `publishedAt desc`).
**FR-398** Never use `!=`, `not-in`, or a second `array-contains` in the same query.

### 9.5 Member search in `ADM` (admin only)

`users` documents carry **no** `searchTokens` field in the canonical data model, so admin member
search is exact-plus-prefix, not cross-script:

**FR-399** Admin member search runs three lookups in parallel:
1. If the query normalises to a valid phone (§10), a direct `get()` on `phoneIndex/{e164}`.
2. If it contains `@`, a direct `get()` on `emailIndex/{emailLower}`.
3. Otherwise a prefix range query on `users` ordered by `displayName`, with `displayName >= q`
   and `displayName < q + {U+F8FF}` (the trailing high private-use codepoint is what turns a range
   query into a prefix query), `limit(25)`. This matches only the script the name was stored in.

Cross-script member search requires adding `searchTokens[]` to `users` in `04-DATA-MODEL.md`; see
OQ-6. Until then the admin UI states `Search matches the spelling as it was entered.`

---

## 10. The enrollment form, field by field

All rules below are enforced **twice**: in the Dart form validators and again in `submitRegistration`.
The client validators exist for feedback; the server validators are the requirement. Message strings
are the English ARB values.

| # | Field | Control | Firestore field | Normalisation | Rules | Message on failure |
|---|---|---|---|---|---|---|
| 1 | Photo | Optional. System photo picker (`image_picker`) → crop to square → `flutter_image_compress` | `photoUrl` | ≤ 1024 px long edge, JPEG q 80, ≤ 300 KB | input ≤ 8 MB, mime `image/*` | `That image could not be used. Choose another.` |
| 2 | Full name | Single-line, `textCapitalization.words` | `displayName` | trim, collapse internal whitespace, strip bidi controls | 3–60 chars; ≥ 1 Unicode letter; must not be digits-only; must not contain `http` or `@` | empty → `Enter your full name.` · short → `Your name must be at least 3 characters.` · long → `Your name can be at most 60 characters.` · invalid → `Enter your name as it should appear on your membership.` |
| 3 | Email | `keyboardType.emailAddress`, `autofillHints.email` | `email` (as typed) · `emailIndex/{emailLower}` | trim, strip bidi controls; index key is `toLowerCase()` | ≤ 254 chars; the lower-cased address matches `^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$` — it is used verbatim as the `emailIndex/{emailLower}` document ID, so anything outside this class is rejected at the API boundary rather than encoded (`04 §8`) | empty → `Enter your email address.` · format → `That does not look like an email address.` · taken → `An account already exists for this email. Sign in instead.` |
| 4 | Password | Obscured, visibility toggle, `autofillHints.newPassword` | *(never stored by us)* | none | 8–64 chars; ≥ 1 letter **and** ≥ 1 digit; no leading/trailing whitespace | short → `Use at least 8 characters.` · weak → `Include at least one letter and one number.` |
| 5 | Confirm password | Obscured | — | none | must equal field 4 | `The two passwords do not match.` |
| 6 | Phone | Country-code selector (default **+91**) + national number, `keyboardType.phone`, LTR-isolated | `phoneE164`, `phoneRaw` (as typed) · `phoneIndex/{e164}` | `toAsciiDigits()`; strip spaces, `-`, `(`, `)`, `.`; drop a single leading `0`; if it begins `+`, treat as already-international | for **+91**: national part matches `^[6-9]\d{9}$` → `+91XXXXXXXXXX`. For other codes: `^\+\d{8,15}$` | empty → `Enter your mobile number.` · format → `Enter a 10-digit Indian mobile number.` · taken → `This mobile number is already registered.` |
| 7 | Address | Multiline, 3 rows | `address` | trim, collapse newlines to at most 2, strip bidi controls | 5–300 chars (`04 §3.1`) | empty → `Enter your address.` · short → `Please give a fuller address.` · long → `Your address can be at most 300 characters.` |
| 8 | Year of birth | 4-digit numeric field (**not** a date picker — we collect year only) | `yearOfBirth` (int), `isAdult` (bool) | `toAsciiDigits()` | integer; `serverYear − 120 ≤ y ≤ serverYear − 18` | empty → `Enter your year of birth.` · range → `Enter a four-digit year.` · under-age → `You must be 18 or older to register. A parent or guardian can add younger family members to their own record.` |
| 9 | 18+ declaration | Checkbox | `isAdult` | — | must be ticked | `Please confirm that you are 18 or older.` |
| 10 | Consents | 5 checkboxes (§4.1) | `users/{uid}/consents/{purposeId}` via `setConsent` | — | `membership_record` and `age_declaration` required | `We need your consent to keep a membership record.` |

Every length cap in this table is **owned by `04-DATA-MODEL.md` §6/§7** and reproduced here for the
form validators; where the two disagree, `04` wins.

**FR-500** Validation runs on **field blur and on submit**, never on every keystroke (an error that
appears while the user is still typing is hostile, especially at a 4-digit year field).
**FR-501** The first invalid field is scrolled into view, focused, and shaken once
(`[+6,−5,+3,−2,0]` px over 320 ms, `HapticFeedback.mediumImpact()`). Never `elasticOut`.
**FR-502** The **year of birth is collected, not a full date of birth**. No day, no month, anywhere in
the product.
**FR-503** The **18+ gate is hard**. A year implying an age below 18 blocks account creation on both
client and server. Minors are recorded as family members on a parent's record with **name and relation
only — no child email, phone or photograph** (that feature is Phase 2; Phase 1 simply refuses).
Rationale: under India's DPDP Act a "child" is anyone under 18, verifiable parental consent is
required, and religious organisations receive **no exemption** (Rule 12 / Fourth Schedule covers only
healthcare, education, creches and child transport). We collect year of birth, so we have actual
knowledge. Flagged for legal review (OQ-7).
**FR-504** `isAdult` is written **by the server** and is true only when both the declaration was ticked
and the derived age is ≥ 18. It is not client-writable.
**FR-505** The current year used for the age computation is the **server's**, never the device's.
**FR-506** Duplicate email is caught in two places: Firebase Auth's `email-already-in-use` first, and
the `emailIndex/{emailLower}` sentinel inside the transaction as the authoritative check. Duplicate
phone is caught **only** by the `phoneIndex/{e164}` sentinel, because Auth does not know about phones
in an email/password project.
**FR-507** A sentinel collision aborts the entire transaction; no `users`, `applications` or partial
index document survives. The callable returns `already-exists` with
`{field: 'email' | 'phone'}` so the client can focus precisely.
**FR-508** Both index collections are **server-write-only**; no client rule grants create, update or
delete on `phoneIndex/**` or `emailIndex/**`.
**FR-509** `phoneRaw` preserves exactly what the member typed (for the admin to recognise), while
`phoneE164` is the normalised key used for `tel:`, WhatsApp and the sentinel. The two are never
conflated.
**FR-510** Every message above exists in all three ARB files and is rendered in **Noto Naskh Arabic**
at 14 sp in the Urdu locale (Nastaliq at error-text size in a bounded row is unreadable and clips).

**AC (form-level)**
1. `AC-FRM-1` Every one of the ten fields has a client validator and a matching server validator, and
   a rules/callable test proves the server refuses each invalid value independently of the client.
2. `AC-FRM-2` `+91 98765 43210`, `098765 43210`, `9876543210` and `۹۸۷۶۵۴۳۲۱۰` all normalise to
   `+919876543210`.
3. `AC-FRM-3` A year of birth of `serverYear − 17` is refused with the exact message, on both client
   and server.
4. `AC-FRM-4` A duplicate phone leaves zero documents behind.
5. `AC-FRM-5` All ten messages render in `ur` and `ur_Latn` with no clipping at 200 % text scale.
6. `AC-FRM-6` No date-of-birth day or month is collected or stored anywhere.

---

## 11. Sharing

**FR-520** Sharing uses `share_plus` as
`SharePlus.instance.share(ShareParams(text: …, subject: …, sharePositionOrigin: rect))`. The static
`Share.share` is deprecated. **`sharePositionOrigin` is required**: omitting it, or passing a zero
rect, crashes on iOS 26. The rect is computed from the invoking widget's
`RenderBox.localToGlobal` — never hardcoded.
**FR-521** Text and image are **never** shared together: WhatsApp drops the text when an image is
attached. Where an image matters (the donation QR), the image is shared alone; everywhere else, text
alone.
**FR-522** Shared text is composed in the **sharer's** active locale, contains no bidi control
characters, and ends with the deep link on its own line.

**Share payloads**

| Source | Text (en) |
|---|---|
| `MJD` | `{title}\n{hijriLabel} · {gregorianDate}\n{time} · {venueName}\n\nAnjuman Gulzar E Qasimi\n{https://…/e/{id}}` |
| `AND` | `{title}\n\n{first 200 chars of body}…\n\nAnjuman Gulzar E Qasimi\n{https://…/a/{id}}` |
| `NHR` | `{title}\n\n{full lyrics in the currently displayed script}\n\nAnjuman Gulzar E Qasimi\n{https://…/n/{id}}` |
| `GAV` | the image file alone, no text |
| `DON` | `{payeeName}\nUPI: {upiId}\n{registrationNumber}\n\n{https://…/donate}` — **no amount, no `upi://` URI** |
| `YTL` | the plain YouTube watch URL |

**FR-523** Sharing a noha shares the **full text**, never a truncated excerpt: honorifics and the last
line are part of the text and must not be cut.
**FR-524** No screen offers "share my membership", "share my donation", or any share of another
member's data. There is no share-your-donation card (that would gamify devotion, which the product
forbids).
**FR-525** Nothing is logged, counted or attributed when a share happens. There are no share counters.

**AC:** 1. `AC-SHR-1` Sharing from any screen on iOS 26 does not crash. 2. `AC-SHR-2` A shared noha
arrives in WhatsApp with its text intact, including `(a.s.)`. 3. `AC-SHR-3` No shared string contains
U+2066–U+2069.

---

## 12. Deep links and cross-cutting contracts

### 12.1 Link scheme

**Firebase Dynamic Links shut down on 25 August 2025.** Phase 1 uses **Android App Links** and **iOS
Universal Links** handled by `go_router`, with `assetlinks.json` and `apple-app-site-association`
served from the Firebase Hosting site.

| URL | Route | Requires |
|---|---|---|
| `https://{host}/e/{eventId}` | `MJD` | approved |
| `https://{host}/a/{id}` | `AND` | approved |
| `https://{host}/n/{nohaId}` | `NHR` | verified |
| `https://{host}/g/{albumId}` | `GAI` | verified |
| `https://{host}/donate` | `DON` | approved |
| `https://{host}/videos` | `YTL` | verified |
| `https://{host}/privacy` | web page only | — |
| `https://{host}/delete-account` | web page only (Play requirement A3) | — |

**FR-530** `assetlinks.json` must list the **Play App Signing SHA-256**, not only the upload-key
fingerprint. This is the single most common cause of "App Links work in debug but not from Play".
**FR-531** Flutter's built-in deep linking is on by default since 3.27; no manual intent filter beyond
the App Links declaration is added.
**FR-532** A deep link arriving while `unauthenticated` or `otpPending` is **stored** in memory,
the auth flow completes, and the link is then resumed exactly once. It is discarded on sign-out.
**FR-533** A deep link to gated content for a non-approved member lands on `HOM` with `LFS` open for
the matching feature — never on an error and never on a blank screen.
**FR-534** A deep link to a document that does not exist or is not published shows the screen's
"no longer listed" empty state with a **Back** action, never a crash and never a silent no-op.
**FR-535** `/privacy` and `/delete-account` are **web pages**, reachable without the app, because Play
policy requires a publicly accessible account-deletion URL.

**AC:** 1. `AC-DPL-1` A link tapped from WhatsApp with the app killed opens the correct screen after
launch. 2. `AC-DPL-2` The same link, tapped while signed out, completes login and then resumes.
3. `AC-DPL-3` An event link tapped by a pending member opens `LFS`. 4. `AC-DPL-4` A link to a deleted
event shows the empty state.

### 12.2 Read tiers, and the one documented exception

| Tier | Collections | Rule condition |
|---|---|---|
| Public | `config/app` | `allow read: if true` |
| Verified | `nohas/**`, `nohaBodies/**`, `gallery_albums/**` (incl. `items`) | `request.auth != null && request.auth.token.email_verified == true` |
| Approved | `events/**`, `announcements/**`, `committee/**`, `config/donation`, `config/calendar` | approval via the claim **or** the `roles/{uid}` mirror — `get(/databases/$(db)/documents/roles/$(request.auth.uid)).data.approved == true` |
| Owner | `users/{uid}` and all its subcollections | `request.auth.uid == uid` |
| Admin | `applications/**`, `admin_notifications/**`, all writes to content collections | `roles/{uid}.admin == true` |
| Server only | `otp_verifications/**`, `mail/**`, `phoneIndex/**`, `emailIndex/**`, `roles/**` (write) | no client rule grants access |

**Members never read another member's `users/{uid}` at any tier.** `users` list is admin-only and
`get` is owner-or-admin (`05 §5`, RT-091). Approval buys content, never the register.

**FR-540** `config/app` is **publicly readable**. This is a deliberate, documented exception to the
two-tier model, required because the force-update gate (FR-058) must work before sign-in and at
`otpPending`. Its contents are non-sensitive by construction: minimum version, the About text, public
contact details and two public URLs. **No personal data may ever be added to `config/app`.**
`05-SECURITY.md` mirrors this exception and its rules unit test asserts an unauthenticated read
succeeds for `config/app` and fails for `config/donation` and `config/calendar`.
**FR-541** Storage mirrors the Firestore tiers:

| Path | Read | Write |
|---|---|---|
| `gallery/{albumId}/**` | verified | admin |
| `events/{eventId}/**` | approved | admin |
| `committee/**` | approved | admin |
| `profile_photos/{uid}/**` | owner + admin | owner (own profile photo only) |
| `config/**` | matches the Firestore tier of the same name | admin |

**FR-542** No Security Rule is ever weakened to make a screen work. If a screen needs data it cannot
read, the screen changes.

### 12.3 Required composite indexes

**Specified in [`04-DATA-MODEL.md` §9](04-DATA-MODEL.md), which is the single source of truth for
`firestore.indexes.json`. This document does not restate them.** An earlier revision duplicated the
list here; the two copies drifted into disagreement on nine entries, and a query written against the
wrong copy fails only in production, only under load, and only for whichever list the developer
happened to read. Indexes are committed to git and deployed from CI — never created by clicking the
console error link, because a console-created index does not exist in the next project deployed to.

What this document owns is the **queries**; `04 §9` owns the indexes that serve them. Every query
specified in §5 must be traceable to an entry there, and adding a query means adding its index in
`04 §9` in the same commit.

**FR-545** `gallery_albums` is queried as `orderBy createdAt DESC limit 24` and the
`itemCount == 0` filter is applied **client-side**, because Firestore requires the first `orderBy` to
match an inequality field and `where itemCount > 0 orderBy createdAt` is therefore not expressible —
and every member-facing gallery query constrains `status == 'published'` (`05 §5`).
**FR-546** Pagination everywhere uses `startAfterDocument` cursors. `offset` is never used: it bills
for every skipped document.

### 12.4 Performance and quality gates that the UI must satisfy

**FR-550** Frame budget on the reference budget device (Snapdragon 4 Gen 2 / Dimensity 6300 class):
p50 ≤ 10 ms, p95 ≤ 16 ms, p99 ≤ 24 ms, **zero frames > 40 ms during scroll**, RSS < 250 MB, cold start
< 2.5 s.
**FR-551** Shaders run on **small rects only** — never full-screen, never per-list-item. Every shader
guards the OpenGL ES Y-flip with `#ifdef IMPELLER_TARGET_OPENGLES { uv.y = 1.0 - uv.y; }`, uses
`FlutterFragCoord()` (never `gl_FragCoord`), binds uniforms **by name**
(`shader.getUniformFloat('uTime')`), and contains no dynamic loops.
**FR-552** Exactly **one** infinite animation exists in the product: the ambient vignette breathe
(6000 ms, yoyo), which is also what drives the `APS` pending ember. It pauses when backgrounded and
stops entirely under reduced motion.
**FR-553** Every image sets `memCacheWidth`/`memCacheHeight` or is wrapped in `ResizeImage`, and
`PaintingBinding.instance.imageCache.maximumSizeBytes` is capped per performance tier.
**FR-554** Play delivery size ≤ **25 MB**, achieved with per-ABI App Bundle splits, the Nastaliq face
delivered by an **on-demand Play Asset Pack** (English-only users never download it),
`--obfuscate --split-debug-info`, and all content imagery served from Storage.

---

## 13. Out of scope for Phase 1, and open questions

### 13.1 Explicitly out of scope

Named here so that no agent adds them "while nearby":

Duas and Islamic-resources module · live Juloos tracking · digital membership cards · QR attendance ·
live streaming · multi-Anjuman support · in-app chat · advanced analytics · **noha audio playback and
karaoke line-sync** · in-app YouTube playback · Google/Apple/phone sign-in · a light theme ·
a member-facing member directory · comments, reactions, view counts or ratings on any content ·
any monetisation surface (ads, sponsorship, paywall, upsell, interstitial) · attendance streaks,
badges, donor leaderboards or any gamification of devotion · add-to-device-calendar from `MJD`
(deferred; the local reminder covers the need) · offline queuing of admin writes ·
CSV/bulk export of member data · a second local database.

### 13.2 Open questions

Each carries a recommendation. **None of these may be resolved by guessing** — resolve with the client
or with a verified source, then write the answer into this document and into
`16-RESEARCH-FINDINGS.md`.

| ID | Question | Recommendation |
|---|---|---|
| **OQ-1** | `00-MASTER-DESIGN-BRIEF.md` specifies noha audio with `just_audio`, karaoke sync, `photo_view`, `flutter_staggered_grid_view`, `visibility_detector`, `smooth_corner`, `shimmer` and `sensors_plus` — **none of which are on the approved dependency list** in `15-AI-EXECUTION-CONTRACT.md` §4, and `nohaBodies` carries no audio field. | Ship Phase 1 on framework primitives (`InteractiveViewer`, a custom `SliverGridDelegate`, scroll-offset reveal, `skeletonizer` pulse) and treat audio as Phase 2. If the client wants audio in Phase 1, it needs a data-model field, an ADR and an approved package — a scope decision, not an implementation detail. |
| **OQ-2** | Typography. | **Resolved.** Four families: Gulzar + Noto Naskh Arabic + Noto Nastaliq Urdu (fallback) + Inter Variable (Latin UI and numerals). See `06 §9.1`, `16 §E`, ADR-0014. |
| **OQ-3** | Password reset uses Firebase's default sender, whose **deliverability** in India is poor. Volume is not an issue on Blaze (10,000/day). | Phase 1.1: a `requestPasswordReset` callable using `generatePasswordResetLink()` routed through our own mailer and sending subdomain. Needs client sign-off as a new Cloud Function. |
| **OQ-4** | Admin Roman-Urdu drafting: is Google Cloud Translation's `romanizeText` available for `ur`? | Unverified. Do not build it. Admins type all three scripts by hand in Phase 1. Never machine-translate lyrics under any circumstance. |
| **OQ-5** | Pending members cannot be reached by broadcast, because `announcements` is approved-only. | Accept for Phase 1. If the committee needs to reach pending applicants, the correct mechanism is a new `application_updates`-channel message written to `users/{uid}/notifications`, not opening up `announcements`. |
| **OQ-6** | Cross-script member search in `ADM` needs `searchTokens[]` on `users`, which the canonical data model does not have. | Add the field to `04-DATA-MODEL.md` **first** if the committee needs it; until then `ADM` search is exact phone/email plus same-script name prefix (FR-399), and the UI says so. |
| **OQ-7** | The year-of-birth + 18-plus gate against DPDP s.9 for a religious body (minors as family members on a parent's record). | Legal review before launch. The gate as specified is the conservative reading; do not soften it without written advice. |
| **OQ-8** | Whether a passive donation QR falls under Play's **Crowdfunding** financial-features category. | Google's documentation does not address it. Conservative read: it does not. Declare **none** in the Financial features declaration and include the reviewer note citing the tax-exempt-donations carve-out and Apple Guideline 3.2.2(iv). |
| **OQ-9** | The exact natural line-height ratio of the shipped Gulzar / Noto Nastaliq faces. | Must be **measured at runtime** with `TextPainter.preferredLineHeight / fontSize` and written into `06-DESIGN-SYSTEM.md`. Never take a number from a blog post. |
| **OQ-10** | Whether `hijri` v3.x still exposes a moon-sighting adjustments API. | Verify before wiring the **Calculate** button in `ADE`. Admin-entered dates are truth regardless, so this only affects the hint. |

---

## 14. Traceability

- Requirement IDs `FR-001`–`FR-554` and acceptance IDs `AC-*` are stable. **Never renumber.** A
  withdrawn requirement is struck through and marked `WITHDRAWN`, keeping its number.
- `09-QA-TEST-PLAN.md` maps every `AC-*` to a test.
- `10-EDGE-CASES.md` references `FR-*` for the behaviour each edge case must preserve.
- `05-SECURITY.md` owns the rules that implement §12.2, and must contain an allow/deny rules-unit-test
  pair for each of these five principals: unauthenticated · authenticated-unverified ·
  **verified-but-pending** (must read `nohas/**`, `nohaBodies/**`, `gallery_albums/**` and their own
  `users/{uid}` subtree; must be denied all **gated** content — `events`, `announcements`,
  `committee`, `config/donation`, `config/calendar` — and every other member's data) ·
  approved member · admin.
- `04-DATA-MODEL.md` owns every field named here. If this document names a field that document does
  not define, reconcile the two documents before writing code — never invent a third name.
