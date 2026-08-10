# 10 — Edge-Case Register

> **Status:** Authoritative for behaviour in abnormal conditions. This document enumerates every
> known way the Anjuman Gulzar-e-Qasmi app can be pushed off its happy path, and fixes the **required**
> behaviour for each. It sits at authority level 3 alongside `02-SPECIFICATION.md`: where the spec says
> what a screen does, this document says what it does when the input is hostile, the network is gone,
> the clock is wrong, two admins act at once, or the content is half-translated. An agent implementing
> a feature **must** read the rows for its category before claiming the feature done; `09-QA-TEST-PLAN.md`
> derives test cases directly from these IDs. IDs are permanent — never renumber, never reuse. If a case
> is later found to be wrong, amend the row and note it; do not delete it.

---

## 0. How to read this register

| Column | Meaning |
|---|---|
| **ID** | `EC-nnn`, stable forever, allocated sequentially **on entry** — so a category's rows are not necessarily numerically contiguous, and never will be after the first amendment. Cite the ID in commit messages, tests (`test('EC-004 …')`) and code comments. |
| **Sev** | **S1** — data loss, security exposure, permanent lockout, or a member blocked from ever joining. **S2** — a feature is broken or silently wrong for a real user. **S3** — degraded or cosmetic, still usable. |
| **Scenario** | The concrete situation. Not a category — a thing that happens to a person. |
| **Required behaviour** | The single correct answer. Not a suggestion. |
| **Handled in** | The file, rule, Function or spec section that owns it. `02 §4.5` means `02-SPECIFICATION.md` section 4.5. |

Three rules govern every row below:

1. **Never a dead end.** No edge case may terminate in an untappable screen, a raw exception string, a
   blank body, or a spinner that never resolves. Every failure has a next action.
2. **Never a lie.** Stale is labelled stale, offline is labelled offline, approximate is labelled
   approximate. The app never invents a percentage, an ETA, a receipt, or a delivery confirmation.
3. **Never celebratory.** Failure copy is calm and plain; success copy is dignified. This is an
   azadari product (`15-AI-EXECUTION-CONTRACT.md` §7).

Anything discovered during the build that is not in this register gets **added here in the same
commit** — that is the only sanctioned destination for a `TODO` (contract §2.7).

---

## A. Membership lifecycle

Registration **is** the membership application, so every lifecycle bug is a person who cannot join the
organisation they belong to. The three structural hazards are: uniqueness sentinels that are claimed
but never released (a permanent lockout), decisions taken twice by two admins in the same second, and
an Auth identity that exists without its `users/{uid}` document. All three are solved the same way —
a Firestore transaction with an explicit precondition — and never by an `if` in the client.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-001 | S2 | A rejected member taps **Re-apply** | `submitRegistration` accepts a second submission when `users/{uid}.status == 'rejected'`. It sets `status: 'pending'`, nulls `remarks`, `decidedAt`, `decidedBy`, and appends `{action:'reapplied', by:uid, at}` to `applications/{uid}.history` — history is append-only, the previous rejection reason is never erased. `roles/{uid}` is untouched (`approved: false` throughout). | `functions/src/registration/submitRegistration.ts` · 02 §4.5 |
| EC-002 | S2 | The same member re-applies four times in ten minutes | One re-application per **24 h**, computed server-side from the newest `history` entry. Beyond that: `resource-exhausted` → `E-RATE` with the hours remaining. The Re-apply button renders disabled with the countdown, never hidden. | `submitRegistration.ts` · 02 §2.7 |
| EC-003 | S1 | A rejected person re-registers with a **different email but the same phone** | `phoneIndex/{phoneE164}` already exists and points at *their own* uid → the `snap.uid !== uid` guard passes and the write succeeds. If it points at a **different** uid → `already-exists`/`phone-in-use`, message: *"This phone number is already registered. If it is yours, please sign in, or contact the committee."* The message never reveals whose account it is. | 04 §8 `reserveIdentity.ts` |
| EC-004 | S1 | **Two admins approve the same application within the same second** | `decideApplication` runs a transaction whose first read is `applications/{uid}.status`; a value other than `'pending'` throws `failed-precondition`/`already-decided`. Exactly one decision email, one push, one `history` entry. The losing admin sees *"This application was already decided by {name}."* and the row disappears from the live queue. | `functions/src/admin/decideApplication.ts` · code below |
| EC-005 | S1 | One admin approves while another rejects, simultaneously | Same precondition. First commit wins; there is no merge and no "last writer wins". The loser's `ADA` list is a live listener and self-corrects without a refresh. | as EC-004 |
| EC-006 | S2 | An admin has an application open when the applicant **deletes their account** | `applications/{uid}` is gone → the callable throws `not-found`/`application-withdrawn`; `ADA` replaces the detail pane with a neutral notice and pops back to the queue. No orphan email is sent. | `decideApplication.ts` · 02 §6.3 |
| EC-007 | S1 | An account is deleted while `status == 'pending'` | `deleteAccount` cascades in the fixed order of `04 §11`, **releasing `phoneIndex` and `emailIndex`** so the person can register again, and deleting every `admin_notifications` document whose `refId == uid` so the review queue shows no ghost row. Auth identity is deleted **last**. | `functions/src/account/deleteAccount.ts` · 04 §11 |
| EC-008 | S1 | A member dies | `deceased: true`. The record is **never** deleted — it is the community's register since 1933. `status` and `roles` are unchanged; all `users/{uid}/tokens/**` are deleted so no push is ever delivered to a bereaved family's phone; the member is filtered out of every notification fan-out and hidden from `ADM`'s default list behind a *Show deceased* toggle. Auth sign-in is **not** disabled — there is no basis to lock the family out of their own data. | `ADM` · 02 §6.4 · 04 §3.1 · Open question Q3 |
| EC-009 | S1 | An **approved** member is later revoked (moved back to `rejected`) | `decideApplication` supports `approved → rejected`. In one operation: `roles/{uid}.approved = false`, custom claim cleared, `revokeRefreshTokens(uid)`, `refreshTime` bumped. The client drops to the browsing state **without signing out**; any gated route currently on screen pops to `/home` and opens `LFS`. Rules deny immediately because they read the mirror, not the claim. | 05 §3, §10 (I6) · 02 §1.2 |
| EC-010 | S2 | Registration succeeds but the OTP email never arrives (mailer down, spam folder, typo) | The user stays in `otpPending` and can resend after **60 s**, max **5 per 24 h**. A `mail/{id}.status == 'failed'` raises an admin alert. `OTP` always shows the exact address the code went to, plus *"Check your spam folder"* and a **Change email** action that returns to `REG` with the form intact. | 05 §9 · 02 §4.2 |
| EC-011 | S2 | The Auth account was created but the `users/{uid}` transaction failed (network drop mid-call) | FR-013: signed in + verified + `users/{uid}` missing ⇒ route to `REG`, prefilled from Auth, treated as a **first** submission. The registration transaction is idempotent by uid, so a retry is always safe. | 02 §1.3 FR-013 |
| EC-012 | S3 | Orphan Auth accounts accumulate (created, never completed a registration) | Swept by **`scheduledJanitor`** — Auth users with `emailVerified == false`, no `users/{uid}` document, and `metadata.creationTime` older than **30 days**, deleted in batches of 400. The scheduler's full remit is recorded once, in `04 §11`; it is not restated here. | `04 §11` · Open question Q4 |
| EC-013 | S2 | A user signs out midway through the application flow and returns days later | State is derived only from `users/{uid}.status` + `emailVerified` (FR-001). Sign-in resumes at exactly the right screen. `localePref` and `onboardingSeen` survive sign-out (FR-012), so the returning user is never re-onboarded. | 02 §1.3 |
| EC-014 | S3 | Approval lands while the member is offline, or on a second device | The `users/{uid}` listener delivers it on the next foreground/reconnect. The approval reveal is keyed by a `shared_preferences` flag **per install**, so a second device plays it once too — which is correct, that device has never shown it. | 02 §4.7 |
| EC-144 | S2 | The decision email hard-bounces (the address no longer exists) | `sendMail` retries **3 times** with backoff, then writes `mail/{id}.status = 'failed'` with the provider's reason and raises an admin alert. The decision itself is **not** rolled back — the in-app `APS` screen and the push are the primary channels; email is a convenience. `ADA` shows *"Decision email could not be delivered"* on the member's row. | `functions/src/mail/sendMail.ts` · 02 §7.3 |
| EC-145 | S2 | An approved member's phone number changes | The phone-change path re-keys `phoneIndex` in one transaction: claim the new key, verify the old key still points at this uid, delete the old key, update `users/{uid}.phoneE164` and `phoneRaw`. A crash between steps leaves the old key claimed, never both keys pointing at nothing. | 04 §8 · 02 §5.13 |

```ts
// functions/src/admin/decideApplication.ts — EC-004 / EC-005 / EC-006 / EC-009
await db.runTransaction(async (tx) => {
  const [appSnap, callerRole] = await tx.getAll(
    db.doc(`applications/${target}`), db.doc(`roles/${callerUid}`));
  if (!appSnap.exists)               throw new HttpsError('not-found', 'application-withdrawn');
  if (callerRole.get('admin') !== true) throw new HttpsError('permission-denied', 'not-admin'); // EC-121
  if (target === callerUid)          throw new HttpsError('permission-denied', 'no_self_change'); // I4
  const current = appSnap.get('status');
  const expected = decision === 'approve' ? ['pending'] : ['pending', 'approved'];  // EC-009
  if (!expected.includes(current))
    throw new HttpsError('failed-precondition', `already-decided:${current}`);
  const now = FieldValue.serverTimestamp();
  tx.update(appSnap.ref, { status: next, decidedAt: now, decidedBy: callerUid,
    remarks: remarks ?? null, history: FieldValue.arrayUnion({ at: new Date(), action: next, by: callerUid }) });
  tx.update(db.doc(`users/${target}`),  { status: next, updatedAt: now });
  tx.set(db.doc(`roles/${target}`),     { approved: next === 'approved', updatedAt: now }, { merge: true });
  tx.set(db.doc(`users/${target}/private/meta`), { refreshTime: now }, { merge: true });  // FR-006
});
// claims + revokeRefreshTokens AFTER commit; on failure, compensating write + AUDIT (EC-023)
```

---

## B. Admin and authorization

Two facts drive this whole category. **Custom claims lag by up to an hour**, which is why Security
Rules authorize from the `roles/{uid}` mirror and never from the claim (C7, `05 §3`). And **callables
do not check token revocation by default**, which is why every admin Function re-reads
`roles/{caller}.admin` from Firestore inside its transaction. A client-side `if (isAdmin)` is a UI
convenience in this product and never a security boundary.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-015 | S1 | An admin demotes **themselves** | Blocked by invariant **I2** before any write: `permission-denied`/`no_self_change`. `ADL` renders the caller's own row without a demote control at all — the server check is the boundary, the missing control is the courtesy. | 05 §10 · `setAdminRole.ts` |
| EC-016 | S1 | Demoting an admin would leave **fewer than two** admins | Blocked by **I1** inside the transaction that counts `roles where admin == true`. Message: *"The Anjuman must always have at least two administrators. Appoint another first."* Two admins must exist **before launch** or I1 is unsatisfiable. | 05 §10 · 14-ADMIN-GUIDE |
| EC-017 | S1 | A demoted admin's ID token is still valid for up to an hour | Three defences, all required: (a) rules authorize from `roles/{uid}`, which is already `false`; (b) `revokeRefreshTokens` is called on every privilege **removal**; (c) `refreshTime` forces `getIdToken(true)` within ≤ 10 s while foregrounded. Every admin callable additionally re-reads `roles/{caller}.admin` server-side — callables do **not** check revocation by default. | 05 §3, §10 (I6) · EC-121 |
| EC-018 | S2 | A demoted admin is offline; their app still shows `/admin` | The UI renders from a stale claim, but every read and write is denied by rules → mapped to `E-PERM`. On reconnect the forced refresh removes the claim and the router redirects to `/home`. No data is exposed at any point. | 02 §1.2 · 05 §3 |
| EC-019 | S1 | A non-admin deep-links or pastes `/admin/members` | Router guard redirects to `/home` with an `E-PERM` toast (FR-003), **and** rules deny the underlying reads independently. The guard is convenience; the rule is the boundary. | `app/router/guards.dart` · 05 §5 |
| EC-020 | S1 | An admin tries to promote a **pending** or **rejected** user | Blocked by **I5**: `roles/{target}.approved` must already be `true`. Prevents an unvetted account gaining CMS write access. | 05 §10 |
| EC-021 | S2 | **Two admins edit the same event** and both press Save | Optimistic concurrency on `updatedAt`. The editor holds the `updatedAt` it loaded; the save is a transaction that aborts if the stored value differs. The loser sees *"This event was changed by {name} at {time}"* with **Reload** and **Overwrite** — never a silent clobber, never an auto-merge. | `features/admin/data/*_repository.dart` · code below |
| EC-022 | S2 | An admin publishes an event whose `startAt` is in the past | Allowed (back-filling the community record is legitimate) but: a confirm dialog, `notifyOnPublish` force-disabled when `startAt < now − 15 min`, and `scheduledEventReminders` skips it. A past event never generates a push. | 02 §6.5 · FR-370 |
| EC-023 | S1 | The Firestore transaction commits but `setCustomUserClaims` then fails | Order is fixed: transaction (mirror + `refreshTime`) → claims → `revokeRefreshTokens`. On a claims failure, retry ×3 with backoff; on final failure, run a compensating transaction reverting `roles/{uid}` and emit `AUDIT role.changed outcome=failed`. Rules read the mirror, so a mirror-without-claim would silently grant access — it must never persist. | `setAdminRole.ts` · 05 §11 |
| EC-024 | S2 | An admin deletes an event that a gallery album references via `eventId` | The album keeps the dangling `eventId`. `GAI` resolves a missing event to *no link* and renders normally; it never blocks, never shows an error. `ADG` shows *"Linked event no longer exists"* with a **Clear link** action. | 02 §5.6, §6.8 |
| EC-025 | S2 | An admin saves content with only the English fields filled | Draft: always allowed. **Publish: blocked unless `en` is non-empty**; other gaps are recorded in `missingLocales[]` and surfaced as a *Needs translation* queue on `ADH` (the `missingLocales array-contains + updatedAt desc` index exists for exactly this — one index per content collection, `04 §9` #7, #12, #16, #20, #23). | 04 §6.4, §9 · 02 §6.1 |
| EC-026 | S3 | An admin whose own `localePref` is `ur` opens a content editor | Admin chrome follows their locale; **content editors always show all three language fields**, each in its own script and direction, regardless of the admin's preference. An admin must be able to see what is missing. | 02 §6.1 |
| EC-027 | S3 | `ADX` broadcast composed when there are zero approved members | Send succeeds, fan-out reaches 0 tokens, and the confirmation states the real number: *"Sent to 0 members."* Never *"Sent successfully"* with no count. | 02 §6.12 · FR-371 |
| EC-028 | S2 | An admin uploads a photo to an album another admin deletes mid-upload | The Storage write succeeds (the prefix still accepts writes) and the Firestore item write fails with `not-found`. The client deletes the just-uploaded object, tells the admin the album is gone, and returns to `ADG`. Orphaned objects are the one thing a cascade cannot see. | 02 §6.8 · 04 §11 |

```dart
// EC-021 — optimistic concurrency for every admin content editor.
Future<void> save(EventDraft d, {required Timestamp loadedUpdatedAt}) =>
  _db.runTransaction((tx) async {
    final snap = await tx.get(_db.doc('events/${d.id}'));
    if (!snap.exists) throw const ContentGone();                       // EC-024 / EC-028
    if (snap.get('updatedAt') != loadedUpdatedAt) throw const StaleEdit();
    tx.update(snap.reference, {...d.toMap(), 'updatedAt': FieldValue.serverTimestamp(),
                               'updatedBy': _uid});
  });
```

---

## C. Identity

Firestore has no unique constraint — **uniqueness is a document ID** (`04 §8`). Every identity edge
case is therefore about claiming, releasing and re-keying `phoneIndex/{e164}` and
`emailIndex/{emailLower}` atomically. The second theme is input chaos: an Indian phone number arrives
in at least eight written forms, sometimes in Eastern Arabic-Indic digits, sometimes carrying invisible
bidi marks pasted from WhatsApp. One normaliser, mirrored exactly on client and server, is the answer.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-029 | S1 | Someone registers with an email that already has an account | `submitRegistration` returns an **identical response and identical latency** whether or not the address exists. The "you already have an account" information is delivered *by email, to that address*, never to the caller. This is the anti-enumeration contract. | 05 §9 |
| EC-030 | S1 | Two different people submit the **same phone number** | The second transaction fails on `phoneIndex/{e164}` with `already-exists`/`phone-in-use`. Generic message, no identity disclosure, and a **Contact the committee** action — a shared family phone is a real situation in this community and needs a human path. | 04 §8 |
| EC-031 | S1 | Phone formatting chaos: `9876543210`, `09876543210`, `+91 98765 43210`, `91-98765-43210`, `۹۸۷۶۵۴۳۲۱۰`, values pasted with RLM/NBSP | One normaliser, used identically on client and server; **the server's result is authoritative**. `phoneE164` stores the normalised value, `phoneRaw` stores exactly what was typed. Bidi controls are stripped before storage — never persisted (research §E). | `core/l10n/digits.dart` · code below |
| EC-032 | S2 | A diaspora member enters `+1 312 555 0143` | Accepted. No `+91` is ever assumed when the input already carries a `+`. `wa.me` links use digits with no `+`; `tel:` is built with `Uri(scheme:'tel', path:…)`, never `Uri.parse` on a spaced string. | research §H · `shared/formatters/` |
| EC-033 | S2 | A member wants to **change their email** | **Not self-service in Phase 1.** `EPF` renders email read-only with *"Contact the committee to change your email address."* A change requires a new address, re-verification, and re-keying `emailIndex` — three failure modes in one flow, and no `changeEmail` callable is on the approved list. Recorded as Q5. | 02 §5.13 · Open question Q5 |
| EC-034 | S1 | A member has accidentally created **two accounts** | No silent merge, ever. Documented admin procedure: approve one, reject the other with a remark, and delete the duplicate via `deleteAccount` **after the member confirms in writing**. A merge would have to move consents, favourites and application history — all of which are legal records. | 14-ADMIN-GUIDE · 04 §11 |
| EC-035 | S2 | `displayName` entered in Urdu script, or mixed `Ali عابد Rizvi` | Stored exactly as typed after NFC normalisation, whitespace collapse and a 60-character cap. Rendered inside an `FSI…PDI` isolate. **`users` carries no `searchTokens`** — admin search matches the script the name was stored in, via the `displayName` prefix range (`02` FR-399), and the UI says so. | `core/l10n/bidi.dart` · 02 FR-399 |
| EC-036 | S2 | `Ali@Example.COM` vs `ali@example.com` | `emailLower` is the only key ever used — for `emailIndex`, the OTP hash and every lookup. Auth preserves the original casing for display. Gmail dot/plus canonicalisation is **not** performed: `a+b@x.com` is a distinct address, because normalising it would create false collisions on providers that treat it as distinct. | 04 §8 · 05 §9 |
| EC-037 | S1 | `yearOfBirth` = `2010` (a minor), `1890`, `0`, or `abcd` | Range `1900 … currentYear − 18`, integer only. Under-18 is refused with a respectful, non-accusatory message and a note that minors are recorded on a parent's record. **`isAdult` is recomputed server-side from `yearOfBirth`** — a client-supplied `isAdult` is ignored. | 02 §4.1 · research §G · 04 §14 Q1 |
| EC-038 | S2 | A display name or address containing zero-width joiners, bidi overrides, or 4,000 characters | Reject at the API boundary: strip Unicode `Cf` (except the ZWNJ U+200C legitimately used in Urdu orthography), cap `displayName` 60, `address` 300. Never store control characters that could reorder an admin's screen. | `submitRegistration.ts` · research §E |
| EC-039 | S3 | The member's name contains an honorific — `Syed Ali Rizvi (a.s.)` style suffixes on committee titles | Truncation, wherever it exists, breaks at a word boundary and **never inside a parenthesised honorific or before `ﷺ` (U+FDFA)**. If the name cannot be shown whole within two lines, it wraps; it is not cut. | contract §7 · `shared/widgets/UrduText` |
| EC-040 | S2 | A member signs in on a second device while the first is still signed in | Both sessions are valid; there is no session limit in Phase 1. Both hold `private/meta` listeners and both unlock within 10 s of approval. FCM tokens are per-device documents, so both receive pushes. | FR-011, FR-042 |

```dart
// core/l10n/digits.dart — EC-031. One function, mirrored 1:1 in functions/src/util/phone.ts.
String? normalisePhoneE164(String input) {
  final ascii = toAsciiDigits(stripBidi(input))          // U+06F0–06F9 and U+0660–0669 → 0-9
      .replaceAll(RegExp(r'[^\d+]'), '');
  var s = ascii.startsWith('00') ? '+${ascii.substring(2)}' : ascii;
  if (!s.startsWith('+')) {
    if (s.length == 11 && s.startsWith('0')) s = s.substring(1);
    if (s.length == 12 && s.startsWith('91')) { s = '+$s'; }
    else if (s.length == 10 && RegExp(r'^[6-9]').hasMatch(s)) { s = '+91$s'; }
    else { return null; }
  }
  if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(s)) return null;                 // E.164
  if (s.startsWith('+91') && !RegExp(r'^\+91[6-9]\d{9}$').hasMatch(s)) return null;
  return s;
}
```

---

## D. Content

Every user-facing string is a `{en, ur, urLatn}` map filled in by volunteers under time pressure
during the season — partial translation is the **normal** state, not the exception, and the UI must be
beautiful when two of three fields are empty. Layout hazards are specific and non-negotiable: no
`ellipsis` on RTL, no fixed-height ancestor around Nastaliq, no `letterSpacing`, no `justify`
(research §E). Media hazards are about size and absence: compress before upload, and design the
missing-image state as carefully as the present one.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-041 | S2 | A 140-character Urdu Nastaliq title in a card | `maxLines: 2` + **`TextOverflow.fade`** — `ellipsis` is forbidden on RTL (Flutter #99736). No fixed-height ancestor, `height` never below the runtime-measured natural ratio, font floor 18 sp. The card grows; the text is never clipped. | research §E · `theme/nastaliq_metrics.dart` |
| EC-042 | S2 | A field has `en` only, and the reader's locale is `ur` | Fallback chain `ur → urLatn → en`. **Never** an empty string, never the raw map key, never the literal `null`. On short strings (titles, labels) the fallback is silent; on long-form bodies (Noha, announcement) a single `fgTertiary` line states *"Not yet available in Urdu."* above the fallback text. | 04 §2 · 02 §0.3 |
| EC-043 | S2 | A Noha has `lyricsUrdu` but no `lyricsRoman` (`hasRoman == false`) | The reader **hides** the Urdu⇄Roman toggle rather than disabling it — a disabled control here is noise, not information. The library list instead carries a small `Roman` chip on the nohas that do have it, so absence is legible at list level. | 02 §5.4, §5.5 |
| EC-044 | S2 | A Noha has `lyricsRoman` but `lyricsUrdu` is empty | The reader opens in Roman with the toggle hidden, and `ADO` flags the item in the *Needs translation* queue. **A Noha with neither body is not publishable** — publish validation requires at least one non-empty body. | 02 §6.7 · 04 §7.2 |
| EC-045 | S3 | A single Urdu line contains an English word or a year | Rendered inside an `FSI…PDI` isolate at the render boundary only. Bidi controls are **never** written to Firestore and are stripped before any `Uri.parse`, search key or document ID. | research §E · `core/l10n/bidi.dart` |
| EC-046 | S2 | An event has no `mapUrl` and no `geo` | The **Directions** button is absent — not disabled. The venue name still renders, and a long-press copies it. If `geo` exists but `mapUrl` does not, build `https://www.google.com/maps/search/?api=1&query={lat},{lng}`. | 02 §5.3 |
| EC-047 | S2 | An `imageUrl` 404s, or Storage returns 403 after an object is deleted | `cached_network_image.errorWidget` renders the Sanad-frame placeholder with the Alam at 12 % opacity — never a broken-image glyph, never crimson, never an error string. One `content.image_failed` log line per URL per session. | `shared/widgets/` · 02 §0.2 |
| EC-048 | S2 | An admin picks a 10 MB, 12 MP photo from the gallery | `flutter_image_compress` runs **before** upload: longest edge 2048 px, quality 82, target ≤ 900 KB. Sources above 12 MB are refused client-side with a plain message. `storage.rules` caps gallery/event writes at **8 MB** and committee/config/profile at **2 MB** — the rule is the boundary, the compression is the courtesy. | 05 §6 · 02 §6.8 |
| EC-049 | S2 | An admin enters Hijri `13/31/1448`, or `30 Safar` in a year the tabular calendar gives 29 days | Hard validation: `1 ≤ m ≤ 12`, `1 ≤ d ≤ 30`, `1300 ≤ y ≤ 1600`. A day the tabular calendar disagrees with produces a **warning, not a block** — local moon sighting legitimately produces such dates, and admin-entered Hijri is the source of truth (research §F). | 02 §6.5 · 04 §6.3 |
| EC-050 | S3 | Fourteen spellings of "Sham-e-Ghareeban" fragment search | `hijri.label` is chosen from a controlled list of ~14 pre-translated season labels in `13-CONTENT-GUIDE.md`; free text is allowed only behind an explicit **Other**. Decided before content entry begins. | 04 §14 Q2 |
| EC-051 | S3 | An album exists with zero items | Hidden from the member-facing grid; visible in `ADG` with an empty state and an **Add photos** action. `coverUrl` absent → the Sanad placeholder. | 02 §5.6, §6.8 |
| EC-052 | S3 | `gallery_albums.itemCount` drifts from the real item count | The member UI never depends on it for correctness — only for the "12 photos" label. `ADG` recomputes on open and writes back if different. Item add/remove writes the count in the same batch. | 04 §7.4 |
| EC-053 | S3 | A YouTube item's video is deleted or made private | `img.youtube.com/vi/{id}/hqdefault.jpg` 404s → placeholder + *"Video unavailable"*. The tap stays enabled and opens YouTube, which gives the authoritative message. We never claim to know why. | 02 §5.7 · research §H |
| EC-054 | S3 | Two announcements share the same `priority` | Sort is `(priority DESC, publishedAt DESC)` — the composite index exists. Ties never reorder between rebuilds. | 04 §9 |
| EC-055 | S2 | Content is deleted while a member has its detail screen open | The snapshot arrives with `exists == false` → the screen replaces its body with *"This is no longer available."* and a **Back** action. Never a crash, never a blank scaffold, never a stale render. | 02 §0.2 |
| EC-146 | S3 | An admin pastes lyrics from Word: CRLF line endings, smart quotes, non-breaking spaces, trailing whitespace on every line | Normalise on save: `\r\n → \n`, NBSP → space, trim trailing whitespace per line, collapse three or more consecutive blank lines to two. **Blank lines are preserved exactly otherwise** — they are the stanza boundaries the reader splits on (EC-056). Never normalise the Urdu characters themselves. | 02 §6.7 · 13-CONTENT-GUIDE |
| EC-056 | S2 | A Noha body is 19,000 characters, or an admin pastes one of 38,000 | Validation caps `lyricsUrdu`/`lyricsRoman` at **20,000 characters** each (`04 §7.2`, `05 §5`). A longer paste is refused **in the editor**, with the character count shown — never accepted and then rejected by the rules. A valid long body is split on blank lines and rendered as stanzas in a `SliverList` so Nastaliq layout stays incremental. | 04 §7.2 · 02 §5.5 |

```dart
// core/l10n/localized_text.dart — EC-042. The only permitted way to read a {en, ur, urLatn} map.
String resolve(Map<String, String?> m, AppLanguage lang) {
  const chains = {                                  // 02 §0.3 — fixed, not configurable
    AppLanguage.en:     ['en', 'urLatn', 'ur'],
    AppLanguage.ur:     ['ur', 'urLatn', 'en'],
    AppLanguage.urLatn: ['urLatn', 'en', 'ur'],
  };
  for (final k in chains[lang]!) {
    final v = m[k]?.trim();
    if (v != null && v.isNotEmpty) return v;
  }
  return '';                                        // callers render their empty state, never the key
}
```

---

## E. Time and calendar

**The Islamic day begins at Maghrib, not midnight**, and Hijri dates in India follow local moon
sighting rather than any algorithm. Getting either wrong shifts every Muharram night event by a day —
the most visible possible failure for this audience. The model answers it with four fields that must
never be derived from one another: `startAt` (UTC), `tzId` (venue), `localDayKey` (04:00 community-day
boundary) and `hijri` (admin truth, calculated hint). Device clocks on budget Android are frequently
wrong, so `DateTime.now()` decides nothing.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-057 | S1 | A majlis runs 20:00–23:00; a member opens the app at 22:30 | It is still **today**. `localDayKey` uses the **04:00 venue-local** community-day boundary, so "Today's majlis" is a single equality query and stays correct until 04:00 the next morning. `DateTime.now().day` is never used for this. | 04 §6.2 · FR-047 |
| EC-058 | S1 | Shab-e-Ashur runs 23:00 → 04:00 across midnight | `crossesMidnight: true`; `localDayKey` is the **evening's** day; `endAt` is the following Gregorian morning. Displayed as `9 Muharram night · 11:00 PM – 4:00 AM`. Filed under the evening people associate it with, not the calendar date it ends on. | 04 §6.1, §6.2 |
| EC-059 | S1 | Ashura morning juloos and Sham-e-Ghareeban fall on **one Gregorian date but two Hijri days** (10th and 11th) | Both carry the same `localDayKey`; `hijri.d` differs (10 and 11). **Hijri is never derived from `localDayKey`** — it is its own stored field. Each row shows its own Hijri day and label. | 04 §6.3 · research §F |
| EC-060 | S1 | A budget device's clock is 40 minutes fast | Every countdown, "is it live" test and ordering uses `serverNow = deviceNow + measuredOffset`. Writes use `FieldValue.serverTimestamp()`. A negative countdown is clamped to zero and the label switches to *In progress* / *Starting now* based on `startAt`/`endAt` vs `serverNow`. | `core/time/server_time.dart` · FR-047 |
| EC-061 | S2 | The device is offline and no server offset has ever been measured | The last measured offset is persisted in `shared_preferences` and reused. If none exists, the **live countdown is not shown at all** — the absolute start time is shown instead. An honest absolute beats a confident wrong relative. | `core/time/server_time.dart` |
| EC-062 | S3 | A member in London opens an event held in Prayagraj | Primary line is always **venue** time with its label: `8:00 PM IST`. A secondary line — `3:30 PM your time` — appears **only** when the device zone differs from `tzId`. Times are never silently converted. | FR-046 |
| EC-063 | S3 | The bundled tzdata is stale and the viewer's zone changed its DST rules | Only the optional secondary line can be wrong; the primary venue time is stored as UTC + `tzId` and is unaffected. Bump the `timezone` package on each release; note it in the release checklist. | 11-RELEASE-PLAYBOOK |
| EC-064 | S1 | The moon is sighted a day later than calculated, after a whole series of events has been created | Two distinct mechanisms, never conflated. (a) `config/calendar.hijriOffsetDays` (−2…+2) shifts **calculated** dates app-wide, instantly. (b) Admin-entered Hijri dates are truth and are **not** shifted by it — a bulk `ADE` action *"Shift Hijri by ±1 day"* rewrites `hijri.{y,m,d,label}` across a selected date range in batches of ≤ 400, each write audited. **`startAt` is never changed** — the Gregorian time was announced and people will arrive at it. | 02 §6.5 · 04 §6.3 |
| EC-065 | S3 | The azadari season boundary (1 Muharram → 8 Rabi-ul-Awwal) shifts with the sighting | `config/calendar.seasonStart` / `seasonEnd` are **Gregorian dates set by the committee**, never computed. Muharram mode keys off `hijri` 1–10 Muharram with the same offset applied. | FR-049, FR-050 |
| EC-066 | S2 | `scheduledEventReminders` misses its slot (deploy, cold start, outage) and the ±7.5 min window passes | Select `status == 'published'` **and** `startAt ∈ [serverNow, serverNow + 75 min]` **and** `reminderSentAt == null`, then set the marker. A late run still catches the event; a past `startAt` is skipped. *This amends FR-370's ±7.5 min window and must be written into `02-SPECIFICATION.md` §7.4 in the same commit.* | `functions/src/scheduled/eventReminders.ts` · Open question Q6 |
| EC-067 | S2 | An admin moves an event's `startAt` after its reminder was already sent | If `startAt` moves by more than **15 minutes**, clear `reminderSentAt` so the 60-minute reminder fires against the new time. The change itself pushes only if the admin ticks `notifyOnPublish`. | 02 §6.5 · FR-370 |
| EC-068 | S2 | A member's device clock makes an OTP look expired | Expiry is **never** computed on the client. `verifyOtp` compares `expiresAt` server-side; the client shows a countdown for information only and always lets the user submit. | 05 §9 |
| EC-069 | S3 | An event spans a year boundary (31 Dec → 1 Jan) | `localDayKey` is ISO `YYYY-MM-DD`, so lexical ordering and equality remain correct across the boundary. No special case. | 04 §6.2 |
| EC-147 | S3 | Two events share the exact same `startAt` in one list | Sort is `(startAt ASC, documentId ASC)`. A stable secondary key means the list does not reshuffle between rebuilds — an unstable order looks like a bug to a member refreshing during the season. | 04 §9 |
| EC-148 | S3 | A member flies to another country; the device time zone changes while the app is running | Nothing venue-side changes: `localDayKey`, `startAt` and the primary displayed time are all anchored to `tzId`. Only the optional *"your time"* secondary line re-resolves, on the next `resumed` lifecycle event. | FR-046 · `core/time/community_day.dart` |

The single implementation of the 04:00 community-day boundary (EC-057 / EC-058 / EC-069) is
`functions/src/time/communityDay.ts`, `communityDayKey(instant, tzId)` — reproduced in full in
`04-DATA-MODEL.md` §6.2. It is written server-side on every event write and never recomputed on a
client whose clock we do not trust. **Never inline this logic and never write a second copy**,
including in documentation.

---

## F. Network and offline

The app is used outdoors, at night, inside an imambargah with thick walls, on ₹200/month data. Two
asymmetries govern everything here. **Firestore writes queue and replay; Cloud Functions callables and
Storage uploads do not** — so a favourite toggles instantly offline while a registration cannot even
start, and the UI must make that difference visible rather than letting the member discover it.
**Firestore never pre-fetches**: an offline query returns only what was cached while online, so cache
warming is a deliberate feature, not an optimisation.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-070 | S1 | **First ever launch with no network and no cache** | The bundled seed (About, committee, 10 nohas, donation instructions, onboarding strings) renders behind a *Showing saved content* chip. It is **never written to Firestore** and is superseded by the first successful live read. The app is useful before it has ever been online. | FR-038 (`assets/seed/seed_v1.json`) |
| EC-071 | S2 | A screen was never visited while online, then opened offline | Firestore offline queries return **only cached documents** — an empty result, not an error. This is why cache warming is deliberate: one primer query set per cold start (FR-037). An un-warmed screen shows the offline empty state with **Retry**, never a spinner. | FR-036, FR-037 |
| EC-072 | S2 | The cache is four months stale | Firestore never expires cached documents. On any screen where `isFromCache == true`, the chip carries the **last successful sync date** persisted in `shared_preferences`: *"Showing saved content — last updated 14 April."* Stale is labelled, not hidden. | FR-039 |
| EC-073 | S2 | A member favourites a Noha and edits their profile while offline | Firestore writes queue and replay automatically; the UI is optimistic and shows *Will sync when online* from `hasPendingWrites`. **Callables do not queue** — `submitRegistration`, `verifyOtp`, `decideApplication`, `deleteAccount` fail immediately offline with `E-NET` and an explicit offline state. This asymmetry must be visible in the UI, not discovered by the user. | FR-039 · 02 §2.3 |
| EC-074 | S1 | A profile photo upload fails at 70 % | **Storage uploads are not queued like Firestore writes.** `photoUrl` is written only after the upload completes *and* `getDownloadURL()` succeeds. On failure the local file path is kept in `shared_preferences` and `PRF` offers **Retry upload**. `photoUrl` never points at an object that does not exist. | 02 §5.13 |
| EC-075 | S2 | The app is killed mid-upload | The resumable session is lost — we do not persist the session URI in Phase 1. On next open the member is told plainly that the upload did not finish, with **Retry**. No silent half-state. | as EC-074 |
| EC-076 | S3 | A previous avatar object is orphaned in Storage | Upload to `profile_photos/{uid}/avatar_{millis}.jpg`, write `photoUrl`, **then** delete the previous object. A failure leaves at most one orphan, cleaned on the next successful upload and by `deleteAccount`'s prefix delete. | 05 §6 · 04 §11 |
| EC-077 | S1 | A `snapshots()` listener is rebuilt on every widget build, or never cancelled | Every listener is owned by an `autoDispose` Riverpod `StreamProvider`; no `.listen()` in a widget; `ref.onDispose` cancels. **No `snapshots()` without a `limit()`** — an unbounded listener is the single largest bill-shock source (research §D). CI lint: `tool/check_layers.dart` (the listener rule lives there, not in a separate file). | 03 §4 · 04 §12 |
| EC-078 | S3 | `CACHE_SIZE_UNLIMITED` grows the cache on a 16 GB phone | The document corpus is ~5 MB; images live in `cached_network_image`'s own LRU, capped per tier (28–96 MB). Settings offers **Clear cached content** → `clearPersistence()` (only while signed out, no active listeners) followed by a re-warm. | FR-036 · 03 §7.2 |
| EC-079 | S2 | Captive-portal Wi-Fi: connected, but Firebase is unreachable | `connectivity_plus` drives **only the chip**, never authorization or retry logic. Reachability is decided by the query result, not the plugin (FR-040). | FR-040 |
| EC-080 | S2 | Airplane mode is toggled while the member is typing the OTP | The typed code is retained. `verifyOtp` fails with `E-NET` and a **Retry**; the code stays valid for its remaining TTL. Nothing is resent automatically. | 02 §4.2 |
| EC-081 | S2 | A very slow 2G connection; the member taps **Submit** three times | Mutations are **never auto-retried** and the button is disabled for the duration of the call. After 8 s a *"Still working…"* line appears. `submitRegistration` is idempotent by uid, so a genuine duplicate is harmless. | 02 §4.1 |
| EC-082 | S1 | The member picks Urdu but the **Nastaliq Play Asset Pack has not downloaded** | Fall back to the bundled Noto Naskh Arabic for the entire UI — correct, readable Urdu, wrong calligraphic style — plus one quiet line: *"The Nastaliq typeface will download when you are online."* **Never blank text, never tofu boxes.** `fontFamilyFallback` always ends at a bundled face. | research §E · `theme/tokens/type.dart` |
| EC-083 | S3 | Reconnection flushes 30 queued writes at once | Firestore replays in order; the UI clears `hasPendingWrites` per document as each lands. No batching UI, no progress bar, no blocking. | FR-039 |

---

## G. Notifications

FCM is fire-and-forget: a `success` response means *accepted for delivery*, never *delivered*. Tokens
rotate without warning, survive a sign-out unless explicitly deleted, and outlive uninstalls. The
safety net for all of it is `users/{uid}/notifications/{id}` — every push is also a Firestore document,
so a member who denied permission, disabled a channel, or was offline for a week loses nothing. During
Muharram the volume problem is real: ten events a day, one community, one tray.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-084 | S2 | FCM rotates the token | `onTokenRefresh` writes `users/{uid}/tokens/{newToken}` and deletes the old document it knows about. Tokens it does not know about are removed when a send returns `messaging/registration-token-not-registered`, and by the 270-day `lastSeenAt` sweep. | FR-042 · `scheduledJanitor` (`04 §11`) |
| EC-085 | S3 | One member, three devices | Fan-out is per token; all three ring. The in-app centre is deduplicated by writing `users/{uid}/notifications/{type}_{refId}` — a deterministic ID, so one event can never appear twice in `NTC`. | FR-045, FR-371 |
| EC-086 | S2 | FCM reports success but the app was uninstalled and nothing is delivered | **A `success` from FCM is not proof of delivery** and is never surfaced as one. `ADX` reports "queued to N devices", never "delivered". Dead tokens are cured only by the not-registered response and the 270-day sweep. | FR-371 · 02 §6.12 |
| EC-087 | S1 | A handed-down phone: the previous owner signs out, the new owner signs in, and the **old owner's notifications keep arriving** | Sign-out must do **both**: delete `users/{uid}/tokens/{token}` *and* call `FirebaseMessaging.instance.deleteToken()`. Deleting only the document leaves the same token registered against the next uid too. This is a privacy incident waiting to happen; it is tested explicitly. | FR-012 · code below |
| EC-088 | S2 | A notification is tapped while the app is **terminated** | `getInitialMessage()` is read during `bootstrap` and the payload is **held** until the router and auth state are ready, then routed once. Backgrounded uses `onMessageOpenedApp`. Both paths are tested on a real device. | FR-044 · `app/startup/bootstrap_gate.dart` |
| EC-089 | S3 | A notification arrives while the app is **foregrounded** | Android shows no system tray entry for a foreground message — render a tappable in-app banner (not a toast, toasts are not tappable) and write the `NTC` entry. iOS uses `setForegroundNotificationPresentationOptions`. | FR-044, FR-045 |
| EC-090 | S2 | A push points at content that has since been deleted | The route opens and resolves to the EC-055 empty state. The `NTC` row remains — it is a record of what happened — and opens the same empty state. Never a crash, never a silent no-op on tap. | FR-044 · EC-055 |
| EC-091 | S1 | Android 13+ notification permission is refused, then the member wants reminders | The system dialog **never appears again**. Settings shows the real OS state (re-checked on every `AppLifecycleState.resumed`) and its action deep-links to the app's system settings page via `openAppSettings()`. `NTC` still receives everything (FR-045), so nothing is lost meanwhile. | FR-041, FR-045 · research §C |
| EC-092 | S2 | Muharram: 10 events a day plus announcements — the tray floods | At most **one** reminder per event (`reminderSentAt`); Android `group` + `groupSummary` per channel so the tray shows one summary per category; a server-side cap of **6 pushes per member per community day** for `announcements` + `broadcasts` combined, with the excess deferred to the next day. `application_updates` and `majlis_reminders` are transactional and **exempt** from the cap. | `functions/src/notify/fanout.ts` · FR-043 |
| EC-093 | S2 | A member reads Roman Urdu but receives an English push | Text is composed per recipient in their `localePref` (FR-372), defaulting to `en` when absent. Changing the language in-app writes `users/{uid}.localePref` immediately, so the next push is correct. | FR-372 |
| EC-094 | S2 | A member is approved, then revoked, between fan-out and delivery | Delivery still happens — FCM cannot be recalled. Tapping a gated target lands on `HOM` and opens `LFS` (FR-044). No gated content is ever fetched, because rules deny it. | FR-044 · EC-009 |
| EC-095 | S2 | The Android notification channel does not exist when the first push arrives | All four channels (`majlis_reminders`, `announcements`, `application_updates`, `broadcasts`) are created during `bootstrap`, before any listener is attached. On API 26+ a message to an unknown channel is dropped silently. | FR-043 · `bootstrap.dart` |
| EC-096 | S3 | Notification permission is granted but the member disabled one channel in system settings | Not detectable per channel. `NTC` is the safety net — every push is also a Firestore document, so the member can always find what they missed. | FR-045 |
| EC-149 | S3 | A push is composed for a member whose account was deleted a moment earlier | The cascade deletes `users/{uid}/tokens/**` before the Auth identity, so the fan-out's per-member token read returns empty and the member is skipped. A token that slips through returns `registration-token-not-registered` and is deleted on the spot. | 04 §11 · FR-371 |
| EC-097 | S3 | The APNs token is not yet available at first launch on iOS | Retry the token upsert on the next `resumed` lifecycle event. Never block the UI on token registration. | FR-042 |

```dart
// EC-087 — sign-out teardown. Both halves are required.
Future<void> signOut() async {
  final token = await _messaging.getToken();
  if (token != null) await _tokens.delete(uid, token);   // users/{uid}/tokens/{token}
  await _messaging.deleteToken();                        // without this the next user inherits it
  await _auth.signOut();                                 // providers disposed by authStateChanges
}
```

---

## H. Accessibility and devices

The membership skews older and the hardware skews cheap: entry-level Android, 720p panels, one hand,
often at night. Nastaliq compounds every accessibility problem — it needs a taller line box than Latin,
it cannot be ellipsised, letter-spaced or justified, and its thin strokes lose contrast faster on
near-black. The device-tier system (`03 §7.2`) is a capability budget; reduce-motion is an
accessibility contract. They are separate scopes on purpose: a fast phone must still obey the setting.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-098 | S1 | System font scale at **200 %** with Nastaliq at its natural line-height ratio | No fixed heights anywhere Nastaliq can appear — that means no `ListTile`, `Chip`, `Tab` or `AppBar.title` (all are `hide`-listed out of `lib/ui/ui.dart`). Every screen is verified at 2.0× with zero clipping and zero horizontal overflow. | FR-053 · 03 §3 · research §E |
| EC-099 | S2 | The bottom nav labels collide at 200 % scale | Above `textScaler == 1.6` the nav renders **icons only**, each with a `Semantics` label and a tooltip. Nav labels are Naskh 14–16 sp, never Nastaliq (research §E). | 02 §2.2 · FR-053 |
| EC-100 | S2 | TalkBack reads an Urdu screen in an English voice | The app declares its locale through `MaterialApp.locale`, which TalkBack honours app-wide. `UNVERIFIED:` whether Flutter exposes a reliable **per-node** locale to TalkBack for mixed-script screens — test on a real device before relying on it and record the finding in `16-RESEARCH-FINDINGS.md`. | FR-054 · Open question Q7 |
| EC-101 | S2 | A screen reader hits the live countdown and re-announces every second | The ticking widget is wrapped in `ExcludeSemantics` with a static `Semantics` sibling: *"Starts in about three hours."* Same pattern for every animated numeral. | FR-054 · 02 §5.1 |
| EC-102 | S3 | A 720p, 360 × 640 dp device (or a 320 dp width in split-screen) | Layouts are verified at **320 dp** width. The cover-flow (`viewportFraction 0.74`) and the departure-board countdown must fit without horizontal scroll; below 340 dp the cover-flow degrades to the snapping list already specified for Tier C. | 07 §12 · 03 §7.2 |
| EC-103 | S2 | API 23–28, or an API 33 device with no Vulkan → Impeller's **GLES** path | Every fragment shader carries `#ifdef IMPELLER_TARGET_OPENGLES { uv.y = 1.0 - uv.y; }`. Tier classification puts most such devices on B/C (shaders off), but a Vulkan-less 8-core API 33 device classifies as **Tier A on GLES** — the guard is not theoretical. **To be verified on D1/D2 (`09 §8`) before the Day 1 exit gate; not yet measured.** | research §B · 07 §8 |
| EC-104 | S1 | Nastaliq body text rendered in crimson on near-black | **Never.** `#C8102E` is 3.34:1 — fills and graphics only, never text under 24 sp. `#E63946` (4.72:1) is the text red. Urdu body copy is `fgPrimary`; Nastaliq strokes are thin and lose more contrast than Latin at the same ratio. | 06 · design brief |
| EC-105 | S2 | Reduce-motion is enabled | `MediaQuery.disableAnimationsOf` zeroes every transform, parallax, scroll-linked and ambient animation; opacity and colour fades survive at 150 ms; the one infinite animation stops; shaders fall back to static gradients. Tier and reduce-motion are **separate scopes** — a fast phone must still obey the setting. | FR-056 · 03 §7.3 |
| EC-106 | S3 | The approval reveal plays for a screen-reader user | The animation is `ExcludeSemantics`; a single announcement is posted: *"Your membership has been approved."* The reveal is never the only channel for the information — `APS` and `NTC` both carry it. | 02 §4.7 |
| EC-107 | S3 | An OEM skin replaces the system font | Irrelevant: all **four** faces ship with the app — Inter and Noto Naskh Arabic in the base APK, Gulzar and Noto Nastaliq Urdu in the on-demand asset pack — and `fontFamilyFallback` terminates at Noto Naskh Arabic. Urdu never depends on a system font. | research §E · 06 §9.1 |
| EC-108 | S3 | The device is rotated | Portrait-locked, except the gallery viewer (`GAV`) and the 3D Alam route. No layout in the app assumes landscape. | 02 §5.6 |
| EC-150 | S3 | The system font scale is set **below** 1.0 (0.85 on some OEM skins) | Type scales down for Latin chrome, but Nastaliq has a hard **18 sp floor** applied after the scaler — below that the joined script becomes unreadable rather than merely small. Enforced in `theme/tokens/type.dart`, not per-widget. | research §E · 06 |
| EC-109 | S2 | A Tier C device opens the 3D Alam route | The entry is visibly **disabled** with *"Not available on this device"* — consistent with the app's locked-but-visible philosophy. The WebView `<model-viewer>` costs 60–150 MB RAM and is Tier A only. | 07 §11 · 03 §7.2 |

---

## I. Donation

This screen exists inside a narrow, verified policy carve-out: Play excludes *tax-exempt donations*
from Play Billing, and Apple 3.2.2(iv) permits a free app to collect funds **outside** the app
(research §C). The engineering consequences are absolute and every one of them is a rejection risk if
broken: **static QR image plus copyable UPI ID only** — no payment SDK, no WebView checkout, no
`upi://pay` deep link, no prefilled amount, and the screen unlocks nothing.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-110 | S3 | The member has no UPI app installed | Nothing to detect and nothing to handle: **there is no deep link and no Pay button anywhere in the product**. The screen shows a static QR and a copyable UPI ID. Copy always works. | research §C · 02 §5.9 |
| EC-111 | S2 | The screen is opened offline and `qrRemoteUrl` has never been fetched | The **bundled asset** `config/donation.qrAssetPath` is the primary and always renders. The remote URL is an override used only once fetched and cached. There is never an empty box where the QR should be. | 02 §5.9 · research §H |
| EC-112 | S1 | The committee changes its UPI ID but nobody re-uploads the QR | `config/donation.upiId` text is the authoritative value on screen. When `qrRemoteUrl` is set but unreachable, the bundled asset renders under the caption *"Showing saved QR — please check the UPI ID above."* Changing the UPI ID is a **two-part release-checklist item**: config write **and** new QR upload. `ADD` states this on the form. | 02 §6.10 · 11-RELEASE-PLAYBOOK |
| EC-113 | S1 | The donation screen is viewed in Urdu (RTL) | The QR is wrapped in an explicit `Directionality(textDirection: TextDirection.ltr)`. **Mirroring a QR destroys it.** The UPI ID is LTR-isolated. Same treatment for the Alam, photographs and clocks. | research §E · 02 §0.2 |
| EC-114 | S2 | A member pays and expects a receipt from the app | The screen states plainly, in all three languages, that the app **cannot** confirm or receipt a payment, and gives the legal entity name, registration number, how funds are used, and the committee contact. There is no thank-you screen and no confirmation state — the app never learns that a payment happened, and a fake confirmation would be both dishonest and a compliance problem. | research §C · 02 §5.9 |
| EC-115 | S3 | A member wants to save or forward the QR | Use the share sheet — the user chooses "Save to Photos" themselves, which needs **zero permissions on both platforms**. `share_plus` requires `sharePositionOrigin`; a null or zero rect **crashes on iOS 26**. | research §H |
| EC-151 | S2 | A **pending** member taps Donate | `config/donation` is gated content — rules require `approved`. The tap opens `LFS`, not an error, and the sheet explains what the feature is. The Anjuman does not solicit money from people it has not yet admitted; this is a deliberate product position, not an oversight. | 02 §1.1, §4.6 · 05 §5 |
| EC-116 | S1 | An admin pastes a malformed or hostile string into `upiId` | Validated against `^[A-Za-z0-9.\-_]{2,256}@[A-Za-z]{2,64}$`, plus a confirm dialog that echoes the new value, plus an `AUDIT config.written` alert on `config/donation` specifically (threat T6). A wrong UPI ID sends the community's money to a stranger. | 05 §11 · 02 §6.10 |

---

## J. Security and abuse

Security Rules are the **only** real authorization boundary in this architecture, and the asset they
protect is every member's name, phone number, address and photograph — plus the fact of their
membership of a Shia organisation, which under GDPR Art. 9 *reveals religious belief*. That is why our
Art. 9(2)(d) posture depends on content staying behind an authenticated account, and why the
highest-value tests we write are rules-unit tests (research §I). Rules cannot count, cannot rate-limit
and cannot inspect a file's bytes — everything they cannot express lives in a callable or in App Check.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-117 | S1 | A new collection is added without a matching rule | The terminal `match /{document=**} { allow read, write: if false; }` denies it. A rules-unit test asserts that an **unknown path is denied for every actor** — that test is the regression guard for this entire class of bug. | 05 §5, §14 |
| EC-118 | S1 | An approved member scripts a read of the whole `committee` collection | Rules cannot express a rate limit. Controls: App Check enforcement, Firestore **Data Access** audit logs alerting on read spikes, and — decisively — the *members* directory is admin-only. `committee` holds public office-holder contacts by design; no member's personal number is readable by another member anywhere in the product. | 05 §11 · 04 §7.5 |
| EC-119 | S1 | A member requests another member's `users/{uid}` | Denied by rules: own document or admin only. Verified by explicit allow/deny pairs in the rules-unit-test matrix for all five actor classes. | 05 §5, §14 |
| EC-120 | S1 | A ≤ 2 MB non-image blob is uploaded with a spoofed `image/jpeg` content type | Accepted by rules (`contentType` is client-declared) into the uploader's **own** `profile_photos/{uid}/` prefix, readable only by them and admins. Magic-byte validation is deferred and recorded as residual risk. No other prefix is member-writable. | 05 §6, §15.3 |
| EC-121 | S1 | An admin is demoted, then calls `decideApplication` with their still-valid ID token | Every admin callable re-reads `roles/{caller}.admin` **from Firestore**, inside the transaction. Callables do **not** verify token revocation by default, so the claim alone is not an authorization decision. | 05 §3 · EC-004 code |
| EC-122 | S1 | Someone drives the callables from a script outside the app | `enforceAppCheck: true` on every callable (after the monitoring-mode rollout), plus per-IP registration limits (3/h) and per-email OTP limits. App Check enforcement is **not** automatic — it is an explicit option. | 05 §7, §9 · research §D |
| EC-123 | S2 | Sixty community members register from one mosque Wi-Fi on launch night | Firebase Auth caps account creation at **100/hour/IP**, and we cap registrations at 3/hour/IP. The app must surface this honestly: *"Too many sign-ups from this network. Please try again in an hour, or use mobile data."* (`E-RATE`). This is a predicted launch-day event, not a hypothetical — brief the committee. | 05 §9, §15.4 · research §D |
| EC-124 | S1 | An attacker brute-forces a 6-digit OTP | 5 attempts per code, 10-minute TTL, `sha256(code + PEPPER + emailLower)` compared with `timingSafeEqual`, 60 s resend cooldown, 5 resends per 24 h. `otp_verifications` is server-only in every rule, forever. | 05 §9 |
| EC-125 | S2 | A member typos someone else's address and OTP codes arrive at an innocent inbox | The email says *"If you did not request this, no action is needed"* and contains **no link that acts**. The typo'd account is unusable and is swept by EC-012. | 02 §7.3 · EC-012 |
| EC-126 | S1 | A member's phone is stolen while signed in | The member resets their password via `FPW`. `UNVERIFIED:` whether Firebase Auth revokes existing refresh tokens on a password reset — **verify against the Auth docs before relying on it**; if it does not, an admin must call the revocation path. Remote sign-out is otherwise not a Phase 1 feature; say so plainly rather than implying protection we do not have. | Open question Q8 |
| EC-127 | S2 | A repackaged APK or a rooted device | Play Integrity rejects the App Check token → `E-APPCHECK`: *"This device could not be verified. Reinstall from Google Play."* with a store link. Never a technical message. | 05 §7 · 02 §2.7 |
| EC-128 | S3 | A member screenshots gated content and shares it outside the community | **`FLAG_SECURE` is deliberately not set.** It would break the legitimate sharing of Noha lyrics and event details, which is a core purpose of the app. Our GDPR Art. 9(2)(d) posture rests on the *authentication* boundary, not on screenshot prevention. | research §G · 12-PRIVACY-COMPLIANCE |
| EC-152 | S1 | An **admin** account is compromised | Containment order from the breach runbook: demote the suspect admin (respecting I1 — promote a replacement first if only two exist), `revokeRefreshTokens`, rotate the mailer key and OTP pepper in Secret Manager, force App Check enforcement, then scope from the Data Access and Functions logs. Every `role.changed` event already alerts the technical lead on **every occurrence**, which is what makes this detectable at all. | 05 §10, §12 |
| EC-129 | S1 | A log line leaks personal data | Never logged: OTP codes, ID/App Check tokens, `address`, raw email (`sha256(emailLower)` instead), full `phoneE164` (last 4 digits only). A log is a copy of the data with weaker access control. | 05 §11 |

---

## K. Lifecycle and release

A shipped app cannot be recalled. Everything here is about the gap between the client on a member's
phone and the server the committee changes daily: a rule the old client cannot satisfy, a schema it
cannot parse, a config value that bricks it. The force-update gate is the escape hatch and is
therefore itself the most dangerous surface in the CMS — it **fails open** by design (FR-060), because
a bad config read must never brick an app that would otherwise have worked from cache.

| ID | Sev | Scenario | Required behaviour | Handled in |
|---|---|---|---|---|
| EC-130 | S1 | An old client cannot satisfy a new Security Rule | `FUG` compares `package_info_plus.version` to `config/app.minSupportedVersion` using **semver** ordering (`1.10.0 > 1.9.0` — string comparison fails this) at startup and on every resume, and replaces the whole navigator stack. Not dismissible: no back, no scrim, no close. | FR-058, FR-059 |
| EC-131 | S2 | `config/app` cannot be read (offline, rules error, first run) | The gate **fails open** and the app proceeds normally. A bad config read must never brick the app. This is the reason `config/app` is publicly readable. | FR-060 |
| EC-132 | S1 | An admin sets `minSupportedVersion` **higher than the version actually on the Play Store** | Every user is thrown into an unpassable gate. `ADB` refuses any value above the admin's own running build version, and requires the version string to be typed to confirm. This is the single most dangerous field in the CMS. | 02 §6.11 |
| EC-133 | S1 | A shipped client meets a document with `schemaVersion > kSupportedSchemaVersion` | Skip the document and log — never crash, never render a half-parsed document. Every `fromFirestore` tolerates unknown fields and defaults missing optionals. A breaking rename takes **three releases**: dual-write, backfill, drop. | 04 §10 |
| EC-134 | S2 | A Firebase regional outage | The app runs entirely from cache; listeners resume automatically. Callables fail with `E-NET`/`E-SRV` and a **Retry**. No screen shows a raw error, and no state machine advances on a failed call. | 02 §2.7 |
| EC-135 | S3 | The system locale changes while the app is running | `didChangeLocales` fires. If the member has ever chosen a language, `localePref` **overrides** the system locale and nothing changes. Only a member who never chose follows the system. | FR-020, FR-021 |
| EC-136 | S2 | The language is switched mid-screen, mid-form, mid-Noha | The locale provider rebuilds the subtree in place: no route push, no state loss. Text-field contents and scroll positions are preserved; validation messages re-render in the new language. The Noha reader keeps the reader's line — the Urdu⇄Roman toggle is a **cross-fade in place**, never a page swap. | 02 §2.1, §5.5 |
| EC-137 | S2 | Switching to Urdu flips the whole app to RTL mid-session | The `Directionality` flip is instantaneous and total. Everything on the do-not-mirror list — Alam, donation QR, photographs, media transport controls, checkmarks, clocks — is individually wrapped in an explicit LTR `Directionality`. Verified screen by screen in the RTL audit. | research §E · 09-QA-TEST-PLAN |
| EC-138 | S2 | `ur_Latn` reaches a date formatter | **CLDR has no `ur_Latn` data — `DateFormat('…','ur_Latn')` throws.** The `RemapLocale` shim maps `ur_Latn → en_IN` for Material, Cupertino and `intl`; a custom `WidgetsLocalizations` delegate returning LTR is registered **before** `GlobalWidgetsLocalizations.delegate`. | research §E · 03 §10 |
| EC-139 | S2 | Android auto-backup restores an authenticated state onto a different device | `android:allowBackup="false"`. The trade-off — a reinstalling member must sign in again and re-sees onboarding — is accepted deliberately: restoring credentials to another handset is the worse outcome. | `android/app/src/main/AndroidManifest.xml` · Open question Q9 |
| EC-140 | S3 | The app is uninstalled and reinstalled | `shared_preferences` is gone, so onboarding replays and the approval reveal may replay once (it is keyed per install). Sign-in restores everything authoritative from `users/{uid}`. Acceptable and, for the reveal, arguably correct. | EC-014 |
| EC-141 | S2 | A staged rollout is halted and some members stay on the newer version | Every schema change must be backward compatible in the same direction (04 §10), so an older *and* a newer client can read the same documents throughout a partial rollout. `minSupportedVersion` is raised only after the rollout completes. | 04 §10 · 11-RELEASE-PLAYBOOK |
| EC-142 | S1 | An obfuscated release crashes and `build/symbols/` was not archived | The crash report is unreadable **forever**. Archiving `build/symbols/$VERSION` is a release gate, not a nicety — the release is not done until the symbols are stored. Equally: always smoke-test the release AAB on a real device, because R8 breaks plugins that debug builds never reveal. | research §J · 11-RELEASE-PLAYBOOK |
| EC-153 | S1 | A `dev`-flavour build is shipped, or a `prod` build points at the `dev` Firebase project | `bootstrap` asserts that `Firebase.app().options.projectId` matches the flavour's expected project and **halts with a full-screen developer error** in dev, or refuses to start in a release build with the wrong pairing. Flavours map 1:1 to Firebase projects; a mix-up writes real members into a throwaway database. | 03 §8 · `core/env/env.dart` |
| EC-143 | S1 | A store reviewer signs in and hits the pending wall, a rate limit, or an OTP they cannot receive | A permanent reviewer account exists with `status: 'approved'` and `emailVerified: true`, exempt from OTP because it never re-registers, plus a second **pending** account so the reviewer can see the tiered model working as designed. Both are documented in App Review Information and Play's Sign-in details, with a written explanation of the approval gate so tiering is not reported as a broken app. | research §C · 11-RELEASE-PLAYBOOK |

---

## Coverage, gating and how this register is used

| Category | Cases | Where the coverage is proven |
|---|---|---|
| A · Membership lifecycle | 16 | Functions unit tests (emulator) + the Day 6 E2E: register → OTP → pending → approve → reject → re-apply |
| B · Admin and authorization | 14 | Functions unit tests for I1–I6 + rules-unit tests for the five actor classes (`05 §14`) |
| C · Identity | 12 | Pure-Dart unit tests on `normalisePhoneE164` (one case per row) + transaction tests on the sentinels |
| D · Content | 17 | Widget and golden tests at 1.0×/2.0× in all three locales + the pseudo-locale build |
| E · Time and calendar | 15 | Pure-Dart unit tests on `localDayKey` and the Hijri resolver, with `hijridate` as the oracle |
| F · Network and offline | 14 | Integration tests with the emulator offline + manual airplane-mode passes on a real device |
| G · Notifications | 15 | Manual matrix on two physical devices: foreground / background / terminated × each `type` |
| H · Accessibility and devices | 13 | The Day 6 accessibility pass: two sub-₹10,000 handsets, 200 % scale, TalkBack, reduce-motion |
| I · Donation | 8 | Manual, plus the store reviewer notes that cite the policy carve-out |
| J · Security and abuse | 14 | `@firebase/rules-unit-testing` allow/deny pairs — **deployment is gated on these passing** |
| K · Lifecycle and release | 15 | Release rehearsal on a signed AAB installed on a real device before every submission |

**Gates.** No feature is `done` until the rows for its category are satisfied (`15-AI-EXECUTION-CONTRACT.md`
§5). No `firestore.rules` or `storage.rules` change merges without its matching rules-unit test in the
same commit. No release ships with an unresolved **S1** row.

**Amending this register.** New case → next free ID, appended to its category table, with the same five
columns filled. A case proven wrong → amend the *Required behaviour* cell and note the change in
`CHANGELOG.md`; never delete a row and never reuse an ID, because tests and commit messages cite them.

---

## Open questions

Each carries a recommendation. None may be resolved silently in code — resolve it here, then implement.

| # | Question | Recommendation |
|---|---|---|
| **Q1** | **The bundled seed filename conflicted across documents** (`02-SPECIFICATION.md` FR-038 said `assets/seed/seed.json`; `03-ARCHITECTURE.md` §2 said `assets/seed/seed_v1.json`). | **Closed.** The filename is **`assets/seed/seed_v1.json`** — the version suffix lets a future seed ship alongside the old one during a staged rollout and lets a stale seed be detected. FR-038 has been corrected. |
| **Q2** | **Storage path for profile photos conflicted** — `04-DATA-MODEL.md` §11 named the cascade prefix `users/{uid}/**` while `05-SECURITY.md` §6 defined the rule at `profile_photos/{userId}/`. | **Closed.** `storage.rules` is the enforceable artefact and wins: the prefix is **`profile_photos/{uid}/avatar_{millis}.jpg`** — one segment after the uid, so it matches the single-segment `{fileName}` wildcard. `04` §2 and §11 and `02` FR-541 have been corrected; the earlier path matched no rule at all, so every avatar upload was denied *and* `deleteAccount` would have erased nothing. |
| **Q3** | **Deceased members and a memorial listing.** EC-008 hides them from `ADM` by default; whether the community wants a visible memorial section is a committee decision, not an engineering one. | Phase 1: record `deceased` and suppress outbound messaging only. Ask the committee before building any memorial UI — this is an area where guessing is not acceptable (contract §7). |
| **Q4** | **Where does the orphan-Auth-account sweep live?** No Function on the approved list owns it (EC-012). | **Closed.** Folded into the renamed **`scheduledJanitor`** — the only janitor we have, whose whole remit (FCM tokens, expired `otp_verifications`, orphan Auth users, `applications` history trim) is now recorded in `04-DATA-MODEL.md` §11. No new Function was added. |
| **Q5** | **Self-service email change** is excluded from Phase 1 (EC-033). | Phase 2 `changeEmail` callable: new address → OTP to the new address → re-key `emailIndex` and update Auth in one transaction. Requires an ADR and an addition to the approved-Functions list. |
| **Q6** | **`scheduledEventReminders` catch-up window** (EC-066) amends FR-370's ±7.5 minutes to a 75-minute forward window plus a `reminderSentAt` marker. | Adopt it and write it into `02-SPECIFICATION.md` §7.4 in the same commit. Without a catch-up, one missed cron slot silently drops every reminder in that window. |
| **Q7** | **`UNVERIFIED:` per-node locale for TalkBack** on mixed-script screens (EC-100). | Test on a real device with TalkBack in Urdu during the Day 6 accessibility pass, and write the result into `16-RESEARCH-FINDINGS.md` §E. The app-wide `MaterialApp.locale` is the known-good fallback. |
| **Q8** | **`UNVERIFIED:` whether Firebase Auth revokes refresh tokens on a password reset** (EC-126). | Verify against the Auth documentation before the security review. If it does not, add an explicit admin-initiated revocation path and say clearly in the UI what a password reset does and does not do. |
| **Q9** | **`android:allowBackup="false"`** (EC-139) costs returning members their onboarding flag. | Ship with backup disabled. Revisit with `dataExtractionRules` only if reinstall friction is reported by testers during the 14-day closed test. |
| **Q10** | **The 6-per-day push cap** (EC-092) has no admin-visible counter, so an admin cannot tell that a broadcast was deferred. | Phase 1: log it and surface the deferred count in the `ADX` send confirmation. Phase 2: a proper send-queue view. Never drop a message silently. |
