/**
 * deleteAccount — Play policy A3 / PRIVACY-3. docs/12 §5, §8.
 *
 * Two things have to be true at once, and they pull in opposite directions:
 * the member's data really goes, AND the DPDP consent records stay, because
 * they are legal evidence with their own retention rule. A cascade that is
 * thorough enough to take the consents with it fails the second requirement;
 * one that leaves an index doc behind fails the first.
 */
import { beforeEach, describe, expect, it } from 'vitest';
import {
  adminAuth,
  clearEmulatorData,
  db,
  fns,
  seedMember,
} from './support/emulators';
import { callAs, callAsAdmin } from './support/invoke';

async function seedMemberData(uid: string): Promise<void> {
  const batch = db.batch();
  batch.set(db.doc(`users/${uid}/tokens/device-1`), { platform: 'android' });
  batch.set(db.doc(`users/${uid}/tokens/device-2`), { platform: 'android' });
  batch.set(db.doc(`users/${uid}/favorites/noha-1`), { addedAt: new Date() });
  batch.set(db.doc(`users/${uid}/notifications/n-1`), { read: false });
  batch.set(db.doc(`users/${uid}/private/meta`), { refreshTime: new Date() });
  batch.set(db.doc(`users/${uid}/consents/membership_record`), {
    granted: true,
    version: 1,
    locale: 'en',
    noticeVersionHash: 'abc',
    history: [{ granted: true, at: new Date(), version: 1, locale: 'en' }],
  });
  await batch.commit();
}

describe('deleteAccount', () => {
  beforeEach(async () => {
    await clearEmulatorData();
  });

  it('cascades the subcollections, the root docs and the index docs', async () => {
    const member = await seedMember({
      approved: true,
      application: 'approved',
      phoneE164: '+919812345678',
    });
    await seedMemberData(member.uid);

    const result = await callAs(fns.deleteAccount, member.uid);

    expect(result).toEqual({ ok: true });

    for (const sub of ['tokens', 'favorites', 'notifications', 'private']) {
      const docs = await db.collection(`users/${member.uid}/${sub}`).listDocuments();
      expect(docs, `users/${member.uid}/${sub} should be empty`).toHaveLength(0);
    }

    expect((await db.doc(`users/${member.uid}`).get()).exists).toBe(false);
    expect((await db.doc(`roles/${member.uid}`).get()).exists).toBe(false);
    expect((await db.doc(`applications/${member.uid}`).get()).exists).toBe(
      false,
    );
    expect((await db.doc(`emailIndex/${member.email}`).get()).exists).toBe(
      false,
    );
    expect((await db.doc('phoneIndex/+919812345678').get()).exists).toBe(false);
  });

  it('retains the consent records', async () => {
    const member = await seedMember({ approved: true });
    await seedMemberData(member.uid);

    await callAs(fns.deleteAccount, member.uid);

    const consent = await db
      .doc(`users/${member.uid}/consents/membership_record`)
      .get();
    // DPDP consent records are evidence of what was agreed and when. They
    // outlive the account on purpose — docs/12.
    expect(consent.exists).toBe(true);
    expect(consent.get('granted')).toBe(true);
    expect(consent.get('history')).toHaveLength(1);
  });

  it('deletes the Auth account itself', async () => {
    const member = await seedMember({ approved: true });

    await callAs(fns.deleteAccount, member.uid);

    await expect(adminAuth.getUser(member.uid)).rejects.toMatchObject({
      code: 'auth/user-not-found',
    });
  });

  it('refuses an administrator, and never touches the account they name', async () => {
    const admin = await seedMember({ approved: true, admin: true });
    const victim = await seedMember({ approved: true });
    await seedMemberData(victim.uid);

    // The callable takes no target uid, by design: deletion is the member's
    // own action and an admin can never perform it for somebody else. And an
    // administrator is demoted first (setAdminRole keeps the two-admin
    // floor), never deleted in place — otherwise the last admin can leave
    // and the first-admin door quietly reopens (2026-08-23 review).
    await expect(
      callAsAdmin(fns.deleteAccount, admin.uid, { uid: victim.uid }),
    ).rejects.toMatchObject({ code: 'failed-precondition' });

    expect((await db.doc(`users/${victim.uid}`).get()).exists).toBe(true);
    expect((await adminAuth.getUser(victim.uid)).uid).toBe(victim.uid);
    expect((await db.doc(`users/${admin.uid}`).get()).exists).toBe(true);
  });

  it('succeeds for an account that never completed registration', async () => {
    // No user doc, so no email or phone to unindex. The cascade must not
    // depend on data that a half-finished signup never wrote.
    const member = await seedMember({ application: null, mirror: false });
    await db.doc(`users/${member.uid}`).delete();

    const result = await callAs(fns.deleteAccount, member.uid);

    expect(result).toEqual({ ok: true });
    await expect(adminAuth.getUser(member.uid)).rejects.toMatchObject({
      code: 'auth/user-not-found',
    });
  });
});
