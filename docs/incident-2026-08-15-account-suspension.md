# Incident — Google account disabled, 2026-08-15

**Status:** CLOSED — appeal failed. **Decision 2026-08-18:** after five days
of appeals the account was not restored. The backend moves to a new Firebase
project owned by a committee member's ~6-month-old, actively-used Google
account. Blaze is purchased there first; then `scripts/migrate_to_new_project.sh`
is the runbook. The old project id (and its `*.web.app` URL) is unrecoverable —
project ids are globally unique and never recycled — so the download URL
changes, the QR code is reprinted, and every installed APK must be replaced.

## What happened

The Google account `anjumangulzareqasimi@gmail.com` was disabled by Google on
2026-08-15. Google's stated reason:

> It looks like this account was created or used with multiple other accounts
> to violate Google's policies. The account might have been created by a
> computer program or bot.

Everything the app depends on is owned by that account, so all of it went down
together. Verified by direct REST probe at 10:49 IST:

| Service | Result |
|---|---|
| `identitytoolkit` (sign-in) | `403 CONSUMER_SUSPENDED` |
| `firestore` | `403` — *"Consumer 'projects/anjuman-gulzar-e-qasimi' has been suspended"* |
| `firebasestorage` | `412` |
| `cloudfunctions` (asia-south1) | `404` |
| Hosting `*.web.app` | `404 Site Not Found` |
| `firebase-tools` CLI refresh token | `400` — revoked |

**Why members saw it fail hours later, not instantly.** A Firebase ID token
lasts about one hour. While a phone still held a valid token the app kept
serving from cache. The moment it expired, the SDK asked
`securetoken.googleapis.com` for a new one, got 403, and everything stopped at
once. The delay is the signature of this exact failure, not a coincidence.

## Probable trigger — for the appeal, not for the record

Not confirmed by Google, so this is inference. The pattern that matches the
stated reason:

- the Gmail account is **new** (created ~August 2026 for this organisation),
- it was used almost immediately to create a Cloud project and attach Blaze
  billing — a sequence heavily associated with abuse,
- most of the activity against it came from **automated CLI tooling**
  (`firebase-tools`, and `firebase-debug.log` shows the request user-agent as
  `claude-code_2-1-233_agent`) rather than from browser sessions,
- there is little ordinary consumer Gmail history on the account to offset any
  of the above.

To an automated classifier that reads as a bot-created account. It is not one.

## What is actually at risk

**Recoverable from this repository, regardless of the appeal outcome:**

| Asset | Where it lives |
|---|---|
| Security rules | `firestore.rules`, `storage.rules` |
| Composite indexes | `firestore.indexes.json` |
| All six callables + the push trigger | `functions/src/**` |
| Hosting config and the three web pages | `firebase.json`, `public/**` |
| The whole app | `lib/**` |
| The signed APKs | `build/`, and `public/app/*.apk` |

**Lost if the account is not restored:**

| Asset | Size of loss |
|---|---|
| Auth accounts | 2 admin + 1 test member |
| `users/`, `roles/` | the same 3 records |
| `config/app`, `config/donation`, `config/calendar` | a handful of admin-authored fields |
| Gallery / majalis / committee / videos content | **nothing — all empty by client direction** |
| The `anjuman-gulzar-e-qasimi` project ID and `*.web.app` subdomain | naming only |

The database is nearly empty because the client directed on 2026-08-14 that all
real content would be entered by admins through the CMS. That decision is the
reason this outage is survivable.

**Also on this account and worth checking:** the Google Play Console developer
account, if it was registered under the same address. That does not affect the
sideloaded event build, but it does affect the Play launch.

## Appeal — draft

Submitted at `accounts.google.com/v3/signin/speedbump/disabled/...`, step 2 of 3.

> **VERIFY EVERY SENTENCE BELOW BEFORE SENDING. Delete anything that is not
> literally true. A single inaccurate claim in an appeal is worse than a
> shorter appeal.**

```
This account belongs to Anjuman Gulzar E Qasimi, a registered Shia Muslim
community organisation in Allahabad (Prayagraj), Uttar Pradesh, India,
established in 2024. It is the organisation's official contact address and I
am a member of its managing committee.

I created this account in 2026 for one purpose: to publish a free mobile
application for our community members. The account is used for the
organisation's Firebase project (anjuman-gulzar-e-qasimi), on the Blaze plan
with our own payment method attached, and for correspondence about the app.

I believe the account was flagged because of how it was used rather than by
whom. It is a new address that was used soon after creation to create a Cloud
project and enable billing, and most of the activity on it came from developer
command-line tools (the Firebase CLI) rather than from ordinary browsing. I
understand that this pattern can resemble automated abuse. I can confirm it is
a single genuine person working on a single genuine project.

The account has never been used to create or operate other accounts, to send
bulk or unsolicited mail, or for any commercial activity. The application
itself is free, collects no payments, and serves roughly a few hundred members
of one local community.

The suspension has taken our app offline entirely, days before a community
gathering at which we had planned to distribute it.

I am happy to verify my identity and the organisation by any means you
require, including a phone number, government identification, or the
organisation's own documents.

I would be grateful if you would restore the account.
```

## Rules for the appeal

1. **Submit once.** Repeated appeals from multiple addresses reinforce exactly
   the pattern that triggered this.
2. **Do not create a replacement Gmail on the same device or connection right
   now.** A fresh account created minutes after a suspension, on the same
   fingerprint, doing the same things, is very likely to be flagged the same
   way — and that would make the appeal harder, not easier.
3. If a replacement is needed, use an **established personal Google account**
   belonging to a committee member: one with real history, a verified phone
   number, and years of ordinary use.
4. Expect **days**, not hours. Plan the event on the assumption it does not
   arrive in time.

## Actions

- [x] **Client** — appeal submitted; refused after five days.
- [ ] **Client** — check whether Play Console was on the same address.
- [x] **Client** — established account nominated and Blaze attached (2026-08-18).
- [x] **Engineering** — stop a backend outage from bricking the app
      (`resolveState` guards, `_noAutoRetry` on `authStateProvider`).
- [x] **Engineering** — superseded by the client's decision to stay on
      Firebase Hosting; the whole backend now lives on project `gulzaar-83b23`
      (migrated 2026-08-18, 13/13 live checks green).
- [x] **Engineering** — QR regenerated for `https://gulzaar-83b23.web.app/get`
      and verified by decoding it back. **The PRINTED copies still show the
      dead URL and must be reprinted before the event.**
- [x] **Engineering** — `.github/workflows/uptime.yml`, every 15 minutes,
      repointed at the new project.

## The rule this incident establishes

**Nothing that must survive may live only inside one Google account.** The app
binary, the download page, the privacy policy and the account-deletion page are
all obligations to members or to Play, and all four were single-homed on the
project that vanished. They move to a host with a separate blast radius, and
they stay there even after the account is restored.
