# 05 — Security

> **Status:** Authoritative for authorization, Security Rules and incident response; ranked #4 in the
> authority order of `15-AI-EXECUTION-CONTRACT.md`, jointly with `04-DATA-MODEL.md`. It governs *who may
> read or write what*, *how that is enforced*, and *what happens when it fails*. §5 and §6 are the
> deployable artefacts — `firestore.rules` and `storage.rules` in the repo root must be byte-identical.
> Per prohibition #5 of the execution contract no rule here may be weakened to make a feature work, and
> any change needs a matching rules-unit-test in the same commit. Enumerations declared here (`status`,
> `role`, `localePref`, `platform`) are normative for **authorization**; content field types and their
> value sets — including `announcements.priority` — are owned by `04-DATA-MODEL.md`, which this file
> reproduces exactly.

## 1. Threat model

### 1.1 Assets

| Asset | Sensitivity | Why |
|---|---|---|
| **Member PII** — `displayName`, `phoneE164`, `address`, `email`, `yearOfBirth`, `photoUrl` | **Critical** | An identifiable roster of a **Shia Muslim community in Allahabad**. Membership *reveals religious belief* (GDPR Art. 9 special category — see `12-PRIVACY-COMPLIANCE.md`). Names + phones + street addresses of a religious minority is the highest-consequence data in this product. |
| `committee/*` (`phoneE164`, `whatsappE164`) | High | Named office-holders, directly contactable; target for harassment and impersonation fraud. |
| `gallery_albums/*/items` | High | Faces of attendees at religious gatherings. Publication outside the body breaks the Art. 9(2)(d) condition. |
| `events/*` (`geo`, `venueName`, `startAt`) | High | A published schedule of where a minority congregates. Physical-safety relevance. |
| `admin` role | **Critical** | All content writes + approve/reject + promote admins. |
| `otp_verifications/*` | **Critical** | Account-takeover primitive. |
| `nohas` / `nohaBodies` | Low secrecy / **High integrity** | Leakage is near-harmless; defacement of sacred text is a reputational catastrophe. |
| `config/donation.upiId` | Low secrecy / **High integrity** | Swapping it redirects community donations to an attacker. |

### 1.2 Actors

| # | Actor | Motive | Vector | Control |
|---|---|---|---|---|
| T1 | **Bulk PII scraper** (data broker, communal-hostility actor) | Harvest the roster | Registers a real account, verifies email, then queries with the SDK/REST — never the app. `list` on `users`; `get` on `users/{other}`; `committee` before approval | `users` **`list` is admin-only**; `get` is owner-or-admin; `committee` needs `approved` (§5) |
| T2 | **Hostile approved insider** | Same, with a valid session | Enumerating `committee`, `events`, `gallery` at scale | Members can **never** read another member's `users/{uid}`. Approval buys content, not the roster. Data Access audit logs (§11) |
| T3 | **OTP attacker** | Take over an account | Brute force / resend flooding on `verifyOtp`, `resendOtp` | Hashed OTP, 6 digits ✕ 5 attempts ✕ 10 min, 60 s cooldown, per-email and per-IP caps (§9) |
| T4 | **Privilege escalator** | Become admin | Client write of `users/{uid}.role`, `roles/{uid}.admin`, or a forged claim in a patched APK | `role`/`status` outside the update whitelist; `roles/**` is `allow write: if false`; authorization reads only the token and the server-written mirror |
| T5 | **Content defacer** | Corrupt Noha lyrics / Majlis details | Stolen admin session | `hasOnly()` shape validation, admin-only writes, App Check, audit alert on every admin write |
| T6 | **Donation redirector** | Theft | One field: `config/donation.upiId` | Admin-only write + **alert on any `config/**` write**; the UPI ID also appears on the bundled QR asset, so a mismatch is visible |
| T7 | **Automated abuser** | Cost inflation, spam accounts | Scripted SDK access, unbounded `snapshots()`, upload flood | **App Check** on Firestore/Storage/callables; upload caps; billing alerts at \$5/\$20 |
| T8 | **Device thief** | Read cached member data | Firestore's on-disk cache is **not encrypted by the app** | OS device encryption is the boundary; cache cleared on sign-out; disclosed in the privacy notice |
| T9 | **Network attacker** | Intercept at a public venue | TLS interception | SDK TLS 1.2+; no custom `HttpClient`; no `badCertificateCallback` anywhere |
| T10 | **Reverse engineer** | Extract "secrets" from the APK | `apktool` / `strings` on a public download | Nothing in the client is a secret (§8); all authority is server-side |

**The one sentence that matters:** the only thing between a scraper and 500 members' names, phone
numbers and home addresses is `firestore.rules`. There is no API tier to fall back on — which is why
the rules-unit-test suite (§14) gates deployment.

**Out of scope by decision:** root/jailbreak detection, certificate pinning, RASP/anti-tamper, E2E
content encryption. The app holds no client-side secret worth protecting, and each would cost more in
false positives on ₹8,000 Android devices than it returns. Recorded so a later agent does not add them.

## 2. Trust boundaries

```
┌ UNTRUSTED ─ Flutter app · UI gating is COSMETIC · every value is attacker-controlled ┐
└──────────┬───────── ID + App Check token ─────────┬──────────────────────────────────┘
┌──────────▼─────────────────────┐        ┌─────────▼─────────────────────────┐
│ BOUNDARY A — Security Rules    │        │ BOUNDARY B — Callable Functions   │
│ Firestore + Storage            │        │ v2, Node 22, enforceAppCheck      │
│ direct reads/writes            │        │ every state TRANSITION            │
│ sees token claims + /roles     │        │ Admin SDK ⇒ BYPASSES A entirely   │
└──────────┬─────────────────────┘        └─────────┬─────────────────────────┘
┌──────────▼──────────────────────────────────────────▼───────────────────────┐
│ TRUSTED — Firestore (asia-south1) · Storage · Auth custom claims            │
│ Server-only: otp_verifications/** mail/** roles/** users/*/private/**       │
│              phoneIndex/** emailIndex/**                                    │
└─────────────────────────────────────────────────────────────────────────────┘
```

1. **Boundary A is the only defence against direct SDK traffic.** Assume `curl`, not the app.
2. **Boundary B ignores Security Rules.** Every callable must independently assert `request.auth != null`,
   `email_verified`, the required role and the full input shape. A callable that trusts rules is a hole.
3. **Client checks are UX.** `if (user.isAdmin)` is presentation, never a boundary.
4. **State transitions never cross Boundary A.** `status`, `role`, `approved`, `admin`, `refreshTime`,
   `phoneIndex`, `emailIndex` are Function-written only. The client may *request* a transition; never perform one.
5. **Content flows one way** (admin CMS → Firestore → members). No member-generated content in Phase 1
   beyond one profile photo, which removes the whole stored-XSS/UGC-moderation class.

## 3. Authorization model

| Tier | State | Predicate | May read |
|---|---|---|---|
| 0 | `unauthenticated` | no auth | `config/app` (force-update gate, privacy/deletion URLs — §5 note), plus the signed-in owner's own subtree: `users/{uid}` get, `users/{uid}/private/**`, `/tokens/**`, `/consents/**`, `roles/{uid}`, `applications/{uid}`, Storage `profile_photos/{uid}/**`. Tier 0 sees **no content**. |
| 1 | `applicationPending`, `rejected` | signed in (ADR-0020) | **+ `nohas`, `nohaBodies`, `gallery_albums` + `items`**, own `users/{uid}` subtree |
| 2 | `approved` | `approved == true` (claim **or** mirror) | **+ `events`, `announcements`, `committee`, `config/donation`, `config/calendar`** |
| 3 | `admin` | `admin == true` (claim **or** mirror) | **+ all `users`, `applications`, `admin_notifications`, drafts; + all writes** |

Tier 1 is the heart of the product: a pending member gets real value on day one, and *everything* still
sits behind an authenticated account — which is what keeps the Art. 9(2)(d) position intact.

### 3.1 Why `roles/{uid}` exists

Custom claims ride inside the **ID token**, which lives **1 hour**. After `decideApplication` sets
`{approved: true}` the client keeps its stale token until expiry, re-sign-in, or a forced refresh. An
approved member would sit behind the lock screen for up to an hour after a committee member tells them
"you're in" — the worst UX failure available to us (constraint **C7**).

`roles/{uid}` is a **server-written mirror** of the two authorization bits, read by rules with `get()`,
which sees a document the instant it commits:

```
approved() == request.auth.token.approved == true   // fast path: 0 reads, ≤1 h stale
           || roles/{uid}.approved == true          // truth path: 1 billed read, 0 s stale
```

`||` short-circuits, so once the token catches up the `get()` is never evaluated and never billed. The
mirror is Admin-SDK-only and `allow write: if false` for every client — it is *not* a client-writable
authorization field, which is the classic version of this mistake.

### 3.2 `refreshTime` → `getIdToken(true)`

Rules are immediate via the mirror; the *client* still needs the claim for routing and callables.

```ts
// decideApplication / setAdminRole — order matters
await admin.auth().setCustomUserClaims(uid, { approved: true, admin: false });  // 1. claims
const b = db.batch();                                                          // 2. atomic
b.set(db.doc(`roles/${uid}`), { approved: true, admin: false }, { merge: true });
b.set(db.doc(`users/${uid}/private/meta`), { refreshTime: FieldValue.serverTimestamp() }, { merge: true });
b.update(db.doc(`users/${uid}`), { status: 'approved', updatedAt: FieldValue.serverTimestamp() });
await b.commit();
```

```dart
// lib/features/auth/data/claims_refresh_service.dart — repository layer, never in a widget
Timestamp? _lastSeen;
StreamSubscription<void> watch(String uid) =>
    _db.doc('users/$uid/private/meta').snapshots().listen((snap) async {
  final t = snap.data()?['refreshTime'] as Timestamp?;
  if (t == null || t == _lastSeen) return;
  _lastSeen = t;
  await _auth.currentUser?.getIdToken(true);                    // new claims land now
  _publishClaims(await _auth.currentUser!.getIdTokenResult());
});
```

On rejection, demotion or deletion the server also calls `admin.auth().revokeRefreshTokens(uid)` and
writes the mirror `false`: revocation kills the refresh token, the mirror kills access the same second.

## 4. Rules engineering constraints (read before editing §5)

- Rule sets: **≤ 64 KiB** source, **≤ 20 000** AST nodes, call depth ≤ 20.
- **`get()`/`exists()` budget: 10 per single-document request, 20 per query/transaction/batch**; each is a
  **billed read**. The claim-first short circuit keeps the steady state at **0**.
- **Rules are a union of `allow`s.** A trailing `match /{document=**} { allow read, write: if false; }`
  **denies nothing it does not already deny** and cannot override an earlier allow — it is documentation.
  Default-deny comes from *not writing an allow*.
- **`allow read` = `get` + `list`.** Splitting is mandatory for `users`: a document-level predicate on a
  `list` rule does not filter a query, it only makes the query fail — or leaks if written loosely.
- **A missing map key throws** (fails closed, unhelpfully). Validated fields must be required by the same
  rule (`hasAll`) or guarded with `keys().hasAny([...])`.
- `request.time` is server time; any client timestamp is validated `== request.time`, never trusted.

## 5. `firestore.rules` — complete

`config/app` is deliberately world-readable: the force-update gate (`minSupportedVersion`) and the
Play-mandated deletion URL must work **before** sign-in, and it holds only already-public information.
Everything else is default-deny.

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // ── identity & tiers ──────────────────────────────────────────────────────
    function signedIn() { return request.auth != null; }
    function uid()      { return request.auth.uid; }
    // ADR-0020: the app has NO email verification step, so `email_verified`
    // is false for every account and gating on it would lock the whole
    // product. The tiers below gate on being signed in plus the server-set
    // approval, which is the gate that was always doing the real work.
    // (There is deliberately no `verified()` helper any more: a function
    // named "verified" that only checks sign-in would mislead every future
    // reader of this file.)
    function mirror(f) {
      return exists(/databases/$(database)/documents/roles/$(uid()))
          && get(/databases/$(database)/documents/roles/$(uid())).data[f] == true;
    }
    function t1() { return signedIn(); }                                  // Nohas + Gallery
    function t2() { return signedIn() && (request.auth.token.approved == true || mirror('approved')); }
    function t3() { return signedIn() && (request.auth.token.admin == true    || mirror('admin')); }

    // ── shape validators ──────────────────────────────────────────────────────
    function d()   { return request.resource.data; }
    function chg() { return d().diff(resource.data).affectedKeys(); }
    function has(k)  { return d().keys().hasAny([k]); }
    function str(v, n)  { return v is string && v.size() > 0 && v.size() <= n; }
    function opt(v, n)  { return v is string && v.size() <= n; }
    function stamp(f)   { return d()[f] == request.time; }
    function i18n(v, n) {                       // {en, ur, urLatn}; ≥1 locale, no foreign keys
      return v is map && v.keys().hasOnly(['en','ur','urLatn']) && v.keys().hasAny(['en','ur','urLatn'])
        && (!v.keys().hasAny(['en'])     || opt(v.en, n))
        && (!v.keys().hasAny(['ur'])     || opt(v.ur, n))
        && (!v.keys().hasAny(['urLatn']) || opt(v.urLatn, n));
    }
    function toks(v) { return v is list && v.size() <= 120; }
    function e164(v) { return v is string && v.matches('^\\+[1-9][0-9]{7,14}$'); }

    // ── users: the anti-scraping core ─────────────────────────────────────────
    match /users/{userId} {
      allow get:  if signedIn() && (userId == uid() || t3());
      allow list: if t3();                       // no member-to-member enumeration, ever
      allow create, delete: if false;            // submitRegistration / deleteAccount only
      // Owner edits exactly five fields. role, status, email, phoneE164, phoneRaw,
      // yearOfBirth, isAdult, deceased, createdAt are NOT client-writable at any tier.
      // `opt()` checks a value's TYPE and LENGTH; it does not make the key
      // optional. Reading a key that is absent is an evaluation ERROR in
      // rules, which fails the whole condition — so a truly optional field
      // must be guarded by has() first, exactly as nohaBodies.lyricsRoman
      // and committee.phoneE164 already are. Without the guard, any member
      // who has not uploaded a profile photo cannot edit their profile at
      // all, which is nearly every member. Caught by the §14 suite.
      allow update: if signedIn() && userId == uid()
        && chg().hasOnly(['displayName','address','photoUrl','localePref','updatedAt'])
        && str(d().displayName, 60)
        && (!has('address')    || opt(d().address, 300))
        && (!has('photoUrl')   || opt(d().photoUrl, 500))
        && (!has('localePref') || d().localePref in ['en','ur','urLatn'])
        && stamp('updatedAt');
    }
    match /users/{userId}/private/{docId} {      // refreshTime heartbeat
      allow read: if signedIn() && userId == uid();
      allow write: if false;
    }
    match /users/{userId}/tokens/{token} {       // one doc per device
      allow read, list: if signedIn() && userId == uid();
      allow create, update: if signedIn() && userId == uid()
        && d().keys().hasAll(['createdAt','lastSeenAt','platform','appVersion'])
        && d().keys().hasOnly(['createdAt','lastSeenAt','platform','appVersion'])
        && d().createdAt is timestamp && stamp('lastSeenAt')
        && d().platform in ['android','ios'] && str(d().appVersion, 24);
      allow delete: if signedIn() && userId == uid();
    }
    match /users/{userId}/favorites/{nohaId} {   // keyed by a real noha
      allow read, list: if t1() && userId == uid();
      allow create: if t1() && userId == uid()
        && d().keys().hasAll(['createdAt']) && d().keys().hasOnly(['createdAt','titleSnapshot'])
        && stamp('createdAt') && (!has('titleSnapshot') || opt(d().titleSnapshot, 200))
        && exists(/databases/$(database)/documents/nohas/$(nohaId));
      allow delete: if t1() && userId == uid();
      allow update: if false;
    }
    match /users/{userId}/notifications/{notifId} {
      allow read, list: if signedIn() && userId == uid();
      // "Mark as read" is a real specified feature (FR-241). Restricting the diff to these two
      // fields keeps the document server-authored in every other respect, so a client cannot
      // rewrite a notification's title, route or refId.
      allow update: if signedIn() && userId == uid()
        && chg().hasOnly(['read','readAt']) && d().read is bool && stamp('readAt');
      allow create, delete: if false;            // FCM triggers only
    }
    // DPDP consent is legal evidence, not user data. `history[]` is append-only, and a `hasOnly()`
    // that omitted it would silently strip it on every save — so no client write is permitted at all.
    match /users/{userId}/consents/{purposeId} { // DPDP record; never deleted
      allow read, list: if signedIn() && (userId == uid() || t3());
      allow create, update, delete: if false;    // setConsent (Admin SDK) writes state + history[]
    }                                            // atomically; a client rewrite would destroy evidence

    // ── authorization mirror: readable by its owner, written by Functions only ─
    match /roles/{userId} {
      allow get:  if signedIn() && (userId == uid() || t3());
      allow list: if t3();
      allow write: if false;
    }
    match /applications/{userId} {
      allow get:  if signedIn() && (userId == uid() || t3());
      allow list: if t3();
      allow write: if false;                     // submitRegistration / decideApplication
    }

    // ── TIER 1: a verified email is enough. Drafts are invisible to members. ──
    match /nohas/{nohaId} {
      allow read: if t3() || (t1() && resource.data.status == 'published');
      allow create, update: if t3()
        && d().keys().hasAll(['title','tags','searchTokens','featured','hasRoman','sortOrder',
             'status','missingLocales','createdAt','updatedAt','updatedBy','schemaVersion'])
        && d().keys().hasOnly(['title','poet','reciter','tags','searchTokens','featured','hasRoman',
             'sortOrder','status','missingLocales','createdAt','updatedAt','updatedBy','schemaVersion'])
        && i18n(d().title, 120) && opt(d().poet, 80) && opt(d().reciter, 80)
        && d().tags is list && d().tags.size() <= 10 && toks(d().searchTokens)
        && d().featured is bool && d().hasRoman is bool && d().sortOrder is int
        && d().status in ['draft','published']
        && d().missingLocales is list && d().createdAt is timestamp
        && d().updatedBy == uid() && stamp('updatedAt') && d().schemaVersion is int;
      allow delete: if t3();
    }
    // nohaBodies carries no status: it is reachable only by the unguessable auto-ID of a noha that is
    // itself listed only when published. A get() on the parent would double the reader's read cost for
    // a document whose leakage §1.1 classes as near-harmless. Deliberate, recorded residual.
    match /nohaBodies/{nohaId} {
      allow read: if t1();
      allow create, update: if t3()
        && d().keys().hasAll(['lyricsUrdu','updatedAt','schemaVersion'])
        && d().keys().hasOnly(['lyricsUrdu','lyricsRoman','updatedAt','schemaVersion'])
        && str(d().lyricsUrdu, 20000) && (!has('lyricsRoman') || opt(d().lyricsRoman, 20000))
        && stamp('updatedAt') && d().schemaVersion is int;
      allow delete: if t3();
    }
    match /gallery_albums/{albumId} {
      allow read: if t3() || (t1() && resource.data.status == 'published');
      allow create, update: if t3()
        && d().keys().hasAll(['title','itemCount','photoCount','status','searchTokens',
             'missingLocales','createdAt','updatedAt','updatedBy','schemaVersion'])
        && d().keys().hasOnly(['title','coverUrl','itemCount','photoCount','documentCount','eventId',
             'status','searchTokens','missingLocales','createdAt','updatedAt','updatedBy','schemaVersion'])
        && i18n(d().title, 120) && opt(d().coverUrl, 800)
        && d().itemCount is int && d().itemCount >= 0
        // photoCount counts ONLY type == 'photo' items. The Gallery grid
        // cannot read a subcollection, so without it a video-only album —
        // one is created per YouTube link — renders in the member Gallery as
        // a card that opens to "no photographs yet". itemCount cannot serve:
        // it counts youtube and link items too, which is exactly the bug.
        && d().photoCount is int && d().photoCount >= 0
        && d().photoCount <= d().itemCount
        // documentCount (ADR-0021 D4) counts `type == 'document'` items, so the
        // member Gallery can show an album that holds a programme PDF and no
        // photograph. Optional: albums written before it existed stay valid.
        && (!has('documentCount') || (d().documentCount is int && d().documentCount >= 0
             && d().documentCount + d().photoCount <= d().itemCount))
        && (!has('eventId') || str(d().eventId, 64))
        && d().status in ['draft','published'] && toks(d().searchTokens)
        && d().missingLocales is list && d().createdAt is timestamp
        && d().updatedBy == uid() && stamp('updatedAt') && d().schemaVersion is int;
      allow delete: if t3();
      match /items/{itemId} {
        allow read: if t1();          // no status field; reachable only via a published album's ID
        allow create, update: if t3()
          && d().keys().hasAll(['type','url','sortOrder'])
          && d().keys().hasOnly(['type','url','thumbUrl','caption','name','sortOrder'])
          // `document` (ADR-0021): a PDF in Storage under the album's path.
          // It carries a display `name` and no thumbnail; the member Gallery
          // draws a document tile and opens the file in the system viewer.
          && d().type in ['photo','youtube','link','document'] && str(d().url, 800)
          && (d().type in ['link','document'] || (has('thumbUrl') && str(d().thumbUrl, 800)))
          && (!has('thumbUrl') || opt(d().thumbUrl, 800))
          && (d().type != 'document' || (has('name') && str(d().name, 160)))
          && (!has('name') || str(d().name, 160))
          && (!has('caption') || i18n(d().caption, 200)) && d().sortOrder is int;
        allow delete: if t3();
      }
    }
    // ── the collection-group read for YTL (02 §5.7) is DELIBERATELY ABSENT ──
    //
    // It used to read:  match /{path=**}/items/{itemId} { allow read: if t1(); }
    //
    // That rule cannot see the parent album, and `items` carries no `status`
    // of its own, so an UNCONSTRAINED collectionGroup('items') query returned
    // the items of every album — including albums still in `status: 'draft'`,
    // complete with their Storage URLs. The album-level published check on
    // gallery_albums never runs for a collection-group read. Post-ADR-0020 the
    // whole prerequisite was "create an account", so this leaked photographs
    // of attendees at religious gatherings that the committee had staged but
    // not published — the §1.1 High-sensitivity asset whose exposure breaks
    // the Art. 9(2)(d) condition in 12 §10.
    //
    // Nothing in the app uses collectionGroup today (the Videos list is still
    // sample data), so the rule is removed rather than patched. When YTL is
    // built, reinstate it ONLY with the album's status denormalised onto each
    // item and asserted here:
    //   match /{path=**}/items/{itemId} {
    //     allow read: if t1() && resource.data.albumStatus == 'published';
    //   }
    // — which needs `albumStatus` added to 04 §7.4 and written by the same
    // trigger that publishes an album. A get() on the parent is not an option:
    // it costs a read per document and the wildcard capture cannot reliably
    // yield the album id.

    // ── TIER 2: approval required. Drafts are invisible to members. ───────────
    match /events/{eventId} {
      allow read: if t3() || (t2() && resource.data.status in ['published','cancelled']);
      allow create, update: if t3()
        && d().keys().hasAll(['title','venueName','startAt','endAt','tzId','localDayKey',
             'crossesMidnight','hijri','status','notifyOnPublish','searchTokens','missingLocales',
             'createdAt','updatedAt','updatedBy','schemaVersion'])
        && d().keys().hasOnly(['title','description','speaker','venueName','startAt','endAt','tzId',
             'localDayKey','crossesMidnight','hijri','mapUrl','geo','imageUrl','thumbUrl','status',
             'notifyOnPublish','reminderSentAt','searchTokens','missingLocales',
             'createdAt','updatedAt','updatedBy','schemaVersion'])
        && i18n(d().title, 120)
        && (!has('description') || i18n(d().description, 4000))
        && (!has('speaker')     || i18n(d().speaker, 120))
        && i18n(d().venueName, 160)
        // has()-guarded, like eventId: an unguarded opt() on an absent key is
        // an evaluation error, which would refuse every event without a picture.
        && (!has('imageUrl') || opt(d().imageUrl, 800))
        && (!has('thumbUrl') || opt(d().thumbUrl, 800))
        && d().startAt is timestamp && d().endAt is timestamp && d().endAt > d().startAt
        && str(d().tzId, 64) && d().localDayKey.matches('^[0-9]{4}-[0-9]{2}-[0-9]{2}$')
        && d().crossesMidnight is bool
        && d().hijri is map && d().hijri.keys().hasAll(['y','m','d','source'])
        && d().hijri.keys().hasOnly(['y','m','d','label','source'])
        && d().hijri.y is int
        && d().hijri.m is int && d().hijri.m >= 1 && d().hijri.m <= 12
        && d().hijri.d is int && d().hijri.d >= 1 && d().hijri.d <= 30
        && d().hijri.source in ['admin','calculated']
        && (!d().hijri.keys().hasAny(['label']) || d().hijri.label == null
            || i18n(d().hijri.label, 120))
        && d().status in ['draft','published','cancelled'] && d().notifyOnPublish is bool
        && (!has('reminderSentAt') || d().reminderSentAt == null
            || d().reminderSentAt is timestamp)
        && toks(d().searchTokens) && d().missingLocales is list && d().createdAt is timestamp
        && d().updatedBy == uid() && stamp('updatedAt') && d().schemaVersion is int;
      allow delete: if t3();
    }
    match /announcements/{annId} {
      allow read: if t3() || (t2() && resource.data.status == 'published');
      allow create, update: if t3()
        && d().keys().hasAll(['title','body','priority','status','notifyOnPublish','searchTokens',
             'missingLocales','createdAt','updatedAt','updatedBy','schemaVersion'])
        && d().keys().hasOnly(['title','body','priority','publishedAt','status','notifyOnPublish',
             'searchTokens','missingLocales','createdAt','updatedAt','updatedBy','schemaVersion'])
        && i18n(d().title, 120) && i18n(d().body, 4000)
        && d().priority is int && d().priority >= 0 && d().priority <= 2
        && d().status in ['draft','published','archived'] && d().notifyOnPublish is bool
        && (!has('publishedAt') || d().publishedAt is timestamp)
        && toks(d().searchTokens) && d().missingLocales is list && d().createdAt is timestamp
        && d().updatedBy == uid() && stamp('updatedAt') && d().schemaVersion is int;
      allow delete: if t3();
    }
    match /committee/{memberId} {                // phone numbers of named office-holders
      allow read: if t3() || (t2() && resource.data.status == 'published');
      allow create, update: if t3()
        && d().keys().hasAll(['name','designation','sortOrder','status','searchTokens',
             'missingLocales','updatedAt','updatedBy','schemaVersion'])
        && d().keys().hasOnly(['name','designation','phoneE164','whatsappE164','photoUrl',
             'sortOrder','status','searchTokens','missingLocales','updatedAt','updatedBy',
             'schemaVersion'])
        && i18n(d().name, 80) && i18n(d().designation, 80)
        && (!has('phoneE164')    || e164(d().phoneE164))
        && (!has('whatsappE164') || e164(d().whatsappE164))
        && opt(d().photoUrl, 800) && d().sortOrder is int
        && d().status in ['draft','published'] && toks(d().searchTokens)
        && d().missingLocales is list
        && d().updatedBy == uid() && stamp('updatedAt') && d().schemaVersion is int;
      allow delete: if t3();
    }

    // ── config ────────────────────────────────────────────────────────────────
    match /config/app {
      allow read: if true;                       // force-update gate must work pre-auth
      allow write: if t3()
        && d().keys().hasOnly(['minSupportedVersion','aboutUs','contact','privacyPolicyUrl','deletionUrl'])
        && str(d().minSupportedVersion, 24) && i18n(d().aboutUs, 8000) && i18n(d().contact, 2000)
        && str(d().privacyPolicyUrl, 500) && str(d().deletionUrl, 500);
    }
    match /config/donation {
      allow read: if t2();
      allow write: if t3()
        && d().keys().hasOnly(['qrAssetPath','qrRemoteUrl','upiId','payeeName','instructions','registrationNumber'])
        && str(d().upiId, 120) && str(d().payeeName, 160)
        && i18n(d().instructions, 4000) && opt(d().registrationNumber, 80);
    }
    match /config/calendar {
      allow read: if t2();
      allow write: if t3() && d().keys().hasOnly(['hijriOffsetDays','seasonStart','seasonEnd'])
        && d().hijriOffsetDays is int && d().hijriOffsetDays >= -2 && d().hijriOffsetDays <= 2;
    }
    // Any other config/* document is denied by omission.

    match /admin_notifications/{notifId} {
      allow read, list: if t3();
      allow update: if t3() && chg().hasOnly(['readBy']);
      allow create, delete: if false;            // written by triggers
    }

    // ── server-only zones ─────────────────────────────────────────────────────
    match /otp_verifications/{email} { allow read, write: if false; }
    match /mail/{mailId}             { allow read, write: if false; }
    match /phoneIndex/{e164}         { allow read, write: if false; }
    match /emailIndex/{emailLower}   { allow read, write: if false; }

    match /{document=**} { allow read, write: if false; }   // documentation only — see §4
  }
}
```

`localDayKey`, `searchTokens` and `hijri.label` are re-derived server-side by the `onEventPublished`
trigger; rules only enforce that a well-formed value is present. Timezone maths is impossible in rules,
so the client value is a hint and the server value is truth.

## 6. `storage.rules` — complete

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    function signedIn() { return request.auth != null; }
    // ADR-0020 — see the Firestore block: no email-verification step exists,
    // so the tiers gate on sign-in plus server-set approval.
    function verified() { return signedIn(); }
    function mirror(f) {                         // cross-service read of the same mirror
      return firestore.exists(/databases/(default)/documents/roles/$(request.auth.uid))
          && firestore.get(/databases/(default)/documents/roles/$(request.auth.uid)).data[f] == true;
    }
    function t2() { return signedIn() && (request.auth.token.approved == true || mirror('approved')); }
    function t3() { return signedIn() && (request.auth.token.admin == true    || mirror('admin')); }
    // image/* narrowed to the three formats the app can decode
    function isImage(maxBytes) {
      return request.resource != null && request.resource.size < maxBytes
          && request.resource.contentType.matches('image/(jpeg|png|webp)');
    }
    // ADR-0021 — the Gallery also carries documents. PDF only: it is the one
    // format every Android viewer opens, and the one a committee actually
    // circulates (programmes, notices, majlis schedules).
    function isDocument(maxBytes) {
      return request.resource != null && request.resource.size < maxBytes
          && request.resource.contentType == 'application/pdf';
    }
    function safeName(n) { return n.matches('^[A-Za-z0-9._-]{1,128}$'); }

    match /gallery/{albumId}/{fileName} {        // TIER 1 — pending members included
      allow read:   if verified();
      allow write:  if t3() && safeName(fileName)
                    && (isImage(8 * 1024 * 1024) || isDocument(20 * 1024 * 1024));
      allow delete: if t3();
    }
    match /events/{eventId}/{fileName} {         // TIER 2
      allow read:   if t2();
      allow write:  if t3() && safeName(fileName) && isImage(8 * 1024 * 1024);
      allow delete: if t3();
    }
    match /committee/{memberId}/{fileName} {
      allow read:   if t2();
      allow write:  if t3() && safeName(fileName) && isImage(2 * 1024 * 1024);
      allow delete: if t3();
    }
    match /config/{fileName} {                   // donation QR remote override
      allow read:   if t2();
      allow write:  if t3() && safeName(fileName) && isImage(2 * 1024 * 1024);
      allow delete: if t3();
    }
    match /profile_photos/{userId}/{fileName} {  // no member may read another member's photo
      allow read:   if signedIn() && (userId == request.auth.uid || t3());
      allow write:  if signedIn() && userId == request.auth.uid
                    && safeName(fileName) && isImage(2 * 1024 * 1024);
      allow delete: if signedIn() && (userId == request.auth.uid || t3());
    }
    match /{allPaths=**} { allow read, write: if false; }   // documentation only
  }
}
```

**Residual risk:** `contentType` is client-declared, so a determined uploader can store an arbitrary
≤2 MB blob labelled `image/jpeg` under their own `profile_photos/` prefix, readable only by themselves
and admins. Magic-byte validation is deferred — §15.1. Legitimate traffic is always a real JPEG/WebP
because the app compresses with `flutter_image_compress` before upload.

## 7. App Check rollout

| Stage | Action | Exit criterion |
|---|---|---|
| 1. Integrate (Day 1) | `firebase_app_check` in `main()`; Android **Play Integrity**, iOS **App Attest**. Debug provider behind `kDebugMode`; debug token registered for CI + emulator | Tokens appear in the console |
| 2. **Monitoring** (Days 1–14, spanning the mandatory closed test) | **All enforcement off.** Watch Firestore / Storage / Functions request metrics | **≥ 98 % verified requests for 7 consecutive days** across the 12 testers |
| 3. Enforce | Flip Firestore → Storage → Functions, one per day, watching the error rate between each | No spike in `permission-denied` |
| 4. Callables | `enforceAppCheck: true` on every callable — **not** implied by console enforcement | A call with no token returns `unauthenticated` |

```ts
export const submitRegistration = onCall(
  { region: 'asia-south1', enforceAppCheck: true, consumeAppCheckToken: true },
  async (request) => { /* … */ });
```

- `consumeAppCheckToken: true` adds **replay protection** and is used only on `submitRegistration`,
  `verifyOtp`, `resendOtp` (`16 §D`). It requires the client to send a **limited-use** token
  (`FirebaseAppCheck.instance.getLimitedUseToken()`), so client and server must ship together (`16 §D`).
- Play Integrity free tier is **10 000 req/day**; App Check caches tokens (TTL ~1 h, `16 §D`), so 500
  members sit far inside it. Watch the quota during closed testing regardless.
- **Never relax a rule because App Check is enforced.** App Check answers *"is this a genuine build of
  our app?"* — never *"may this user read this?"*.

## 8. Secrets and what is not a secret

| Item | Class | Where |
|---|---|---|
| `google-services.json`, `firebase_options.dart` | **Public by design** — identifiers, not credentials. Security comes from Rules + App Check | Git-ignored; injected into CI as base64 (`11 §2.2`). Public by design ≠ committed — the files are kept out of git so dev and prod can never be crossed |
| `--dart-define` / `--dart-define-from-file` | **NOT a secret store** — recoverable with `strings`. Flavour names, endpoints, flags only | `config/dev.json`, `config/prod.json` |
| Brevo/Resend API key, OTP pepper | **Real secrets** | **Cloud Secret Manager** via `defineSecret()` + `{ secrets: [...] }`. Never `functions.config()` (removed in v2), never an env file in git |
| Android keystore + passwords | Real secret | Base64 in GitHub Actions secrets, decoded at build. **Two offline backups** — losing it ends the ability to update the app |
| App Store Connect `.p8` | Real secret, downloadable **once** | Codemagic encrypted env |
| App Check debug tokens | Bypass credential | CI secrets only; revoked when a contributor leaves |
| `firestore.rules` / `storage.rules` | Public in effect | Must be safe when fully known |

**Rule:** if a value must stay unknown to a member who owns the APK, it may not be in the APK. Exactly
two such values exist (mailer key, OTP pepper) and both are server-side.

## 9. Rate limiting and abuse controls

Enforced **inside the callable**, transactionally against `otp_verifications/{emailLower}` (server-only).

| Control | Limit | Breach response |
|---|---|---|
| OTP code | 6 digits from `crypto.randomInt`; stored only as `sha256(code + PEPPER + emailLower)`; compared with `timingSafeEqual` | — |
| OTP TTL | **10 minutes** (`expiresAt`) | `deadline-exceeded`, offer resend |
| Verify attempts | **5** per code (`attempts`), then the code is invalidated | `resource-exhausted` |
| Resend cooldown | **60 s** (`lastSentAt`) | `resource-exhausted` + seconds remaining |
| Resends per email | **5 per 24 h** | `resource-exhausted` |
| Registrations per IP | **3 per hour** (`request.rawRequest.ip`) | generic failure |
| Auth platform ceiling | **100 account creations/hour/IP** | see §15.2 — a community signing up on one Wi-Fi will hit this |
| Mailer | 300/day (Brevo free); `sendMail` checks a daily counter and queues rather than drops | Admin alert |
| Uniqueness | `phoneIndex/{e164}` + `emailIndex/{emailLower}` claimed in the **same transaction** as the user doc | `already-exists` |
| Enumeration | `submitRegistration` returns an identical response **and identical latency** whether or not the email exists; "already registered" is delivered by email to that address, never to the caller | — |
| Profile upload | 2 MB, `image/(jpeg|png|webp)` (`storage.rules`) | `permission-denied` |

`otp_verifications` docs are deleted on success and swept by `scheduledJanitor` (full remit: see
`04-DATA-MODEL.md` §11). No OTP, ID token or App Check token is ever written to a log (§11).

## 10. Admin invariants

Rules cannot express a count, so these are Boundary-B controls enforced in a transaction inside
`setAdminRole` / `decideApplication`, covered by Functions unit tests rather than rules tests.

| # | Invariant | Prevents |
|---|---|---|
| I1 | **Minimum 2 admins** — a demotion leaving `count(roles where admin == true) < 2` is rejected | The organisation locking itself out of its own CMS with no recovery short of console surgery |
| I2 | **No self-demotion** (`target === caller` with `admin: false`) | A misclick during a heated committee moment |
| I3 | **No self-promotion** — only an existing admin may set `admin: true` on *another* user | Escalation from a stolen non-admin session |
| I4 | **No self-decision** — `decideApplication` rejects `target === caller` | An admin approving their own application |
| I5 | **Target must already be approved** (`roles/{target}.approved === true`) before `admin: true` | Promoting a pending or rejected account |
| I6 | Every change writes claims → mirror → `refreshTime`, and calls `revokeRefreshTokens` on any privilege **removal** | An hour of retained access after demotion |

```ts
await db.runTransaction(async (tx) => {
  const admins = await tx.get(db.collection('roles').where('admin', '==', true));
  if (targetUid === callerUid) throw new HttpsError('permission-denied', 'no_self_change');  // I2/I3/I4
  if (makeAdmin === false && admins.docs.some(x => x.id === targetUid) && admins.size <= 2)
    throw new HttpsError('failed-precondition', 'min_two_admins');                           // I1
  /* … claims, mirror, refreshTime, audit … */
});
```

The **first** admin is seeded once by a one-off Admin SDK script from a trusted machine; the **second**
must exist before launch so I1 is satisfiable. Both are recorded in `14-ADMIN-GUIDE.md`.

## 11. Audit logging

| Event | Fields | Alert |
|---|---|---|
| `application.decided` | `actor`, `subject`, `outcome`, `remarksPresent` | — |
| `role.changed` | `actor`, `subject`, `from`, `to`, `adminCountAfter` | **Every occurrence → technical lead** |
| `config.written` | `actor`, `docId`, `changedKeys` | **Yes, `config/donation` especially (T6)** |
| `account.deleted` | `subject`, `initiatedBy`, `cascadeCounts` | — |
| `otp.failed` | `emailHash`, `attempts`, `ip` | ≥ 20 in 10 min from one IP |
| `appcheck.rejected` | `path`, `count` | Sustained rise |
| `rules.denied` | Firestore **Data Access** audit logs (`DATA_READ`/`DATA_WRITE` enabled on the project) | Spike — the scraper signature |

```ts
logger.info('AUDIT', { event: 'role.changed', actor: callerUid, subject: targetUid,
                       from: prev, to: next, adminCountAfter, ip: req.rawRequest.ip });
```

**Never logged:** OTP codes, ID/App Check tokens, full `phoneE164` (last 4 digits only), `address`, raw
email (`sha256(emailLower)` instead). A log line is a copy of the data with weaker access control.
**Retention:** default 30 days; route the `AUDIT` marker to a bucket with **400-day** retention for the
DPDP record. In-app, `applications/{uid}.history[]` (`{action, by, at, remarks}`) is the member-visible
trail of their own application, append-only because the document is `allow write: if false` for clients.

## 12. Breach runbook — the 72-hour clock

DPDP Rules 2025: on **awareness** of a personal-data breach, notify **affected data principals without
delay** and intimate the **Data Protection Board without delay**, then file a **detailed report within
72 hours**. The clock starts at awareness, not confirmation. This runbook exists because 72 hours is not
enough time to invent one.

| Role | Who | Authority |
|---|---|---|
| **Incident Declarer** | Technical lead | Declares. Anyone may *report*; only this role *declares*. Errs on the side of declaring |
| **Decision Maker / Grievance Officer** | Named Anjuman office-holder, named in the privacy notice | Sole authority to notify the Board and the members |
| **Communicator** | Committee secretary | Sends the trilingual member notice |

| T+ | Action |
|---|---|
| **0 h** | Declare. Open a timestamped log. **Record the moment of awareness** — everything is measured from it |
| **0–1 h** | **Contain:** deploy lockdown rules; rotate the mailer key and OTP pepper in Secret Manager; `revokeRefreshTokens` for implicated uids; demote any suspect admin (respecting I1); force App Check enforcement |
| **1–6 h** | **Scope:** Data Access + Functions logs → which documents, which principals, which fields, what window. Produce a definitive affected-uid list |
| **6–24 h** | **Notify** the Board (intimation) and affected members — in-app, push and email, in all three languages. Do not wait for the full report |
| **24–72 h** | **Detailed report** to the Board: facts, cause, mitigation, remediation, contact |
| **+7 d** | Post-incident review → a new rules-unit-test that would have caught it, in the same PR as the fix |

Keep `firestore.rules.lockdown` in the repo, one command away:

```javascript
rules_version = '2';
service cloud.firestore { match /databases/{database}/documents {
  match /config/app { allow read: if true; }              // keep the force-update gate alive
  match /{document=**} { allow read, write: if false; }
}}
```

Member notice template — **translate to `ur` and `ur_Latn` before launch, not during an incident:**

```
Subject: Important notice about your Anjuman Gulzar E Qasimi account
On [DATE] we became aware that [PLAIN DESCRIPTION OF WHAT HAPPENED].
What was involved: [ITEMISED — e.g. name, phone number, address].
What was NOT involved: [e.g. passwords, payment information — we hold none].
What we have done: [containment steps, with times].
What you should do: [specific and actionable, or "no action is required"].
We have informed the Data Protection Board of India as required by law.
Questions: [GRIEVANCE OFFICER], [EMAIL], [PHONE]. We reply within [N] working days.
— Anjuman Gulzar E Qasimi, Allahabad
```

Google Play and Apple require **no** breach notification. Never delay the member notice for a store.

## 13. OWASP MASVS v2 → concrete controls

| Group | Control here | Status |
|---|---|---|
| **STORAGE-1/2** | `shared_preferences` holds only `localePref`, onboarding-seen and perf tier — no tokens, no PII; the SDK owns credential storage. `debugPrint` stripped in release, `android:allowBackup="false"`, Firestore cache cleared on sign-out | ✅ |
| **CRYPTO-1/2** | No app-implemented crypto. OTP hashing is Node `crypto` sha256 + a Secret-Manager pepper; transport crypto is the SDK's | ✅ |
| **AUTH-1** | Server-side authentication: Firebase Auth + email OTP verified in `verifyOtp`. The client cannot mint a state | ✅ |
| **AUTH-2** | ID tokens (1 h) + refresh tokens; `revokeRefreshTokens` on demotion, rejection and deletion | ✅ |
| **AUTH-3** | Every sensitive operation is a callable with `enforceAppCheck`; deletion requires a recent sign-in (`requires-recent-login`) | ✅ |
| **NETWORK-1** | SDK TLS 1.2+, `usesCleartextTraffic="false"`, iOS ATS defaults untouched | ✅ |
| **NETWORK-2** | Platform trust store; **no pinning** by decision (§1.2) — it breaks on Google cert rotation and bricks the app | ⚪ N/A |
| **PLATFORM-1** | **Zero media permissions** (Android Photo Picker); `POST_NOTIFICATIONS` asked at a moment of value; never `QUERY_ALL_PACKAGES` | ✅ |
| **PLATFORM-2/3** | `go_router` App Links on an allowlisted path set, every id parameter validated before use; one optional `<model-viewer>` route from a local asset, no remote content, JS bridge disabled, tier-gated off — **deferred to ADR-0016**, not shipped in Phase 1 | ✅ |
| **CODE-1/2** | Play App Signing, `debuggable=false`, R8, `--obfuscate --split-debug-info` with symbols archived per release; pinned approved dependency list (`15-AI-EXECUTION-CONTRACT.md` §4), Dependabot on `functions/`, `flutter pub outdated` in CI | ✅ |
| **CODE-3** | Rules `hasOnly()`/type checks + a schema validator on every callable payload + `toAsciiDigits()` before any URI, query or write | ✅ |
| **RESILIENCE-\*** | Out of scope by decision (§1.2). App Check is the anti-automation control; there is no client-side secret to protect | ⚪ N/A |
| **PRIVACY-1/2** | **Year of birth, not date of birth**; no location, contacts or analytics identifiers. Trilingual DPDP Rule 3 notice, itemised per data type, with unbundled per-purpose consent in `users/*/consents` | ✅ |
| **PRIVACY-3/4** | In-app `deleteAccount` (cascading) **and** the public web deletion URL (Play A3), data export, correction of the five self-editable fields. No ad SDK, no analytics, no `google_fonts` runtime fetch — only Firebase (`asia-south1`) and the mailer | ✅ |

## 14. Rules-unit-test matrix

`@firebase/rules-unit-testing` v5 against the emulator. **Deployment is gated on this suite** —
`firebase emulators:exec --only firestore,storage "npm run test:rules"` in CI; the release job does not
run if it fails. `approvedByMirror` exists solely to prove §3.1; deleting it would let a regression in
the mirror path ship silently.

| Persona | Construction |
|---|---|
| `anon` | `unauthenticatedContext()` |
| `unverified` | `authenticatedContext('u1', { email_verified: false })` |
| `pending` | `authenticatedContext('u2', { email_verified: true })` + `roles/u2 = {approved:false, admin:false}` |
| `approvedByClaim` | `authenticatedContext('u3', { email_verified: true, approved: true })` |
| `approvedByMirror` | `authenticatedContext('u4', { email_verified: true })` + `roles/u4 = {approved:true}` |
| `admin` | `authenticatedContext('u5', { email_verified: true, approved: true, admin: true })` |

R = read, W = write; **A** = must allow, **D** = must deny. Every cell is a test; both approved personas
run every approved row.

| Path | anon | unverified | pending | approved | admin |
|---|---|---|---|---|---|
| `config/app` | R **A** / W D | R A / W D | R A / W D | R A / W D | R A / **W A** |
| `nohas/{id}` **published** · `nohaBodies/{id}` | R **D** | R **D** | **R A** / W D | R A / W D | R A / **W A** |
| `gallery_albums/{id}` **published** + `/items/{i}` | R D | R D | **R A** / W D | R A / W D | R A / W A |
| `collectionGroup('items')` where `type == 'youtube'` (`YTL`) | R D | R D | **R A** | R A | R A |
| `events/{id}` published · `announcements` published | R D | R D | **R D** | **R A** / W D | R A / W A |
| **draft** `nohas` · `gallery_albums` · `committee` · `events` · `announcements` — get **and** unconstrained list | R D | R D | **R D** | **R D** | **R A** |
| `committee/{id}` **published** · `config/donation` · `config/calendar` | R D | R D | **R D** | R A / W D | R A / W A |
| `users/{self}` get · update whitelist | D | **A** | **A** | A | A |
| `users/{other}` get · `users` **list** | D | D | **D** | **D** | **A** |
| `users/{self}` update `role`/`status`/`phoneE164` | D | **D** | **D** | **D** | **D** |
| `users/{self}/private/meta` | D | **R A** / **W D** | **R A** / **W D** | R A / W D | R A / W D |
| `users/{self}/tokens/{t}` | D | **A** | **A** | A | A |
| `users/{self}/favorites/{realNohaId}` create `{createdAt}` or `{createdAt,titleSnapshot}` · delete | D | D | **A** | A | A |
| `users/{self}/favorites/{unknownId}` · any create carrying an unlisted field · **update** | D | D | **D** | D | D |
| `users/{self}/notifications/{id}` R · update `{read,readAt}` | D | **R A** / **update A** | **R A** / **update A** | R A / update A | R A / update A |
| `users/{self}/notifications/{id}` update any other field · create · delete | D | **D** | **D** | **D** | **D** |
| `users/{self}/consents/{p}` R · create/update/delete | D | **R A** / **W D** | **R A** / **W D** | R A / **W D** | R A / **W D** |
| `roles/{self}` | R D | **R A** / **W D** | **R A** / **W D** | R A / W D | R A / **W D** |
| `roles/{other}` · `applications` list | D | D | **D** | **D** | **R A** |
| `applications/{self}` | D | **R A** / **W D** | **R A** / **W D** | R A / W D | R A / W D |
| `otp_verifications/*` · `mail/*` · `phoneIndex/*` · `emailIndex/*` | **D** | **D** | **D** | **D** | **D** |
| `admin_notifications/*` | D | D | D | **D** | R **A** / `readBy` update **A** / create **D** |
| Storage `/gallery/**` | R D | R D | **R A** / W D | R A / W D | R A / W A |
| Storage `/events/**` `/committee/**` `/config/**` | R D | R D | **R D** | **R A** / W D | R A / W A |
| Storage `/profile_photos/{self}/avatar_{millis}.jpg` < 2 MB `image/jpeg` | D | **W A** | **W A** | W A | W A |
| Storage same path at 3 MB, or `application/pdf` | D | D | **W D** | **W D** | W D |
| Storage `/profile_photos/{other}/**` | D | D | **W D** | **W D** | R A / **W D** |

Plus admin-authenticated shape denials: an `events` write with an unknown key; `title` as a plain string;
a fourth locale key `hi` in a content map; `localDayKey = '2026-8-9'`; `status = 'live'`; `updatedAt`
≠ `request.time`; `updatedBy` ≠ caller; `committee.phoneE164 = '9876543210'`;
`config/calendar.hijriOffsetDays = 3`; `announcements.priority = 'urgent'` (a string), `= 3` or `= -1`;
a `nohas` write missing `status`; a `committee` write missing `searchTokens`; a `gallery_albums` write
missing `schemaVersion`; a `nohaBodies` write missing `updatedAt`.

```ts
// test/rules/firestore.rules.test.ts
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds, RulesTestEnvironment }
  from '@firebase/rules-unit-testing';
import { doc, getDoc, getDocs, setDoc, updateDoc, collection, serverTimestamp } from 'firebase/firestore';

let env: RulesTestEnvironment;
beforeAll(async () => { env = await initializeTestEnvironment({ projectId: 'anjuman-rules-test',
  firestore: { rules: readFileSync('firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 } }); });
afterAll(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {           // seed past the rules
    const db = ctx.firestore();
    await setDoc(doc(db, 'roles/u2'), { approved: false, admin: false });   // pending
    await setDoc(doc(db, 'roles/u4'), { approved: true,  admin: false });   // mirror-only
    await setDoc(doc(db, 'nohas/n1'), { title: { en: 'Noha' }, status: 'published' });
    await setDoc(doc(db, 'nohas/n2'), { title: { en: 'Draft' }, status: 'draft' });
    await setDoc(doc(db, 'nohaBodies/n1'), { lyricsUrdu: '…', lyricsRoman: '…' });
    await setDoc(doc(db, 'events/e1'), { title: { en: 'Majlis' }, status: 'published' });
    await setDoc(doc(db, 'users/u2'), { displayName: 'A', phoneE164: '+919876543210', address: 'X',
      status: 'pending', role: 'member', localePref: 'en', photoUrl: '' });
  });
});
const pending  = () => env.authenticatedContext('u2', { email_verified: true }).firestore();
const byMirror = () => env.authenticatedContext('u4', { email_verified: true }).firestore();
const byClaim  = () => env.authenticatedContext('u3', { email_verified: true, approved: true }).firestore();

describe('tier 1 — a verified email is enough for Nohas and Gallery', () => {
  it('pending READS a noha body', () => assertSucceeds(getDoc(doc(pending(), 'nohaBodies/n1'))));
  it('pending READS a published noha', () => assertSucceeds(getDoc(doc(pending(), 'nohas/n1'))));
  it('pending is DENIED a DRAFT noha', () => assertFails(getDoc(doc(pending(), 'nohas/n2'))));
  it('pending is DENIED an event', () => assertFails(getDoc(doc(pending(), 'events/e1'))));
  it('anon is DENIED a noha', () =>
    assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'nohas/n1'))));
});
describe('the /roles mirror grants tier 2 with no claim present (C7)', () => {
  it('mirror-only reads an event', () => assertSucceeds(getDoc(doc(byMirror(), 'events/e1'))));
  it('claim-only reads it too',    () => assertSucceeds(getDoc(doc(byClaim(),  'events/e1'))));
});
describe('member data cannot be scraped (T1/T2)', () => {
  it('approved CANNOT list users',   () => assertFails(getDocs(collection(byClaim(), 'users'))));
  it('approved CANNOT read another', () => assertFails(getDoc(doc(byClaim(), 'users/u2'))));
});
describe('no client-side privilege escalation (T4)', () => {
  it('CANNOT set role',   () => assertFails(updateDoc(doc(pending(), 'users/u2'), { role: 'admin' })));
  it('CANNOT set status', () => assertFails(updateDoc(doc(pending(), 'users/u2'), { status: 'approved' })));
  it('CANNOT write the mirror', () => assertFails(setDoc(doc(pending(), 'roles/u2'), { admin: true })));
  it('CAN edit the whitelist', () => assertSucceeds(updateDoc(doc(pending(), 'users/u2'),
    { displayName: 'B', address: 'Y', photoUrl: '', localePref: 'ur', updatedAt: serverTimestamp() })));
  it('CANNOT smuggle role alongside a whitelisted field', () =>
    assertFails(updateDoc(doc(pending(), 'users/u2'),
      { displayName: 'B', role: 'admin', updatedAt: serverTimestamp() })));
});
describe('server-only zones are closed to everyone', () => {
  for (const p of ['otp_verifications/a@b.com', 'mail/m1', 'phoneIndex/+919876543210'])
    it(`nobody reads ${p}`, async () => {
      await assertFails(getDoc(doc(byClaim(), p)));
      await assertFails(getDoc(doc(env.authenticatedContext(
        'u5', { email_verified: true, admin: true }).firestore(), p)));
    });
});
```

Storage tests reuse the environment with `storage: { rules: readFileSync('storage.rules','utf8') }` and
`uploadBytes(ref(...), new Uint8Array(n), { contentType })` to assert the size and MIME limits.

## 15. Open questions

1. **Storage magic-byte validation** for `profile_photos/**` (an `onObjectFinalized` function reading the
   first 12 bytes and deleting non-image objects). Not in the canonical Functions list — needs approval.
2. **Auth's 100-accounts/hour/IP ceiling** will be hit if the committee enrols the membership at one
   gathering on one Wi-Fi. *Recommendation:* stagger enrolment drives and ship a plain-language
   `too-many-requests` string in all three locales.
3. **`config/app` public read** is a deliberate exception to "everything else requires approved". It
   carries only already-public information and must work pre-sign-in for the force-update gate.
   *Alternative if the client objects:* serve `minSupportedVersion` as a static JSON file on Firebase
   Hosting. Flagged for confirmation.
