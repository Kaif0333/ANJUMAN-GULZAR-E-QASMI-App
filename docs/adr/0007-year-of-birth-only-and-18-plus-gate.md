# ADR-0007 — Year of birth only, and an 18+ gate on account creation

> Governs what age data the app collects, who may hold an account, and how minors appear in the
> membership record. Binds the register form, `submitRegistration`, `users/{uid}.yearOfBirth` /
> `isAdult`, the IARC content-rating answers, and the DPDP notice in `docs/12-PRIVACY-COMPLIANCE.md`.

**Status:** Accepted — 2026-08-10
**Deciders:** Client (decision #9), lead engineer. **Legal review outstanding** — see Open questions.
**Related:** ADR-0001, `docs/16-RESEARCH-FINDINGS.md` §G, plan §3

## Context

India's **DPDP Act 2023** with the **DPDP Rules 2025** (notified 13 Nov 2025) brings substantive
obligations into force on **14 May 2027**. Two of its provisions decide this question:

- **A "child" is anyone under 18**, and processing a child's personal data requires **verifiable
  parental consent**. Not a checkbox — verifiable.
- **Religious organisations get no exemption.** The Rule 12 / Fourth Schedule relaxations cover
  healthcare, education, creches and child transport only. We are not on that list.

And critically: **collecting a birth year gives us actual knowledge of age.** Once we know, we cannot
claim we did not. The choice is therefore between building verifiable parental consent — a system an
all-volunteer committee cannot realistically operate — or not holding child accounts at all.

Separately, an accurate date of birth is data we have no product use for. Nothing in Phase 1 needs a
day and month. Under DPDP's purpose-limitation posture, collecting it would be indefensible.

## Decision

1. **Collect `yearOfBirth` (integer) only.** No day, no month. There is no birthday feature in
   Phase 1 and none may be added without revisiting this ADR.
2. **Accounts are 18+.** The register form carries an unbundled adult declaration written into
   `users/{uid}.isAdult`, and **`submitRegistration` enforces the gate server-side**:
   `serverYear − yearOfBirth >= 18` must hold, where `serverYear` comes from server time — never the
   device clock (research §F: budget Android clocks are routinely wrong).
   Because a year alone carries up to ±1 year of ambiguity, the gate is **conservative**: an
   applicant whose year makes them *possibly* 17 is refused.
3. **Minors are recorded as family members on a parent's record** — **name and relation only**. No
   child email, no child phone number, no child photograph, no child login, no notification token.
4. **Play target audience is 18+ / adults**, declared in the IARC questionnaire (mandatory since
   15 Jul 2026). We do not include children in the target-audience answer, which keeps us out of the
   Families policy programme entirely.
5. The DPDP notice states, in its itemised list and in all three locales, that year of birth is
   collected **solely to confirm adult membership eligibility**.

## Consequences

**Positive**

- No child personal data is processed, so the verifiable-parental-consent obligation never attaches.
  This is the only outcome a volunteer committee can actually comply with.
- The data minimisation story is clean and defensible: one integer, one stated purpose, no derived
  profiling.
- Staying out of the Families programme removes a whole class of Play policy surface (ads SDK
  restrictions, families-specific content review, the designed-for-families requirements).
- A single server-side check is the only enforcement point, so it is testable and cannot be bypassed
  by an altered client.

**Negative — what this costs**

- **Self-declaration is not verification.** A determined 16-year-old types a different year and is
  through. We hold no age proof and we are not going to demand identity documents from a mourning
  community. This residual risk is accepted, documented here and in
  `docs/12-PRIVACY-COMPLIANCE.md`, and is the specific point on which legal review is requested.
- **The conservative boundary refuses some genuine adults** — anyone who has turned 18 this calendar
  year but whose birth year suggests otherwise. The rejection copy must not accuse them of lying: it
  explains the eligibility rule and gives the committee's contact route, in all three locales.
- **Younger members of the community cannot have their own account.** Teenagers who attend majalis
  are visible only as a name on a parent's record. This is a real product loss and the most likely
  future request; a Phase 2 solution requires a genuine parental-consent mechanism and its own ADR.
- **No age analytics, no birthday greetings, no cohort reporting**, permanently. And family-member records are a nested shape with no independent identity — not searchable, not notifiable, not migratable to a real account without a data migration.

## Open questions

**Legal review of the year-of-birth + 18-plus gate against DPDP s.9 for a religious body** is
outstanding (research, *Unresolved* #6). Recommendation: obtain written advice before the 14 May 2027
commencement date rather than before launch — the gate as specified is the conservative position, so
advice can only relax it. If counsel requires verifiable parental consent even for the *family member*
name-and-relation records, the fallback is to drop family members entirely rather than build a consent
system.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Full date of birth | No Phase 1 purpose. Collecting it would fail purpose limitation and enlarge the breach blast radius for zero benefit. |
| No age data at all | We would still hold a membership register of adults with no way to keep minors out, and Play's content rating requires a target-audience answer regardless. Ignorance is not a defence once a parent complains. |
| Accept child accounts with parental consent | "Verifiable" parental consent is an identity-verification system. An all-volunteer committee cannot operate one, and building it in a 6–7 day Phase 1 is not credible. |
| Age brackets instead of a year, or a client-side-only check | Brackets are less precise for the eligibility check, no more private in practice, and forfeit the one legitimate use; a client-side check is trivially bypassed and `docs/15-AI-EXECUTION-CONTRACT.md` §6 makes server authority non-negotiable. |
