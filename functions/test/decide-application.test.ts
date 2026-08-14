/**
 * decideApplication — the approval moment. docs/05 §3.2 and §10 (I4),
 * constraint C7.
 *
 * The mirror, the custom claims, the user status and the application record
 * all have to move together. If any one of them lags, a member is told they
 * are in and still sees the locked shell, which is the failure the mirror
 * exists to prevent.
 */
import { beforeEach, describe, expect, it } from 'vitest';
import {
  adminAuth,
  clearEmulatorData,
  db,
  fns,
  seedMember,
  sleep,
} from './support/emulators';
import {
  callAs,
  callAsAdmin,
  expectRejection,
} from './support/invoke';

describe('decideApplication', () => {
  beforeEach(async () => {
    await clearEmulatorData();
  });

  it('denies a signed-in member who is not an admin', async () => {
    const member = await seedMember({ approved: true });
    const applicant = await seedMember({ application: 'pending' });

    await expectRejection(
      callAs(fns.decideApplication, member.uid, {
        uid: applicant.uid,
        approve: true,
      }),
      'permission-denied',
      'admin_required',
    );

    expect((await db.doc(`roles/${applicant.uid}`).get()).get('approved')).toBe(
      false,
    );
  });

  it('moves the mirror, the claims, the status and the application on approval', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    const applicant = await seedMember({ application: 'pending' });

    const result = await callAsAdmin(fns.decideApplication, admin.uid, {
      uid: applicant.uid,
      approve: true,
    });

    expect(result).toEqual({ ok: true });

    // 1. The mirror — this is what the security rules read, so it is what
    //    actually unlocks the app.
    expect((await db.doc(`roles/${applicant.uid}`).get()).data()).toEqual({
      approved: true,
      admin: false,
    });
    // 2. The claims — what the client's own routing reads.
    const record = await adminAuth.getUser(applicant.uid);
    expect(record.customClaims).toEqual({ approved: true, admin: false });
    // 3. The status the member sees.
    expect((await db.doc(`users/${applicant.uid}`).get()).get('status')).toBe(
      'approved',
    );
    // 4. The heartbeat the client watches to force getIdToken(true) — without
    //    it approval lands "up to an hour later", which is constraint C7.
    const meta = await db.doc(`users/${applicant.uid}/private/meta`).get();
    expect(meta.get('refreshTime')).toBeTruthy();
    // 5. The application record itself.
    const application = await db.doc(`applications/${applicant.uid}`).get();
    expect(application.get('status')).toBe('approved');
    expect(application.get('decidedBy')).toBe(admin.uid);
    expect(application.get('decidedAt')).toBeTruthy();
  });

  it('refuses a self-decision (I4)', async () => {
    const admin = await seedMember({
      approved: true,
      admin: true,
      application: 'pending',
    });

    await expectRejection(
      callAsAdmin(fns.decideApplication, admin.uid, {
        uid: admin.uid,
        approve: true,
      }),
      'permission-denied',
      'no_self_decision',
    );

    expect((await db.doc(`applications/${admin.uid}`).get()).get('status')).toBe(
      'pending',
    );
  });

  it('refuses a rejection with no reason', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    const applicant = await seedMember({ application: 'pending' });

    for (const remarks of [undefined, '', '   ', 42]) {
      await expectRejection(
        callAsAdmin(fns.decideApplication, admin.uid, {
          uid: applicant.uid,
          approve: false,
          remarks,
        }),
        'invalid-argument',
        'rejection_needs_reason',
      );
    }

    expect(
      (await db.doc(`applications/${applicant.uid}`).get()).get('status'),
    ).toBe('pending');
  });

  it('records the reason on a rejection and revokes the refresh token', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    const applicant = await seedMember({
      approved: true,
      application: 'pending',
    });

    // revokeRefreshTokens stamps a second-precision timestamp, so the fixture
    // has to be measurably older than the decision for the assertion to mean
    // anything.
    const before = (await adminAuth.getUser(applicant.uid))
      .tokensValidAfterTime;
    await sleep(1100);

    await callAsAdmin(fns.decideApplication, admin.uid, {
      uid: applicant.uid,
      approve: false,
      remarks: 'Please attach a proof of residence in Allahabad.',
    });

    const application = await db.doc(`applications/${applicant.uid}`).get();
    expect(application.get('status')).toBe('rejected');
    expect(application.get('remarks')).toBe(
      'Please attach a proof of residence in Allahabad.',
    );
    expect((await db.doc(`roles/${applicant.uid}`).get()).data()).toEqual({
      approved: false,
      admin: false,
    });
    expect((await db.doc(`users/${applicant.uid}`).get()).get('status')).toBe(
      'rejected',
    );

    // A rejection removes standing, so a previously approved account must not
    // be able to coast on the ID token it already holds.
    const after = (await adminAuth.getUser(applicant.uid)).tokensValidAfterTime;
    expect(Date.parse(after as string)).toBeGreaterThan(
      Date.parse(before as string),
    );
  });

  it('truncates a very long reason rather than storing it whole', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    const applicant = await seedMember({ application: 'pending' });

    await callAsAdmin(fns.decideApplication, admin.uid, {
      uid: applicant.uid,
      approve: false,
      remarks: 'x'.repeat(2000),
    });

    const remarks = (await db.doc(`applications/${applicant.uid}`).get()).get(
      'remarks',
    ) as string;
    expect(remarks).toHaveLength(1000);
  });

  it('refuses a uid with no application', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    const stranger = await seedMember({ application: null });

    await expectRejection(
      callAsAdmin(fns.decideApplication, admin.uid, {
        uid: stranger.uid,
        approve: true,
      }),
      'not-found',
      'no_application',
    );
  });

  it('refuses a call with no uid at all', async () => {
    const admin = await seedMember({ approved: true, admin: true });

    await expectRejection(
      callAsAdmin(fns.decideApplication, admin.uid, { approve: true }),
      'invalid-argument',
      'uid_required',
    );
  });
});
