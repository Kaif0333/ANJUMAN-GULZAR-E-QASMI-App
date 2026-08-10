# ADR-0009 — Every Firebase call goes through a repository

> Governs the boundary between the application and the Firebase SDKs: where `FirebaseFirestore`,
> `FirebaseAuth`, `FirebaseStorage` and `FirebaseFunctions` may be named, what may appear in a domain
> signature, and how tests substitute the backend. Binds `docs/03-ARCHITECTURE.md` §4 and every
> `features/<name>/{domain,data}` folder.

**Status:** Accepted — 2026-08-10
**Deciders:** Lead engineer
**Related:** ADR-0005 (cache metadata crosses this boundary), ADR-0008 (providers do the injection)

## Context

Research §I is unambiguous: *"Firebase must be injected, not called statically — `fake_cloud_firestore`
+ `firebase_auth_mocks` require a repository layer. This is the highest-leverage architectural decision
for testability."* That matters more here than in a typical app. **Security Rules are the only real
authorization boundary in this product**, and the tiered model (ADR-0001) means a rules mistake exposes
every member's phone number and address. Rules are tested against the emulator, but the *client
behaviour around* them — what a pending member's Noha list does, what happens when a read is denied —
can only be tested if the Firestore instance can be replaced, and `FirebaseFirestore.instance` buried
in a widget makes that impossible, permanently and invisibly. The offline model (ADR-0005) adds a
second reason: `metadata.isFromCache` and `hasPendingWrites` must reach the UI, and every `snapshots()`
must carry a `limit()` — contracts that need one place to live.

## Decision

**No widget, controller or provider may name `FirebaseFirestore.instance`, `FirebaseAuth.instance`,
`FirebaseStorage.instance` or `FirebaseFunctions.instance.`**

```dart
// lib/core/firebase/firebase_providers.dart — the ONLY file naming a Firebase singleton.
final firestoreProvider = Provider<FirebaseFirestore>((_) => FirebaseFirestore.instance);
final functionsProvider =            // auth and storage likewise
    Provider<FirebaseFunctions>((_) => FirebaseFunctions.instanceFor(region: 'asia-south1'));

// features/nohas/domain/noha_repository.dart — pure Dart; no Firebase type in any signature.
abstract interface class NohaRepository {
  Stream<List<Noha>> watchNohas({String? query, bool featuredOnly = false, int limit = 200});
  Future<Result<NohaBody>> body(String nohaId);   // nohaBodies/{id}: lazy, never in the list query
}
final nohaRepositoryProvider =
    Provider<NohaRepository>((ref) => NohaRepositoryFirebase(ref.watch(firestoreProvider)));
```

Enforced by `tool/check_layers.dart`, run in the same CI job as `flutter analyze`:

- `domain/` imports no `cloud_firestore`, `firebase_auth`, `firebase_storage` or `flutter/material`; `presentation/` imports no Firebase SDK and no `data/` file; only `data/` may name `Query`, `DocumentSnapshot`, `FieldValue` or `Timestamp`.
- Errors map to `Failure` and return as `Result<T>`; a repository never throws to the UI.
- **Every `snapshots()` carries a `limit()`** — an unbounded listener is the documented bill-shock
  source (research §D).
- Search tokenisation (`.where('searchTokens', arrayContains: toAsciiDigits(q))`) lives in the
  repository, never a widget, and bidi controls are stripped before any query (research §E).

A test overrides one line —
`ProviderScope(overrides: [firestoreProvider.overrideWithValue(FakeFirebaseFirestore())])` — and the
same seam takes `MockFirebaseAuth`.

## Consequences

**Positive**

- Widget and controller tests run with no emulator, no network and deterministic data; with the rules
  tests this covers the tiered model from both sides.
- One place enforces the `limit()` rule, token and digit normalisation (`toAsciiDigits`) and the bidi
  strip — correctness requirements from research §D and §E that would otherwise scatter.
- Firestore field names appear in exactly one layer, so a change to `docs/04-DATA-MODEL.md` has a mechanically findable blast radius, and the `nohas`/`nohaBodies` split (the list streams titles only) is two methods on one interface rather than a rule everyone must remember.

**Negative — what this costs**

- **Three files where one would do** — interface, implementation, provider — per feature, times
  fourteen features. On a 6–7 day build that is real time spent on plumbing.
- **Mapping cost per document.** Every read converts a `DocumentSnapshot` to a domain model, and for
  the gallery grid and Noha list that sits on the scroll path: mappers must be cheap and regex-free.
- **Risk of anaemic pass-throughs**, accepted deliberately — uniformity is worth more than a few thin classes, because the moment one feature reaches for `FirebaseFirestore.instance` "just this once", its testability guarantee is gone for good.
- **Snapshot metadata does not belong in a pure domain model** yet must reach the UI. It crosses as
  explicit freshness / pending-write fields, never a leaked `SnapshotMetadata` — one more thing every
  repository must populate. And `fake_cloud_firestore` does not reproduce Security Rules: repository
  tests prove *behaviour*, never *authorization*, which stays the emulator rules tests' job.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Direct `FirebaseFirestore.instance` in widgets and controllers | Makes every rules-adjacent behaviour untestable — the exact behaviours that, if wrong, expose members' phone numbers and addresses. |
| A single god `FirestoreService` | Becomes a thousand-line file every feature imports, defeats the per-feature deletability `docs/03-ARCHITECTURE.md` §1 requires, and gives no domain types. |
| Repositories returning raw `DocumentSnapshot`, or emulator-only testing with no fakes | The first leaks Firebase into `domain/` and `presentation/` so the substitution seam buys nothing; the second is slow, flaky in CI and impossible for widget tests. The emulator stays for rules tests, where it is irreplaceable. |
| Throwing instead of `Result<T>` | Error handling ends up in widget `catch` blocks; offline and permission-denied are *expected* states here, not exceptions. |
