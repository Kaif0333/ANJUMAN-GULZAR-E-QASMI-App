# ADR-0008 — Riverpod for state, `go_router` for navigation, no code generation

> Governs application state management and routing: the provider vocabulary, the single redirect
> guard that enforces the access tiers in the UI, and deep-link handling. Binds
> `lib/app/router/**`, every `application/` folder, and `docs/03-ARCHITECTURE.md` §5–§6.

**Status:** Accepted — 2026-08-10
**Deciders:** Lead engineer
**Related:** ADR-0001 (the tiers the guard renders), ADR-0009 (what providers inject)

## Context

The product's shape dictates the requirements more than taste does:

- **Navigation is a function of auth phase.** `unauthenticated → otpPending → applicationPending →
  (rejected | approved)` plus an `admin` claim, with a force-update state that absorbs every route.
  A route table that cannot express "recompute destination when this value changes" would mean
  scattering guards across screens.
- **Deep links are mandatory and hand-rolled.** Firebase Dynamic Links shut down 25 Aug 2025, so push
  notifications route through **Android App Links / iOS Universal Links** into the router. Flutter's
  built-in deep linking is on by default since 3.27.
- **Testability is the top architectural priority** (research §I). Firebase must be *injected*; the
  injection seam has to be something a test can override in one line.
- **No code generation.** `riverpod_generator` and `build_runner` are not on the approved dependency
  list (`docs/15-AI-EXECUTION-CONTRACT.md` §4). An agent-built codebase across many sessions plus a
  codegen step is a reliable source of "it works on my machine" and stale generated files in review.

## Decision

**`flutter_riverpod`** for all application state, hand-written providers, with a fixed naming
contract (`docs/03-ARCHITECTURE.md` §5):

| Suffix | Type | Lifetime |
|---|---|---|
| `…RepositoryProvider` / `…ServiceProvider` | `Provider<T>` | keepAlive |
| `…Provider` (data) | `StreamProvider` / `FutureProvider` | `autoDispose` |
| `…ControllerProvider` | `NotifierProvider` / `AsyncNotifierProvider` | `autoDispose` |
| `…Provider(arg)` | `.family` | `autoDispose` |

Providers live only in `application/` or `core/`. Widgets watch data and controller providers, never
a repository provider. `ref.watch` in `build`, `ref.read` in callbacks, `ref.listen` for one-shot
effects. `keepAlive` is explicit and rare — `authSessionProvider`, `appConfigProvider`,
`calendarConfigProvider`, `localePrefProvider`, `serverTimeProvider`. Everything else is
`autoDispose`, which is simultaneously a Firestore cost control (a disposed provider cancels its
`snapshots()`).

**`go_router`** for navigation. Every path is a constant in `lib/app/router/routes.dart`; no route
string appears anywhere else. A **single** `redirect` reads the one immutable `AuthSession` value and
maps `(phase, isAdmin, updateRequired, onboardingSeen, currentPath) → destination`. There is no
second guard, no per-screen check, and no imperative navigation in response to auth changes.

## Consequences

**Positive**

- One place decides where a user may be. Adding a route means adding a row to the table in
  `docs/03-ARCHITECTURE.md` §6 and a case to the guard's test table — not auditing screens.
- `ProviderScope(overrides: [...])` makes the whole graph substitutable in widget tests; combined with
  ADR-0009 a test swaps Firestore for `FakeFirebaseFirestore` in one line.
- `autoDispose` by default gives correct listener teardown for free, which directly bounds Firestore
  read cost.
- No generated files: what an agent reads in the repository is what runs. `flutter analyze` is the
  whole build check.

**Negative — what this costs**

- **Boilerplate and hand-maintained names.** Without `riverpod_generator` every provider is written by
  hand, and nothing mechanically enforces the naming table or catches a provider declared in the
  wrong layer. `tool/check_layers.dart` catches the import direction; naming is review discipline.
- **The redirect becomes the most complex pure function in the app.** It must be unit-tested as an
  exhaustive table (phase × path → destination, including force-update and deep-link targets); an
  untested guard is how a pending member ends up in a gated route or an approved member is bounced to
  onboarding.
- **`go_router` + `StatefulShellRoute` + nested navigator keys are a known source of Android back-button
  and predictive-back defects.** Back behaviour from a deep-linked detail screen (no history) must be
  explicitly specified and tested, not assumed.
- Riverpod's compile-time safety without codegen is weaker: a `.family` argument type mistake or a
  `ref.watch` in a callback is caught at runtime or in review, not by the analyzer.
- Both packages are large-surface community dependencies. A future major version is a migration we
  own; the repository boundary limits the blast radius to `application/` and `presentation/`.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| `riverpod_generator` + `build_runner` | Not on the approved list. Adds a generation step to a multi-session agent build, stale-artefact confusion in review, and CI time, for boilerplate savings only. |
| `provider` (the older package) | No `autoDispose`, no `family`, weaker override story, and `ProviderScope` overrides are the seam our testing strategy depends on. |
| BLoC | Viable and well-tested, but heavier per feature and its stream-based composition duplicates what `StreamProvider` gives directly over Firestore snapshots. More ceremony for the same result in a 6–7 day build. |
| `setState` + `InheritedWidget` only | The auth spine is watched by the router, the shell, half a dozen screens and the token-refresh listener. Hand-rolling that propagation is how the guard drifts. |
| Navigator 2.0 by hand, or `auto_route` | Hand-rolling Navigator 2.0 is weeks of work to reproduce declarative redirects, URL parsing and deep-link integration `go_router` already provides and Flutter already routes into by default; `auto_route` is codegen-based (same objection as `riverpod_generator`) with a smaller ecosystem for the deep-link + shell combination we need. |
