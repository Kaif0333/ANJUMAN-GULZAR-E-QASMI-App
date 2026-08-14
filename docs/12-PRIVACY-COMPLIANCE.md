# 12 — Privacy and Compliance

> **Status:** Authoritative for what we must do with members' personal data and what we must tell
> them. Governs the DPDP notice and consent design, data-principal rights as product features, the
> named grievance contact, breach handling, retention and purge, the children's-data position, the
> GDPR Art. 9(2)(d) posture for diaspora members, the privacy-policy content checklist and the Play
> Data Safety answer sheet. Field names come from [04-DATA-MODEL.md](04-DATA-MODEL.md); controls come
> from [05-SECURITY.md](05-SECURITY.md); external facts carry a `§` into
> [16-RESEARCH-FINDINGS.md](16-RESEARCH-FINDINGS.md), which outranks this file.
> **This document is not legal advice.** Sections 9 and 10 carry explicit legal-review flags.

---

## 1. What applies to us

| Regime | Applies because | In force | Consequence here |
|---|---|---|---|
| **DPDP Act 2023 + DPDP Rules 2025** (notified 13 Nov 2025) | We are an Indian body processing digital personal data of Indian residents | **Substantive obligations commence 14 May 2027** (§A8, §G) | Everything in §3–§9 |
| **IT Act s.43A + SPDI Rules 2011** | The interim regime until DPDP's commencement | Now, until superseded | Reasonable security practices; our DPDP-grade controls exceed it |
| **GDPR** | Members resident in the EU/EEA (diaspora), Art. 3(2)(a) | Now | §10 — and it is the reason the gallery and directory stay members-only |
| **Google Play** Data safety, Account deletion, Families/target audience | Distribution | Now (§A3, §C) | §11, §12, and [11-RELEASE-PLAYBOOK.md](11-RELEASE-PLAYBOOK.md) §7 |
| **Apple** App Privacy, Guideline 5.1 | iOS readiness | On iOS submission | Same answers as §12 |

**Not applicable, and we should stop being asked about them:** no PCI-DSS (we handle no card data and
no payment flow — [11-RELEASE-PLAYBOOK.md](11-RELEASE-PLAYBOOK.md) §7.3); no HIPAA; no COPPA (a US
statute, and we are 18+); no RBI payment-aggregator rules (we neither collect nor route funds).

**DPDP penalties, for calibration:** up to **₹250 crore** for failure to take reasonable security
safeguards, **₹200 crore** for failing to notify a breach, **₹200 crore** for children's-data
failures, **₹50 crore** for other contraventions. The exposure is not proportionate to the size of
the organisation, which is why §9 carries a legal-review flag rather than a decision.

---

## 2. Our status: Data Fiduciary, not Significant

**Provenance.** Only the items in `16 §G` are verified against a primary source. The section numbers
and penalty bands cited below are the author's reading of the DPDP Act 2023 and the 2025 Rules and are
**not independently verified**; they must be confirmed in the legal review (`02` OQ-7) before any of
them is quoted in a published notice.

We determine the purpose and means of processing, so we are a **Data Fiduciary** (DPDP s.2(i)). We
are almost certainly **not** a Significant Data Fiduciary: that is a designation the Central
Government makes on volume and sensitivity, risk to rights, and impact on sovereignty (s.10). A
1,000–3,000-member community app in one city is not a plausible candidate.

| Because we are a Data Fiduciary | Because we are **not** Significant |
|---|---|
| Itemised Rule 3 notice (§3) | No mandatory Data Protection Officer |
| Free, informed, specific, unambiguous, **unbundled** consent (§4) | No independent data auditor |
| Reasonable security safeguards ([05-SECURITY.md](05-SECURITY.md)) | No periodic Data Protection Impact Assessment |
| Breach notification (§7) | No algorithmic-due-diligence obligation |
| Erasure on withdrawal or purpose completion (§8) | No government-specified transfer restriction |
| Rights fulfilment and a named contact (§5, §6) | |

**No Consent Manager is required.** Registration as a Consent Manager applies to entities that *are*
Consent Managers (₹2 crore net-worth threshold); a Data Fiduciary keeps its own records instead
(§G). Ours are `users/{uid}/consents/{purposeId}` (§4).

**DPDP has no open-ended "legitimate interests" basis.** Section 7 lists a closed set of "certain
legitimate uses", none of which cover membership administration, a photo gallery, or push
notifications. We therefore rely on **consent for everything**, deliberately and conservatively.

---

## 3. The Rule 3 notice — itemised

Rule 3 requires the notice to be **standalone** (not folded into terms of service), in **plain
language**, with an **itemised list** of the personal data collected and a **specific purpose for
each item**, and available in **English or any Eighth Schedule language at the data principal's
option**. **Urdu is an Eighth Schedule language.** Our Urdu notice is therefore a compliance
instrument, not a courtesy — and Roman Urdu, which is not a scheduled language, is an accessibility
aid that never substitutes for the Urdu text.

| Item | Field | Specific purpose | Required? |
|---|---|---|---|
| Full name | `displayName` | Identify you on your membership record and to committee administrators | Yes |
| Email address | `email` | Sign in; verify your account by one-time code; send decisions about your application | Yes |
| Phone number | `phoneE164`, `phoneRaw` | Let the committee contact you about your membership and about programmes | Yes |
| Postal address | `address` | Confirm you are within the Anjuman's community and send physical notices | Yes |
| Year of birth | `yearOfBirth` | Confirm you are 18 or over. **We do not ask for your full date of birth** | Yes |
| Photograph | `photoUrl` | Show your picture on your own profile and to committee administrators | **No — optional** |
| Family members | `familyMembers[]` | Record your household on your membership record: name and relation only | No |
| Device notification token | `tokens/{token}` | Deliver notifications you asked for; remove the token when you turn them off | No |
| Language preference | `localePref` | Show the app and our emails in your language | Yes |
| Consent record | `consents/{purposeId}` | Prove what you agreed to, when, and in which language | Yes — a legal obligation |

**Where the notice lives.** Presented in full on the registration screen (`REG`) *before* the first
consent tick, and reachable forever at Settings → Privacy → *Privacy notice*. It is never pre-scrolled
past, never pre-ticked, and never combined with the app's terms.

**Versioning.** The notice text is versioned; `noticeVersionHash` is the **SHA-256 hex digest of the
exact rendered notice string for the locale it was displayed in**, computed client-side at display
time and stored with every consent record. It answers the only question that matters in a dispute:
*what did this person actually read?* A material change bumps the purpose `version` and triggers
re-consent (§4).

---

## 4. Consent — unbundled, evidenced, withdrawable

Five purposes, five independent decisions. There is no single "I agree" that covers the app.

| `purposeId` | Covers | Blocking? | Withdrawal effect |
|---|---|---|---|
| `membership_record` | Storing and processing the registration data in §3 as a membership application and record | **Yes** — without it there is no account | Equivalent to account deletion; the app routes to `DEL` and explains this before proceeding |
| `age_declaration` | The 18-or-over self-declaration (`isAdult`) | **Yes** (§9) | Same as above |
| `push_notifications` | Sending majlis reminders, announcements and application updates to this device | No | Token document deleted; `application_updates` continue in-app only |
| `gallery_appearance` | Appearing in photographs published in the Gallery | No | Removal request path, §5 |
| `directory_listing` | Being visible to other approved members in the member directory | No | Removed from the directory within one snapshot cycle (`FR-226`) |

**Record shape** is fixed by [04-DATA-MODEL.md](04-DATA-MODEL.md): `{granted, version, grantedAt,
locale, noticeVersionHash, history[]}` at `users/{uid}/consents/{purposeId}`, written only by the
`setConsent` callable, with `history[]` **append-only** (cap 50) in the same transaction as the state
change. Withdrawal is recorded as a new `granted: false` entry — it never overwrites or erases the
grant, because we must be able to prove both that consent existed and that it ended.

**Withdrawal must be as easy as granting** (DPDP s.6(4)). It is: the same four toggles at Settings →
Privacy, one tap, no confirmation dialogue except where withdrawal implies deletion, no retention
offer, no dark pattern. This is a rule to check in code review, not an aspiration.

**Re-consent** is triggered when a purpose's `version` increases. The app shows the changed notice on
next launch and asks again for that purpose only. Non-blocking purposes default to **withdrawn**
until re-granted; blocking purposes gate the app until answered.

**Consent is never inferred** from continued use, from a scroll, from a pre-ticked box, or from an OS
permission grant. The Android `POST_NOTIFICATIONS` permission and the `push_notifications` consent are
two separate things and both are required.

---

## 5. Data-principal rights as product features

A right that exists only in a policy document is not implemented.

| Right | DPDP | Surface | Response window |
|---|---|---|---|
| **Access** (s.11) | Summary of data processed, the processing activities, and who it was shared with | `PRF` renders every field held about the member; `APS` shows the full application history; the Privacy notice enumerates sub-processors (§13) | Immediate, in-app |
| **Correction / completion** (s.12) | Correct inaccurate, complete incomplete, update | `PRF` (profile), edited in place. **Self-service: name, address, photograph, language.** **Committee-mediated: email, phone, year of birth** — email is the sign-in identity and an `emailIndex` key; phone is a `phoneIndex` key whose move is a server transaction; year of birth carries the 18+ floor. Each of those rows names the route in the app rather than failing silently | Immediate when self-service; **7 working days** for the three committee-mediated fields |
| **Erasure** (s.12(3)) | Erase unless retention is legally required | `DEL` in-app **and** the public web URL required by Play (§A3). One `deleteAccount` callable, cascade order fixed in [04-DATA-MODEL.md](04-DATA-MODEL.md) §11, immediate, no undo | Immediate |
| **Grievance redressal** (s.13) | A readily available means, exhausted before approaching the Board | Named contact in the notice, the policy and the app's About screen (§6) | **Acknowledge 3 working days, resolve 30 days** |
| **Nomination** (s.14) | Nominate someone to exercise the rights on death or incapacity | **Not built in Phase 1** — open question 3 | — |

**Photographs of a member in the Gallery are not erased by `deleteAccount`.** The app cannot know who
is in a photograph. Removal is a documented request to the grievance contact, actioned within **30
days**, and the requester does not need to still be a member to ask. This is stated in the privacy
policy in all three languages.

**What survives erasure**, and why, must be stated plainly to the member before they confirm: the
pseudonymous `erasure_log` entry (`{uidHash, deletedAt, channel}`, three years — it is the evidence
that we honoured the request); UID references in `events.updatedBy` and `applications.decidedBy`,
which the UI resolves to "Former administrator"; and community content the member authored as an
administrator, which is organisational record, not personal data.

---

## 6. The named contact (Rule 9)

DPDP requires the Data Fiduciary to publish the contact details of the person who can answer
questions about the processing of personal data. For us that is one named office-holder, not a
role-only mailbox.

| | Detail |
|---|---|
| Role | **Grievance Officer**, and the same person is the **Decision Maker** in the breach runbook ([05-SECURITY.md](05-SECURITY.md) §12) |
| Named | A specific committee office-holder, by name, with their designation — `TO BE FILLED BEFORE LAUNCH` |
| Published in | The privacy notice, the privacy policy web page, the app's About screen, and the Play listing's contact details — **all four, identically** |
| Contact | A dedicated email address plus a postal address at the Anjuman's registered premises |
| SLA | Acknowledge within **3 working days**, resolve within **30 days**, in the member's own language |
| Log | Every grievance recorded off-platform in a dated register: date received, subject, action, date closed. Retained 3 years. Not stored in Firestore — it would itself be a personal-data store with weaker controls |

On transfer to an organization Play account ([11-RELEASE-PLAYBOOK.md](11-RELEASE-PLAYBOOK.md) §14),
the fiduciary identity in the policy changes in the same week. A stale entity name in a privacy policy
is a compliance defect, not a typo.

---

## 7. Breach — the 72-hour clock

The operational runbook, roles and containment commands are in [05-SECURITY.md](05-SECURITY.md) §12
and are not repeated here. The compliance obligations they satisfy:

1. **On awareness** — not on confirmation — notify **affected data principals without delay**, and
   intimate the **Data Protection Board** without delay.
2. **Within 72 hours of awareness**, file the detailed report: the nature, extent and timing of the
   breach and the location of its occurrence; its likely impact; the measures taken to mitigate risk;
   the safeguards implemented to prevent recurrence; the findings on who caused it; the intimations
   already made to affected principals; and the Grievance Officer's contact.
3. **Record the moment of awareness** in writing at declaration. Every deadline is measured from it,
   and it is the first thing the Board will ask for.
4. **Never delay the member notice** for a store, a fix, or a full root-cause analysis. Google Play
   and Apple require no breach notification; the Board and the members do.

The member notice template exists in three languages **before** any incident
([05-SECURITY.md](05-SECURITY.md) §12). Translating a breach notice into Nastaliq under a 72-hour
clock is not a plan.

---

## 8. Retention and purge

DPDP s.8(7): erase when the purpose is no longer served, unless retention is legally required. Full
per-collection table in [04-DATA-MODEL.md](04-DATA-MODEL.md) §11. The enforcement mechanisms:

| Data | Period | Mechanism |
|---|---|---|
| `users/{uid}/notifications` | 180 days | Firestore TTL on `expireAt` |
| `admin_notifications` | 365 days | Firestore TTL |
| `otp_verifications/{email}` | 10 min logical, ~24 h physical | Rejected on `expiresAt`; deleted opportunistically. **Server-only, no client read path** |
| `mail/{id}` | 30 days — it holds an email address | Firestore TTL on `expireAt` |
| `applications/{uid}.history[]` | 24 months post-decision | `scheduledJanitor` — see [04-DATA-MODEL.md](04-DATA-MODEL.md) §11 |
| `users/{uid}/tokens/{token}` | Stale after 270 days unseen | `scheduledJanitor` — see [04-DATA-MODEL.md](04-DATA-MODEL.md) §11 |
| Structured logs | 30 days default; **400 days** for the `AUDIT` marker | Cloud Logging retention |
| `erasure_log` | 3 years | Manual review; contains no personal data |
| Everything else on account deletion | Immediate | `deleteAccount` cascade |

TTL policies are configured per field on the Firestore database (`gcloud firestore fields ttls
update`), not in `firestore.indexes.json`. **The field list above is the record of what must be
configured** — a TTL that exists in this table but not on the database is a retention failure that
nothing will surface on its own. Verify it at each release using the pre-submission checklist.

Personal data is **never** written to analytics, to a spreadsheet, to a WhatsApp group, or to a log
line. `05-SECURITY.md` §11 enumerates what may never be logged: OTP codes, tokens, full phone numbers,
addresses, raw email.

---

## 9. Children's data — position, mitigation, and an explicit legal-review flag

**A "child" under DPDP is anyone under 18** (s.2(f)), and s.9 requires **verifiable parental consent**
before processing a child's personal data, plus a prohibition on tracking and on behavioural
advertising directed at children. **Religious organisations get no exemption**: Rule 12 and the Fourth
Schedule list only healthcare, education, creches and child-transport contexts (§G). Because we
collect `yearOfBirth`, we have **actual knowledge** of age — the "we didn't know" defence does not
exist for us, by design.

**Our position:** no person under 18 holds an account.

| Control | Implementation |
|---|---|
| Year of birth only | No full date of birth is collected anywhere (client decision 9) |
| 18+ gate | `isAdult` must be `true`; `yearOfBirth` implying an age under 18 is rejected **on both client and server** at registration (`AC-REG-*`). It cannot later be edited around: `yearOfBirth` is not client-writable at all (02 §5.13 FR-232, FR-234) |
| Recorded as a declaration | `consents/age_declaration` with its own notice hash — evidence, not a checkbox |
| Minors exist only as `familyMembers[]` | `{name, relation, yearOfBirth?}` on a parent's record. **No child email, phone, photo, account, login or notification token** |
| Target audience | Declared **18 and over only** in Play; no Families policy surface, no child-appealing design |
| No tracking | No analytics SDK, no advertising SDK, no behavioural profiling of anyone (§14) |

**Residual risks — flagged for legal review, not resolved here.**

1. A 17-year-old can enter a false year of birth. There is no verification mechanism, and none of the
   available ones (ID upload, credit check, parental-email loop) is proportionate for a community app
   of this size — each would collect *more* sensitive data to protect against a lower risk.
2. A `familyMembers[]` entry naming a minor **is** the personal data of a child. It is provided by the
   parent, but DPDP requires consent that is *verifiable*, and self-assertion by the account holder
   that they are the parent may not meet that bar.
3. Gallery photographs of community gatherings will inevitably include children. Mitigations in place:
   members-only access, no face recognition, no tagging, no names attached to faces, and a documented
   30-day removal path (§5). Whether that is sufficient under s.9 is not something this document can
   decide.

**Recommendation:** obtain a written opinion from an Indian data-protection practitioner covering all
three points before **14 May 2027**, and record the outcome as an ADR. Research §Unresolved item 6
already lists this. If counsel finds the position insufficient, the cheapest compliant fallback is to
drop `familyMembers[]` entirely and publish gallery albums only with an explicit per-album
confirmation that no identifiable minor appears — both are contained changes if decided early and
expensive ones if decided late.

---

## 10. GDPR Art. 9(2)(d) — why the gallery and the directory must stay members-only

DPDP deliberately has **no sensitive-data category**. GDPR does, and **membership of a Shia Muslim
organisation reveals religious belief**, which is Art. 9(1) special-category data. For any member
resident in the EU/EEA, GDPR reaches us through Art. 3(2)(a).

The available exemption is **Art. 9(2)(d)**: processing carried out in the course of the legitimate
activities of a not-for-profit body with a religious aim, with appropriate safeguards, **on condition
that** the processing relates **solely to members, former members, or persons in regular contact with
the body**, and that **the personal data are not disclosed outside that body without the consent of
the data subjects**.

That condition is not advisory. It converts four product decisions into legal requirements:

1. **The gallery is never public.** Photographs of identifiable people at religious gatherings are
   special-category data. Storage rules keep `/gallery/**` behind an authenticated account, and the
   web presence hosts only the privacy policy and the deletion page — never content, never a preview.
2. **The committee directory is approved-members-only.** `AC-CMT-3` and the rules unit tests are the
   enforcement; `FR-213` and `AC-CMT-4` forbid any bulk export or share-all path.
3. **The member list is never shared, exported or published** — not to a printer, not to a WhatsApp
   group, not as a CSV. `FR-296`: no export exists anywhere in the app, and its absence is
   grep-verifiable.
4. **Analytics stay off or identifier-free** (§14). A third-party analytics SDK receiving an event
   from this app is a disclosure of religious affiliation outside the body.

Our tiered access model already satisfies all four — which is the point worth understanding: the
login wall is not a growth-hostile choice we tolerate, it is the control that makes the whole
processing lawful for diaspora members. Weakening it to "let people preview the gallery" would break
the Art. 9(2)(d) condition. This is why [11-RELEASE-PLAYBOOK.md](11-RELEASE-PLAYBOOK.md) §10.3 says
exactly this to Apple's reviewer.

**Storage location and transfers.** Firestore and Cloud Storage are in **`asia-south1` (Mumbai)**
(§G). Firebase **Authentication** data (email, password hash, UID) and **FCM** infrastructure are
operated by Google outside India — **never claim in the privacy policy that all data stays in India.**
(`UNVERIFIED` — `16 §D`; verify the current sub-processor list with Google before publication. The
conservative wording stands either way: never claim that all data stays in India.)
Under GDPR this is not a Chapter V "transfer" in the EDPB's sense, because the controller is itself
established in a third country and collects directly from the data subject rather than exporting from
an EU establishment; DPDP places no outbound restriction on a non-Significant Data Fiduciary.

**`UNVERIFIED` — Art. 27 EU representative.** The Art. 27(2)(a) exemption is unavailable to processing
that is not occasional or that involves special categories. Ours is continuous and special-category,
albeit at small scale. *Recommendation:* treat an Art. 27 representative as **probably required if we
knowingly enrol EU-resident members**, obtain an opinion, and in the interim do not market the app
outside India. Record as an ADR either way.

---

## 11. Privacy policy — content checklist

One public page on Firebase Hosting, reachable **without login**, in all three languages, versioned
and dated. Every box must be tickable before submission.

☐ Legal identity: full registered name, registration number, registered address, and the statement
that we are the Data Fiduciary · ☐ Itemised data list, **identical to §3 and to §12** · ☐ Specific
purpose per item · ☐ Legal basis (consent) and the five unbundled purposes · ☐ How to withdraw each
consent and exactly what happens when you do · ☐ Sub-processors, named, with what each receives (§13)
· ☐ The explicit statement that we never disclose the member list or gallery outside the membership
· ☐ Retention periods per category (§8) · ☐ Every right in §5 with the surface and the response
window · ☐ Grievance Officer by **name**, email, postal address and SLA · ☐ Breach-notification
commitment · ☐ Children: the 18+ position and the `familyMembers` limitation (§9) · ☐ Security
measures in general terms, without giving an attacker a map · ☐ Where data is stored — Firestore and
Storage in Mumbai, **Authentication and messaging infrastructure operated by Google outside India**
· ☐ Account deletion: both paths, what is deleted, what survives and why (§5) · ☐ Cookies and
trackers: **none** — and the hosted page must actually set none · ☐ How the policy changes and how
members are told · ☐ Version number, effective date, and the `noticeVersionHash` of the current
notice.

**The separate deletion page** (`/delete-account`, required by §A3) must state the app name, the
in-app path, the web request path for someone who has lost access, what is deleted, what is retained
and for how long, and the response window. It must be reachable without an account.

---

## 12. Play Data Safety — the answer sheet

This table is canonical. [11-RELEASE-PLAYBOOK.md](11-RELEASE-PLAYBOOK.md) §7.1 points here. Google
audits declared behaviour against actual behaviour (§C): if a field is added to `users/{uid}`, this
table changes in the same release, or the declaration becomes false.

| Play data type | Collected | Shared | Optional | Purposes |
|---|---|---|---|---|
| Personal info → Name (`displayName`) | Yes | **No** | No | App functionality, Account management |
| Personal info → Email address (`email`) | Yes | **No** | No | App functionality, Account management |
| Personal info → Phone number (`phoneE164`) | Yes | **No** | No | App functionality, Account management |
| Personal info → Address (`address`) | Yes | **No** | No | App functionality, Account management |
| Personal info → Other info (`yearOfBirth`, `familyMembers`) | Yes | **No** | Year of birth: No; family members: **Yes** | App functionality |
| Photos and videos → Photos (`photoUrl`) | Yes | **No** | **Yes** | App functionality |
| Device or other IDs (FCM registration token) | Yes | **No** | **Yes** | App functionality |
| Location · Financial info · Health · Messages · Contacts · Calendar · Files · App activity · Web browsing · Audio · Search history | **No** | — | — | — |
| Analytics · Advertising · Crash logs · Diagnostics | **No** — none ships in Phase 1 (§14) | — | — | — |

**Security practices:** data encrypted in transit → **Yes**. Users can request that data be deleted →
**Yes**, plus the deletion URL. Committed to Play's Families policy → **not applicable** (18+).
Independent security review → **No**. Advertising ID → **not used**; the merged manifest must contain
no `com.google.android.gms.permission.AD_ID`
([11-RELEASE-PLAYBOOK.md](11-RELEASE-PLAYBOOK.md) §3).

"Collected" is used in Play's sense — transmitted off the device. Nothing here is "shared": no data
goes to a third party for their own purposes. Google acts as our infrastructure provider, which Play
does not classify as sharing.

---

## 13. Sub-processors

| Processor | Receives | Where |
|---|---|---|
| Google — Cloud Firestore, Cloud Storage | All membership and content data | **`asia-south1`, Mumbai** |
| Google — Firebase Authentication | Email, password hash, UID, sign-in metadata | Operated by Google **outside India** |
| Google — Cloud Messaging | Device token, notification payloads | Google infrastructure, global |
| Google — Cloud Functions, Hosting, App Check / Play Integrity | Request payloads, device-integrity signals | `asia-south1` for Functions |
| **Brevo or Resend** | Recipient email address and message content, for OTP and decision emails | EU/US — named in the policy once chosen (§D) |

No analytics vendor, no advertising network, no crash-reporting vendor, no CDN other than Google's.
**Adding any processor requires updating §12, §13, the privacy policy and the Play declaration in the
same release** — and, if it touches special-category data, re-checking §10.

---

## 14. Analytics posture

Phase 1 ships **no** `firebase_analytics`, **no** `firebase_crashlytics` and **no** advertising SDK —
none is on the approved dependency list
([15-AI-EXECUTION-CONTRACT.md](15-AI-EXECUTION-CONTRACT.md) §4), and `google_mobile_ads` is explicitly
forbidden. This is a deliberate compliance position, not an oversight: it makes four Data Safety
answers trivially true, removes the Advertising ID question entirely, and keeps §10 intact.

Crash visibility in Phase 1 comes from Play Console's Android vitals, which is aggregate and
attributable to no member. If crash reporting is later wanted, the decision needs an ADR and must
answer: does the payload identify a member; does it leave `asia-south1`; does it constitute disclosure
of religious affiliation outside the body under §10; and which Data Safety rows change.

---

## 15. Open questions

1. **Children's-data position** (§9). *Recommendation:* written opinion from an Indian
   data-protection practitioner on all three residual risks, before 14 May 2027, recorded as an ADR.
   Already logged as research §Unresolved item 6.
2. **GDPR Art. 27 representative** (§10). *Recommendation:* assume required if EU-resident members are
   knowingly enrolled; obtain an opinion; do not market outside India in the interim.
3. **Nomination right** (§5, DPDP s.14). Not built in Phase 1, and genuinely relevant for an elderly
   membership. *Recommendation:* Phase 1.5 — a `nominee {name, relation, phoneE164}` map on
   `users/{uid}` plus a documented off-platform verification step. It needs a data-model amendment and
   an admin procedure, so it is not something to improvise late.
4. **Retention enforcement for `mail` and `applications.history`** (§8) — **resolved, kept for the
   record.** `mail/{id}` now carries an `expireAt` TTL field in the model
   ([04-DATA-MODEL.md](04-DATA-MODEL.md) §7.8), so its 30-day retention is a Firestore TTL policy like
   the others. The 24-month `history[]` trim is one duty of `scheduledJanitor` — see
   [04-DATA-MODEL.md](04-DATA-MODEL.md) §11 for its full remit.
5. **In-app data export** (§5). The access right is currently satisfied by `PRF` + `APS` rendering
   every field held, which is defensible but not a portable copy. *Recommendation:* a
   `Download my data` action producing a JSON of the member's own documents, emailed via the existing
   mailer. It must never become an admin-facing bulk export — `FR-296` forbids that, and §10 is why.
6. **Grievance Officer identity** (§6) is `TO BE FILLED BEFORE LAUNCH`. *Recommendation:* the
   committee names the office-holder before the first closed-testing build, because the privacy policy
   must be live and complete on Day 0 for the Play declarations to be answerable.
