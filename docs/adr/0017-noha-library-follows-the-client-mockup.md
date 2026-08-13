# ADR-0017 — The Noha library follows the client's mockup, and the reader gains English

- **Status:** Accepted
- **Date:** 2026-08-13
- **Deciders:** the client, directly
- **Supersedes in part:** `02-SPECIFICATION.md` §5.4 layout, §5.5 script toggle;
  `04-DATA-MODEL.md` §7.1 "there never will be" clause

## Context

The Noha library is the screen a pending member lives in, so it is the screen the client looked at
hardest. Reviewing the build, the client said plainly: *"The nohas section is not as we thought."*

Two gaps, asked and answered the same day:

1. **What a row does.** The specification described a metadata list with a bookmark. The client's
   own mockup sheet shows a crimson play seal, a reciter line under each title, and the chip set
   `All · Popular · New · Saved`. Asked what the play seal should do, the client chose the text
   reader — and added *"and add urdu, roman and english"*.
2. **What the list shows before the committee's content exists.** The client chose 8–10
   clearly-labelled sample rows over a near-empty screen, so the demo at the event looks like a real
   library.

The tension: `15-AI-EXECUTION-CONTRACT.md` §7 forbids machine-translating Noha lyrics, and
`04-DATA-MODEL.md` stated there would never be an English field.

## Decision

**Adopt the mockup's anatomy, and add English as a third *committee-authored* script position.**

- Chips become `All · Popular · New · Saved`; `nohas/{id}` gains `popular` and `recent` booleans.
- Rows gain the play seal, the reciter line and a favourite heart.
- The reader's segmented control offers **only the positions a given noha carries**, opening on the
  member's app language.
- `nohaBodies/{id}` gains `lyricsEn` — **written by a human on the committee, never generated.**
  When it is absent, the English position simply does not appear.
- Sample rows carry real titles and reciter names but **null lyrics**, so every one of them opens
  the pending panel rather than inventing verse. The row's `Sample` badge stays visible.

## Consequences

**Good.** The screen matches what the client showed their community. A member who reads English —
common among younger members of the diaspora — is served without anyone pretending a transliteration
is a translation. The honest-sample approach lets the event demo look complete without a single
fabricated line of scripture.

**The cost, stated plainly.** English renderings are now committee work: someone must write them, and
until they do, English is invisible. That is the intended pressure — the alternative was machine
translation, which is not on the table.

**The prohibition is unchanged where it counts.** §7 still forbids generating, inferring or
back-filling any Noha text. ADR-0017 widens *who may author* a rendering; it does not license a
machine to author one.

**Audio stays out.** The play seal opens the text. FR-175 (no audio in Phase 1) is untouched —
confirmed with the client when this decision was taken.
