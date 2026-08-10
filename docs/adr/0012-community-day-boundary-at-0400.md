# ADR-0012 — The community day begins at 04:00 venue-local, not midnight

> Governs the definition of "today" throughout the app: the denormalized `events/{id}.localDayKey`,
> the "Today's Majlis" query, the season day-by-day schedule, and the scheduled reminder Function.
> The single implementation is `functions/src/time/communityDay.ts`; see `docs/04-DATA-MODEL.md` §6.2.

**Status:** Accepted — 2026-08-10
**Deciders:** Lead engineer
**Related:** ADR-0011 (the Hijri day, a different boundary), `docs/16-RESEARCH-FINDINGS.md` §F

## Context

Majalis do not respect midnight. A majlis starts at 20:00 and ends at 23:00; **Shab-e-Ashur runs
23:00 → 04:00**; the Sham-e-Ghareeban programme begins after Maghrib on the 10th and continues into
the small hours. With a civil-midnight boundary three things break at once: at 22:45, mid-majlis, the
Home screen's "Today" card disappears; an all-night programme files under **two** days or under the
morning it ended; and "tomorrow's schedule" shown at 01:00 is the wrong night.

Underneath sits a second problem — **clock skew on cheap Android is real**, so `DateTime.now()` cannot
be trusted for ordering or for "is it today".

## Decision

**The community day runs 04:00 venue-local → 03:59:59 the next venue-local morning.** Every event
carries a server-written `localDayKey` (`YYYY-MM-DD`) computed on that boundary from `startAt` and
`tzId`, so "today's majlis" is a single equality filter — the cheapest query in the app.

```ts
// functions/src/time/communityDay.ts — the ONLY implementation. Never inline this logic.
export function communityDayKey(instant: Date, tzId: string): string {
  const p = new Intl.DateTimeFormat('en-CA', { timeZone: tzId, year: 'numeric', month: '2-digit',
    day: '2-digit', hour: '2-digit', hour12: false }).formatToParts(instant);
  const get = (t: string) => p.find(x => x.type === t)!.value;
  const y = +get('year'), m = +get('month'), d = +get('day');
  const hour = +get('hour') % 24;             // some ICU builds emit 24 for midnight
  const utcNoon = Date.UTC(y, m - 1, d, 12);  // noon anchor: immune to DST arithmetic
  return new Date(utcNoon - (hour < 4 ? 86_400_000 : 0)).toISOString().slice(0, 10);
}
```

- **Format first, shift the civil date second.** Subtracting four hours from the instant is wrong
  across a DST transition. India has had no DST since 1945, but `tzId` is a field, not a constant, and
  a diaspora branch is a Phase 2 certainty.
- **Storage contract:** UTC `Timestamp` + `tzId` (the **venue's** zone, never the viewer's) +
  `localDayKey` + `crossesMidnight`. The offset `+05:30` is never hardcoded anywhere.
- **The Function owns the key** — written on create, recomputed on any change to `startAt` or `tzId`.
  The client computes **today's key only**, from a server-offset-corrected clock, and never recomputes
  a stored one.
- **Display venue time** ("8:00 PM IST") to everyone, with the viewer's local time as an optional
  secondary line. Never silently convert.
- This is **not** the Hijri boundary. The Islamic day begins at **Maghrib** (ADR-0011): `localDayKey`
  answers "which evening's programme is this", `hijri.d` answers "which Islamic day", and two events
  on one `localDayKey` may carry different `hijri.d`.

## Consequences

**Positive**

- The Home card stays correct for the whole duration of the event a member is attending — precisely
  when they are most likely to open the app.
- An all-night programme files once, under the evening it began, and `crossesMidnight` drives the
  "8 Sep 23:00 → 9 Sep 04:00" rendering without a second document.
- "Today's majlis" is one equality on an indexed field: roughly five document reads for the whole Home
  screen instead of a season scan.
- Server-authoritative and timezone-explicit, so a diaspora venue is a data change, not a code change.

**Negative — what this costs**

- **A genuine 02:00–04:00 event files under the previous day.** For majalis that is exactly right; for
  a hypothetical 03:00 sehri notice it is not. `docs/14-ADMIN-GUIDE.md` must state that the day rolls
  at 04:00.
- **"Today" changes at 04:00, not midnight**, which will surprise an admin checking the portal at
  01:00 and a developer debugging at 02:00. Every test asserting on "today" must pin a fake clock.
- **`localDayKey` is denormalized** and can drift from `startAt`. Any edit path touching `startAt` or
  `tzId` that forgets to recompute silently corrupts the schedule — and a **manual edit in the Firebase
  console bypasses the Function entirely**. Rule: events are edited through the admin portal only.
- The constant `4` is a cultural judgement, not a derived value. It is right for Prayagraj majalis
  timing, and it is asserted here so no future agent "fixes" it to midnight.
- The client needs a server-time offset before it can compute today's key, adding a dependency from
  Home's first paint to the bootstrap sequence.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Civil midnight | The Home card vanishes mid-majlis, all-night programmes file under the wrong day, and "tomorrow" at 01:00 is wrong. This is the bug the ADR exists to prevent. |
| Sunset/Maghrib boundary for `localDayKey` | Correct for the *Islamic* day — which is what `hijri.d` records — but it varies daily by location, needs a solar calculation on the client, and cannot produce a stable indexable string for a cheap equality query. |
| Query by `startAt` range instead of a day key | A range query per screen instead of one equality, more index pressure, and the 04:00 rule still has to live somewhere — just in more places. |
| Client-side computation of the stored key | Budget Android clocks are frequently wrong and two clients would disagree about an event's key. The key is data; data is server-written. |
| A local wall-clock string instead of UTC + `tzId` | Loses global ordering, reminder computation, and any ability to show a diaspora viewer their own time. |
