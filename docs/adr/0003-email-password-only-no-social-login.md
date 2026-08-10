# ADR-0003 — Email and password only; no social login

> Governs the authentication providers enabled on the Firebase project and, by consequence, whether
> Sign in with Apple is mandatory for the iOS build. Binds `docs/02-SPECIFICATION.md` (register /
> login / verify screens), the `submitRegistration` / `verifyOtp` / `resendOtp` Functions, and the
> Firebase Auth provider configuration.

**Status:** Accepted — 2026-08-10
**Deciders:** Client (confirmed), lead engineer
**Related:** ADR-0004 (own mailer), ADR-0001 (registration is the application)

## Context

Apple **Guideline 4.8** requires Sign in with Apple in any app that offers a third-party or social
login. The guideline's own exception is explicit: *"Your app **exclusively** uses your company's own
account setup and sign-in systems."* Adding a single Google Sign-In button therefore obliges us to
build, test and maintain Sign in with Apple, including Apple's private-relay addresses.

Private relay is not a cosmetic problem here. **Registration is the membership application**
(ADR-0001): a committee admin reads the applicant's name, email, phone and address and decides
whether this is a member of the Anjuman. An opaque `…@privaterelay.appleid.com` address that the
admin cannot recognise, cannot contact outside the app, and that breaks if the user later disables
forwarding, degrades the one workflow the whole product depends on.

We also do not use Firebase Auth's built-in verification email. Email delivery from
`firebaseapp.com` lands in spam in India far more often than a DKIM-signed subdomain (research §D),
so verification runs through our own OTP: `submitRegistration` writes
`otp_verifications/{email}: {hash, expiresAt, attempts, lastSentAt}` (server-only, no client access)
and `verifyOtp` sets `emailVerified` server-side on success.

## Decision

**Email/password is the only enabled provider in Firebase Auth for Phase 1.** No Google, no Facebook,
no phone-number sign-in, no anonymous auth, no Sign in with Apple.

- Email is normalised to lower case and reserved through the `emailIndex/{emailLower} → {uid}`
  sentinel; phone through `phoneIndex/{e164} → {uid}`.
- Password reset uses Firebase Auth's own flow (the one transactional email we do **not** own).
- SMS OTP is excluded outright: India's DLT/TRAI registration regime makes it a legal and operational
  project of its own (research §D).
- The App Store Connect submission states, in reviewer notes, that the app uses only the
  organisation's own sign-in system and therefore falls under the Guideline 4.8 exception.

## Consequences

**Positive**

- Sign in with Apple is **not required**, removing an entire iOS-only auth implementation, its
  private-relay edge cases, and its test matrix from a 6–7 day build.
- One identity, one recovery path, one deletion path. `deleteAccount`'s cascade has no federated
  credential to unlink.
- Every applicant reaches the admin with a real, human-readable email address the committee can
  recognise and reply to.
- No third-party identity provider means no additional entry in the DPDP notice's itemised list and
  no extra recipient of member data.

**Negative — what this costs**

- **Registration friction is higher.** No one-tap signup. For an older membership this is the single
  most likely point of abandonment; the register screen's copy, error states and Roman-Urdu labels
  carry more weight than any other screen in the app.
- **Passwords must be remembered or reset**, and reset is email-only. A member who has lost access to
  their email address has no self-service recovery — the fallback is a committee admin contacting
  them, which is a documented support procedure, not a feature.
- **Firebase Auth quota exposure.** Password reset is capped at **10,000/day on Blaze** (150/day on
  Spark), and **account creation is rate-limited to 100/hour per IP**. A registration drive where the
  whole community signs up on one imambargah Wi-Fi **will** hit that ceiling. The register screen must
  detect the quota error specifically and show "too many registrations from this network, please try
  again shortly" in all three locales — not a generic failure.
- Deliverability is now partly ours to defend: our OTP goes through our own mailer (ADR-0004), but
  password-reset mail still originates from Firebase's sender and may land in spam. The verify screen
  must tell the member to check spam, and `resendOtp` must be discoverable.
- Adding Google Sign-In later is not a small change — it triggers Sign in with Apple, a new Data
  Safety declaration, and a privacy-notice revision. It is a Phase 2 decision with its own ADR.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Google Sign-In + Sign in with Apple | Doubles the auth surface in a 6–7 day build and puts Apple private-relay addresses into a membership register that a human admin must act on. |
| Phone-number (SMS) auth as primary | India's DLT/TRAI sender registration is a multi-week regulatory task; SMS also costs per message forever, for a body funded by donations. |
| Firebase Auth's built-in email verification link | Deliverability from `firebaseapp.com` is materially worse in India, and a link-based flow cannot be resumed inside the app the way a 6-digit code can. Our OTP also gives us `attempts` and `lastSentAt` for abuse control. |
| Magic link (passwordless email) | Same deliverability exposure, plus link-handling now depends on App Links / Universal Links, which we already had to rebuild after Dynamic Links shut down (research §D). One fragile dependency too many for the primary sign-in path. |
| Anonymous auth with later upgrade | Tier 1 access is keyed on `email_verified` (ADR-0001); an anonymous account can never satisfy it, and anonymous UIDs pollute `users/**` and the deletion cascade. |
