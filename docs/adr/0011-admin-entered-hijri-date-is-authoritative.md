# ADR-0011 — The admin-entered Hijri date is authoritative; calculated dates are a marked hint

> Governs how Hijri dates enter, are stored in, and are displayed by the app. Binds
> `events/{id}.hijri{y,m,d,label,source}`, `config/calendar.hijriOffsetDays`, the admin event editor,
> and every surface that renders an Islamic date. See `docs/04-DATA-MODEL.md` §6.3.

**Status:** Accepted — 2026-08-10
**Deciders:** Client (content is admin-entered, decision #8), lead engineer
**Related:** ADR-0012 (the Gregorian day key), `docs/16-RESEARCH-FINDINGS.md` §F

## Context

**Hijri dates in India follow local moon sighting, not calculation.** This is not an approximation
problem that a better library solves. **Umm al-Qura is the Saudi civil calendar**, computed for Mecca
— *structurally* wrong for Prayagraj, not merely imprecise. Tabular algorithms disagree with sighting
and with each other. And **Sunni and Shia committees in the same city can announce different dates**,
as can two Shia committees.

For this community the consequence is concrete. The whole azadari season — **1 Muharram to
8 Rabi-ul-Awwal** — hangs off one announcement. A calculated calendar that puts Ashura on the wrong
Gregorian day sends every member to the imambargah on the wrong night, and the app becomes the reason
they missed it. The committee that announces the date is the authority; the app's job is to publish
what they announced.

## Decision

**The admin-entered Hijri date is the source of truth.** Every event carries
`hijri: { y, m, d, label{en,ur,urLatn}, source: 'admin' | 'calculated' }`.

| `source` | Meaning | UI obligation |
|---|---|---|
| `'admin'` | The committee entered it. **Authoritative.** | Render plainly: "10 Muharram 1448". |
| `'calculated'` | Derived from `localDayKey` + `config/calendar.hijriOffsetDays`. | **Must be visibly marked approximate** — "10 Muharram 1448 (approx.)" — in all three locales, and may never be used for anything a member acts on. |

Supporting decisions:

- **One global `hijriOffsetDays` (−2..+2) in `config/calendar`**, set by an admin after the local announcement and applied to every calculated date at once. `seasonStart` / `seasonEnd` sit in the same document as `localDayKey` bounds so Home can switch to day-by-day season mode.
- **`hijri.label` is a first-class field**, not decoration — "Shab-e-Ashur", "Chehlum",
  "Sham-e-Ghareeban" is what members search for. It is an `{en, ur, urLatn}` map like every other
  user-facing string and every locale's value is tokenised into `searchTokens`.
- **The Islamic day begins at Maghrib.** A 21:00 programme on the Gregorian day whose daytime was 9 Muharram carries `hijri.d = 10`. Therefore **two events sharing one `localDayKey` may legitimately carry different `hijri.d`**, and no query, sort or UI may assume otherwise.
- The `hijri` package (v3.0.1) generates the hint and pre-fills the admin form and nothing else; it is
  never the displayed truth, and it is tested against
  [dralshehri/hijridate](https://github.com/dralshehri/hijridate) as an oracle.
- Notifications, reminders and "today's majlis" are driven by `startAt` / `localDayKey` — Gregorian,
  server-computed — **never** by a Hijri value.

## Consequences

**Positive**

- The app can never contradict the committee: when the announcement comes late or differs from
  neighbouring cities, the admin types the date and every screen is correct.
- Nights are modelled honestly. Shab-e-Ashur and Sham-e-Ghareeban land on the Hijri day the community
  actually observes — the single most important correctness property in the product.
- Search works the way members think: they search "Chehlum", not "20 Safar". And one offset field
  fixes an entire season's hints in a single edit, with no deployment.

**Negative — what this costs**

- **Data-entry burden on volunteers, every season.** Roughly forty events each need a Hijri day typed
  and checked. If the admin skips it the member sees "(approx.)" everywhere — degraded but never
  wrong, which is the correct failure mode.
- **A wrong admin entry propagates silently** to the detail screen, the schedule and any share text.
  The admin editor must show the calculated value beside the entered one and warn on a divergence
  greater than the configured offset — a review affordance, not a block.
- **No Hijri→Gregorian search or navigation.** "Everything on 8 Muharram across years" needs a
  composite index we have not budgeted; Phase 1 browses by Gregorian date and by label.
- **The offset is global**, so it encodes one sighting authority. A diaspora branch or a second city
  observing a different date breaks the model — a Phase 2 problem needing a per-venue offset.
- Any UI rendering a calculated date must carry the "(approx.)" marker in three locales — an easy
  omission, so it is a checklist item in `docs/09-QA-TEST-PLAN.md`.

## Open questions

Whether `hijri` v3.x still exposes a **moon-sighting adjustments API** is `UNVERIFIED` (research,
*Unresolved* #4). It does not block: if the API is gone, the hint is the tabular value plus
`hijriOffsetDays`, which is what we apply anyway.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Umm al-Qura (`ummalqura_calendar`) | The Saudi **civil** calendar, computed for Mecca. Structurally wrong for an Indian sighting-based community. |
| A tabular/arithmetical Hijri algorithm as truth | Disagrees with local sighting by up to two days, and disagrees between implementations. It would put Ashura on the wrong night. |
| An external moon-sighting API | No authoritative source for *this* committee's announcement; adds a network dependency to a screen that must work offline; and it still would not match when local committees differ. |
| Store only the Gregorian date and compute Hijri at render time | Loses `label` — the field members actually search — and makes every displayed Hijri date an approximation with no way to correct an individual event. |
| Per-event offset instead of a global one | More precise in theory; in practice it multiplies the volunteer data entry and invites inconsistency within a single season. |
