# Live backend verification — 2026-08-14

Run against the **deployed** project `anjuman-gulzar-e-qasimi` (asia-south1), not an emulator,
using the app's own API key through the public Identity Toolkit and Firestore REST APIs — the same
surfaces a patched APK or a plain `curl` would use.

This exists because 54 rules tests and 71 function tests all run against **emulators**. They prove
the rules and the callables are correct; they cannot prove the deployed copies are the same ones.

## Result: 12 / 12

| # | What was tested | Expected | Actual |
|---|---|---|---|
| 1 | A stranger registers and files an application | allowed | allowed |
| 2 | Unapproved member reads published nohas (constrained query) | allowed | allowed |
| 3 | Unapproved member reads their own record | allowed | allowed |
| 4 | Unapproved member reads `events` | **denied** | denied 403 |
| 5 | Unapproved member reads `announcements` | **denied** | denied 403 |
| 6 | Unapproved member reads `committee` (phone numbers) | **denied** | denied 403 |
| 7 | Unapproved member reads `config/donation` | **denied** | denied 403 |
| 8 | Any member lists `users` — the roster | **denied** | denied 403 |
| 9 | Any member reads another member's roles mirror | **denied** | denied 403 |
| 10 | Member approves themselves via `decideApplication` | **denied** | denied |
| 11 | Member promotes themselves via `setAdminRole` | **denied** | denied |
| 12 | Member deletes their own account (Play A3) | allowed | allowed |

## One result that looked like a failure and was not

An **unconstrained** `list` of `nohas` returns 403. That is correct: Firestore evaluates a list
against every document it could return, and the collection can hold drafts, so the query is refused
rather than filtered. The query the app actually issues — `where status == 'published'` — is
allowed. Both were verified separately.

The first version of this check listed the collection unconstrained and reported a failure. The
test was wrong, not the rules. Recorded because the same shape will mislead the next person: a 403
on a collection read is usually a query that needs a constraint, not a broken rule.

## What this does NOT cover

- **The approval path end to end.** Verifying it needs an admin session, and the two seeded admin
  accounts deliberately have no password — they set one themselves via Forgot Password. The
  callable's happy path is covered by `functions/test/decide-application.test.ts`; the *authorization*
  half is covered live by rows 10 and 11 above.
- **Storage rules.** Deployed, covered by the rules suite, not exercised here.
- Test accounts created by this run delete themselves via `deleteAccount`, which is also row 12.

## How to re-run

`python scripts/e2e_live.py` — it creates a throwaway account, asserts each row, and removes the
account. Safe to run against production; it writes nothing that survives.
