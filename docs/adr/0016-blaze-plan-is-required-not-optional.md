# ADR-0016 — The Blaze plan is a requirement, not a cost preference

> Governs which Firebase billing plan the `dev` and `prod` projects run on, and therefore whether
> Cloud Functions and Cloud Storage exist at all. Binds every server-side flow in the app.

**Status:** Accepted — 2026-08-10
**Deciders:** Client (asked to run on Spark), lead engineer
**Related:** ADR-0004 (own mailer Function), ADR-0006 (`roles/` mirror written by a Function),
`docs/16-RESEARCH-FINDINGS.md` A7, A7b, A7c

## Context

The client asked whether Phase 1 could run on the **Spark (no-cost) plan** for now, upgrading later.
The motivation is sound — avoid putting a card against a community organisation's project before
there is anything to bill.

Verified against Firebase's pricing page on 2026-08-10:

| Product | Spark | Notes |
|---|---|---|
| **Cloud Functions** | **Not available** | The pricing page lists Cloud Functions as *"Not applicable"* under Spark. The no-cost 2M invocations/month allowance exists **only on Blaze**. |
| **Cloud Storage** | **Not available for new buckets** | Since **3 Feb 2026** Firebase follows standard GCS rules: creating or maintaining a bucket requires a linked billing account regardless of usage. Only pre-existing *legacy* buckets keep the old 5 GB Spark allowance. |
| Cloud Firestore | Available | 1 GiB, 50K reads/day, 20K writes/day |
| Authentication | Available | password reset 150/day on Spark vs 10,000/day on Blaze |
| Cloud Messaging | Available | free on both plans, no usage cap |

This is decisive rather than inconvenient, because the architecture is server-authoritative by
design (ADR-0006, and `05-SECURITY.md` §2 boundary B). On Spark the following do not exist:

- `submitRegistration`, `verifyOtp`, `resendOtp` — **no registration and no OTP**, so no member can
  create an account at all;
- `decideApplication`, `setAdminRole` — **no admin approval**, which is the product's central flow;
- `sendMail` — no OTP, approval or rejection email (ADR-0004);
- every FCM publish trigger and the scheduled reminder sweep — **no notifications**;
- `deleteAccount` — **no account deletion**, which Play has required as an in-app path since
  15 Apr 2024 (research A3). The app would be **ineligible for the Play Store**.
- Cloud Storage — no gallery photographs, no album items, no member avatars. The Gallery is one of
  only two features a pending member can use, so tier 1 loses half its value.

What remains on Spark is a read-only Firestore app with no way to sign up, no way to be approved,
no photographs and no notifications. That is not a reduced Phase 1; it is a different product.

**The premise the question rests on is also worth correcting.** Blaze is not "the paid plan" — it is
the same no-cost allowances plus a card on file, billed only on overage. Blaze *includes* 2M function
invocations/month, the same 50K/20K Firestore quotas, 5 GB Storage and unlimited FCM. Spark is
therefore not a cheaper Blaze; for this app it is a **non-functional** Blaze.

## Decision

**Both Firebase projects (`agq-dev`, `agq-prod`) run on the Blaze plan from day one.**

Cost is controlled by engineering, not by plan choice:

1. **Cloud Billing budget alerts at $5 and $20** on both projects before the first deploy. Firebase
   has no hard spend cap, so alerts are the only early-warning mechanism (research §D).
2. **App Check** on Firestore, Storage and every callable — the single largest defence against
   scripted cost inflation (threat T7, `05-SECURITY.md` §1.2).
3. **Every `snapshots()` carries a `limit()`.** An unbounded live listener on a growing collection is
   the classic runaway read bill.
4. **Images compressed client-side before upload** (≤ 300 KB avatars, ≤ 1600 px content) and served
   from derivatives, never at full resolution.
5. Firestore **offline persistence** with deliberate cache warming, so repeat views cost nothing.

Realistic steady-state cost at 1,000–5,000 members: **₹0–₹400/month, most likely ₹0** — the app's
traffic sits inside the free allowances that Blaze retains.

## Consequences

**Accepted:** a payment instrument must be attached to the Google Cloud billing account before
development can proceed past the client-only scaffold. This is now a **Day 0 blocker**, on the same
critical path as the Play Console account, and is recorded as such in `docs/08-ROADMAP.md`.

**Accepted:** a misconfiguration can in principle produce a bill. Mitigated by the five controls
above; the budget alerts fire long before any amount that would matter to the organisation.

**Rejected — "start on Spark, upgrade when needed":** there is no such path. Development cannot
begin on the server tier without Blaze, so the upgrade would have to happen before day one anyway;
choosing Spark first only delays the same step while making every intermediate build untestable.

**Rejected — "restructure to avoid Cloud Functions":** admin approval requires setting a custom
claim, which requires the Admin SDK. Moving that to a trusted client would mean an admin's device
holding credentials that can grant approval — precisely threat T4. Security prohibition #5 forbids
weakening the boundary to fit an infrastructure constraint.

**Follow-up:** if the organisation is unwilling to attach a card at all, the decision to reopen is
the client's, and the honest consequence is that Phase 1 as specified cannot ship. That conversation
should happen before Day 1, not after the build.
