# ADR-0014 — Gulzar for Nastaliq, Noto Naskh Arabic for UI chrome; all fonts bundled

> Governs which typefaces ship, under which licences, how they are delivered, and which script is used
> at which size. Binds `pubspec.yaml` font declarations, `lib/theme/tokens/type.dart`,
> `lib/theme/nastaliq_metrics.dart`, and the Play Asset Pack configuration.

**Status:** Accepted — 2026-08-10 · **Deciders:** lead engineer, with the design brief's typography section
**Supersedes:** the family choice in `design-research/00-MASTER-DESIGN-BRIEF.md` §Typography (which names
Noto Nastaliq Urdu as the primary face) — per `docs/15-AI-EXECUTION-CONTRACT.md` §1,
`docs/16-RESEARCH-FINDINGS.md` §E outranks the design brief on licensing and font facts.

## Context

**Licensing first.** Bundling a font is redistribution, and there is no defensible way to ship a face
whose licence we cannot cite (research §E). **Gulzar**, **Noto Naskh Arabic** and **Noto Nastaliq
Urdu** are all SIL OFL 1.1. **Jameel Noori Nastaleeq — the face most Urdu readers in India expect, and
the one a designer or an agent reaches for by habit — has no published licence at all**, so it is
prohibited outright.

**Typography second.** Nastaliq's natural line-height ratio is around 2.0, and **Nastaliq at
`height: 2.0` destroys a 44 dp button**. Every widget with an imposed height — `ListTile`, `Chip`,
`Tab`, `AppBar.title`, buttons — clips or floats it, so Urdu UI chrome needs a Naskh face at 14–16 sp.

## Decision

| Role | Family | Size |
|---|---|---|
| Urdu verse, Noha lyrics, Urdu headings, any Urdu run ≥ 16 sp | **Gulzar** (Nastaliq) | 20–26 |
| Urdu UI chrome — buttons, tabs, chips, nav labels, form labels, errors | **Noto Naskh Arabic** | 14–16 |
| Roman-Urdu verse | **Gulzar** (its matching Latin) | per the Latin scale |
| Latin UI chrome and all numerals | **Inter Variable** (`tnum`) | per the Latin scale |
| Fallback chain | `['Inter', 'Gulzar', 'NotoNastaliqUrdu', 'NotoNaskhArabic']` | — |

- **Four bundled families**, two delivery mechanisms. Bundled in the binary; never `google_fonts`
  runtime fetch. OFL licences registered via `LicenseRegistry.addLicense()` so they appear on the
  app's licence page (FR-220). **Base APK: Inter Variable + Noto Naskh Arabic. On-demand Play Asset
  Pack: Gulzar + Noto Nastaliq Urdu** — the Nastaliq faces run 300 KB–1.5 MB on their GSUB/GPOS
  tables and English-only members never download them. Largest single size win.
- **Measure, never hardcode, the line-height ratio.** `lib/theme/nastaliq_metrics.dart` computes
  `TextPainter.preferredLineHeight / fontSize` at runtime and no `TextStyle.height` may go below it.
  Clipping is always caused by a `height` under the natural ratio, a fixed-height ancestor, or
  `TextHeightBehavior(applyHeightToFirstAscent: false)` — never by Flutter clipping to font metrics.
- **`TextLeadingDistribution.proportional`** for multi-line Urdu body, **`even`** for single-line
  Nastaliq in a bounded container; `StrutStyle.forceStrutHeight: true` is forbidden (a strut is a floor,
  never a ceiling). **Never** `TextOverflow.ellipsis` on RTL (use `fade` + `maxLines`),
  `TextAlign.justify` on Urdu, or `letterSpacing` on Nastaliq (it breaks the joined script).
- **Do not subset the Nastaliq face** — subsetters mistake ligature targets for unused glyphs. If ever attempted: `--layout-features='*'`, keep U+200C/200D and U+2066–2069, and **diff-render the real Noha corpus** before and after. (`--tree-shake-icons` does not apply to text fonts at all.)

## Consequences

**Positive**

- Every shipped face has a citable OFL licence; the licence page is truthful and legal exposure is nil.
- Gulzar's matching Latin sets Urdu and Roman Urdu in one voice — a Roman-Urdu line no longer reads as
  a different document to the member switching between them. Naskh chrome gives buttons, tabs and chips
  predictable heights, so the 44–48 dp tap target and Nastaliq coexist, and asset-pack delivery keeps
  the download small for English-reading members.

**Negative — what this costs**

- **Members will notice it is not Jameel Noori** — the face Urdu readers in India know from print.
  Gulzar is a fine Nastaliq but not that one; a real perception cost accepted for a defensible licence.
- **Four families in the graph** (Gulzar, Noto Naskh Arabic, Noto Nastaliq Urdu fallback, Inter), each with weight files in the size budget. The fallback chain must be set on every text style or a stray Latin glyph inside an Urdu string falls back to a random system face.
- **The Play Asset Pack is a build-and-CI tax**: an install-time failure path, an Android-only mechanism (iOS ships the face in the bundle), and a "font not yet downloaded" state the language switcher must handle gracefully.
- **The design brief's Urdu type scale must be re-derived** — its `height` values (`urVerse` 2.05,
  `urVerseSm` 2.10, `urBody` 1.95) were authored against Noto Nastaliq metrics, so they are now
  starting points to check against Gulzar's measured ratio, never to lower below it.
- Nastaliq is unusable in most Material widgets (ADR-0010's `hide` list is the enforcement), and because
  text selection on RTL Nastaliq is Flutter's least-tested path, Noha lyrics must offer **Copy** and
  **Share** instead of character selection.

## Open questions

**Resolved:** Gulzar's Latin is used for Roman-Urdu **verse** only; all UI chrome and numerals are
Inter, so no dependency is placed on a `wght` axis or `tnum` in Gulzar. (The Latin scale in
`docs/06-DESIGN-SYSTEM.md` §9.2 is specified in off-grid `fontVariations` weights 510/560/590/680 plus
`FontFeature.tabularFigures()`, which is exactly why Inter Variable is bundled rather than dropped.)

Still open: the **natural line-height ratio of both Nastaliq faces** must be measured on device
(research, *Unresolved* #7): let `nastaliq_metrics.dart` measure at startup and have the tokens
consume that measurement, so no number is ever copied from a blog.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| **Jameel Noori Nastaleeq**, or Mehr Nastaliq Web | Jameel Noori has **no published licence** — unquantified legal risk on a client's production app. Mehr is CC BY-SA 4.0, whose ShareAlike ambiguity makes it unsafe to bundle without written permission; CC is explicitly not recommended for typefaces. |
| Noto Nastaliq Urdu as the primary face (the design brief's original choice) | Correctly licensed and retained as the fallback, but it has no matching Latin, so Roman Urdu would need a fourth unrelated family and would read as a different document. |
| `google_fonts` runtime fetch, or system fonts for Urdu | Runtime fetch breaks offline use — the core scenario — and is a third-party transfer with an adverse European precedent. System fonts are wildly inconsistent across Android OEMs; many budget Indian devices have no Nastaliq at all and fall back to Naskh or tofu. |
| Nastaliq for UI chrome as well | `height: 2.0` destroys a 44 dp button and puts Nastaliq inside the fixed-height widgets where it clips. |
