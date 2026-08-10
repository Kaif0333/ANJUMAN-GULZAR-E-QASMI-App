# ADR-0015 — Open a personal Play account now; transfer to an organization account later

> Governs the Google Play publishing identity for Phase 1 and therefore the release timeline. Binds
> `docs/08-ROADMAP.md` (the Day 3 closed-test upload) and `docs/11-RELEASE-PLAYBOOK.md` (store
> listing, testers, rollout).

**Status:** Accepted — 2026-08-10
**Deciders:** Client (decision #6), lead engineer
**Related:** `docs/16-RESEARCH-FINDINGS.md` §A (A1, A2, A5), plan constraints C1, C2

## Context

Three external clocks run whether or not we write code:

| ID | Fact | Date |
|---|---|---|
| **A1** | Play requires `targetSdk` **36** for all new apps and updates | **31 Aug 2026** (extension to 1 Nov 2026 via Play Console → Policy status) |
| **A2** | Android **developer verification** — all Play apps must be registered in Play Console | **30 Sep 2026** |
| **A5** | **Personal** developer accounts created after 13 Nov 2023 must run **12 testers × 14 continuous days** of closed testing before production access. **Organization accounts are exempt.** | ~3-week lead time |

An organization account would remove A5 entirely — but it requires a verifiable legal entity, a
D-U-N-S-style identity check, and Google's acceptance of the Anjuman's registration documents. That
verification is not something we can complete on demand, and **whether a religious trust/society
registration certificate is on Google's accepted India document list is `UNVERIFIED`** (research,
*Unresolved* #1). Waiting for it before opening any account would stall the release behind an
unbounded administrative process.

## Decision

**Open a personal Play developer account on Day 0 and publish Phase 1 from it. Transfer to an
organization account after launch, once the Anjuman's documents are confirmed acceptable.**

The critical consequence is scheduling, and it is the reason this ADR exists:

- **`compileSdk` / `targetSdk` = 36 in the first commit.** Non-negotiable; A1 is 21 days away.
- **Upload an early build to closed testing on ~Day 3**, not on Day 7. The 14-day clock runs in
  parallel with the build, not after it. `docs/08-ROADMAP.md` sequences Day 3 as *pending-state
  experience + Noha Library + Gallery* precisely so that the first tester build is the tier a pending
  member actually lives in, and is worth someone's time.
- **Recruit testers on Day 0**, before any code exists. Target **16–18** opt-ins to hold **12**
  concurrently for the full 14 days.
- Realistic production date: **Day 18–21**, even though the code is complete on Day 7.
- Complete **developer verification** as soon as the account exists (A2, 30 Sep 2026).
- The IARC content-rating questionnaire is completed with **target audience 18+** (ADR-0007).

## Consequences

**Positive**

- Nothing blocks on an administrative process with no deadline. The account exists on Day 0 and the
  mandatory clock starts on Day 3.
- Closed testing stops being a compliance chore and becomes a genuine feedback loop: twelve real
  community members use the pending-state experience — the state most new members will live in — for
  two weeks before the public sees it.
- Days 8–21 are not idle. They are the hardening, feedback and iOS window.
- The organization transfer, when it happens, is an administrative change; the app, its listing, its
  installs and its reviews continue.

**Negative — what this costs**

- **The 14-day clock is the critical path.** Finishing the code faster does not ship the app faster.
  Any slip in the Day 3 upload slips production day-for-day, which makes that one upload the most
  schedule-critical event in the project.
- **Testers see an incomplete build first.** On Day 3 there is no Majalis schedule, no announcements,
  no committee directory, no donation screen. First impressions form on placeholder content, so the
  tester briefing must state plainly what is and is not built — and the build must still be
  respectful, because it carries the organisation's name and its Alam.
- **14 *continuous* days with ≥ 12 opted-in testers.** Google counts opt-ins; people uninstall, change phones, or
  never accept the invitation. Over-recruiting to 16–18 is the only defence, and tester status must be
  checked in the Play Console every few days, not at the end.
- **Twelve is a floor, not a target — and it is not negotiable.** *(Added 2026-08-10, after the client
  asked whether 6–7 testers would do.)* Play gates the *production access* application itself on the
  count; a run with 7 opted-in testers does not produce a shorter delay or a partial approval, it
  produces no eligibility at all, and the 14-day clock then restarts once the twelfth tester joins.
  Recruiting the last five people is therefore worth more to the launch date than any amount of
  engineering. Testers need only a Google account and a phone; committee members, their families and
  regular attendees all qualify, and they may keep the app installed and simply not use it.
- **The developer name on the store listing is an individual, not the Anjuman**, until the transfer
  completes. The client must accept that publicly, and the listing copy and the in-app About screen
  must make the organisation's identity unmistakable regardless.
- **The transfer itself is unproven for us.** Eligibility, the accepted document set, and the mechanics
  must be re-confirmed at transfer time — treat this as `UNVERIFIED` until done.
- Two Play-policy deadlines (A1, A2) now fall inside the project window and must be tracked as release
  gates, not as background facts.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Open an **organization** account first and skip closed testing | Exempt from A5, but gated on Google accepting the Anjuman's registration documents — a process with no committed timeline, and whose acceptance for a religious trust in India is `UNVERIFIED`. It could delay launch indefinitely. **Revisit, do not dismiss:** if the Anjuman already holds a D-U-N-S number and current registration papers, this removes the 12-tester requirement outright and is likely *faster* than the personal route, since the 14-day clock disappears entirely. Worth one hour of checking what documentation exists before recruiting begins. Re-raised with the client 2026-08-10. |
| Personal account, but start closed testing on Day 7 when the app is finished | Adds a full 14 days to the end of the schedule for zero benefit. The clock does not care how complete the build is. |
| Skip Play; distribute an APK directly | Abandons discovery, auto-update, App Bundle size splitting, Play Integrity for App Check, and the client's stated goal of a store presence. It also fails A2 developer verification, which now applies to apps distributed on Android broadly. |
| iOS first, Android later | Apple requires Xcode 26 / iOS 26 SDK builds and a $99/yr membership, has its own review latency, and the community is overwhelmingly on Android. Android-first with an iOS-ready codebase is the correct order. |
| Wait for the 1 Nov 2026 `targetSdk` extension instead of shipping on 36 | The extension is a request, not a right, and `targetSdk 36` costs nothing if it is set in the first commit. Deliberately choosing the deadline extension over a one-line configuration is not a trade. |
