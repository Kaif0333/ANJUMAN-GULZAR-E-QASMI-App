# ADR-0006 — A `/roles/{uid}` mirror alongside custom claims

> Governs how authorization state (`approved`, `admin`) reaches Security Rules and the client, and how
> a decision takes effect immediately rather than up to an hour later. Binds `decideApplication`,
> `setAdminRole`, `firestore.rules`, `storage.rules`, and the `refreshTime` listener in
> `lib/features/auth/`.

**Status:** Accepted — 2026-08-10
**Deciders:** Lead engineer
**Related:** ADR-0001 (the tiers this authorises), `docs/16-RESEARCH-FINDINGS.md` §D, plan constraint C7

## Context

Custom claims are the correct place for authorization: they ride in the ID token, Security Rules read
them for free, and they cannot be forged. But **claims reach a client only on a new sign-in, on
automatic token refresh (ID tokens live one hour), or on an explicit `getIdToken(true)`**.

That is fatal for this product's central moment. An admin taps **Approve**, telephones the member —
"you're in" — and the member stares at a locked app for up to sixty minutes. The approval reveal, the
single cinematic beat the app permits itself, would fire an hour after the news arrived by phone.
Two further constraints shape the answer: the claim payload is capped at **1000 bytes** and is for
access control only, and **authorization must never read a client-writable field** —
`users/{uid}.status` is a member-facing document and can never be the rules predicate.

## Decision

Authorization is written in **three places, in one server-side batch, in a fixed order**, and read in
**two**. Write path (`decideApplication`, `setAdminRole`, both Functions v2, Admin SDK):

1. `users/{uid}.status = 'approved' | 'rejected'` and `role` — the **member-facing** record, the only
   one the UI displays.
2. `roles/{uid} = { admin: bool, approved: bool }` — the **rules mirror**, in the same batch as step 1.
3. `auth.setCustomUserClaims(uid, { approved, admin })` — the **fast path**, free to read in rules.
4. `users/{uid}/private/meta.refreshTime = serverTimestamp()` — written **last**, on purpose: it is the
   signal, and it must not fire before the state it announces exists.

**Read path** — every gated rule takes the claim first and falls back to the mirror:

```
function mirror(f) { return get(/databases/$(database)/documents/roles/$(request.auth.uid)).data[f] == true; }
function t2() { return verified() && (request.auth.token.approved == true || mirror('approved')); }
function t3() { return verified() && (request.auth.token.admin    == true || mirror('admin')); }
```

`roles/{uid}` is **`allow read, write: if false`** for every client — rules-internal `get()` is not
subject to rules and the Admin SDK bypasses them, so nothing legitimate is blocked and nothing
illegitimate can touch the document.

**Client path** — a `snapshots()` listener on `users/{uid}/private/meta` calls `getIdToken(true)` then
`currentUser.reload()` when `refreshTime` advances (`docs/03-ARCHITECTURE.md` §5). Client-side
`isAdmin` comes from the **ID-token claim only**, never `users/{uid}.role`, and decides only what is
*drawn*.

## Consequences

**Positive**

- Approval is effective **immediately**: the mirror authorises the very next request even if the
  member's token is 59 minutes old, and the forced refresh brings the claim down in a second or two so
  subsequent requests take the free path. The approval reveal plays at the moment the admin acts.
- Demotion is equally immediate — a removed admin loses `/admin/**` on the next request, not an hour later; for a security boundary that matters more than promotion does. And authorization never reads a client-writable field.

**Negative — what this costs**

- **`get()` in Security Rules is a billed document read**, on every gated request from a client whose
  token has not yet refreshed. The `||` short-circuits once the claim lands and Firestore caches the
  lookup within a single rule evaluation, so the cost is bounded — but not zero, and it is why the
  claim is written *as well as* the mirror rather than instead of it.
- **The same truth lives in three documents.** A partial write is the worst failure mode in the
  system: `users.status = approved` with no mirror and no claim leaves a member told they are approved
  and denied by rules. Mitigations, all mandatory: steps 1–2 in one `WriteBatch`, step 4 strictly
  last, the Function idempotent on re-invocation, and `applications/{uid}.history[]` recording every
  transition so a stuck account can be diagnosed and replayed.
- **The rules-unit matrix must cover the transition**, not just the end states: claim+mirror, mirror-only (the window this ADR exists for), claim-only (a partially rolled-back decision). In `docs/09-QA-TEST-PLAN.md`; gates deployment.
- One extra collection with no client access at all, easy for a future agent to mistake for dead code
  — hence its entry in `docs/04-DATA-MODEL.md` referencing this ADR. And the `refreshTime` listener is
  a permanent extra (single-document, cheap) `snapshots()` that must not be forgotten in the deletion
  cascade.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Custom claims alone | Up to a one-hour delay between the admin's decision and the member's access. Unacceptable for the product's defining moment, and equally unacceptable for admin demotion. |
| `/roles/{uid}` mirror alone, no claims | Every single gated read pays a billed `get()` forever, and the client has no trustworthy `isAdmin` for drawing the admin entry point. Claims exist precisely to make the hot path free. |
| Rules read `users/{uid}.status` directly | `users/{uid}` is written by the member (profile edits). Authorizing from a client-writable field is a privilege-escalation hole; forbidden by `docs/15-AI-EXECUTION-CONTRACT.md` §6. |
| Client polls `getIdToken(true)` on a timer, or stores richer data in the claim | Polling is wasteful and still cannot make Rules authorise before the token arrives — the mirror is what makes the request succeed. The claim payload is capped at 1000 bytes and is documented as access control, not data storage. |
| Force sign-out on decision, so the member signs back in with a fresh token | Hostile: the member is ejected at the exact moment they are welcomed, and the approval reveal cannot play across an auth boundary. |
