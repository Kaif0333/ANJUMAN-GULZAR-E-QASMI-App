# ADR-0019 — The email code moves from registration to login, with trusted devices

- **Status:** Accepted
- **Date:** 2026-08-14
- **Decider:** the client, directly
- **Supersedes:** `02-SPECIFICATION.md` §1 registration OTP step; the `otpPending` position in the
  auth state machine (`03-ARCHITECTURE.md` §5); the OTP threat row T3 is re-scoped, not removed

## Context

The specification put a 6-digit email code at **registration**: register → code → verified → the
application goes to the committee. Reviewing this, the client made a different judgement:

> *"No need OTP and all for sign-in or registration because it's an admin approval base — admin
> approval is more secured than OTP. And for login let's keep OTP because there is no admin here to
> verify and [it] can cause security reasons if someone else uses others account. So let's keep
> login here and remember me button so that multiple OTP does not require."*

The reasoning is sound and worth stating plainly, because it is better than the spec's:

- **At registration, a code proves almost nothing.** It proves the person controls that mailbox. It
  does not prove they are a member of the community — and a human committee member reading the
  application, who very likely knows the applicant personally, is a far stronger gate. The code was
  security theatre in front of a stronger check.
- **At login, a code proves the thing that actually matters.** Once an account is approved it can
  read members-only content, so the risk is a stolen or shared password. That is precisely where a
  second factor earns its friction.

## Decision

**No email code at registration. An email code at login, with a remember-this-device option.**

| Step | Behaviour |
|---|---|
| Register | Name, email, password, phone, address, year of birth, 18+ declaration. Account created, application filed. **No code.** The member is told the committee will review it. |
| Login, new device | Email + password → 6-digit code emailed → entered → session established. |
| Login, remembered device | Email + password → straight in. No code. |
| SMS / phone OTP | **Never.** Phone is stored for the committee to contact members; it is not an auth factor. |

**Email verification is achieved by the first successful login code.** The rules' tier-1 predicate is
`email_verified == true` (05 §5), so it still gates all content — the moment simply moves. A member
who registers and never completes a login has an application on file and no access, which is the
correct outcome.

**Trusted devices.** Completing a code with *remember me* ticked records a device under
`users/{uid}/trustedDevices/{deviceId}` with a server-generated secret, a creation time and a
last-seen time. Presenting a valid, unexpired record skips the code. Records expire after **90 days**
and are wiped by `deleteAccount` and on any password change. A member can see and revoke them in
Settings — a device list nobody can revoke is worse than no device list.

## Consequences

**Better.** Registration loses a step, which matters most for the older members this app is built
for. The second factor now sits where the asset is. No SMS means no per-message cost, no telecom
delivery failures, and nothing to abuse by SMS-pumping — an attack the spec's design was exposed to
and this one simply does not have.

**Worse, honestly.** A registration with no code lets someone file an application using an email
address they do not control. The committee absorbs that: they already ring applicants before
approving (14 §4.3), and an application is worthless without approval. Rate limiting on registration
therefore matters more than it did, since there is no code slowing down bulk submissions.

**Re-scoped, not removed.** Threat T3 (OTP attacker) now applies to the login code: still 6 digits,
hashed at rest, 5 attempts, 10-minute expiry, 60-second resend cooldown, per-email and per-IP caps.
Trusted-device records are a new asset and are covered by the same account-takeover threat.

## Alternatives rejected

- **Code on every login, no remember-me.** The client rejected it and they are right: members open
  this app during majalis season, at night, one-handed, often on poor signal. A code every time
  would train them to resent it.
- **Firebase's built-in verification link.** Zero setup, but it sends a Google-addressed email
  containing a link rather than a code from the Anjuman, and the app's screens are built for a code.
  The client chose to create a Brevo account instead.
