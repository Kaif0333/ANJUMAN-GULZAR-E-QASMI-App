/**
 * Runs as a vitest `setupFiles` entry, which means it is evaluated before any
 * module in the test file's graph — including `firebase-admin`, which reads the
 * project id out of the environment the moment `initializeApp()` is called.
 * Nothing else in this suite may set these variables, because by the time a
 * test file body runs it is already too late.
 *
 * The suite is refused outright if the emulator hosts are missing. That is not
 * pedantry: without `FIRESTORE_EMULATOR_HOST` the admin SDK cheerfully talks to
 * the LIVE anjuman-gulzar-e-qasimi project, and this suite creates and deletes
 * users, roles and applications. A test run that silently deletes a real
 * member's account is a worse outcome than a test run that refuses to start.
 */

/**
 * Deliberately NOT the production project id. The Firestore and Auth emulators
 * namespace their data per project, so this value has to match the
 * `--project=` flag passed to `firebase emulators:exec` (see package.json and
 * .github/workflows/ci.yml) or the tests would write to one namespace and
 * assert against another.
 */
export const PROJECT_ID = 'anjuman-functions-test';

const START_HINT = [
  'Start the emulators and run the suite inside them:',
  '',
  '  cd functions && npm run test:emu',
  '',
  'or, if you already have emulators running, export FIRESTORE_EMULATOR_HOST',
  'and FIREBASE_AUTH_EMULATOR_HOST before calling `npm test`.',
].join('\n');

function requireEmulatorHost(name: string): string {
  const value = process.env[name];
  if (!value) {
    throw new Error(
      `${name} is not set. Refusing to run: without it this suite would ` +
        `create and DELETE users in the live Firebase project.\n\n${START_HINT}`,
    );
  }
  return value;
}

export const FIRESTORE_HOST = requireEmulatorHost('FIRESTORE_EMULATOR_HOST');
export const AUTH_HOST = requireEmulatorHost('FIREBASE_AUTH_EMULATOR_HOST');

process.env.GCLOUD_PROJECT = PROJECT_ID;
process.env.GOOGLE_CLOUD_PROJECT = PROJECT_ID;
process.env.FIREBASE_CONFIG = JSON.stringify({ projectId: PROJECT_ID });

// A developer machine may well have this pointing at a real service account.
// Emulator host variables already win over it, but removing it means a
// misconfigured run fails loudly rather than authenticating to something real.
delete process.env.GOOGLE_APPLICATION_CREDENTIALS;
