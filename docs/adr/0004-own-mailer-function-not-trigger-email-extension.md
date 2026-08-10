# ADR-0004 — Our own `sendMail` Function, not the Trigger Email extension

> Governs how the app sends transactional email (OTP, application decision, and any future
> committee notice). Binds the `mail/{id}` queue collection, the `sendMail` Cloud Function, and the
> DNS records for the sending subdomain.

**Status:** Accepted — 2026-08-10
**Deciders:** Client (decision #7 — "email: our choice"), lead engineer
**Related:** ADR-0003 (OTP is our own), `docs/16-RESEARCH-FINDINGS.md` §A6, §D

## Context

The obvious path is the Firebase **Trigger Email** extension: drop a document in a collection, the
extension sends it. It is also a dead end — **Firebase Extensions shut down on 31 Mar 2027; after
that date extensions cannot be installed or edited** (research A6). Building the app's OTP delivery,
and therefore its entire registration flow, on a component that cannot be reconfigured after a fixed
date is not acceptable for an app expected to run for years with no dedicated maintainer.

Provider economics as verified in Aug 2026: **Brevo 300 emails/day permanent free** (~9,000/month),
**Resend 3,000/month permanent free**, **SendGrid's permanent free plan retired 27 May 2025**
($19.95/month after a 60-day trial). Amazon SES is cheapest at scale and has **ap-south-1 (Mumbai)**.
Firebase's default `firebaseapp.com` sender lands in spam in India far more often than a DKIM-signed
subdomain. SMS is excluded entirely (India DLT/TRAI registration).

## Decision

Write **`sendMail`**, a Cloud Function v2 (Node 22, TypeScript) that posts to the provider's REST
API. **Brevo** is the launch provider (300/day is comfortably above our transactional volume);
Resend is the drop-in alternate. The provider is one adapter module behind one interface, so
switching is a file, not a migration.

- **Queue shape:** `mail/{id}: { to, template, params, status, createdAt }` — **server-only**; the
  Security Rules deny every client read and write. Nothing outside a Function ever writes to it.
- `status` moves `queued → sending → sent | failed`, with `attempts` and the provider message id
  recorded on the document for audit. **Field shapes are owned by `docs/04-DATA-MODEL.md` §7.8.**
- **Idempotency:** the document id is the natural key (e.g. `otp_{uid}_{lastSentAt}`), so a retried
  Function invocation cannot send twice.
- **Templates** (`otp`, `welcome_pending`, `application_approved`, `application_rejected`,
  `account_deleted` — the enum is owned by `docs/04-DATA-MODEL.md` §7.8 and each one's trigger,
  params and subject are defined in `docs/02-SPECIFICATION.md` §7.3) are rendered server-side and
  are **trilingual**, selected by `users/{uid}.localePref`. Urdu bodies are sent as UTF-8 HTML.
- **Deliverability is configured before the first send:** dedicated sending **subdomain**, with
  **SPF, DKIM and DMARC** records published. Never the bare apex domain, never `firebaseapp.com`.
- The provider API key lives in **Secret Manager**, injected as a Function secret. It is never in
  `--dart-define`, never in the repo, never in client config (research §J: `--dart-define` is not a
  secret store).
- `resendOtp` is rate-limited against `otp_verifications/{email}.lastSentAt` **before** it enqueues,
  so the mail quota cannot be burned by a retry loop.

## Consequences

**Positive**

- No dependency with a known shutdown date on the critical registration path.
- Full control of the failure surface: we can log, retry, back off, alert, and inspect a stuck message
  in `mail/{id}` — none of which the extension exposed.
- Trilingual templates and locale selection are trivial because we own the render step.
- Cost is ₹0 at our scale, and the escape hatch (SES `ap-south-1`) is a single adapter away.

**Negative — what this costs**

- **We now own reliability.** Retries with exponential backoff, dead-lettering after N attempts,
  bounce and complaint handling, and monitoring are ours to write. The "~40-line function" of the
  plan is realistically ~200 lines with error handling, and it must be tested.
- **We now own deliverability.** SPF/DKIM/DMARC must be correct at launch and stay correct; a domain
  reputation problem becomes a registration outage, because OTP is the only way into the app.
- **A hard daily ceiling.** Brevo's 300/day is fine for OTPs and decisions but means **email is not a
  broadcast channel** — a notice to 1,000 members cannot go by email. FCM push
  (`onEventPublished`, `onAnnouncementPublished`) is the broadcast channel; this is a product
  constraint, not a temporary limit.
- **A second vendor**, with its own account, API key rotation, and its own status page to check when
  registrations stop working. The runbook in `docs/11-RELEASE-PLAYBOOK.md` must name it.
- Function cold start (1–3 s light, 3–12 s with `firebase-admin`) sits between "member taps register"
  and "code arrives". The provider SDK is lazily required inside the handler to keep this at the low
  end, and the verify screen never implies instant delivery.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Firebase **Trigger Email** extension | Shuts down **31 Mar 2027**; cannot be installed or edited after that date. Building the registration path on it guarantees a forced migration under time pressure. |
| Firebase Auth's built-in verification email | `firebaseapp.com` sender has materially worse Indian inbox placement; no control over content, language, or resend policy; gives us no `attempts` counter for abuse control (ADR-0003). |
| SendGrid | Permanent free plan retired 27 May 2025 — $19.95/month for an organisation funded by donations, to send a few hundred emails. |
| Amazon SES from day one | Cheapest at scale and has Mumbai, but sandbox exit, per-region setup and IAM add day-0 work for volume we do not have. Kept as the documented escape hatch behind the same adapter interface. |
| Self-hosted SMTP | Inbox placement for a new IP is a project, not a task. Non-starter. |
| SMS OTP instead of email | India DLT/TRAI sender registration is a multi-week regulatory process with a per-message cost forever. |
