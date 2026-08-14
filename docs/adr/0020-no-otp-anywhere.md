# ADR-0020 — No OTP anywhere; sign-in is email and password

- **Status:** Accepted
- **Date:** 2026-08-14
- **Decider:** the client, directly — *"No need of OTP entirely. No OTP system in our app."*
- **Supersedes:** ADR-0019 in full (which had moved the code from registration to login)
- **Amends:** `05-SECURITY.md` §3 tier table and §5/§6 rules; `02-SPECIFICATION.md` §1 OTP screens;
  the `otpPending` state in `03-ARCHITECTURE.md` §5

## Context

ADR-0019 moved the email code from registration to login. Reviewing that, the client removed it
entirely. The reasoning behind 0019 still stands and now applies to the whole system: **the
committee's approval is the real gate**, and it is a human who very likely knows the applicant
personally. A code proves control of a mailbox, which is not what this organisation needs proved.

## The consequence that had to be fixed, not just noted

Every tier in the Security Rules was predicated on `email_verified == true`:

```
function t1() { return verified(); }                       // Nohas + Gallery
function t2() { return verified() && (approved …); }
function t3() { return verified() && (admin …); }
```

With no verification step of any kind, `email_verified` is **false on every account, forever**.
Deleting the OTP code alone would have left these predicates in place and **locked the entire
product** — no member, not even an admin, could read anything. The app would have shipped bricked,
and it would have looked like a rules bug rather than a consequence of the product decision.

So the tiers now gate on being signed in:

```
function t1() { return signedIn(); }
function t2() { return signedIn() && (approved …); }
function t3() { return signedIn() && (admin …); }
```

## What this does and does not weaken

**Tiers 2 and 3 are unchanged in strength.** `approved` and `admin` are set only by
`decideApplication` and `setAdminRole` — Cloud Functions, behind admin authorization, with the
invariants in 05 §10. Everything sensitive (events, announcements, the committee directory with its
phone numbers, donation details, the member records) still requires a human committee decision.

**Tier 1 is weakened, and this is the real cost.** Nohas and the Gallery are now readable by anyone
who can create an account, and an account can be created with any email address, including one the
registrant does not control. Previously they had to at least prove they could read that mailbox.

Why this is acceptable here, stated so nobody has to re-derive it:

- Tier 1 is the *deliberately open* content tier (ADR-0001). It is devotional poetry and community
  photographs the organisation wants read.
- Content still sits behind an authenticated account in every case, which is what preserves the
  GDPR Art. 9(2)(d) position in `12 §10` — that argument turns on members-only, not on
  verified-email.
- The alternative — verified emails — was never load-bearing for anything sensitive.

**Two smaller consequences, worth being explicit about:**

1. **Approval notices can go to the wrong mailbox.** If an applicant mistypes their email, the
   "you're approved" mail reaches a stranger. Mitigation is procedural and already in the admin
   guide: the committee rings applicants before approving (14 §4.3). Worth a line in the admin
   training.
2. **Registration rate limiting matters more.** There is no code slowing bulk account creation.
   App Check plus a per-IP cap on `submitRegistration` carries that load now.

**Password reset is unaffected** — it is Firebase's own emailed link and still proves mailbox
control at the moment it matters.

## Consequences for the build

- `functions/src/login_otp.ts` deleted; `requestLoginCode`, `verifyLoginCode` and
  `revokeTrustedDevice` no longer exist. No trusted-device store, no device secrets.
- `otp_verifications/**` is now dead in the data model; the rules keep denying it, which costs
  nothing and stays correct if it is ever revived.
- `AuthRepository.resolveState` no longer branches on `emailVerified` — doing so would have
  stranded every member on a verification screen with no way to satisfy it.
- **Brevo is no longer required for sign-in.** It remains wanted for approval and rejection
  notices, which are ordinary transactional mail, so it is a nice-to-have rather than a launch
  blocker.

## Alternatives rejected

- **Keeping `email_verified` and auto-setting it server-side on registration.** This would have
  preserved the rules unchanged, but a claim asserting "verified" for an unverified address is a
  lie told to our own authorization layer. Anyone reading the rules later would draw a false
  conclusion about who can reach tier 1. If the guarantee is gone, the predicate should say so.
- **Firebase's built-in verification link.** Rejected by the client as still being a verification
  step.
