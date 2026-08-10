# ADR-0017 — The dedicated 3D Alam route

> Governs whether the app ships a single full-screen "View the Alam in 3D" route, which packages that
> would add, and what must be true of the model before it is drawn at all. Binds
> `docs/07-MOTION-3D-SPEC.md` §12, `PerfPolicy.model3dRoute` in `docs/03-ARCHITECTURE.md` §7.2, the
> approved dependency list in `docs/15-AI-EXECUTION-CONTRACT.md` §4, and `docs/05-SECURITY.md`
> PLATFORM-2/3.

**Status:** **Proposed — not Accepted.** Until this record is Accepted the route is **out of Phase 1**:
`PerfPolicy.model3dRoute` reads `false` on every tier, no `MOR` entry exists, and no document may
describe the route as delivered.
**Deciders:** Client / the committee (the model and its religious review), lead engineer (the packages
and the lifecycle)
**Related:** ADR-0002 (GPU-procedural depth — this route is its one declared exception), ADR-0013 (the
other WebView question, decided the other way), `docs/16-RESEARCH-FINDINGS.md` §B

## Context

ADR-0002 delivers "maximum 3D" GPU-procedurally — fragment shaders on small rects, `Matrix4`
perspective, scroll-scrub, `CustomPainter` — and explicitly refuses a 3D engine. It reserves **one**
exception: a single dedicated, opaque, full-screen route that renders an Alam model through the
WebView `<model-viewer>` path.

That exception has been carried in the documents as though it were part of Phase 1. It is not, for
three separate reasons, any one of which is sufficient on its own:

1. **The packages are not approved.** `webview_flutter` and `model_viewer_plus` appear in no group of
   `docs/15-AI-EXECUTION-CONTRACT.md` §4, and §2.2 makes an unlisted dependency a hard prohibition —
   adding one is an architectural decision, not an implementation detail. ADR-0002 asserted it was its
   own approval; it is not, and it named a third package (`flutter_3d_controller`) that nothing else
   in the document set mentions.
2. **There is no model.** `docs/07-MOTION-3D-SPEC.md` §12 assumes `assets/3d/alam.glb`. No such asset
   exists, and nobody has been asked to supply one.
3. **The Alam is not an asset.** It is the organisation's battle standard and the centre of its
   identity. `docs/15-AI-EXECUTION-CONTRACT.md` §7 forbids guessing at religious depiction, so a
   model must be supplied or approved by the committee — a generated or "close enough" Alam is worse
   than no route at all.

## Decision (proposed)

**Phase 1 ships without the 3D Alam route.** `docs/07-MOTION-3D-SPEC.md` §12 stays in the document set
as a specification so this record has something concrete to approve or reject, marked as not shipping.

If the committee wants the route, accepting this ADR requires all four of the following, together:

1. **Packages.** `webview_flutter` and `model_viewer_plus` are added to
   `docs/15-AI-EXECUTION-CONTRACT.md` §4 in the same commit, with their size cost measured against the
   ≤ 25 MB Play delivery budget (`docs/08-ROADMAP.md`) before the first import — not after.
2. **Leaf-route lifecycle.** The route is opaque, full-screen, and a **leaf**: never in a list, never
   behind a transparent route, never on Home, never prefetched. The WebView is created on push and
   **disposed on pop**, so no second renderer is alive while the rest of the app is.
3. **A kill-switch in `config/app`.** A single server-side flag disables the route without a store
   release, and it is off by default. Tier gating is additional, not a substitute:
   `PerfPolicy.model3dRoute` stays `false` on tier C regardless of the flag.
4. **Religious review of the model.** The committee supplies or approves `assets/3d/alam.glb` in
   writing, and the approval is recorded here. `docs/13-CONTENT-GUIDE.md` states who reviewed it and
   when.

Until every one of those four is true, this record stays **Proposed** and the route does not exist.

## Consequences

**Positive**

- Phase 1's dependency graph keeps **no third-party renderer and no WebView**, which is what keeps the
  binary inside the size budget and the bus factor above one.
- The most sacred surface in the app cannot ship on an unreviewed model because a schedule was tight.
- The specification survives intact, so the route remains a one-ADR decision later rather than a
  re-design.

**Negative — what this costs**

- The single most "wow" moment in the concept is not in the first release. Mitigated by the
  GPU-procedural signature moments ADR-0002 does deliver; the marketing claim must be adjusted rather
  than the build hurried.
- Deferral has a cost of its own: a route specified but never built rots. `docs/07-MOTION-3D-SPEC.md`
  §12 must be re-validated against the Flutter and package versions of the day before it is trusted.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Ship it in Phase 1 on a placeholder or generated model | The Alam is the organisation's identity; an unreviewed depiction is a cultural failure that no performance win offsets, and `docs/15-AI-EXECUTION-CONTRACT.md` §7 forbids it outright. |
| Ship it behind a hidden flag with the packages already added | The packages are the cost. Adding ~1.5 MB of WebView surface and a second renderer for a route nobody can reach spends the budget without delivering the feature. |
| Approximate the Alam with a shader instead of a model | That is exactly what ADR-0002 already does everywhere else in the app; a procedural Alam that is *nearly* right is the same depiction problem with worse fidelity. |
| Drop the route permanently and delete §12 | Forecloses a decision that is the committee's to make. Deferring costs one document section; deleting costs the option. |
