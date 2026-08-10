# 00 — Vision

> **Status:** Committed. This document governs *why* the app exists, *who* it is for, and what
> Phase 1 must leave possible. It sets no field names and no acceptance criteria — those live in
> `02-SPECIFICATION.md`, `01-GOALS.md` and `04-DATA-MODEL.md`. When a build decision looks equally
> defensible two ways, this document is the tiebreaker. When it contradicts
> `16-RESEARCH-FINDINGS.md` on a matter of external fact, research wins (see
> `15-AI-EXECUTION-CONTRACT.md` §1).

---

## 1. The institution

**Anjuman Gulzar-e-Qasmi** was established in **1933** in Allahabad (Prayagraj), Uttar Pradesh. It
is a Shia Muslim community organisation whose central work is **azadari** — the organised mourning
of Imam Husain (a.s.) and the Ahlulbayt (a.s.). Its identity mark is the silver **Alam**, the battle
standard. Its stated purpose, in its own words: *"Uniting hearts in the love of Ahlulbayt (a.s.) and
serving humanity since 1933."*

Ninety-plus years of majalis, juloos, nohas, committee service and community record currently exist
in three places: in people's memories, in paper registers, and in WhatsApp. None of those three is
searchable, none is durable, and none of them reaches a member who moved to Dubai in 2011.

This app is the institution's first piece of digital infrastructure. It is not a marketing site and
not an experiment. It is the place where the Anjuman's programme, its archive and its membership
roll become authoritative and permanent.

---

## 2. The problems, precisely

| # | Problem today | What it costs | What the app does |
|---|---|---|---|
| P1 | **Programme updates are scattered across WhatsApp groups.** A majlis time changes; the correction lives in one group, at one moment, and is buried by fifty messages within the hour. | Members arrive at the wrong time or not at all. The committee re-announces the same thing four times. | One authoritative schedule (`events/{id}`), edited once by an admin, pushed to every device. |
| P2 | **Majalis timings are missed.** Azadari runs on the Islamic day — programmes begin *after Maghrib*, several run 23:00→04:00, and Gregorian "today" splits them wrongly. | Shab-e-Ashur listed on the wrong date is not a bug, it is a member missing the most important night of the year. | Server-computed `localDayKey` on a 04:00 venue-local boundary; nights modelled explicitly; admin-entered Hijri is truth (see `16-RESEARCH-FINDINGS.md` §F). |
| P3 | **Announcements are lost in group chats.** Anything older than yesterday is unfindable; anyone who joined the group last week never saw it at all. | Institutional memory decays weekly. | `announcements/{id}` — persistent, dated, searchable, offline-readable, ordered by priority. |
| P4 | **Nohas are scattered across platforms** — a YouTube link here, a PDF there, a photo of a handwritten page in someone's camera roll, Roman Urdu typed inconsistently by whoever had the phone. | A recited tradition survives only as long as someone remembers where the file went. | A single Noha Library with Urdu **and** Roman Urdu, offline, searchable across all three scripts. |
| P5 | **There is no organised archive.** Photographs of the last ten Muharrams are on twelve phones and one dead laptop. | The Anjuman cannot show its own history to its own children. | `gallery_albums` tied to `eventId`, curated by admins, kept members-only. |
| P6 | **A 90-year-old institution has no digital identity.** No canonical member list, no verified way to say "this is the Anjuman speaking", no address for the diaspora. | Anyone can post as the Anjuman. Nobody can prove they are of it. | Registration *is* the membership application; the committee approves; the roll becomes real data. |

None of these is a technology problem in origin. They are all the same problem: **the Anjuman has no
single place that is authoritative.** Everything else in the product follows from fixing that.

---

## 3. Who it serves

**The member.** Frequently 40+, on a sub-₹10,000 Android phone, one-handed, standing in a courtyard
at night, on congested or absent mobile data, reading Urdu more comfortably than English, or reading
Roman Urdu more comfortably than either. This person is not "the average user" of a design system —
they are *the* user. Every performance budget, every offline requirement, every 48 dp tap target and
the whole trilingual system exists for them. If the app is beautiful and this person cannot use it
in an imambargah with one bar of signal, we have failed.

**The committee.** A small number of volunteers who already do this work by hand, at night, between
jobs. They are not trained operators and they will not be trained. The admin portal is inside the
same app, on the same phone, in the same languages — because a committee member will publish
tomorrow's majlis from the back of a car, not from a desktop CMS. Every hour the app costs them is
an hour taken from azadari, so publishing an event must take under two minutes.

**The prospective member and the visitor.** Someone who heard about the Anjuman and installed the
app tonight. They register, and *while their application waits*, they get the Noha Library and the
Gallery in full. This is the single most consequential product decision in Phase 1: an unapproved
account is a **guest in the real building**, not a face at a locked door. A person who reads a noha
on their first evening will still be here when the committee approves them next week.

**The diaspora.** Members in the Gulf, the UK, North America — the people furthest from the
courtyard and most dependent on it. They get the venue's time first ("8:00 PM IST") with their own
local time as a secondary line, never a silent conversion. They also drive two hard constraints:
timezone correctness is not optional, and because some of them are in the EU/UK, membership of a
religious body is Article 9 special-category data — which is precisely why the gallery, the
committee directory and the member list stay behind an authenticated account, always
(`12-PRIVACY-COMPLIANCE.md`).

**Who it does not serve in Phase 1:** the general public, other Anjumans, and children. The app is
declared 18+ (`16-RESEARCH-FINDINGS.md` §C, §G); minors are recorded as family members on a parent's
record with name and relation only.

---

## 4. What we are actually building

> A quiet, offline-capable, trilingual app that tells a member exactly what is happening tonight,
> keeps the Anjuman's nohas and photographs in one durable place, and turns a paper membership roll
> into a living record the committee controls.

Everything else is in service of that sentence.

The register is a **plaque, not a dashboard** (`design-research/00-MASTER-DESIGN-BRIEF.md`). The
design direction — **CHIRAGH**, one silver light in near-total darkness, one crimson seal, elevation
by light rather than shadow, exactly one infinite animation in the entire product — is not styling.
It is the position that in a mourning context, *restraint reads as respect*. Things are removed to
mark significance, never added: Muharram mode desaturates the accent, halves the motion and deletes
the banners.

---

## 5. What "good" looks like in one year

By **August 2027**, if this worked:

1. **Nobody asks "what time is the majlis?" in the WhatsApp group any more.** They open the app,
   because it is faster than typing the question. This is the truest single measure of success.
2. **The committee publishes to the app first**, and WhatsApp becomes the *forward*, not the source.
3. **The azadari season of 1449 AH ran entirely on the app** — every night of Muharram scheduled in
   advance, every change pushed, Shab-e-Ashur and Sham-e-Ghareeban filed on the correct Islamic
   nights, the whole programme readable offline in the imambargah.
4. **The membership roll is real** — a list the committee trusts enough to use for its own
   decisions, with phone numbers that dial and addresses that are current.
5. **The archive has one full season in it**, tied to events, and members show it to each other.
6. **The Anjuman never had a policy incident** — no Play removal, no data breach, no complaint about
   a photograph published without consent.
7. **Cost is still effectively zero** (`16-RESEARCH-FINDINGS.md` §D: ₹0–₹400/month at this scale).
   An institution that survived ninety years should not acquire a monthly bill it cannot predict.

## 6. What "good" looks like in five years

By **2031**, if this compounds:

- The app is **the record of the institution**, not a view onto it — the place a researcher, a
  grandchild, or a new committee goes to find out what the Anjuman did in a given year.
- A **complete noha corpus** in Urdu and Roman Urdu, with audio, sung by the people who sang it.
- The digital platform vision in §7 has largely shipped, **incrementally, on the same data model**,
  without a rewrite and without a migration that lost anything.
- The Anjuman is on an **organisation** Play/App Store account under its own registered name, with
  its own domain, and the app is transferable between generations of committee — the institution
  owns it, not a developer and not one volunteer's Google account.
- Other Anjumans have asked for the same thing, and that is a deliberate business decision to make
  then, with eyes open (§7, multi-Anjuman).

---

## 7. The arc: Phase 1 → the longer vision

The client's Digital Platform Vision document lists far more than Phase 1 ships. **None of the
following is in Phase 1** (see `01-GOALS.md` §Non-goals for the binding list). What follows is the
commitment that the Phase 1 architecture will not *block* them — and, where a future module would be
expensive to retrofit, the specific decision taken now to keep it cheap later.

| Future capability | Phase 1 affordance that keeps it cheap | Cost if we ignore it now |
|---|---|---|
| **Duas, Ziyarat, Amaal, Tasbeeh** | The `nohas` + `nohaBodies` split (list metadata separate from body text so the list streams titles only) is a **general devotional-text pattern**, not a noha-specific one. A Duas module is the same two collections with a different root and the same `{en, ur, urLatn}` body shape. | Low, if the reader UI is built as a text-renderer taking a body document — not as "the Noha screen". |
| **Qur'an** | Same reader contract; the difference is corpus size and the absolute rule that Qur'anic text is never animated, skeletonised or machine-translated (`15-AI-EXECUTION-CONTRACT.md` §7). | Low. Deliberately deferred: a Qur'an module is a content and licensing problem, not an engineering one. |
| **Prayer times, Qibla, Islamic calendar** | `config/calendar` already carries `hijriOffsetDays` and the season bounds; the app already computes a venue-local community day and already treats Maghrib as the day boundary. | Medium. These need device location and sensors — a new runtime permission and a **new Data safety declaration**, so they are a store-listing event, not just a code change. Plan them for one release, not piecemeal. |
| **Muharram planner / night-by-night programme** | `events` already model nights explicitly (`crossesMidnight`, `localDayKey`, `hijri.label`), and Home already switches to a day-by-day schedule between 1 Muharram and 8 Rabi-ul-Awwal. | Very low. Phase 1 is most of the data work already. |
| **Audio archive (noha recitations)** | `gallery_albums/{id}/items` already carries a `type` discriminator; Storage paths and the tiered read rules already distinguish member-visible from approved-only media. | Low to add, **high to run**: audio is the first feature with a real bandwidth bill. Budget alerts (`$5/$20`) exist from day one for exactly this. |
| **Live streaming** | Phase 1's YouTube approach — thumbnail grid in-app, tap opens the YouTube app — extends to a live video with **zero** new ToS surface and zero WebView cost. | Very low, provided nobody "improves" it into an embedded player. Do not. |
| **QR attendance** | Deliberately unbuilt. When it comes, attendance is a **subcollection under the event**, never a counter on the event document (write contention on a hot doc during a juloos). | Low, if that rule is respected. |
| **Digital membership cards** | `users/{uid}` already holds the verified identity, `photoUrl` and `status`. A card is a rendering of data we will already have. | Low. The card is a design task, not a data task. |
| **Richer member profiles / directory** | `users/{uid}` already carries `deceased` and `yearOfBirth`; consents are already per-purpose (`users/{uid}/consents/{purposeId}`), so a *directory listing* consent is a new purpose ID, not a schema change. | Low — **because** consent was unbundled from the start. Retrofitting per-purpose consent onto an existing roll is the expensive version. |
| **Multi-language beyond three** | Every user-facing content field is already a `{en, ur, urLatn}` map with a defined fallback chain, and every UI string is already in ARB. | Low for UI, medium for content: a fourth language means a fourth key in every content map and an admin who can write it. |
| **Multi-Anjuman / white-label** | **Honest answer: this one is not free.** Nothing in Phase 1 blocks it, but collection roots are not tenant-scoped and rules assume a single organisation. | High. This is the correct trade: paying a tenancy tax on every rule, query and index for years, to serve a customer who does not exist, would make the Phase 1 product worse for the members who do. If it happens, it is a deliberate v2 project. Recorded as such in `docs/adr/`. |
| **Payment gateway / online donations** | Out on purpose and likely to stay out: the tax-exempt-donation carve-out (Play) and Apple 3.2.2(iv) are exactly what let a free app collect funds outside itself with no IAP and no nonprofit accreditation. A gateway forfeits that position. | Deliberate. Revisit only with a real reason and an ADR. |

**The architectural promise, in one line:** every future module above is *content plus a reader*,
*content plus a schedule*, or *a rendering of data we already hold*. Phase 1 builds the reader, the
schedule, the identity and the offline substrate — so the additions are content problems, not
rewrites.

---

## 8. What we will not trade away

These outrank velocity, feature count, and visual ambition. They are the reasons to say no.

1. **Reverence.** No confetti, no bounce, no festive register. The names of Allah, the Prophet ﷺ,
   the Ahlulbayt (a.s.), Qur'anic text and Noha lyrics are never animated, scrambled, particle-ised,
   or used as a loading skeleton. The Alam is not a spinner.
2. **The budget phone.** A feature that only works well on a flagship is not shipped; it is tiered
   down or dropped. 60 fps on entry-level Android beats 120 fps on a Pixel.
3. **Offline.** A member in an imambargah with no signal must still be able to read the schedule,
   the nohas and the announcements. Offline is a feature, not a degraded mode.
4. **Members' data.** Names, phone numbers, addresses and photographs of a religious community are
   the most sensitive thing we hold. Security Rules are the requirement; features adapt to them.
   The member list is never shared, never exported to a third party, never used for analytics.
5. **The committee's time.** If an admin workflow takes longer than the WhatsApp message it
   replaces, they will go back to WhatsApp and the app dies quietly.
6. **The institution's ownership.** Every credential, key, account and asset is documented and
   handed over (`11-RELEASE-PLAYBOOK.md`). Nothing about this app may depend on one person.

---

## 9. Open questions

| # | Question | Recommendation |
|---|---|---|
| V1 | **Current membership size** is unknown to the build team, so adoption targets in `01-GOALS.md` are expressed as percentages of the committee's own roll rather than absolute numbers. | Ask the committee for the roll size before launch so the day-90 adoption target has a denominator. |
| V2 | **Does the Anjuman hold a registered society/trust number and certificate?** It is needed on the donation screen (`config/donation.registrationNumber`) and for the later organisation-account transfer. | Collect it during Day 0 with the donation QR and payee name; blocked otherwise (`16-RESEARCH-FINDINGS.md` — unresolved item 1). |
| V3 | **Who owns editorial judgement on the archive** — which photographs of which people may be published, and how a member asks for their own photo to be removed? | Assign a named committee member as the content owner in `13-CONTENT-GUIDE.md`; the removal path is a DPDP erasure obligation, not a courtesy (`12-PRIVACY-COMPLIANCE.md`). |
| V4 | **Is there an existing paper or Excel membership roll to import?** It would change the first-week experience from "empty roll" to "recognise your own record". | If it exists, treat import as a Day 7 seeding task with explicit consent handling; if not, the roll builds organically and that is acceptable. |
