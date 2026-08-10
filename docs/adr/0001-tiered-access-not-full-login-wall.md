# ADR-0001 — Tiered access, not a full login wall

> Governs who may read what **before** an admin has decided on a membership application. Binds the
> `go_router` redirect guard, `firestore.rules`, `storage.rules`, the bottom-nav shell and every gated
> feature's locked state. Implemented in `docs/03-ARCHITECTURE.md` §6, `docs/05-SECURITY.md` §t1/t2/t3,
> `docs/02-SPECIFICATION.md` (pending-state screens).

**Status:** Accepted — 2026-08-10
**Deciders:** Client (decision #1, confirmed), lead engineer
**Related:** ADR-0006 (immediate effect of approval), ADR-0003 (account is email/password)

## Context

Registration **is** the membership application: a person registers, verifies their email by OTP, and
then waits for a committee admin to approve or reject. Approval is a human act by volunteers — the
realistic latency is hours to days, and it is not something engineering can shorten.

Three forces meet at that waiting period:

1. **Retention.** The state a new member spends their first days in decides whether the app survives
   on their phone. A holding screen with a spinner is an uninstall.
2. **GDPR Art. 9(2)(d)** (research §G). Membership of a Shia organisation *reveals* religious belief.
   The not-for-profit exemption holds only while processing relates to members and **data is not
   disclosed outside the body without consent**. Anything readable by the anonymous public breaks it —
   in particular gallery photographs of identifiable members and the committee directory with phone
   numbers.
3. **Store review** (research §C). Play (*App content → Sign-in details*) and Apple (Guideline 2.1)
   both require reusable, never-expiring, location-independent credentials. A reviewer who sees only a
   wall reports the app as broken.

## Decision

Four access tiers, enforced server-side in Security Rules and mirrored — never *replaced* — by the
router guard.

| Phase | Sees |
|---|---|
| `unauthenticated` | onboarding, language chooser, login, register, `/legal/**` |
| `otpPending` | `/register/verify` only |
| `applicationPending` **or** `rejected` | the **real app shell**: `nohas/**`, `nohaBodies/**`, `gallery_albums/**` + `items` fully live (search, read, favourite, offline); plus `/videos`, `/search` (reduced scope), `/notifications`, `/profile`, `/status`, `/more`, `/settings`, `/settings/delete-account`, `/about`, `/legal/**` |
| `approved` | everything above plus `events`, `announcements`, `committee`, `config/donation`, `config/calendar` |
| `approved` + `admin` claim | plus `/admin/**` |

The rules predicate for tier 1 is `verified()` — `request.auth != null &&
request.auth.token.email_verified == true` — **not** `approved`. Tier 2 is `t2()` (`docs/05-SECURITY.md`).
Storage mirrors it exactly: `/gallery/**` readable by any verified account, everything else tier 2.

Locked destinations stay **visible** in the navigation with a lock glyph. Tapping one opens a
respectful bottom sheet (what the feature is, that the application is pending, the submission date) —
never an error, never a dead end. Rejection shows the admin's remark and a **Re-apply** path.

## Consequences

**Positive**

- The install is worth keeping on day one: the Noha Library and Gallery alone justify it.
- The Art. 9(2)(d) condition is satisfied — nothing is readable without an authenticated account, and
  member PII (`users/**`, `committee` phone numbers) stays behind `approved`.
- Store review works with a *pending* demo account plus a pre-approved one (research §C), so the
  reviewer can evaluate real content and understand the gate rather than filing it as a bug.
- A rejected member is not expelled from the product; they keep tier 1 while they re-apply.

**Negative — what this costs**

- **Two authorization tiers everywhere.** Every collection, every Storage prefix and every rules unit
  test doubles: allow/deny pairs for unauthenticated, verified-pending, rejected, approved, admin.
  This is the largest single line item in `docs/09-QA-TEST-PLAN.md`.
- **Every gated feature ships twice** — its real screen and its locked nav entry + sheet copy, in
  three locales. Design and translation surface grows by roughly one sheet per feature.
- **A hostile signup gets the whole Noha corpus and gallery** after only an email OTP. Accepted: the
  content is devotional and is recited publicly; the defences are App Check (Play Integrity),
  `resendOtp` rate limiting and `limit()` on every listener — not access control.
- The guard has to be correct in **two** places (rules and router) and they can drift. Mitigation:
  the router guard is treated as UI convenience only; `docs/15-AI-EXECUTION-CONTRACT.md` §6 forbids
  treating a client check as a boundary, and the rules tests are the gate on deployment.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Fully public browsing, account only for gated features | Breaks the Art. 9(2)(d) condition — gallery photos of identifiable members would be disclosed outside the body. Also removes the only reason to register. |
| Hard wall until `approved` (the conventional design) | The member's first days are a dead end; uninstall before the admin ever opens the portal. Store reviewers see nothing reviewable. |
| Firebase **anonymous auth** guest mode | Tier 1's predicate is `email_verified`, which an anonymous account can never satisfy; anonymous UIDs would also pollute `users/**` and the `deleteAccount` cascade. |
| Time-limited trial (7 days of full access) | Arbitrary, and it punishes the member for the committee's response time. Nothing in the product depends on urgency. |
| Auto-approve, admin revokes later | Inverts the client's membership model; a religious membership register is not self-service, and it would put unvetted people in the committee directory's audience. |
