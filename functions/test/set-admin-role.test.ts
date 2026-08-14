/**
 * setAdminRole — the highest-privilege action in the app.
 * docs/05-SECURITY.md §10, invariants I1 through I6.
 *
 * Every branch here exists because of a specific way a five-person committee
 * in Allahabad can lock itself out of its own membership queue, or be walked
 * into by somebody who got hold of one account.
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
import { callAs, callAsAdmin, expectRejection } from './support/invoke';

describe('setAdminRole', () => {
  beforeEach(async () => {
    await clearEmulatorData();
  });

  it('denies a signed-in member who is not an admin', async () => {
    const member = await seedMember({ approved: true });
    const target = await seedMember({ approved: true });

    await expectRejection(
      callAs(fns.setAdminRole, member.uid, { uid: target.uid, admin: true }),
      'permission-denied',
      'admin_required',
    );

    expect((await db.doc(`roles/${target.uid}`).get()).get('admin')).toBe(false);
  });

  it('refuses a self-change in either direction (I2, I3)', async () => {
    const admin = await seedMember({ approved: true, admin: true });

    // I3 — no self-promotion.
    await expectRejection(
      callAsAdmin(fns.setAdminRole, admin.uid, { uid: admin.uid, admin: true }),
      'permission-denied',
      'no_self_change',
    );
    // I2 — and no self-demotion either, which is what stops a compromised
    // session from quietly taking the real admin out of the picture.
    await expectRejection(
      callAsAdmin(fns.setAdminRole, admin.uid, { uid: admin.uid, admin: false }),
      'permission-denied',
      'no_self_change',
    );

    expect((await db.doc(`roles/${admin.uid}`).get()).get('admin')).toBe(true);
  });

  it('refuses to promote somebody who is not an approved member (I5)', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    const pending = await seedMember({ approved: false });
    const stranger = await seedMember({ approved: false, mirror: false });

    await expectRejection(
      callAsAdmin(fns.setAdminRole, admin.uid, { uid: pending.uid, admin: true }),
      'failed-precondition',
      'target_not_approved',
    );
    // No mirror doc at all must fail the same way as a mirror saying "no".
    await expectRejection(
      callAsAdmin(fns.setAdminRole, admin.uid, {
        uid: stranger.uid,
        admin: true,
      }),
      'failed-precondition',
      'target_not_approved',
    );
  });

  it('promotes an approved member, moving the mirror and the claims together', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    const target = await seedMember({ approved: true, application: 'approved' });

    const result = await callAsAdmin(fns.setAdminRole, admin.uid, {
      uid: target.uid,
      admin: true,
    });

    expect(result).toEqual({ ok: true });
    expect((await db.doc(`roles/${target.uid}`).get()).data()).toEqual({
      approved: true,
      admin: true,
    });
    expect((await adminAuth.getUser(target.uid)).customClaims).toEqual({
      approved: true,
      admin: true,
    });
    expect((await db.doc(`users/${target.uid}`).get()).get('status')).toBe(
      'approved',
    );
  });

  it('refuses to demote the second-to-last admin (I1)', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    const second = await seedMember({ approved: true, admin: true });

    // Two admins in the collection. Demoting either leaves one, and one admin
    // is one forgotten password away from a frozen membership queue.
    await expectRejection(
      callAsAdmin(fns.setAdminRole, admin.uid, { uid: second.uid, admin: false }),
      'failed-precondition',
      'min_two_admins',
    );

    expect((await db.doc(`roles/${second.uid}`).get()).get('admin')).toBe(true);
    expect((await adminAuth.getUser(second.uid)).customClaims).toMatchObject({
      admin: true,
    });
  });

  it('allows a demotion while three admins remain, and revokes immediately (I6)', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    const second = await seedMember({ approved: true, admin: true });
    const third = await seedMember({ approved: true, admin: true });

    const before = (await adminAuth.getUser(third.uid)).tokensValidAfterTime;
    await sleep(1100);

    const result = await callAsAdmin(fns.setAdminRole, admin.uid, {
      uid: third.uid,
      admin: false,
    });

    expect(result).toEqual({ ok: true });
    expect((await db.doc(`roles/${third.uid}`).get()).data()).toEqual({
      approved: true,
      admin: false,
    });
    expect((await adminAuth.getUser(third.uid)).customClaims).toEqual({
      approved: true,
      admin: false,
    });
    // I6 — a demoted admin must not keep admin rights until their token
    // happens to expire.
    const after = (await adminAuth.getUser(third.uid)).tokensValidAfterTime;
    expect(Date.parse(after as string)).toBeGreaterThan(
      Date.parse(before as string),
    );

    // And the floor still holds afterwards: two are left, so the next demotion
    // is refused.
    await expectRejection(
      callAsAdmin(fns.setAdminRole, admin.uid, { uid: second.uid, admin: false }),
      'failed-precondition',
      'min_two_admins',
    );
  });

  it('does not apply the two-admin floor to a target who is not an admin', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    await seedMember({ approved: true, admin: true });
    const member = await seedMember({ approved: true });

    // Only two admins exist, but the target is not one of them, so I1 is not
    // engaged. A floor that fires here would block ordinary member admin.
    const result = await callAsAdmin(fns.setAdminRole, admin.uid, {
      uid: member.uid,
      admin: false,
    });

    expect(result).toEqual({ ok: true });
    expect((await db.doc(`roles/${member.uid}`).get()).data()).toEqual({
      approved: true,
      admin: false,
    });
  });

  it('refuses a call with no uid at all', async () => {
    const admin = await seedMember({ approved: true, admin: true });

    await expectRejection(
      callAsAdmin(fns.setAdminRole, admin.uid, { admin: true }),
      'invalid-argument',
      'uid_required',
    );
  });
});
