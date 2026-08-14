/**
 * The offline half of the harness: `firebase-functions-test` wrapping each v2
 * callable so it can be invoked with a synthetic `CallableRequest`.
 *
 * This skips the HTTP layer entirely, which is the point — it lets a test say
 * "an admin, by claim, calls decideApplication with this payload" in one line
 * instead of minting a token. Firestore and Auth are still the real emulators,
 * so every write, transaction and claim change in the handler really happens.
 *
 * `./emulators` is imported first so the admin app is initialized (and its
 * project id resolved) before firebase-functions-test rewrites FIREBASE_CONFIG.
 * It is handed our own project id for the same reason: called with no argument
 * it substitutes `not-a-project`, and every emulator write would land in a
 * namespace the assertions never look at.
 */
import { PROJECT_ID } from './emulators';
import functionsTest from 'firebase-functions-test';
import { expect } from 'vitest';

const ft = functionsTest({ projectId: PROJECT_ID });

interface SyntheticRequest {
  data: unknown;
  auth?: { uid: string; token: Record<string, unknown> };
  rawRequest?: unknown;
  acceptsStreaming?: boolean;
}

type Wrapped = (req: SyntheticRequest) => Promise<unknown>;

/**
 * The claims a real signed-in member carries in this app. `email_verified` is
 * false because ADR-0020 removed every verification step — see
 * `createAuthUser` in ./emulators for the same reasoning.
 */
export function tokenFor(
  uid: string,
  extra: Record<string, unknown> = {},
): Record<string, unknown> {
  return {
    sub: uid,
    uid,
    email: `${uid}@example.test`,
    email_verified: false,
    firebase: { sign_in_provider: 'password' },
    ...extra,
  };
}

/** Invoke a callable as a signed-in caller. */
export function callAs(
  fn: unknown,
  uid: string,
  data: unknown = {},
  extraClaims: Record<string, unknown> = {},
): Promise<unknown> {
  const wrapped = ft.wrap(fn as never) as unknown as Wrapped;
  return wrapped({
    data,
    auth: { uid, token: tokenFor(uid, extraClaims) },
    rawRequest: {},
    acceptsStreaming: false,
  });
}

/** Invoke a callable as an admin, by custom claim. */
export function callAsAdmin(
  fn: unknown,
  uid: string,
  data: unknown = {},
): Promise<unknown> {
  return callAs(fn, uid, data, { admin: true, approved: true });
}

/** Invoke a callable with no auth at all. */
export function callAnonymously(
  fn: unknown,
  data: unknown = {},
): Promise<unknown> {
  const wrapped = ft.wrap(fn as never) as unknown as Wrapped;
  return wrapped({ data, rawRequest: {}, acceptsStreaming: false });
}

/**
 * Asserts on BOTH halves of an HttpsError. The code alone is not enough:
 * `invalid-argument` covers a bad phone and a bad year of birth alike, and a
 * test that cannot tell them apart passes when the wrong branch fires.
 */
export async function expectRejection(
  call: Promise<unknown>,
  code: string,
  message: string,
): Promise<void> {
  await expect(call).rejects.toMatchObject({ code, message });
}
