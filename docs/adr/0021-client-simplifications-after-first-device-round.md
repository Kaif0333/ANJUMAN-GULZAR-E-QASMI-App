# ADR-0021 — Client simplifications after the first device-testing round

**Status:** Accepted — client direction, 2026-08-19.
**Supersedes in part:** 02-SPECIFICATION.md §5.4 (GAL/ADG), §5.6 (CMT/ADC), §5.7 (YTL), §5.14 (NTC permission timing), §5.1 (HOM header), §3 (SPL/ONB logo); 06-DESIGN-SYSTEM.md §4 (wordmark); 13-CONTENT-GUIDE.md (sort order).

## Context

The committee tested the event build on real phones for a week and came back
with fifteen findings. Several are defects (recorded in the commit that
accompanies this ADR); the rest are **direction** — the client overruling a
specified behaviour. Each of those is recorded here so a later review does
not "correct" the app back to the specification.

The standing rule (CLAUDE.md, `docs/15` §1): when the client overrules the
spec, the spec changes. What follows is the spec changing.

## Decisions

### D1 — No visible sort-order fields, anywhere
`sortOrder` stays in the data model (the rules require it, the lists use it),
but **no editor shows it**. It is assigned automatically: new items append
(`sortOrder = now.millisecondsSinceEpoch`), and where the committee cares
about order — gallery items — they drag. The "Protocol order, not
alphabetical" field on the committee editor and the "Order" field on the
video editor are gone. *Client:* "why is order in many sections, what is the
use of it?"

### D2 — A committee entry is a name, a designation, and optionally a phone
`whatsappE164` is withdrawn from the editor and from the member-facing card.
One number per person; the app never dials or messages it, so "which app" is
not a question the Anjuman needs to ask. The field stays in the rules'
`hasOnly` so existing documents remain valid; nothing writes it.
*Client:* "already number is asked, why again WhatsApp number?"

### D3 — Publishing a gallery album is one action, not two
The album editor no longer opens on a "Save as draft" primary. Flow: tap
**Add photographs**, pick, and the album is created **published** with the
upload. Title is optional — an untitled album is named by its date. Draft
remains available as a secondary "keep private for now" toggle, because a
committee member assembling a large album over a week still needs it. The
same applies to the video editor. *Client:* "why create a draft every time?
It should be easy and quick."

### D4 — The Gallery carries documents
A fourth item kind, `document`, for **PDF** files up to 20 MB, stored under
the album's Storage path with a display `name`. Members see a document tile
and open it in the system viewer. PDF only — it is the one format every
Android device opens without an extra app, and the one a committee actually
circulates. Word/Excel/raw video files are **not** accepted; video remains
YouTube links (ADR-0018). Rules: `docs/05` §5 items, §6 `isDocument`.
*Client:* "the gallery must accept all type of document file like jpg, png,
pdf, everything."

### D5 — Notification permission is asked on first entry to the shell
The spec deferred the Android 13+ notification prompt to "a moment of value".
The client wants the conventional first-launch prompt. It is asked **once**,
immediately after the member first reaches the shell, with the system dialog
— never a custom form. A refusal is remembered and never re-asked by the app;
Settings shows where to turn it on. **No storage permission is requested**,
and none is declared: the Gallery uses the Android Photo Picker, which needs
none (constraint C10), and asking for one would be both pointless and a Play
policy finding. *Client:* "a pop-up appears to ask permissions like other
apps."

### D6 — Language purity
A member who chose English or Roman Urdu sees **no Urdu script** in chrome:
the Nastaliq wordmark on onboarding and the Urdu line under the Home greeting
are rendered only for `ur`. The **logo badge is part of the logo** and is
exempt — it is artwork, not copy. *Client:* "when user is opting for English,
why again showing Urdu."

### D7 — The Home greeting addresses the member
Under "Assalamu Alaikum" the app shows the **member's own name**
(`displayName` from `users/{uid}`), not the organisation's Urdu name.
Falls back to nothing — never to a placeholder — while the record loads.

### D8 — The Home header is the wordmark, not the eyebrow
"GULZAR E QASIMI", set as a display wordmark (06 §4 type ramp), in place of
the uppercase tracked eyebrow "ANJUMAN GULZAR E QASIMI". The word *Anjuman*
is dropped from the header only; the full name stays everywhere else.
*Client:* "make it look as a brand."

### D9 — The supplied logo, not a drawing of it
Splash, onboarding, About and the download page render
`assets/brand/logo_mark.png` — the client's artwork with its plate keyed out.
The procedural `AlamMark` path remains only as the app-icon source and the
hold-screen glyph. *Client:* "the logo is wrong, make it exact as I have
given."

### D10 — No "Sample", "Draft" or "Not verified" badges in member-facing UI
Status words belong in the admin editors only. The donation screen's
"Sample" tag on the UPI ID is removed. *Client:* "unprofessional and not
production ready."

### D11 — Majalis and Gallery follow the client's reference layouts
The client supplied two reference screens in chat on 2026-08-19 (described
here because the images themselves are not in the repository).
Majalis: title left with the hero image right, Upcoming/Past segmented
control, date-block rows with a venue thumbnail. Gallery: "By Events"
horizontal cards over an "All Albums" list with thumbnail, date and count.
**Layout and hierarchy follow the references; colour stays the brand palette
(06 §2) — the references' gold accent is not adopted.** The Majlis editor
gains a venue/cover image (`events.imageUrl`, already in the rules).

### D12 — The first administrator is created by the app, not the console
`claimFirstAdmin` (functions/src/membership.ts): an allow-listed committee
address that signs in while no other admin exists is promoted with a real
claim. Hand-editing `roles/{uid}` in the console is no longer a supported
path — it cannot set the claim, and Storage then refuses the admin's uploads.

### D13 — A document-only album is visible (added 2026-08-23)
`gallery_albums.documentCount` (optional, additive) counts `document` items in
the same batch as `itemCount`; an album is visible to members when it holds a
photograph **or** a document. A programme PDF alone is a reason to open an
album. Video-only albums still stay on the Videos screen.

### D14 — The tab is "Events"
The client's reference names the tab *Events*; the member-facing label is
**Events** / **تقریبات** in every locale. Code identifiers stay `majalis`.

### D15 — Review-driven hardening (2026-08-23)
From the adversarial review of the merged tree, all additive: `events.thumbUrl`
(the 480 px derivative cards decode); covers are written on album create only
and are the 480 px derivative; PDFs are checked for `%PDF-`; document tiles
open `https` only; the notification ask fires on arrival in the shell, not on
the tier flip; notification channels are created from an `Application`
subclass; `deleteAccount` refuses an administrator (demote first).

## Consequences

- `docs/02` §5.4, §5.6, §5.7, §5.14 and `docs/13` are amended by reference to
  this ADR rather than rewritten; the FR numbering is unchanged.
- `sortOrder` and `whatsappE164` survive in the rules so that no migration
  is needed and no existing document becomes invalid.
- Test coverage: `rules-tests` gains admin write tests with the editors'
  real payloads; `test/` gains the language-purity and greeting tests.
