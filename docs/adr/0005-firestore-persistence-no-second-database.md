# ADR-0005 — Firestore offline persistence is the local database; no second store

> Governs local persistence and the offline-first behaviour of the app. Binds `bootstrap.dart`
> (cache configuration), `lib/app/startup/cache_warmer.dart`, `lib/core/prefs/prefs.dart`, and the
> staleness surface (`isFromCache` / `hasPendingWrites`) in every repository.

**Status:** Accepted — 2026-08-10
**Deciders:** Lead engineer
**Related:** ADR-0009 (repository layer), `docs/16-RESEARCH-FINDINGS.md` §D, §H

## Context

Members read this app in an imambargah at night: thick walls, poor signal, prepaid data. Offline
reading of the Noha Library, the gallery and the majalis schedule is a requirement, not a nicety.

The usual answer — a local database mirroring the server — is unavailable:

- **Isar is unmaintained** ([isar#1581](https://github.com/isar/isar/discussions/1581)).
- **Original Hive is abandoned.**

Meanwhile **Firestore's offline persistence is already on by default on mobile**, with a 100 MB
default cache, and it already handles the hard parts: write queueing, conflict-free replay on
reconnect, and per-document freshness metadata.

## Decision

**Firestore persistence is the local database.** No Isar, no Hive, no Drift, no sqflite, no
ObjectBox. Alongside it, exactly two other stores:

| Store | Holds |
|---|---|
| Firestore persistent cache, `CACHE_SIZE_UNLIMITED` (practical target ~200 MB) | every document the member has read: nohas, bodies, albums, events, announcements, config |
| `shared_preferences` | scalars only — `localePref`, `onboardingSeen`, device tier + watchdog demotion, last-seen notification id, consent-notice hash |
| `assets/seed/seed_v1.json` (bundled) | a small respectful seed so **first launch with no network** still shows content |

Three obligations follow and are not optional:

1. **Cache warming is deliberate.** Persistence does **not** pre-fetch. An offline query returns only
   what is already cached — an empty list, not an error. `cache_warmer.dart` runs after bootstrap and
   pulls the bounded sets the tiered model guarantees a member can read: featured nohas, the current
   season's events, the latest announcements, `config/*`. Every warm query carries a `limit()`.
2. **Staleness is surfaced, never hidden.** Repositories propagate `metadata.isFromCache` and
   `hasPendingWrites` into the domain layer so the UI can show the offline chip and "showing saved
   copy" honestly (`docs/02-SPECIFICATION.md` state matrix).
3. **The cache is not encrypted by the app.** It relies on OS device encryption. This is recorded in
   the threat model in `docs/05-SECURITY.md`; nothing more sensitive than the member's own profile
   and public devotional content is ever cached.

## Consequences

**Positive**

- One source of truth, one query language, one set of models. No sync layer to write, and no class of
  bug where local and remote disagree — historically the largest source of defects in offline apps.
- Zero added binary size and zero native build risk (no NDK artefacts, no FFI, no per-ABI `.so`).
- No unmaintained dependency in the persistence layer, which is the one layer that can lose a
  member's data.
- Reconnect replay of queued writes (a favourite toggled in airplane mode) is free.

**Negative — what this costs**

- **No offline full-text search across three scripts.** Firestore's only offline-capable predicate is
  the `searchTokens` array — one `arrayContains` on the **leading** normalised term per collection
  (Firestore permits only one per query), with the remaining terms filtered client-side — which is
  **whole-word** matching on a normalised token bag. Server-side prefix expansion is deliberately not
  stored (`docs/04-DATA-MODEL.md` §6.4). Fuzzy matching and mid-word matching in Nastaliq are simply
  not available in Phase 1. If the community asks for them, that is a new ADR (`hive_ce` or `drift`
  as an index alongside Firestore, never as a replacement).
- **Empty results offline look like "no content".** Every list needs a distinct *offline-and-not-yet-
  cached* empty state, separate from *genuinely empty*. That is extra design and extra tests.
- **Cache warming costs document reads** on every cold start where the data has changed, and reads are
  what Firestore bills. Warming sets are therefore bounded and `limit()`ed; an unbounded warm query
  would be a bill-shock source exactly like an unbounded `snapshots()`.
- **No relational queries, no joins, no aggregation** locally. Anything cross-collection is a
  denormalisation decision in `docs/04-DATA-MODEL.md` (this is why `localDayKey` and `searchTokens`
  exist).
- An unlimited cache grows with use. We set a practical ceiling near 200 MB and keep total app RSS
  under the 250 MB budget; a member with years of gallery browsing must never see the OS evict the
  app for size.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| **Isar** | Unmaintained (isar#1581). A dead database under a member register is an unacceptable risk. |
| **Hive** (original) | Abandoned by its author. |
| `hive_ce` (community fork) | Alive, but it would be a *second* store to keep in sync with Firestore for a capability (full-text search) Phase 1 does not ship. Reserved as the documented option if search requirements grow. |
| **Drift / sqflite** | Real SQL and real FTS, but requires a hand-written sync layer, migrations, and conflict resolution — days of work and the largest bug surface in the app, to duplicate what Firestore's cache already does. |
| ObjectBox | Same duplication cost, plus native artefacts in every ABI against a ≤ 25 MB delivery budget. |
| Firestore **bundles** (`loadBundle`) for the seed | Attractive and still on the table for a future release, but it requires a build-time bundle generation step in CI; a plain JSON asset achieves first-run-offline today with no pipeline. |
| Disable persistence, rely on network | Fails the core use case — reading nohas in an imambargah with no signal. |
