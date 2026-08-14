# 04 — Data Model

> **Status:** Authoritative. This is the only source of truth for Firestore collection names, field
> names, types and shapes. Per `docs/15-AI-EXECUTION-CONTRACT.md` §2.1, **a field not in this file
> does not exist** — add it here, with a type and a reason, before writing code that touches it.
> Access control per collection is in `docs/05-SECURITY.md`; screen behaviour in
> `docs/02-SPECIFICATION.md`. Every field this document adds beyond the brief's canonical summary is
> listed in §13, so the delta is auditable.

## 1. Conventions

| Concern | Rule |
|---|---|
| Database | Firestore **Standard edition**, single `(default)` database, location **`asia-south1`** (Mumbai). |
| Naming | `lowerCamelCase` fields. Collections are `lowerCamelCase` except three names fixed by the brief: `gallery_albums`, `admin_notifications`, `otp_verifications`. Do not "tidy" them. |
| Locale key | **`urLatn`** — no hyphen, no underscore. `ur_Latn` appears only in ARB filenames and `Locale()` construction. |
| Timestamps | `Timestamp`, UTC, written with `serverTimestamp()`. **Never `DateTime.now()`** — budget Android clocks drift (research §F). |
| Absent values | Optional scalars are **omitted**, not `null`, except where the table marks `null` as meaningful (`applications.decidedAt`, `events.reminderSentAt`). Booleans are always present with an explicit default. |
| Digits | ASCII `0-9` only in every stored string; `toAsciiDigits()` runs before every write (research §E). |
| Bidi controls | **Never persisted.** U+2066–2069 / U+200E / U+200F are applied at the render boundary, stripped on write *and* on read. |
| Document IDs | Auto-ID (20 chars) for content, `{uid}` for per-user docs, natural keys only for sentinels (§8). No `/`, never `.`/`..`, ≤ 1500 bytes. |
| `id` field | Not stored. The document ID *is* the ID; repositories inject it on read. |
| Notation | `L10n` = `map{en?,ur?,urLatn?:string}` (§2) · `ts` = `Timestamp` · `uid` = Auth UID string. |

**Media reference discipline.** Organisation content (`events.imageUrl`, `gallery_albums.coverUrl`,
`items.url`/`thumbUrl`, `committee.photoUrl`) stores an **absolute https download URL** —
`cached_network_image` needs one, and this content is members-only, not secret. **Member avatars are
different:** `users/{uid}.photoUrl` stores the **Storage object path**
(`profile_photos/{uid}/avatar_{millis}.jpg` — one segment after the uid, so it matches the
single-segment `{fileName}` wildcard in `05-SECURITY.md` §6), resolved via
`StorageRepository.mediaUrl(path)` at render
time, so obtaining a URL at all requires passing the Storage rule. A member's photograph never gets a
long-lived unauthenticated URL written into a document other members can read.

## 2. The localised-text pattern

Every admin-authored user-facing string is an `L10n` map. Keys are optional; **at least one must be
non-empty**; whitespace-only counts as absent. Fixed fallback chains: `en → urLatn → ur` ·
`ur → urLatn → en` · `urLatn → en → ur`. Roman Urdu is the universal bridge — an English reader can
*read* it and an Urdu reader can *decode* it — so Nastaliq is always last for `en`.

The resolver returns **which locale actually supplied the string**, because direction and font are
properties of the *snippet*, not the app: an Urdu title inside an English UI must be RTL Nastaliq, and
a Roman fallback inside an Urdu UI must be LTR Latin.

```dart
// lib/core/l10n/localized_text.dart — pure value type, no Firebase imports, unit-testable.
enum AppLocale {
  en('en', TextDirection.ltr, AppFontRole.latin),
  ur('ur', TextDirection.rtl, AppFontRole.nastaliq),
  urLatn('urLatn', TextDirection.ltr, AppFontRole.latin);
  const AppLocale(this.key, this.direction, this.fontRole);
  final String key; final TextDirection direction; final AppFontRole fontRole;
}

const kFallbackChain = <AppLocale, List<AppLocale>>{
  AppLocale.en:     [AppLocale.en, AppLocale.urLatn, AppLocale.ur],
  AppLocale.ur:     [AppLocale.ur, AppLocale.urLatn, AppLocale.en],
  AppLocale.urLatn: [AppLocale.urLatn, AppLocale.en, AppLocale.ur],
};

@immutable
class ResolvedText {
  const ResolvedText(this.value, this.resolved, this.requested);
  final String value;
  final AppLocale resolved;   // the locale that actually supplied `value`
  final AppLocale requested;  // what the UI asked for
  bool get isFallback => resolved != requested;
  TextDirection get direction => resolved.direction;  // per snippet, never per app
  AppFontRole get fontRole => resolved.fontRole;
}

@immutable
class LocalizedText {
  const LocalizedText({this.en, this.ur, this.urLatn});
  final String? en, ur, urLatn;

  factory LocalizedText.fromMap(Object? raw) {
    if (raw is! Map) return const LocalizedText();
    String? pick(String k) {
      final v = raw[k];
      if (v is! String) return null;
      final s = stripBidi(v).trim();          // controls never survive a read
      return s.isEmpty ? null : s;            // whitespace-only == absent
    }
    return LocalizedText(en: pick('en'), ur: pick('ur'), urLatn: pick('urLatn'));
  }

  String? operator [](AppLocale l) =>
      switch (l) { AppLocale.en => en, AppLocale.ur => ur, AppLocale.urLatn => urLatn };

  /// Null only when every locale is empty — which the CMS must prevent.
  ResolvedText? resolve(AppLocale want) {
    for (final l in kFallbackChain[want]!) {
      final v = this[l];
      if (v != null) return ResolvedText(v, l, want);
    }
    return null;
  }

  /// Drives `missingLocales` (§6.4) and the admin "needs translation" queue.
  Set<AppLocale> get missing => AppLocale.values.where((l) => this[l] == null).toSet();

  Map<String, String> toMap() => {
        if (en != null) 'en': en!, if (ur != null) 'ur': ur!, if (urLatn != null) 'urLatn': urLatn!,
      };
}
```

`L10nText` (in `lib/ui/`) consumes a `ResolvedText` and wraps it in
`Directionality(textDirection: r.direction, child: Text(r.value, style: theme.forRole(r.fontRole)))`.
No caller reads `.value` without also reading `.direction`. A fallback shows **no badge or error** —
it is silently correct for the reader; the gap surfaces to admins through `missingLocales`.

## 3. `users` and subcollections

### 3.1 `users/{uid}`

| Field | Type | Req | Default | Constraints | Notes |
|---|---|---|---|---|---|
| `displayName` | string | ✔ | — | 2–60 chars, trimmed | Not an `L10n` map: a person has one name. Rendered inside `FSI…PDI`. |
| `email` | string | ✔ | — | lowercase, `^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$` | Mirrors the Auth email; uniqueness via `emailIndex` (§8). |
| `phoneE164` | string | ✔ | — | `^\+[1-9]\d{7,14}$` | Canonical form; used for `phoneIndex` and every `tel:` link. |
| `phoneRaw` | string | ✔ | — | ≤ 20 chars | Exactly what the member typed; display only, never dialled. |
| `address` | string | ✔ | — | **5–300 chars** | Free text, locality granularity. Not geocoded in Phase 1. An Indian postal address with a mohalla, a landmark and a PIN routinely exceeds 200. |
| `yearOfBirth` | int | ✔ | — | `1900 ≤ y ≤ thisYear − 18` | **Year only**, no full DOB (client decision 9; research §G). |
| `photoUrl` | string | — | omitted | Storage object path | See §1 media discipline. |
| `status` | string | ✔ | `'pending'` | `pending\|approved\|rejected` | Server-written only; mirrored to `roles/{uid}.approved`. |
| `role` | string | ✔ | `'member'` | `member\|admin` | **Display only.** Authorisation reads the claim + `roles/{uid}`. |
| `localePref` | string | ✔ | `'en'` | `en\|ur\|urLatn` | Member-writable. Also picks the language of server email and push. |
| `isAdult` | bool | ✔ | — | must be `true` | The 18+ self-declaration; recorded again as `consents/age_declaration`. |
| `deceased` | bool | ✔ | `false` | admin-writable | Suppresses push, reminders, directory listing. Record retained as community history. |
| `familyMembers` | array\<map\> | — | `[]` | ≤ 12; **`{name, relation}` only** | Minors are recorded **here and nowhere else** — no child email, phone, photo **or year of birth** (research §G, `docs/12-PRIVACY-COMPLIANCE.md` §3). Adding any further key requires the legal review in `02-SPECIFICATION.md` OQ-7 **and** a matching change to `12 §3`'s notice in the same commit. Open question 1. |
| `createdAt` | ts | ✔ | serverTimestamp | immutable | |
| `updatedAt` | ts | ✔ | serverTimestamp | | Bumped on every write. |
| `schemaVersion` | int | ✔ | `1` | | §10. |

```json
{ "displayName": "Sayyid Kaif Abbas", "email": "kaif.abbas@example.com",
  "phoneE164": "+919000000123", "phoneRaw": "90000 00123",
  "address": "Bakshi Bazar, Chowk, Prayagraj, Uttar Pradesh 211003", "yearOfBirth": 1991,
  "photoUrl": "profile_photos/8Kx2pQ1mNfT4bVc9dR3s/avatar_1786099200123.jpg",
  "status": "approved", "role": "member", "localePref": "ur", "isAdult": true, "deceased": false,
  "familyMembers": [{ "name": "Zainab Fatima", "relation": "daughter" }],
  "createdAt": {"_seconds":1786012800,"_nanoseconds":0},
  "updatedAt": {"_seconds":1786099200,"_nanoseconds":0}, "schemaVersion": 1 }
```

**The auth state machine is derived, never stored as one field:**

| App state | Firebase Auth | `users.status` | `roles/{uid}` |
|---|---|---|---|
| `unauthenticated` | no session | — | — |
| `otpPending` | signed in, `emailVerified == false` | `pending` | `{admin:false, approved:false}` |
| `applicationPending` | signed in, verified | `pending` | `{admin:false, approved:false}` |
| `rejected` | signed in, verified | `rejected` | `{admin:false, approved:false}` |
| `approved` | signed in, verified | `approved` | `{admin:false, approved:true}` |
| `admin` | + `admin` custom claim | `approved` | `{admin:true, approved:true}` |

We run our own OTP, so `verifyOtp` sets `emailVerified: true` through the Admin SDK and then writes
`refreshTime`, forcing the ID token refresh that carries `email_verified` into the rules.

### 3.2 Subcollections

**`users/{uid}/private/meta`** — fixed document ID `meta`.

| Field | Type | Req | Notes |
|---|---|---|---|
| `refreshTime` | ts | ✔ | **The claim-propagation trigger** (C7). Any Function changing a custom claim writes this last; the client holds a `snapshots()` listener on this one document and calls `getIdToken(true)` on change. Without it an approved member waits up to an hour. |
| `lastTokenRefreshAck` | ts | — | Written by the client after a successful forced refresh; lets support see whether propagation completed. |

**`users/{uid}/tokens/{token}`** — document ID **is** the FCM token (~160 chars, well under the limit).

| Field | Type | Req | Notes |
|---|---|---|---|
| `createdAt` | ts | ✔ | |
| `lastSeenAt` | ts | ✔ | Written at most once per 24 h, guarded in `shared_preferences` — not on every launch. |
| `platform` | string | ✔ | `android\|ios` |
| `appVersion` | string | ✔ | `1.0.3+14` from `package_info_plus`; diagnoses per-version push failures. |

`scheduledJanitor` runs a **collection-group** query for `lastSeenAt < now − 270d` and deletes, plus
any token FCM reports `UNREGISTERED` — see §11 for its full remit.

**`users/{uid}/favorites/{nohaId}`** — document ID is the noha ID; the document is a marker.

| Field | Type | Req | Notes |
|---|---|---|---|
| `createdAt` | ts | ✔ | Ordering for "recently saved". |
| `titleSnapshot` | string | — | Resolved title at save time, so the favourites list renders offline even if `nohas/{id}` was never cached. |

**`users/{uid}/notifications/{id}`** — the in-app feed.

| Field | Type | Req | Default | Notes |
|---|---|---|---|---|
| `type` | string | ✔ | — | `event\|announcement\|application\|system`; drives icon and route — `system` is used for feed-only messages with no push (e.g. reaching pending applicants, `02-SPECIFICATION.md` OQ-5). A broadcast is a published announcement, so it carries `announcement`; the Android channel is a separate axis. |
| `refId` | string | — | omitted | Target document ID. |
| `title` / `body` | L10n | ✔ | — | Written in all three locales by the Function; client resolves per §2. |
| `route` | string | ✔ | — | `go_router` path (`/events/AbC123`), validated against a route-pattern whitelist before navigation. |
| `read` | bool | ✔ | `false` | |
| `readAt` | ts | — | omitted | |
| `createdAt` | ts | ✔ | serverTimestamp | |
| `expireAt` | ts | ✔ | `createdAt + 180d` | Firestore TTL field (§11). |

**`users/{uid}/consents/{purposeId}`** — DPDP consent register. `purposeId` ∈ `membership_record` ·
`push_notifications` · `gallery_appearance` · `directory_listing` · `age_declaration`. Consents are
**unbundled**; DPDP has no legitimate-interests basis (research §G).

| Field | Type | Req | Notes |
|---|---|---|---|
| `granted` | bool | ✔ | Current state. Withdrawal must be as easy as granting. |
| `version` | int | ✔ | Version of the *purpose definition*, bumped when its text changes materially. |
| `grantedAt` | ts | ✔ | Time of the current state, granted or withdrawn. |
| `locale` | string | ✔ | The locale the notice was **displayed in**. Evidence, not a preference. |
| `noticeVersionHash` | string | ✔ | SHA-256 hex (64) of the exact notice text shown — proves *what* was agreed to. |
| `history` | array\<map\> | ✔ | Append-only, cap 50: `{granted, at, version, locale, noticeVersionHash}`, written in the same transaction as the state change by the `setConsent` callable. |

```json
// users/{uid}/private/meta
{ "refreshTime": {"_seconds":1786099200,"_nanoseconds":0} }
// users/{uid}/tokens/eR9…
{ "createdAt": {"_seconds":1786012800,"_nanoseconds":0},
  "lastSeenAt": {"_seconds":1786099200,"_nanoseconds":0},
  "platform": "android", "appVersion": "1.0.3+14" }
// users/{uid}/favorites/Nh42kQ
{ "createdAt": {"_seconds":1786099200,"_nanoseconds":0}, "titleSnapshot": "Ghareeb-ul-Watan" }
// users/{uid}/notifications/Ntf01
{ "type": "application", "refId": "8Kx2pQ1mNfT4bVc9dR3s",
  "title": { "en": "Membership approved", "ur": "رکنیت منظور", "urLatn": "Rukniyat manzoor" },
  "body":  { "en": "Your application has been approved by the committee." },
  "route": "/home", "read": false, "createdAt": {"_seconds":1786099200,"_nanoseconds":0},
  "expireAt": {"_seconds":1801651200,"_nanoseconds":0} }
// users/{uid}/consents/push_notifications
{ "granted": true, "version": 1, "grantedAt": {"_seconds":1786012800,"_nanoseconds":0},
  "locale": "ur", "noticeVersionHash": "b41f0e2c9a7d5f83c1e6b0d248a97f5310cb2e4d9a6f8b71c0d3e5a2f4b6c8d0",
  "history": [{ "granted": true, "at": {"_seconds":1786012800,"_nanoseconds":0},
                "version": 1, "locale": "ur", "noticeVersionHash": "b41f0e…c8d0" }] }
```

## 4. `roles/{uid}` — the rules mirror

Two booleans, written **only** by Cloud Functions, read by Security Rules via
`get(/databases/$(database)/documents/roles/$(request.auth.uid))`. It exists because custom claims
take up to an hour to reach a client (C7); the mirror makes authorisation effective on the next
request. Each rules `get()` is a **billed read**, so rules consult the claim first and fall back to
the mirror only when the claim is absent or stale — one extra read in the narrow window between
approval and token refresh, never on the steady-state hot path.

| Field | Type | Req | Default | Notes |
|---|---|---|---|---|
| `admin` | bool | ✔ | `false` | Mirrors the `admin` custom claim. |
| `approved` | bool | ✔ | `false` | Mirrors `users/{uid}.status == 'approved'`. |
| `updatedAt` | ts | ✔ | serverTimestamp | |

```json
{ "admin": false, "approved": true, "updatedAt": {"_seconds":1786099200,"_nanoseconds":0} }
```

## 5. `applications/{uid}`

Document ID is the applicant's UID: one application per account. **Re-application overwrites in place
and appends to `history`** — a rejected member is never at a dead end.

| Field | Type | Req | Default | Notes |
|---|---|---|---|---|
| `formData` | map | ✔ | — | Snapshot of `{displayName, email, phoneE164, phoneRaw, address, yearOfBirth, isAdult, photoUrl?}` frozen at submit time. `users/{uid}` stays editable; the application must record what was actually decided on. |
| `status` | string | ✔ | `'pending'` | `pending\|approved\|rejected`, kept in lockstep with `users.status` by `decideApplication` in one batch. |
| `remarks` | string | — | omitted | ≤ 500 chars. Shown verbatim to a rejected member. |
| `submittedAt` | ts | ✔ | serverTimestamp | Reset on re-application. |
| `decidedAt` | ts | — | `null` | Meaningful null while pending; keeps the index stable. |
| `decidedBy` | uid | — | `null` | Retained after that admin's account is deleted; UI resolves an unresolvable UID to "Former administrator". |
| `history` | array\<map\> | ✔ | `[]` | ≤ 20: `{at, action: submitted\|reapplied\|approved\|rejected, by, remarks?}`. |
| `locale` | string | ✔ | — | Locale at submission — decides the language of the decision email. |
| `schemaVersion` | int | ✔ | `1` | |

```json
{ "formData": { "displayName": "Sayyid Kaif Abbas", "email": "kaif.abbas@example.com",
    "phoneE164": "+919000000123", "phoneRaw": "90000 00123",
    "address": "Bakshi Bazar, Chowk, Prayagraj, Uttar Pradesh 211003",
    "yearOfBirth": 1991, "isAdult": true },
  "status": "approved", "submittedAt": {"_seconds":1786012800,"_nanoseconds":0},
  "decidedAt": {"_seconds":1786099200,"_nanoseconds":0}, "decidedBy": "Qm7WvE2rTa5YbN8cLx1J",
  "history": [ { "at": {"_seconds":1786012800,"_nanoseconds":0}, "action": "submitted", "by": null },
    { "at": {"_seconds":1786099200,"_nanoseconds":0}, "action": "approved",
      "by": "Qm7WvE2rTa5YbN8cLx1J", "remarks": "Known to the committee." } ],
  "locale": "ur", "schemaVersion": 1 }
```

## 6. `events/{id}` — Majalis and programmes

| Field | Type | Req | Default | Constraints | Notes |
|---|---|---|---|---|---|
| `title` | L10n | ✔ | — | ≤ 120 chars/locale | |
| `description` | L10n | — | `{}` | ≤ 4000 | Index-exempt (§9). |
| `speaker` | L10n | — | `{}` | ≤ 120 | Zakir/Khateeb. A name — localised by *script*, never translated. |
| `venueName` | L10n | ✔ | — | ≤ 160 | |
| `startAt` | ts | ✔ | — | **UTC instant** | The absolute moment the programme begins. |
| `endAt` | ts | ✔ | — | `> startAt`, span ≤ 18 h | Required: "today's majlis stays today until it ends" is impossible without it. |
| `tzId` | string | ✔ | `'Asia/Kolkata'` | IANA zone | **The venue's zone, never the viewer's.** All displayed times are venue times. |
| `localDayKey` | string | ✔ | derived | `^\d{4}-\d{2}-\d{2}$` | §6.2. Server-written only. |
| `crossesMidnight` | bool | ✔ | derived | | True when the venue-local civil date of `endAt` ≠ that of `startAt`; drives "8 Sep 23:00 → 9 Sep 04:00" rendering. |
| `hijri` | map | ✔ | — | §6.3 | `{y:int, m:1–12, d:1–30, label:L10n\|null, source:'admin'\|'calculated'}`. |
| `mapUrl` | string | — | omitted | `https://` only | Opened with `url_launcher`. |
| `geo` | GeoPoint | — | omitted | | Static map thumbnail only; no geo queries in Phase 1. |
| `imageUrl` | string | — | omitted | https download URL | ≤ 1600 px long edge, compressed on upload. |
| `status` | string | ✔ | `'draft'` | `draft\|published\|cancelled` | Members read `published` **and** `cancelled` — a cancellation must be visible. |
| `notifyOnPublish` | bool | ✔ | `true` | | Consumed once by `onEventPublished`, which writes it back to `false` so a re-publish cannot re-notify. |
| `reminderSentAt` | ts \| null | ✔ | `null` | server-written | Deduplication marker for the scheduled 24 h reminder (FR-370, EC-066). **Meaningful null** — `scheduledEventReminders` selects `where('reminderSentAt', isEqualTo: null)`, which matches an explicit null and **not** a missing field, so this field is always present. The scheduler stamps it in the same batch, so a retried or overlapping run cannot double-notify. Cleared by `ADE` when `startAt` moves by more than 15 minutes (EC-067) to re-arm the reminder; that is the one client write permitted to it. |
| `searchTokens` | array\<string\> | ✔ | derived | ≤ 120 | §6.4. |
| `missingLocales` | array\<string\> | ✔ | derived | ⊆ `[en,ur,urLatn]` | §6.4. |
| `createdAt` / `updatedAt` | ts | ✔ | serverTimestamp | | |
| `updatedBy` | uid | ✔ | — | | Admin UID. |
| `schemaVersion` | int | ✔ | `1` | | |

```json
{ "title": { "en": "Majlis-e-Shab-e-Ashur", "ur": "مجلسِ شبِ عاشور", "urLatn": "Majlis-e-Shab-e-Ashur" },
  "description": { "en": "Nightly majlis followed by nauha and matam until Fajr.",
                   "urLatn": "Raat ki majlis, baad mein nauha aur matam Fajr tak." },
  "speaker": { "en": "Maulana Sayyid Ali Naqi", "ur": "مولانا سید علی نقی" },
  "venueName": { "en": "Imambargah Gulzar E Qasimi, Chowk", "ur": "امام بارگاہ گلزار قاسمی، چوک" },
  "startAt": {"_seconds":1789930800,"_nanoseconds":0}, "endAt": {"_seconds":1789948800,"_nanoseconds":0},
  "tzId": "Asia/Kolkata", "localDayKey": "2026-09-08", "crossesMidnight": true,
  "hijri": { "y": 1448, "m": 1, "d": 10, "source": "admin",
             "label": { "en": "Shab-e-Ashur", "ur": "شبِ عاشور", "urLatn": "Shab-e-Ashur" } },
  "mapUrl": "https://maps.app.goo.gl/exampleGulzarQasmi",
  "geo": { "latitude": 25.4358, "longitude": 81.8463 },
  "imageUrl": "https://firebasestorage.googleapis.com/v0/b/agq-prod.appspot.com/o/events%2FAbC123%2Fhero_1600.jpg?alt=media&token=…",
  "status": "published", "notifyOnPublish": false, "reminderSentAt": null,
  "searchTokens": ["majlis","shab","ashur","shabeashur","imambargah","gulzar","qasmi","chowk",
                   "ali","naqi","مجلس","شب","عاشور","امام","بارگاہ"],
  "missingLocales": ["ur"], "createdAt": {"_seconds":1789600000,"_nanoseconds":0},
  "updatedAt": {"_seconds":1789700000,"_nanoseconds":0}, "updatedBy": "Qm7WvE2rTa5YbN8cLx1J",
  "schemaVersion": 1 }
```

### 6.1 Why three time fields, not one

`startAt` alone cannot answer "what is on today", because for a community that gathers after Maghrib
"today" is not the civil day. `startAt + tzId` can answer it — but only by running a timezone
conversion per candidate document, which means downloading every candidate document. Denormalised
`localDayKey` turns "today's majlis" into a **single equality filter**: the cheapest query in the app,
and the only formulation that stays correct offline against the local cache.

### 6.2 `localDayKey` — the 04:00 community-day boundary

The community day runs **04:00 venue-local → 03:59:59 the next venue-local morning**. A 20:00–23:00
majlis is still "today" at 22:45; an all-night Shab-e-Ashur programme running 23:00 → 04:00 files
under the **evening it began**, not the morning it ended.

```ts
// functions/src/time/communityDay.ts — the ONLY implementation. Never inline this logic.
export function communityDayKey(instant: Date, tzId: string): string {
  const p = new Intl.DateTimeFormat('en-CA', { timeZone: tzId, year: 'numeric', month: '2-digit',
    day: '2-digit', hour: '2-digit', hour12: false }).formatToParts(instant);
  const get = (t: string) => p.find(x => x.type === t)!.value;
  const y = +get('year'), m = +get('month'), d = +get('day');
  const hour = +get('hour') % 24;             // some ICU builds emit 24 for midnight
  const utcNoon = Date.UTC(y, m - 1, d, 12);  // noon anchor: immune to DST arithmetic
  return new Date(utcNoon - (hour < 4 ? 86_400_000 : 0)).toISOString().slice(0, 10);
}
```

Formatting **first** and shifting the civil date **second** is exact across DST transitions;
subtracting four hours from the instant is not. India has had no DST since 1945, but `tzId` is a
field, not a constant, and a diaspora branch is a Phase 2 certainty. The Function writes
`localDayKey` on create and on any change to `startAt` or `tzId`. The client computes **today's key
only**, from a server-offset-corrected clock, and never recomputes a stored key.

### 6.3 `hijri` — admin truth, calculated hint

Hijri dates in India follow **local moon sighting**, not calculation; two committees in Prayagraj can
announce different dates (research §F).

| `hijri.source` | Meaning | UI obligation |
|---|---|---|
| `'admin'` | The committee entered it. **Authoritative.** | Render plainly: "10 Muharram 1448". |
| `'calculated'` | Derived from `localDayKey` + `config/calendar.hijriOffsetDays`. | **Must be visibly marked approximate** — "10 Muharram 1448 (approx.)" — in all three locales, and never used for anything a member acts on. |

`hijri.label` is the occasion name ("Shab-e-Ashur", "Chehlum", "Sham-e-Ghareeban") — what members
actually search for. It is therefore an `L10n` map like every other user-facing string, and every
locale's value is tokenised into `searchTokens`. Because the Islamic day begins at **Maghrib**, a
21:00 programme on the Gregorian day whose daytime was 9 Muharram carries `hijri.d = 10`. Two events
sharing one `localDayKey` may legitimately carry different `hijri.d`; the model permits it and no
query or UI may assume otherwise.

### 6.4 `searchTokens` and `missingLocales`

`searchTokens` is a normalised bag of whole words from every locale of the fields listed in
`02-SPECIFICATION.md` FR-392 (`title`, `venueName`, `speaker`, `hijri.label`; for nohas also `poet`,
`reciter`, `tags`). **The normalisation pipeline is specified once, in `02-SPECIFICATION.md` §9.2**,
and is shared by `lib/core/search/tokenizer.dart` and `functions/src/search/tokenizer.ts` through a
golden fixture file. Written server-side only; capped at **120** tokens per document.

**No prefix expansion.** Storing every prefix would multiply index entries ~6× for a corpus of a few
hundred documents. Server-side search issues one `array-contains` on the **leading** normalised term
per collection (Firestore permits only one per query), then filters the remaining terms client-side
(`02-SPECIFICATION.md` FR-396). Type-ahead runs entirely client-side over the cached corpus — the only
search that works in an imambargah with no signal.

`missingLocales` lists the locale keys for which any **required** localised field is empty. It makes
the admin "needs translation" queue one `array-contains` query instead of a full-collection scan.

## 7. Content collections

### 7.1 `nohas/{id}` — list metadata only

| Field | Type | Req | Default | Notes |
|---|---|---|---|---|
| `title` | L10n | ✔ | — | ≤ 120 chars. |
| `poet` | string | — | omitted | ≤ 80. A name, stored in the script the admin entered. |
| `reciter` | string | — | omitted | ≤ 80. |
| `tags` | array\<string\> | ✔ | `[]` | ≤ 10 tags, each ≤ 24 chars; controlled vocabulary in `docs/13-CONTENT-GUIDE.md` (`muharram`, `chehlum`, `bibi-sakina`…). |
| `searchTokens` | array\<string\> | ✔ | derived | §6.4. |
| `featured` | bool | ✔ | `false` | Home carousel. |
| `hasRoman` | bool | ✔ | derived | `nohaBodies.lyricsRoman` non-empty. Lets the reader decide whether to show the Urdu⇄Roman toggle **without reading the body document**. |
| `sortOrder` | int | ✔ | `1000` | Step 10, so an insert never rewrites neighbours. |
| `status` | string | ✔ | `'draft'` | `draft\|published`. |
| `missingLocales` | array\<string\> | ✔ | derived | |
| `createdAt`/`updatedAt`/`updatedBy`/`schemaVersion` | | ✔ | | As §6. |

### 7.2 `nohaBodies/{id}` — document ID **identical** to its `nohas/{id}`

| Field | Type | Req | Constraints | Notes |
|---|---|---|---|---|
| `lyricsUrdu` | string | ✔ | ≤ 20 000 chars, `\n`-separated lines | Nastaliq source. Index-exempt (§9). |
| `lyricsRoman` | string | — | ≤ 20 000 chars | Transliteration only. |
| `updatedAt` | ts | ✔ | | |
| `schemaVersion` | int | ✔ | | |

| `lyricsEn` | string | — | ≤ 20 000 chars | **Committee-authored English rendering only.** |

**Urdu and Roman are two scripts of one text, not two translations.** `lyricsEn` is a third thing
again — a *meaning* rendering — and it is admissible **only** because the client directed it on
2026-08-13 (ADR-0017) and **only** when a human from the committee wrote it. The original
prohibition stands undiluted where it matters: `docs/15-AI-EXECUTION-CONTRACT.md` §7 forbids
machine-translating Noha lyrics, so `lyricsEn` is never generated, never inferred from the Urdu, and
never back-filled by tooling. Absent the field, the reader simply does not offer the English
position. Transliteration may be offered as an admin *draft* only. The split from `nohas/{id}` is the most
valuable denormalisation in the model: 250 nohas × ~4 KB of lyrics ≈ 1 MB, so streaming the list from
`nohas` alone costs ~400 B/doc and a body is read exactly once, when a reader opens it.

```json
// nohas/Nh42kQ
{ "title": { "en": "Ghareeb-ul-Watan", "ur": "غریب الوطن", "urLatn": "Ghareeb-ul-Watan" },
  "poet": "Mir Anees", "reciter": "Anjuman Gulzar E Qasimi", "tags": ["muharram","imam-hussain"],
  "searchTokens": ["ghareeb","ul","watan","ghareebulwatan","anees","muharram","غریب","الوطن"],
  "featured": true, "hasRoman": true, "sortOrder": 120, "status": "published",
  "missingLocales": [], "createdAt": {"_seconds":1786000000,"_nanoseconds":0},
  "updatedAt": {"_seconds":1786500000,"_nanoseconds":0},
  "updatedBy": "Qm7WvE2rTa5YbN8cLx1J", "schemaVersion": 1 }
// nohaBodies/Nh42kQ   ← same document ID
{ "lyricsUrdu": "غریب الوطن ہے حسینؑ\nنہ کوئی ساتھ ہے …",
  "lyricsRoman": "Ghareeb-ul-watan hai Hussain (a.s.)\nNa koi saath hai …",
  "updatedAt": {"_seconds":1786500000,"_nanoseconds":0}, "schemaVersion": 1 }
```

### 7.3 `announcements/{id}`

| Field | Type | Req | Default | Notes |
|---|---|---|---|---|
| `title` | L10n | ✔ | — | ≤ 120. |
| `body` | L10n | ✔ | — | ≤ 4000. Index-exempt. |
| `priority` | int | ✔ | `0` | `0` normal · `1` important · `2` urgent. An **int**, not a string, so `orderBy priority desc, publishedAt desc` is a real index rather than an alphabetical accident. |
| `publishedAt` | ts | — | **omitted** | Written when `status → published`; absent on a draft. |
| `status` | string | ✔ | `'draft'` | `draft\|published\|archived`. |
| `notifyOnPublish` | bool | ✔ | `true` | Cleared after `onAnnouncementPublished` fires. |
| `searchTokens` / `missingLocales` | arrays | ✔ | derived | |
| `createdAt`/`updatedAt`/`updatedBy`/`schemaVersion` | | ✔ | | |

```json
{ "title": { "en": "Juloos route change", "ur": "جلوس کے راستے میں تبدیلی",
             "urLatn": "Juloos ke raaste mein tabdeeli" },
  "body": { "en": "The 10 Muharram juloos will proceed via Bakshi Bazar…" },
  "priority": 2, "publishedAt": {"_seconds":1789700000,"_nanoseconds":0},
  "status": "published", "notifyOnPublish": false,
  "searchTokens": ["juloos","route","change","bakshi","bazar","جلوس"],
  "missingLocales": ["ur","urLatn"], "createdAt": {"_seconds":1789690000,"_nanoseconds":0},
  "updatedAt": {"_seconds":1789700000,"_nanoseconds":0}, "updatedBy": "Qm7WvE2rTa5YbN8cLx1J",
  "schemaVersion": 1 }
```

### 7.4 `gallery_albums/{id}` and `gallery_albums/{id}/items/{itemId}`

| Album field | Type | Req | Default | Notes |
|---|---|---|---|---|
| `title` | L10n | ✔ | — | ≤ 120. |
| `coverUrl` | string | — | omitted | https download URL of a ≤ 800 px derivative. |
| `itemCount` | int | ✔ | `0` | Denormalised — see below. |
| `photoCount` | int | ✔ | `0` | `>= 0`, `<= itemCount` | Count of `type == 'photo'` items ONLY. The member Gallery grid cannot read a subcollection, so this is how it knows an album has photographs. A video-only album (one is created per YouTube link) has `photoCount: 0` and is hidden from the grid — `itemCount` cannot serve, because it counts `youtube` and `link` items too. Maintained by the same single writer that maintains `itemCount`. |
| `eventId` | string | — | omitted | Links to `events/{id}`; enables "photos from this majlis". |
| `status` | string | ✔ | `'draft'` | `draft\|published`. |
| `searchTokens` | array\<string\> | ✔ | derived | ≤ 120. From `title{3}` only — an album has no other free text. §6.4 rules apply. Required because the pending tier can search the Gallery (`02-SPECIFICATION.md` §8), which is one of only two collections that tier can read at all. |
| `missingLocales` | array\<string\> | ✔ | derived | |
| `createdAt`/`updatedAt`/`updatedBy`/`schemaVersion` | | ✔ | | |

| Item field | Type | Req | Default | Notes |
|---|---|---|---|---|
| `type` | string | ✔ | — | `photo\|youtube\|link`. |
| `url` | string | ✔ | — | `photo` → Storage download URL · `youtube` → the **11-char video ID**, not a watch URL · `link` → `https://` URL. |
| `thumbUrl` | string | **conditional** | — | Required for `photo` (**480 px** derivative, matching `PerfPolicy.galleryThumbPx` for tier B, so the mid tier renders 1:1) and `youtube` (`https://img.youtube.com/vi/{id}/hqdefault.jpg` — no API key, zero ToS surface). **Omitted for `link`**, which has no thumbnail to derive. |
| `caption` | L10n | — | `{}` | ≤ 200. |
| `sortOrder` | int | ✔ | `1000` | Step 10. |

```json
// gallery_albums/Gz7Kq2
{ "title": { "en": "Ashura Juloos 1447", "ur": "عاشورہ جلوس ۱۴۴۷", "urLatn": "Ashura Juloos 1447" },
  "coverUrl": "https://firebasestorage.googleapis.com/v0/b/agq-prod.appspot.com/o/gallery%2FGz7Kq2%2Fcover_800.jpg?alt=media&token=…",
  "itemCount": 42, "eventId": "AbC123", "status": "published",
  "searchTokens": ["ashura","juloos","1447","عاشورہ","جلوس"], "missingLocales": [],
  "createdAt": {"_seconds":1786600000,"_nanoseconds":0},
  "updatedAt": {"_seconds":1786600500,"_nanoseconds":0},
  "updatedBy": "Qm7WvE2rTa5YbN8cLx1J", "schemaVersion": 1 }
// gallery_albums/Gz7Kq2/items/Itm004
{ "type": "youtube", "url": "Kt7bV2xQ9La",
  "thumbUrl": "https://img.youtube.com/vi/Kt7bV2xQ9La/hqdefault.jpg",
  "caption": { "en": "Alam procession leaving the imambargah" }, "sortOrder": 40 }
```

**`itemCount` maintenance — one writer, no triggers.** The admin CMS writes each item and
`FieldValue.increment(±1)` on the parent album **in the same `WriteBatch`**. No Firestore trigger
maintains it: two writers guarantee drift, and a trigger costs an invocation per photo on a 40-photo
upload. The counter is a display value (grid badge, "42 photos"), never an authorisation or
pagination input; an admin "Recount album" action reconciles it with a one-off `count()` if a batch
half-fails. Denormalised at all because the album grid would otherwise need one `count()` per album —
24 aggregation queries to draw one screen.

### 7.5 `committee/{id}`

| Field | Type | Req | Default | Notes |
|---|---|---|---|---|
| `name` | L10n | ✔ | — | ≤ 80. |
| `designation` | L10n | ✔ | — | ≤ 80 ("Sadr", "Naib Sadr", "Secretary"). |
| `phoneE164` | string | — | omitted | `^\+[1-9]\d{7,14}$`. Published only with that person's `directory_listing` consent. |
| `whatsappE164` | string | — | omitted | Same format. The button is **hidden** unless the `whatsapp://` scheme probe succeeds (research §H) — `canLaunchUrl('https://wa.me/…')` is not an installed-check. |
| `photoUrl` | string | — | omitted | https download URL. |
| `sortOrder` | int | ✔ | `1000` | Protocol order, not alphabetical. Step 10. |
| `status` | string | ✔ | `'draft'` | `draft\|published`. |
| `searchTokens` | array\<string\> | ✔ | derived | ≤ 120. From `name{3}` and `designation{3}`. §6.4 rules apply. Required because Committee is one of the five search sections in `02-SPECIFICATION.md` §8. |
| `missingLocales` | array\<string\> | ✔ | derived | |
| `createdAt`/`updatedAt`/`updatedBy`/`schemaVersion` | | ✔ | | |

```json
{ "name": { "en": "Sayyid Mohammad Qasim", "ur": "سید محمد قاسم" },
  "designation": { "en": "Sadr", "ur": "صدر", "urLatn": "Sadr" },
  "phoneE164": "+919000000456", "whatsappE164": "+919000000456",
  "photoUrl": "https://firebasestorage.googleapis.com/v0/b/agq-prod.appspot.com/o/committee%2FCm01%2Fphoto_512.jpg?alt=media&token=…",
  "sortOrder": 10, "status": "published",
  "searchTokens": ["sayyid","mohammad","qasim","sadr","سید","محمد","قاسم","صدر"],
  "missingLocales": ["urLatn"],
  "updatedAt": {"_seconds":1786600000,"_nanoseconds":0},
  "updatedBy": "Qm7WvE2rTa5YbN8cLx1J", "schemaVersion": 1 }
```

### 7.6 `config/*` — three singleton documents

| Doc | Field | Type | Notes |
|---|---|---|---|
| `config/donation` | `qrAssetPath` | string | The **bundled** asset (`assets/donation/upi_qr.png`), so the screen works offline. |
| | `qrRemoteUrl` | string\|null | Optional override, preferred only after one successful fetch. |
| | `upiId` | string | Copyable text. **Never** rendered into a `upi://pay` deep link (C8). |
| | `payeeName` | string | Legal entity name, shown on-screen. |
| | `instructions` | L10n | How funds are used — required on the same screen by the store position. |
| | `registrationNumber` | string | Society/trust registration number, shown on-screen. |
| `config/app` | `minSupportedVersion` | string | Semver, compared as a parsed triple against `package_info_plus`; ties pass. Drives the force-update gate. |
| | `aboutUs` / `contact` | L10n | |
| | `privacyPolicyUrl` / `deletionUrl` | string | Firebase Hosting URLs. The deletion page is **Play-mandated** (A3). |
| `config/calendar` | `hijriOffsetDays` | int | `−2 … +2`; one global offset applied to every *calculated* Hijri date after the local sighting announcement. |
| | `seasonStart` / `seasonEnd` | string | `localDayKey` bounds of the azadari season (1 Muharram → 8 Rabi-ul-Awwal); Home switches to day-by-day mode between them. |

```json
// config/donation
{ "qrAssetPath": "assets/donation/upi_qr.png", "qrRemoteUrl": null,
  "upiId": "anjumangulzarqasmi@examplebank", "payeeName": "Anjuman Gulzar E Qasimi",
  "instructions": { "en": "Contributions support majlis arrangements, sabeel and community relief.",
                    "ur": "…", "urLatn": "…" }, "registrationNumber": "UP/SOC/2024/00742" }
// config/calendar
{ "hijriOffsetDays": 0, "seasonStart": "2026-06-16", "seasonEnd": "2026-08-24" }
```

All three are read once at boot into a Riverpod provider with a `snapshots()` listener, are the first
documents warmed into the offline cache, and ship as a bundled seed JSON so the very first launch
with no network still renders.

### 7.7 `admin_notifications/{id}`

| Field | Type | Req | Default | Notes |
|---|---|---|---|---|
| `type` | string | ✔ | — | `new_application\|reapplication\|deletion_request\|mail_failed\|notify_suppressed` — **five values**. `deletion_request` is written by the public web deletion form (`docs/11-RELEASE-PLAYBOOK.md` §7), which cannot act on the account directly; `mail_failed` by `sendMail` after three failed provider calls (FR-363); `notify_suppressed` by `functions/src/notify.ts` when the daily ceiling (§7.9, `docs/14-ADMIN-GUIDE.md` §6.2) refused a notification for content that nevertheless published. |
| `refId` | string | ✔ | — | Subject UID or document ID. Purged when that account is deleted (§11). |
| `createdAt` | ts | ✔ | serverTimestamp | |
| `readBy` | array\<uid\> | ✔ | `[]` | Per-admin read state without a per-admin subcollection; the admin count is single digits. |
| `expireAt` | ts | ✔ | `createdAt + 365d` | TTL. |
| `collection` | string | — | omitted | `notify_suppressed` only: `events\|announcements`, so the alert can name what did not go out. |
| `reason` | string | — | omitted | `notify_suppressed` only: `muharram_daily_ceiling\|daily_ceiling`. Chooses the admin copy (`adminNotifySuppressedMuharram` / `adminNotifySuppressedDaily`). |
| `ceiling` / `sentToday` | int | — | omitted | `notify_suppressed` only: the limit that was hit, and how many had already gone out. |

### 7.9 `notify_ledger/{localDayKey}` — the daily notification allowance

Server-only; no client rule grants it and the catch-all denies it. Document ID is the **community
day key** (§6.2), so the 04:00 boundary applies: a notification sent at 01:00 belongs to the night
still in progress, not to a fresh allowance.

`docs/14-ADMIN-GUIDE.md` §6.2 makes the ceiling a rule of the organisation — *"one notification a
day is the ceiling"* during Muharram, five otherwise. It is enforced here, in a **transaction**,
rather than in the admin UI, because two admins publishing from two phones in the same second would
otherwise both pass a read-then-write check and put two notifications on the community's lock
screens during Ashura.

| Field | Type | Req | Notes |
|---|---|---|---|
| `dayKey` | string | ✔ | Mirrors the document ID; makes an exported row self-describing. |
| `muharram` | bool | ✔ | Whether Muharram mode was in force when the day's first slot was claimed. Derived from `config/calendar.seasonStart` + 10 days (FR-050) — the one definition of Muharram in the system, and the committee's own moon sighting rather than a calculation (ADR-0011). |
| `ceiling` | int | ✔ | `1` in Muharram mode, `5` otherwise. |
| `refs` | array\<string\> | ✔ | `"{collection}/{id}"` per claimed slot. Its length **is** the count, and membership makes the claim idempotent: an at-least-once trigger redelivery for a document already counted sends nothing again. |
| `firstSentAt` / `lastSentAt` | ts | ✔ | serverTimestamp. |
| `expireAt` | ts | ✔ | `+90 d` TTL — long enough for a post-Muharram review, short of a permanent log of committee activity. |

An entry that is refused leaves `notifyOnPublish` **true**: nothing was consumed, so returning the
entry to draft and publishing it again tomorrow will notify. The transactional decision applies only
to **community** notifications; `onMemberDecided` is transactional in the other sense — one person,
about their own application — and is exempt, matching FR-043, which makes `application_updates`
non-optional while a member is pending.

### 7.8 Server-only collections — **no client access in any rule, ever**

| Collection | Field | Type | Notes |
|---|---|---|---|
| `otp_verifications/{emailLower}` | `hash` | string | SHA-256 of `code + PEPPER + emailLower`, **in that order** (`05-SECURITY.md` §9). The OTP itself is **never** stored; comparison uses `timingSafeEqual`. `emailLower` is the document ID, so verification needs no extra lookup. |
| | `expiresAt` | ts | `sentAt + 10 min`, enforced **in code**. The TTL policy is a garbage collector (up to 24 h late), not the expiry check. |
| | `attempts` | int | Incremented per verify; ≥ 5 invalidates the code. |
| | `lastSentAt` | ts | `resendOtp` limit: ≥ **60 s** between sends, ≤ **5 per 24 h** per email (`05-SECURITY.md` §9). |
| `mail/{id}` | `to` | string | Recipient email — **personal data**, 30-day retention (§11). |
| | `template` | string | `otp\|welcome_pending\|application_approved\|application_rejected\|account_deleted` — **five values**. Each template's trigger, parameters and subject line are defined once, in `02-SPECIFICATION.md` §7.3; this list must match it exactly. `mail_failed` is **not** a template — no email is sent; it is an `admin_notifications.type` (§7.7). |
| | `params` | map | Template variables including `locale`. |
| | `status` | string | `queued\|sending\|sent\|failed`. **`failed`, never `error`.** `sending` is claimed by the worker before the provider call, so a retry cannot double-send an OTP. |
| | `attempts` | int | Default `0`. Incremented per provider call; three, then `failed` and an `admin_notifications` of type `mail_failed` (FR-363, ADR-0004). |
| | `providerMessageId` | string | Returned by the email provider on a successful send; the only handle support has for tracing a delivery complaint. |
| | `expireAt` | ts | ✔, `createdAt + 30 d`. Firestore TTL field (§11) — `mail/{id}` holds personal data. |
| | `createdAt` / `sentAt` / `error` | ts/ts/string | |
| `erasure_log/{id}` | `uidHash` | string | SHA-256 of the deleted UID — proves an erasure happened without retaining an identifier. |
| | `deletedAt` / `channel` | ts/string | `in_app\|web_form\|admin`. 3-year retention for DPDP accountability. |

```json
// otp_verifications/kaif.abbas@example.com
{ "hash": "3f2a…", "expiresAt": {"_seconds":1786013400,"_nanoseconds":0},
  "attempts": 1, "lastSentAt": {"_seconds":1786012800,"_nanoseconds":0} }
// mail/mQ8f2
{ "to": "kaif.abbas@example.com", "template": "application_approved",
  "params": { "displayName": "Sayyid Kaif Abbas", "locale": "ur" }, "status": "sent",
  "attempts": 1, "providerMessageId": "<202608101200.7f3a@brevo>",
  "createdAt": {"_seconds":1786099200,"_nanoseconds":0},
  "sentAt": {"_seconds":1786099203,"_nanoseconds":0},
  "expireAt": {"_seconds":1788691200,"_nanoseconds":0} }
```

## 8. Uniqueness sentinels — `phoneIndex` / `emailIndex`

Firestore has no unique constraint. Uniqueness **is** a document ID.
`phoneIndex/{phoneE164}` → `{uid, createdAt}` (`+` is legal in an ID) ·
`emailIndex/{emailLower}` → `{uid, createdAt}`, the address validated against
`^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$` **before** it is used as an ID; anything containing `/` or
outside that class is rejected at the API boundary rather than encoded. Written only by Functions
(`submitRegistration`, `deleteAccount`, the phone-change path); rules deny all client access — a
member must never be able to enumerate the community's phone numbers.

```ts
// functions/src/registration/reserveIdentity.ts
export async function reserveIdentityAndCreateApplication(
  db: FirebaseFirestore.Firestore, uid: string, form: RegistrationForm): Promise<void> {
  const phoneRef = db.doc(`phoneIndex/${form.phoneE164}`);
  const emailRef = db.doc(`emailIndex/${form.emailLower}`);
  await db.runTransaction(async (t) => {
    // All reads first — a transaction may not read after a write.
    const [phoneSnap, emailSnap] = await t.getAll(phoneRef, emailRef);
    if (phoneSnap.exists && phoneSnap.get('uid') !== uid) throw new HttpsError('already-exists', 'phone-in-use');
    if (emailSnap.exists && emailSnap.get('uid') !== uid) throw new HttpsError('already-exists', 'email-in-use');
    const now = FieldValue.serverTimestamp();
    t.set(phoneRef, { uid, createdAt: now });
    t.set(emailRef, { uid, createdAt: now });
    t.set(db.doc(`users/${uid}`), { ...form.toUserDoc(), status: 'pending', role: 'member',
      deceased: false, createdAt: now, updatedAt: now, schemaVersion: 1 });
    t.set(db.doc(`applications/${uid}`), { formData: form.toSnapshot(), status: 'pending',
      submittedAt: now, decidedAt: null, decidedBy: null, locale: form.locale,
      history: [{ at: new Date(), action: 'submitted', by: null }], schemaVersion: 1 });
    t.set(db.doc(`roles/${uid}`), { admin: false, approved: false, updatedAt: now });
  });
}
```

Two easily-missed details: `serverTimestamp()` is **not permitted inside an array element**, so
`history` uses the Function's `new Date()` and accepts ~1 s of skew on an audit entry; and the
pre-read exists only to produce a *specific* error message — it is the transaction's read/write
conflict detection, not the `if`, that makes this race-free.

## 9. `firestore.indexes.json`

Committed to git, deployed with `firebase deploy --only firestore:indexes`. **Never create an index
from the console in production** — it will not exist in the next project you deploy to. Limit is 200
composite indexes; we use 30.

**This section is the only index specification.** `02-SPECIFICATION.md` does not declare indexes; it
points here. Every query written anywhere in the app must be traceable to a line below, and every
line below must be traceable to a query — an index with no query is paid for on every write forever.
Other documents cite an index as **#n**, meaning its **position in the `indexes` array below**, `#1`
first: `#1–7` `events`, `#8–12` `nohas`, `#13–16` `announcements`, `#17–20` `gallery_albums`,
`#21–23` `committee`, `#24` `items`, `#25–26` `applications`, `#27` `users`, `#28` `notifications`,
`#29` `mail`. Inserting an index in the middle re-points every later citation — append instead.

```json
{ "indexes": [
  { "collectionGroup": "events", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"localDayKey","order":"ASCENDING"},{"fieldPath":"startAt","order":"ASCENDING"}]},
  { "collectionGroup": "events", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"startAt","order":"ASCENDING"}]},
  { "collectionGroup": "events", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"startAt","order":"DESCENDING"}]},
  { "collectionGroup": "events", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"searchTokens","arrayConfig":"CONTAINS"},{"fieldPath":"startAt","order":"DESCENDING"}]},
  { "collectionGroup": "events", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"hijri.m","order":"ASCENDING"},{"fieldPath":"hijri.d","order":"ASCENDING"},{"fieldPath":"startAt","order":"DESCENDING"}]},
  { "collectionGroup": "events", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"reminderSentAt","order":"ASCENDING"},{"fieldPath":"startAt","order":"ASCENDING"}]},
  { "collectionGroup": "events", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"missingLocales","arrayConfig":"CONTAINS"},{"fieldPath":"updatedAt","order":"DESCENDING"}]},
  { "collectionGroup": "nohas", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"sortOrder","order":"ASCENDING"}]},
  { "collectionGroup": "nohas", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"featured","order":"ASCENDING"},{"fieldPath":"sortOrder","order":"ASCENDING"}]},
  { "collectionGroup": "nohas", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"tags","arrayConfig":"CONTAINS"},{"fieldPath":"sortOrder","order":"ASCENDING"}]},
  { "collectionGroup": "nohas", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"searchTokens","arrayConfig":"CONTAINS"},{"fieldPath":"sortOrder","order":"ASCENDING"}]},
  { "collectionGroup": "nohas", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"missingLocales","arrayConfig":"CONTAINS"},{"fieldPath":"updatedAt","order":"DESCENDING"}]},
  { "collectionGroup": "announcements", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"priority","order":"DESCENDING"},{"fieldPath":"publishedAt","order":"DESCENDING"}]},
  { "collectionGroup": "announcements", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"publishedAt","order":"DESCENDING"}]},
  { "collectionGroup": "announcements", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"searchTokens","arrayConfig":"CONTAINS"},{"fieldPath":"publishedAt","order":"DESCENDING"}]},
  { "collectionGroup": "announcements", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"missingLocales","arrayConfig":"CONTAINS"},{"fieldPath":"updatedAt","order":"DESCENDING"}]},
  { "collectionGroup": "gallery_albums", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"createdAt","order":"DESCENDING"}]},
  { "collectionGroup": "gallery_albums", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"eventId","order":"ASCENDING"},{"fieldPath":"createdAt","order":"DESCENDING"}]},
  { "collectionGroup": "gallery_albums", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"searchTokens","arrayConfig":"CONTAINS"},{"fieldPath":"createdAt","order":"DESCENDING"}]},
  { "collectionGroup": "gallery_albums", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"missingLocales","arrayConfig":"CONTAINS"},{"fieldPath":"updatedAt","order":"DESCENDING"}]},
  { "collectionGroup": "committee", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"sortOrder","order":"ASCENDING"}]},
  { "collectionGroup": "committee", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"searchTokens","arrayConfig":"CONTAINS"},{"fieldPath":"sortOrder","order":"ASCENDING"}]},
  { "collectionGroup": "committee", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"missingLocales","arrayConfig":"CONTAINS"},{"fieldPath":"updatedAt","order":"DESCENDING"}]},
  { "collectionGroup": "items", "queryScope": "COLLECTION_GROUP", "fields": [ {"fieldPath":"type","order":"ASCENDING"},{"fieldPath":"sortOrder","order":"ASCENDING"}]},
  { "collectionGroup": "applications", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"submittedAt","order":"ASCENDING"}]},
  { "collectionGroup": "applications", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"decidedAt","order":"DESCENDING"}]},
  { "collectionGroup": "users", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"deceased","order":"ASCENDING"},{"fieldPath":"displayName","order":"ASCENDING"}]},
  { "collectionGroup": "notifications", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"read","order":"ASCENDING"},{"fieldPath":"createdAt","order":"DESCENDING"}]},
  { "collectionGroup": "mail", "queryScope": "COLLECTION", "fields": [ {"fieldPath":"status","order":"ASCENDING"},{"fieldPath":"createdAt","order":"ASCENDING"}]}
], "fieldOverrides": [
  { "collectionGroup": "nohaBodies",    "fieldPath": "lyricsUrdu",  "indexes": [] },
  { "collectionGroup": "nohaBodies",    "fieldPath": "lyricsRoman", "indexes": [] },
  { "collectionGroup": "events",        "fieldPath": "description", "indexes": [] },
  { "collectionGroup": "announcements", "fieldPath": "body",        "indexes": [] },
  { "collectionGroup": "applications",  "fieldPath": "history",     "indexes": [] },
  { "collectionGroup": "applications",  "fieldPath": "formData",    "indexes": [] },
  { "collectionGroup": "tokens", "fieldPath": "lastSeenAt",
    "indexes": [{ "order": "ASCENDING", "queryScope": "COLLECTION_GROUP" }] }
]}
```

`"indexes": []` **disables** single-field indexing: every indexed field costs two index entries per
write plus storage, and none of those fields is ever filtered or ordered on. `tokens.lastSeenAt` is
the opposite case — a **collection-group** single-field index, which Firestore does not create
automatically and without which `scheduledJanitor` (§11) cannot run.

Member queries on `events` use `where('status', whereIn: ['published','cancelled'])`, and the rules
in `docs/05-SECURITY.md` allow exactly that set: **query and rule must change together**, or every
event list returns permission-denied.

Three of these are easy to mistake for duplicates and are not:

- **`announcements` carries both `status+publishedAt` and `status+priority+publishedAt`.** A composite
  index only serves a query whose ordered fields are a *prefix* of it, so the second cannot serve the
  plain reverse-chronological list (`ANL`, paged 20, and the cache warmer in `03-ARCHITECTURE.md`) —
  `priority` sits in the middle. Both are required.
- **`items` is the project's only `COLLECTION_GROUP` index.** The Videos list queries every album's
  `items` subcollection at once for `type == 'youtube'`; a `COLLECTION`-scoped index would not serve
  it. The matching collection-group **read rule** must exist in `05-SECURITY.md`, or the query is
  denied no matter how the index is declared.
- **`events` gained `status+reminderSentAt+startAt`** (#6) for the scheduled 24 h reminder sweep. The
  scheduler runs on the Admin SDK and so bypasses rules, but **not** indexes.
- **`missingLocales+updatedAt` exists once per content collection** (#7, #12, #16, #20, #23). The
  admin "needs translation" queue covers all five, not just `events` — a noha title entered only in
  Urdu is the common case, and a full-collection scan on the admin dashboard is not affordable.

TTL policies are **not** in this file. Set them on `users/*/notifications.expireAt`,
`admin_notifications.expireAt`, `otp_verifications.expiresAt` and `mail.expireAt` with
`gcloud firestore fields ttls update`; the exact commands are recorded in
`docs/12-PRIVACY-COMPLIANCE.md` §8.
`UNVERIFIED:` whether the installed `firebase-tools` supports declaring `"ttl": true` inside
`fieldOverrides` — check before relying on it.

## 10. `schemaVersion` and migration policy

`schemaVersion` (int) sits on every admin-authored content document plus `users` and `applications`.
**Current value across the model: `1`.**

| Change | Bump? |
|---|---|
| Add an optional field | **No** — readers ignore unknown fields, writers default the new one. |
| Add a required field with a safe default | **No** — backfill with a migration, leave the version alone. |
| Change a field's type, unit or meaning | **Yes.** |
| Rename/remove a field a shipped client still reads | **Yes**, plus the dual-write rule below. |

**Client contract.** `kSupportedSchemaVersion = 1`. A repository reading a document with
`schemaVersion > kSupportedSchemaVersion` must **skip it and log** — never crash, never render a
half-parsed document. Every `fromFirestore` tolerates unknown fields and defaults missing optionals.

**Runbook.** Migrations are idempotent Admin-SDK scripts at `scripts/migrations/NNN_*.ts`, `--dry-run`
by default, batched at 400 writes, run against `dev` first, recorded in `CHANGELOG.md`. They never run
from a client, never touch `createdAt`, always write `updatedAt`. A breaking rename takes **three
releases**: (1) the Function dual-writes old and new, the client reads new-or-old; (2) a migration
backfills history; (3) the old field is dropped. Any change a shipped client cannot tolerate must be
preceded by raising `config/app.minSupportedVersion` and letting the force-update gate drain the old
version.

## 11. Retention, and what `deleteAccount` cascades

| Collection | Retention | Cascaded? |
|---|---|---|
| `users/{uid}` + `private`, `tokens`, `favorites`, `notifications`, `consents` | Life of the account | **Yes** — recursive delete of the document and all subcollections. |
| `applications/{uid}` | Life of the account; `history` 24 months post-decision | **Yes**, in full. |
| `roles/{uid}` | Life of the account | **Yes**, deleted *before* the Auth user, so no window exists in which a deleted member is still `approved`. |
| `phoneIndex/{e164}`, `emailIndex/{emailLower}` | Life of the account | **Yes** — otherwise the person can never re-register. |
| `otp_verifications/{email}` | 10 min logical, ~24 h physical | **Yes**, opportunistically. |
| `mail/{id}` | **30 days** (holds an email address) | **Yes** — any queued/failed mail to the deleted address. |
| `admin_notifications/{id}` | 365 days (TTL) | **Yes**, every document whose `refId == uid`. |
| Storage `profile_photos/{uid}/**` | Life of the account | **Yes** — the avatar and every prior object under the prefix. This is the only path member photographs are ever written to; see §1. |
| Firebase Auth user | — | **Yes, last.** Data first, identity last: a mid-cascade failure leaves the account intact and the operation retryable. |
| `erasure_log/{id}` | 3 years | **Created**, not deleted: `{uidHash, deletedAt, channel}`, no personal data. |
| `events`, `nohas`, `nohaBodies`, `announcements`, `gallery_albums`, `committee`, `config/*` | Indefinite (community record) | **No.** |
| `events.updatedBy`, `applications.decidedBy` | Indefinite | **No** — the UID is kept as a pseudonymous audit reference; the UI resolves an unresolvable UID to "Former administrator". |

**`scheduledJanitor`** (daily, 03:00 Asia/Kolkata) — one scheduler, one remit, recorded here and
nowhere else. It was named `scheduledTokenCleanup` while tokens were its only duty; the name no
longer described the work, so it is `scheduledJanitor`:

1. `users/*/tokens/**` where `lastSeenAt < now − 270 d`, plus any token FCM reports `UNREGISTERED`.
2. `otp_verifications/**` where `expiresAt < now` — the TTL policy is a garbage collector, up to 24 h
   late; this is the sweep.
3. Auth users with `emailVerified == false`, **no** `users/{uid}` document, and
   `creationTime < now − 30 d` — batched at 400.
4. `applications/*/history[]` older than 24 months after `decidedAt`, truncated to the `submitted`
   entry and the deciding entry.

Photographs in `gallery_albums` showing a former member are **not** deleted automatically — the app
cannot know who is in a photo. Removal is a documented admin request path with a 30-day response
window in `docs/12-PRIVACY-COMPLIANCE.md`. `deleteAccount` is one callable performing the cascade in a
fixed order with `bulkWriter`, safe to re-run, and refuses to delete the last admin (the same
min-2-admins invariant `setAdminRole` enforces).

## 12. Read cost per screen

Firestore bills **per document read**, not per query; cached reads are free, but a `snapshots()`
listener bills the full initial snapshot and then only changed documents. Every rules `get()` is also
a billed read.

| Screen | Query | Cold | Warm | Note |
|---|---|---|---|---|
| Boot | 3 × `config/*`, `users/{uid}`, `private/meta` | 5 | 0–2 | Bundled seed JSON covers the first launch offline. |
| Home — pending member | featured nohas `limit 5` + albums `limit 6` | **11** | 0 | No event or announcement reads: the client does not issue them (FR-133) and rules would deny them. |
| Home — approved, in season | today (`localDayKey ==`, ≤ 5) + next upcoming 1 + carousel 5 + announcements 1 + featured nohas 5 + albums 6 | **≤ 23** | ≤ 3 | The single equality on `localDayKey` is why this is 5 reads and not "scan the season". |
| Majalis list | `status whereIn`, `startAt >= now`, `orderBy startAt`, `limit 20` | 20/page | 0–2 | Cursors, never offsets — offsets bill for skipped documents. |
| Event detail | `events/{id}` | 1 | 0 | Almost always already cached from the list. |
| Noha library | `status ==`, `orderBy sortOrder`, `limit 25` | 25/page | 0 | ~400 B/doc **because bodies are a separate collection**; reading bodies here would cost the same 25 reads but ~100 KB. |
| Noha reader | `nohaBodies/{id}` | 1 | 0 | Favourited nohas are pre-warmed so the reader opens offline. |
| Gallery grid | albums `limit 24` | 24 | 0 | `itemCount` denormalised — otherwise 24 aggregation queries. |
| Album viewer | items `orderBy sortOrder`, `limit 30` | 30/page | 0 | |
| Committee | `status ==`, `orderBy sortOrder` | ~15 | 0 | Warmed at boot; effectively static. |
| Global search | `array-contains` × {events, nohas, announcements, gallery_albums, committee}, `limit 20` each | ≤ 100 | ≤ 100 | Five sections per `02-SPECIFICATION.md` §8. The **pending tier issues only two** of the five (`nohas`, `gallery_albums`, ≤ 40) — the other three are gated collections and would return permission-denied, so the search screen must build its query set from the caller's tier, not fire all five and swallow errors. Type-ahead is client-side over the cache; only an explicit "Search" commits the query. |
| Notifications | `orderBy createdAt desc`, `limit 30` | 30 | 1–2 | |
| Admin queue | `applications status == 'pending'`, `orderBy submittedAt`, `limit 25` | 25 | changed only | A live listener; steady state is one read per new application. |

At 1,000–3,000 members × ~10 sessions/month × ~60 reads/session ≈ **0.6–1.8 M reads/month** against a
free tier of 50,000 reads/**day** (~1.5 M/month) — ₹0 to a few tens of rupees. Bill shock does not
come from the steady state; it comes from an unbounded `snapshots()` without `limit()`, a listener
rebuilt on every widget build, and full-resolution gallery images. Budget alerts at $5 and $20 are set
on day one (research §D).

## 13. Amendments to the canonical summary

Defined by this document, absent from the brief's one-line model. Nothing canonical was renamed or
removed. `users`: `familyMembers`, `schemaVersion` · `private/meta`: `lastTokenRefreshAck` ·
`favorites`: `titleSnapshot` · `notifications`: `title`, `body`, `route`, `read`, `readAt`,
`createdAt`, `expireAt`, `refId` (only the path was canonical) · `consents`: `history` (withdrawal
must be evidenced, not overwritten) · `roles`: `updatedAt` · `applications`: `locale`,
`schemaVersion` (decision emails must be sent in the applicant's language) · `events`:
`missingLocales`, `reminderSentAt` (the reminder cannot be deduplicated without it) · `nohas`:
`status`, `missingLocales`, `createdAt`, `updatedAt`, `updatedBy`,
`schemaVersion` (uniform draft/publish across all admin content) · `nohaBodies`: `updatedAt`,
`schemaVersion` · `announcements`: `notifyOnPublish`, `searchTokens`, `missingLocales`, `createdAt`,
`updatedAt`, `updatedBy`, `schemaVersion`, and `priority` typed as **int** · `gallery_albums`,
`committee`: `status`, `searchTokens`, `missingLocales`, `updatedAt`, `updatedBy`, `schemaVersion` ·
`mail`: `sentAt`, `error`, `attempts`, `providerMessageId`, `expireAt` · **new** `erasure_log/{id}` ·
`hijri.label` typed as `L10n` because §2 applies to all user-facing content text ·
`admin_notifications`: a fifth `type`, `notify_suppressed`, plus `collection`, `reason`, `ceiling`,
`sentToday` (§7.7) · **new** `notify_ledger/{localDayKey}` (§7.9) — `docs/14-ADMIN-GUIDE.md` §6.2
states a daily notification ceiling as an organisational rule, and a rule enforced only in an admin
screen is not enforced at all once there are two admins with two phones.

## 14. Open questions

1. **`users.familyMembers`.** The plan records minors on a parent's record, but DPDP s.9 treats *any*
   processing of a child's personal data as requiring verifiable parental consent, and name +
   relation is personal data. **Recommendation:** the household field ships as **`{name, relation}`**
   — `yearOfBirth` is removed, because `12-PRIVACY-COMPLIANCE.md` §3's notice states name and
   relation only and no Phase 1 feature consumes a child's year of birth — with the UI behind a build
   flag, enabled only after the legal review already flagged in `16-RESEARCH-FINDINGS.md` §G.
2. **`hijri.label` vocabulary.** Free text invites fourteen spellings of "Sham-e-Ghareeban", which
   fragments search. **Recommendation:** a controlled list of ~14 season labels in
   `docs/13-CONTENT-GUIDE.md`, pre-translated into all three locales, free text allowed only as an
   explicit "Other" — decided before content entry begins, not after.
3. **`applications.history` retention after approval.** **Closed** — the recommendation was adopted:
   24 months, then `scheduledJanitor` truncates to the `submitted` and the deciding entry (§11).
4. **Photo-appearance consent linkage.** `gallery_albums/*/items` has no link to the
   `gallery_appearance` consent of the people shown. **Recommendation:** out of Phase 1 scope; handle
   via the documented admin removal path, add `consentRefs` in Phase 2.
5. **Index-entry size cap.** `UNVERIFIED:` the exact byte limit at which an indexed string field
   causes a write to fail. Irrelevant while the long fields are index-exempt (§9), but confirm before
   removing any of those exemptions.
