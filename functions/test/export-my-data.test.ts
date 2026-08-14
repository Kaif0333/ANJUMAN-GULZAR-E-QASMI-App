/**
 * exportMyData — the data-principal access right (DPDP §11, docs/12 §5).
 *
 * The member can see everything held about them, in the app, without emailing
 * anybody. The one thing the export must NOT contain is the server's own
 * secrets: trusted-device records are stored as hashes and the hash never
 * leaves the server.
 */
import { beforeEach, describe, expect, it } from 'vitest';
import { clearEmulatorData, db, fns, seedMember } from './support/emulators';
import { callAs } from './support/invoke';

interface ExportPayload {
  user: Record<string, unknown> | null;
  application: Record<string, unknown> | null;
  consents: Array<Record<string, unknown>>;
  favourites: string[];
  trustedDevices: Array<Record<string, unknown>>;
}

describe('exportMyData', () => {
  beforeEach(async () => {
    await clearEmulatorData();
  });

  it('returns the member record, the application, consents, favourites and devices', async () => {
    const member = await seedMember({
      approved: true,
      application: 'approved',
      displayName: 'Mohammed Kazim',
    });
    const batch = db.batch();
    batch.set(db.doc(`users/${member.uid}/consents/push_notifications`), {
      granted: true,
      version: 1,
      locale: 'en',
      noticeVersionHash: 'abc123',
    });
    batch.set(db.doc(`users/${member.uid}/favorites/noha-ya-hussain`), {
      addedAt: new Date(),
    });
    batch.set(db.doc(`users/${member.uid}/trustedDevices/device-1`), {
      platform: 'android',
      createdAt: new Date(),
      lastSeenAt: new Date(),
      secretHash: 'THIS-MUST-NEVER-LEAVE-THE-SERVER',
    });
    await batch.commit();

    const result = (await callAs(fns.exportMyData, member.uid)) as ExportPayload;

    expect(result.user).toMatchObject({
      displayName: 'Mohammed Kazim',
      email: member.email,
      status: 'approved',
    });
    expect(result.application).toMatchObject({ status: 'approved' });
    expect(result.consents).toEqual([
      expect.objectContaining({ purpose: 'push_notifications', granted: true }),
    ]);
    expect(result.favourites).toEqual(['noha-ya-hussain']);
    expect(result.trustedDevices).toHaveLength(1);
    expect(result.trustedDevices[0]).toMatchObject({
      id: 'device-1',
      platform: 'android',
    });
  });

  it('never exports a device secret', async () => {
    const member = await seedMember({ approved: true });
    await db.doc(`users/${member.uid}/trustedDevices/device-1`).set({
      platform: 'android',
      createdAt: new Date(),
      lastSeenAt: new Date(),
      secretHash: 'THIS-MUST-NEVER-LEAVE-THE-SERVER',
    });

    const result = (await callAs(fns.exportMyData, member.uid)) as ExportPayload;

    expect(JSON.stringify(result)).not.toContain(
      'THIS-MUST-NEVER-LEAVE-THE-SERVER',
    );
    expect(result.trustedDevices[0]).not.toHaveProperty('secretHash');
  });

  it('returns nulls and empty lists rather than failing for a bare account', async () => {
    // An applicationPending member who has consented to nothing yet still has
    // the right to ask what is held about them, and must get an answer.
    const member = await seedMember({ application: null, mirror: false });
    await db.doc(`users/${member.uid}`).delete();

    const result = (await callAs(fns.exportMyData, member.uid)) as ExportPayload;

    expect(result.user).toBeNull();
    expect(result.application).toBeNull();
    expect(result.consents).toEqual([]);
    expect(result.favourites).toEqual([]);
    expect(result.trustedDevices).toEqual([]);
  });
});
