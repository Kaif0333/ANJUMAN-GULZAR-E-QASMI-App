# ADR-0010 — All Material imports go through one barrel file

> Governs how the app imports Flutter's widget libraries. Exactly one file may import
> `package:flutter/material.dart`; everything else imports `lib/ui/ui.dart`. Binds
> `docs/03-ARCHITECTURE.md` §3 and `tool/check_material_imports.dart`.

**Status:** Accepted — 2026-08-10
**Deciders:** Lead engineer
**Related:** ADR-0014 (why `ListTile`/`Chip` are hidden), `docs/16-RESEARCH-FINDINGS.md` §B

## Context

**Material and Cupertino were frozen in the Flutter SDK on 7 Apr 2026** and are moving to standalone
`material_ui` / `cupertino_ui` packages. `package:flutter/material.dart` already emits a deprecation
warning ([flutter#183615](https://github.com/flutter/flutter/issues/183615)). Material 3 Expressive
and Liquid Glass are not in Flutter and the team is not accepting contributions for them.

A Flutter app of this size has that import at the top of two to three hundred files. When the split
lands, an app that imported it directly faces a repository-wide mechanical edit — the kind of change
that is trivial for a human with a working IDE and genuinely risky for an agent working across
sessions with a partial view of the tree.

There is a second, unrelated problem the same seam solves. This is an RTL app whose primary script is
Nastaliq, and **Nastaliq must never sit in a fixed-height box** (research §E). Several Material
widgets impose heights by construction — `ListTile`, `Chip`, `Divider` — and they are exactly the
widgets an agent reaches for by reflex. Likewise `Colors` and `Theme`: the token system in
`lib/theme/` is the only palette, and `Colors.red` compiles perfectly.

## Decision

```dart
// lib/ui/ui.dart — the only file allowed to import package:flutter/material.dart.
export 'package:flutter/material.dart' hide Card, Chip, ListTile, Divider, Colors, Theme;
export 'package:flutter/widgets.dart';
export 'package:flutter/services.dart'
    show Clipboard, ClipboardData, DeviceOrientation, FilteringTextInputFormatter,
         HapticFeedback, LengthLimitingTextInputFormatter, SystemChrome,
         SystemUiOverlayStyle, TextInputFormatter, appFlavor;
export '../theme/agq_tokens.dart'; export '../core/perf/perf.dart'; export '../core/motion/motion.dart';
```

- Every other file in `lib/` imports `ui/ui.dart` and nothing from `package:flutter/material.dart`.
  **One exception, mechanically required:** `lib/theme/**` may import Material directly, because the
  `hide Theme` in the barrel makes `Theme.of(context)` unreachable and the token extension has to
  resolve it (`AGQTokens.of(context)` calls `Theme.of(context).extension<AGQTokens>()`). The
  allow-list is exactly `lib/ui/ui.dart` **and** `lib/theme/**`; nothing else in `lib/` may.
- `tool/check_material_imports.dart` **(Day 1 — not yet written; until it lands the inline grep in
  `.github/workflows/ci.yml` is the only Material check)** runs in the same CI job as
  `flutter analyze` and fails the build on any violation. This is the only enforcement that works —
  the IDE will keep offering the direct import forever.
- The `hide` list is load-bearing, not stylistic. Replacements live in `lib/shared/widgets/`:
  `AgqCard`, `AgqRow` (the `ListTile` substitute, height-free), and a hairline rule from the token
  set instead of `Divider`.
- Exporting the token classes and the `Perf` / `Motion` scopes from the same barrel means the correct
  colour, duration and tier APIs arrive with the same import that the widgets do.

## Consequences

**Positive**

- The `material_ui` migration is a one-file change: swap the export, adjust the `hide` list, run the
  analyzer. Against a frozen library with a published direction, this converts an unbounded future
  risk into a bounded one.
- `Colors` and `Theme` are unreachable, so `docs/15-AI-EXECUTION-CONTRACT.md` §6's "never hardcode a
  colour" becomes a compile error instead of a review comment.
- `ListTile` and `Chip` are unreachable, so the most common way to break Nastaliq rendering cannot be
  written by accident.
- One import line per file instead of three or four (widgets, material, services, tokens).

**Negative — what this costs**

- **The barrel is a lie about provenance.** A reader cannot tell from the import whether `AnimatedBuilder`
  came from `widgets.dart` or something else, and IDE "go to definition" takes one extra hop. New
  contributors and agents must be told; hence this ADR and `docs/03-ARCHITECTURE.md` §3.
- **The IDE fights it.** Auto-import will suggest `package:flutter/material.dart` every time a symbol
  is unresolved, and an agent will accept it. The CI check catches this, but only after the fact —
  expect it to fail builds regularly in the first days.
- **The `hide` list must be maintained.** Adding a Material widget that legitimately needs one of the
  hidden names requires a deliberate decision and a shared-widget replacement, not a local
  `import ... show`. That friction is intentional but it is friction.
- **At migration time the `hide` list must be re-derived** against `material_ui`'s export surface,
  which may not match today's names. The one-file change is one file, not zero thought.
- A barrel that re-exports three libraries plus token classes creates a wide symbol surface; name
  collisions between our tokens and future Material symbols are possible and would surface as
  ambiguous-import errors across the codebase at once.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Import `package:flutter/material.dart` directly everywhere | A repository-wide mechanical edit across ~300 files when the split lands, performed by agents with partial context. Exactly the change that goes wrong quietly. |
| Wait for the split, then migrate with a codemod | The codemod would still have to strip our hardcoded-colour and fixed-height violations, which the barrel prevents from being written in the first place. Waiting also forfeits the second benefit entirely. |
| Use only `package:flutter/widgets.dart` and build every component ourselves | Removes the migration risk completely, but hand-building buttons, sheets, scaffolds, ink and dialogs is days of work and a worse accessibility story than Material's. Not affordable in a 6–7 day Phase 1. |
| A lint rule instead of a barrel (`avoid_importing_material`) | `flutter_lints` has no such rule and custom lints require `custom_lint` + codegen, which is not on the approved dependency list. A 40-line import parser in `tool/` does the job with no dependency. |
| Barrel per feature | Multiplies the migration surface by fourteen and gives every feature the chance to un-hide `ListTile`. |
