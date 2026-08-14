/**
 * The emulator-backed half of the harness: a real admin SDK talking to a real
 * Firestore and a real Auth emulator, so the callables run their actual reads,
 * writes, transactions, custom claims and token revocation.
 *
 * Import order in this file is load-bearing. `../../src/index` calls
 * `initializeApp()` at module scope, and ES module evaluation follows import
 * declaration order, so `./setup-env` must be listed first for the project id
 * and emulator hosts to be in place before the admin app resolves them.
 */
import { AUTH_HOST, FIRESTORE_HOST, PROJECT_ID } from './setup-env';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
// Imported for its side effect (initializeApp) as much as for the exports —
// and importing the real barrel is itself a check that index.ts still exports
// all six callables under the names the app calls them by.
import * as callables from '../../src/index';

export const fns = callables;
export const db = getFirestore();
export const adminAuth = getAuth();
export { PROJECT_ID };

/**
 * Every test account shares one password. The Auth emulator does not enforce
 * strength, and a single constant keeps the sign-in helper free of bookkeeping.
 */
export const TEST_PASSWORD = 'emulator-only-password';

let counter = 0;

/** Collision-free ids without pulling in a uuid dependency. */
export function nextUid(prefix = 'u'): string {
  counter += 1;
  return `${prefix}-${Date.now().toString(36)}-${counter.toString(36)}`;
}

async function emulatorDelete(url: string, what: string): Promise<void> {
  const res = await fetch(url, { method: 'DELETE' });
  if (!res.ok) {
    throw new Error(`Failed to clear ${what}: ${res.status} ${await res.text()}`);
  }
}

/**
 * Wipes both emulators. Called before every test, not after, so a failing test
 * leaves its data behind for inspection in the emulator UI.
 */
export async function clearEmulatorData(): Promise<void> {
  await Promise.all([
    emulatorDelete(
      `http://${FIRESTORE_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`,
      'Firestore',
    ),
    emulatorDelete(
      `http://${AUTH_HOST}/emulator/v1/projects/${PROJECT_ID}/accounts`,
      'Auth',
    ),
  ]);
}

export interface TestAccount {
  uid: string;
  email: string;
}

/**
 * Creates an Auth account. `emailVerified` is pinned false on purpose: after
 * ADR-0020 removed every verification step, that is the state of EVERY real
 * account forever, and it is exactly the state the old `requireVerified()`
 * rejected. Test accounts must not be quietly healthier than real ones.
 */
export async function createAuthUser(
  opts: {
    uid?: string;
    email?: string;
    claims?: Record<string, unknown>;
  } = {},
): Promise<TestAccount> {
  const uid = opts.uid ?? nextUid();
  const email = opts.email ?? `${uid}@example.test`;
  await adminAuth.createUser({
    uid,
    email,
    emailVerified: false,
    password: TEST_PASSWORD,
  });
  if (opts.claims) await adminAuth.setCustomUserClaims(uid, opts.claims);
  return { uid, email };
}

/** A member as the app knows one: Auth account + claims + mirror + user doc. */
export interface SeedMemberOptions {
  uid?: string;
  email?: string;
  approved?: boolean;
  admin?: boolean;
  /** Omit the roles mirror entirely, to model an account that never applied. */
  mirror?: boolean;
  /** Omit the custom claims, to exercise the mirror-only branch of requireAdmin. */
  claims?: boolean;
  status?: 'applicationPending' | 'approved' | 'rejected';
  application?: 'pending' | 'approved' | 'rejected' | null;
  phoneE164?: string;
  displayName?: string;
}

export async function seedMember(
  opts: SeedMemberOptions = {},
): Promise<TestAccount> {
  const approved = opts.approved ?? false;
  const admin = opts.admin ?? false;
  const status =
    opts.status ?? (approved ? 'approved' : 'applicationPending');
  const displayName = opts.displayName ?? 'Test Member';

  const account = await createAuthUser({
    uid: opts.uid,
    email: opts.email,
    claims: opts.claims === false ? undefined : { approved, admin },
  });

  const batch = db.batch();
  batch.set(db.doc(`users/${account.uid}`), {
    displayName,
    email: account.email,
    phoneE164: opts.phoneE164 ?? `+9199${String(counter).padStart(8, '0')}`,
    phoneRaw: '9900000000',
    address: 'Chowk, Allahabad',
    yearOfBirth: 1990,
    isAdult: true,
    localePref: 'en',
    role: 'member',
    status,
    deceased: false,
    schemaVersion: 1,
  });
  if (opts.mirror !== false) {
    batch.set(db.doc(`roles/${account.uid}`), { approved, admin });
  }
  if (opts.application !== null) {
    batch.set(db.doc(`applications/${account.uid}`), {
      uid: account.uid,
      displayName,
      status: opts.application ?? 'pending',
      decidedAt: null,
      decidedBy: null,
      remarks: null,
      schemaVersion: 1,
    });
  }
  await batch.commit();
  return account;
}

/**
 * A genuine ID token, minted by the Auth emulator, carrying whatever custom
 * claims were set before sign-in. Nothing here is hand-forged: the callable
 * pipeline verifies this token through `getAuth().verifyIdToken()`, the same
 * call it makes in production.
 */
export async function signIn(email: string): Promise<string> {
  const res = await fetch(
    `http://${AUTH_HOST}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=emulator-key`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email,
        password: TEST_PASSWORD,
        returnSecureToken: true,
      }),
    },
  );
  const body = (await res.json()) as { idToken?: string };
  if (!res.ok || !body.idToken) {
    throw new Error(
      `Auth emulator sign-in failed for ${email}: ${res.status} ${JSON.stringify(body)}`,
    );
  }
  return body.idToken;
}

/** Reads a JWT payload without verifying it — for asserting on token claims. */
export function decodeTokenPayload(token: string): Record<string, unknown> {
  const payload = token.split('.')[1];
  return JSON.parse(Buffer.from(payload, 'base64').toString('utf8'));
}

export function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}
