/**
 * THE REGRESSION SUITE FOR 2026-08-14.
 *
 * Two defects reached production on the same day and neither was visible to
 * the rules tests, to `flutter analyze`, or to a green deploy:
 *
 *  1. `requireVerified()` gated on `email_verified`, months after ADR-0020
 *     removed every verification step. `email_verified` is false on every
 *     account forever, so the predicate failed unconditionally: no application
 *     could be approved, no member could reach the approved tier, and
 *     `deleteAccount` — a Play Store requirement — always errored.
 *
 *  2. `enforceAppCheck: true` while the App Check rollout is at stage 0 and the
 *     app sends no App Check token, so the framework rejected every call from
 *     our own client before our code ran at all.
 *
 * Both are properties of the FULL callable pipeline, so every test here goes
 * over real HTTP with a real Auth-emulator ID token. The invariants:
 *
 *  - every callable refuses an unauthenticated caller with our own code;
 *  - every callable REACHES ITS OWN LOGIC for a legitimately signed-in caller
 *    whose email is unverified — defect 1;
 *  - no callable rejects a request that carries no App Check token — defect 2.
 */
import { beforeEach, describe, expect, it } from 'vitest';
import {
  clearEmulatorData,
  db,
  decodeTokenPayload,
  fns,
  seedMember,
  signIn,
} from './support/emulators';
import { callOverHttp, FRAMEWORK_REJECTION } from './support/http';

interface Arranged {
  idToken: string;
  data: unknown;
}

interface CallableCase {
  name: string;
  fn: unknown;
  /** A payload that is well-formed but reaches no further than the auth guard. */
  anonymousPayload: unknown;
  /** Builds a caller and payload for which the callable must genuinely succeed. */
  arrange: () => Promise<Arranged>;
  /** What a successful call must produce. */
  assertSuccess?: (result: unknown) => void | Promise<void>;
}

const VALID_REGISTRATION = {
  displayName: 'Mohammed Kazim',
  address: 'Chowk, Allahabad',
  phoneRaw: '9876543210',
  phoneE164: '+919876543210',
  yearOfBirth: 1990,
  isAdult: true,
  localePref: 'en',
};

const VALID_CONSENT = {
  purpose: 'push_notifications',
  granted: true,
  locale: 'en',
  noticeText:
    'We send notifications about majalis, juloos timings and committee announcements.',
  version: 1,
};

const CASES: CallableCase[] = [
  {
    name: 'submitRegistration',
    fn: fns.submitRegistration,
    anonymousPayload: VALID_REGISTRATION,
    arrange: async () => {
      // A brand-new applicant: an Auth account and nothing else, which is
      // exactly the state the app is in when it files the application.
      const applicant = await seedMember({ application: null, mirror: false });
      await db.doc(`users/${applicant.uid}`).delete();
      return {
        idToken: await signIn(applicant.email),
        data: VALID_REGISTRATION,
      };
    },
    assertSuccess: (result) => expect(result).toEqual({ ok: true }),
  },
  {
    name: 'decideApplication',
    fn: fns.decideApplication,
    anonymousPayload: { uid: 'someone', approve: true },
    arrange: async () => {
      const admin = await seedMember({ approved: true, admin: true });
      const applicant = await seedMember({ application: 'pending' });
      return {
        idToken: await signIn(admin.email),
        data: { uid: applicant.uid, approve: true },
      };
    },
    assertSuccess: (result) => expect(result).toEqual({ ok: true }),
  },
  {
    name: 'setAdminRole',
    fn: fns.setAdminRole,
    anonymousPayload: { uid: 'someone', admin: true },
    arrange: async () => {
      const admin = await seedMember({ approved: true, admin: true });
      const target = await seedMember({ approved: true, application: 'approved' });
      return {
        idToken: await signIn(admin.email),
        data: { uid: target.uid, admin: true },
      };
    },
    assertSuccess: (result) => expect(result).toEqual({ ok: true }),
  },
  {
    name: 'setConsent',
    fn: fns.setConsent,
    anonymousPayload: VALID_CONSENT,
    arrange: async () => {
      const member = await seedMember({ approved: true });
      return { idToken: await signIn(member.email), data: VALID_CONSENT };
    },
    assertSuccess: (result) => expect(result).toEqual({ ok: true }),
  },
  {
    name: 'exportMyData',
    fn: fns.exportMyData,
    anonymousPayload: {},
    arrange: async () => {
      const member = await seedMember({ approved: true });
      return { idToken: await signIn(member.email), data: {} };
    },
    assertSuccess: (result) => {
      expect(result).toMatchObject({ user: { status: 'approved' } });
    },
  },
  {
    name: 'deleteAccount',
    fn: fns.deleteAccount,
    anonymousPayload: {},
    arrange: async () => {
      const member = await seedMember({ approved: true });
      return { idToken: await signIn(member.email), data: {} };
    },
    assertSuccess: (result) => expect(result).toEqual({ ok: true }),
  },
];

describe('the callable pipeline', () => {
  beforeEach(async () => {
    await clearEmulatorData();
  });

  describe('rejects an unauthenticated caller', () => {
    for (const testCase of CASES) {
      it(`${testCase.name} refuses a call with no ID token`, async () => {
        const res = await callOverHttp(testCase.fn, {
          data: testCase.anonymousPayload,
        });

        expect(res.status).toBe(401);
        expect(res.errorStatus).toBe('UNAUTHENTICATED');
        // Our own machine code, not the framework's generic refusal — proof
        // the request got as far as the handler's own guard.
        expect(res.errorMessage).toBe('sign_in_required');
      });
    }
  });

  describe('accepts a legitimately signed-in caller (ADR-0020 regression)', () => {
    for (const testCase of CASES) {
      it(`${testCase.name} reaches its own logic and succeeds`, async () => {
        const { idToken, data } = await testCase.arrange();

        // The premise of the defect, asserted rather than assumed: a real
        // token from a real sign-in carries email_verified === false. Any
        // future guard that consults it fails this whole block.
        const claims = decodeTokenPayload(idToken);
        expect(claims.email_verified).toBe(false);

        const res = await callOverHttp(testCase.fn, { idToken, data });

        expect(res.errorMessage).toBeUndefined();
        expect(res.status).toBe(200);
        await testCase.assertSuccess?.(res.result);
      });
    }
  });

  describe('App Check rollout is at stage 0 (docs/05 §7)', () => {
    for (const testCase of CASES) {
      it(`${testCase.name} does not reject a call carrying no App Check token`, async () => {
        const { idToken, data } = await testCase.arrange();

        // Our app sends no App Check token. Flipping enforceAppCheck to true
        // before the client change turns every one of these into a 401 with
        // the framework's generic message, and the backend goes dark.
        const res = await callOverHttp(testCase.fn, { idToken, data });

        expect(res.errorMessage).not.toBe(FRAMEWORK_REJECTION);
        expect(res.status).not.toBe(401);
      });
    }
  });

  describe('an admin recognised only by the roles mirror', () => {
    // Constraint C7: the mirror is what makes approval land in seconds. An
    // admin who was promoted moments ago has the mirror but not yet the claim.
    let adminEmail: string;
    let applicantUid: string;

    beforeEach(async () => {
      const admin = await seedMember({
        approved: true,
        admin: true,
        claims: false,
      });
      adminEmail = admin.email;
      const applicant = await seedMember({ application: 'pending' });
      applicantUid = applicant.uid;
    });

    it('is accepted by decideApplication', async () => {
      const idToken = await signIn(adminEmail);
      expect(decodeTokenPayload(idToken).admin).toBeUndefined();

      const res = await callOverHttp(fns.decideApplication, {
        idToken,
        data: { uid: applicantUid, approve: true },
      });

      expect(res.status).toBe(200);
      expect(res.result).toEqual({ ok: true });
    });
  });
});
