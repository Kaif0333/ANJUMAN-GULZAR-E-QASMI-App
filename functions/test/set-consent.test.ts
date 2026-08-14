/**
 * setConsent — the DPDP consent register. docs/12 §4, docs/04 §7.
 *
 * These records are legal evidence, not preference flags, and the three
 * properties that make them evidence are all server-side: the notice hash is
 * computed here so a patched APK cannot forge it, the history appends so a
 * withdrawal cannot be erased by a later grant, and membership_record cannot be
 * switched off in passing because withdrawing it is account deletion.
 */
import { createHash } from 'node:crypto';
import { beforeEach, describe, expect, it } from 'vitest';
import { clearEmulatorData, db, fns, seedMember } from './support/emulators';
import { callAs, expectRejection } from './support/invoke';

const NOTICE =
  'We send notifications about majalis, juloos timings and committee announcements. ' +
  'You can withdraw this consent at any time from Settings.';

const VALID = {
  purpose: 'push_notifications',
  granted: true,
  locale: 'en',
  noticeText: NOTICE,
  version: 1,
};

function payload(overrides: Record<string, unknown> = {}) {
  return { ...VALID, ...overrides };
}

function sha256(text: string): string {
  return createHash('sha256').update(text, 'utf8').digest('hex');
}

describe('setConsent', () => {
  beforeEach(async () => {
    await clearEmulatorData();
  });

  it('rejects a purpose that is not in the register', async () => {
    const member = await seedMember({ approved: true });

    for (const purpose of ['analytics', 'marketing', '', undefined]) {
      await expectRejection(
        callAs(fns.setConsent, member.uid, payload({ purpose })),
        'invalid-argument',
        'unknown_purpose',
      );
    }
  });

  it('accepts every purpose the register defines', async () => {
    const member = await seedMember({ approved: true });

    for (const purpose of [
      'membership_record',
      'push_notifications',
      'gallery_appearance',
      'directory_listing',
      'age_declaration',
    ]) {
      const result = await callAs(
        fns.setConsent,
        member.uid,
        payload({ purpose }),
      );
      expect(result).toEqual({ ok: true });
      expect(
        (await db.doc(`users/${member.uid}/consents/${purpose}`).get()).exists,
      ).toBe(true);
    }
  });

  it('rejects a missing or non-boolean grant', async () => {
    const member = await seedMember({ approved: true });

    for (const granted of [undefined, 'true', 1, null]) {
      await expectRejection(
        callAs(fns.setConsent, member.uid, payload({ granted })),
        'invalid-argument',
        'granted_required',
      );
    }
  });

  it('rejects a locale outside the three the notice exists in', async () => {
    const member = await seedMember({ approved: true });

    await expectRejection(
      callAs(fns.setConsent, member.uid, payload({ locale: 'hi' })),
      'invalid-argument',
      'bad_locale',
    );
  });

  it('rejects a notice that is missing, stub or implausibly large', async () => {
    const member = await seedMember({ approved: true });

    for (const noticeText of [undefined, '', 'agreed', 'x'.repeat(20001)]) {
      await expectRejection(
        callAs(fns.setConsent, member.uid, payload({ noticeText })),
        'invalid-argument',
        'bad_notice',
      );
    }
  });

  it('rejects a non-positive version', async () => {
    const member = await seedMember({ approved: true });

    for (const version of [0, -1, 1.5, 'one']) {
      await expectRejection(
        callAs(fns.setConsent, member.uid, payload({ version })),
        'invalid-argument',
        'bad_version',
      );
    }
  });

  it('refuses to withdraw the membership record', async () => {
    const member = await seedMember({ approved: true });

    // It is the basis on which everything else is held, so switching it off
    // is account deletion. Saying so is kinder than a switch that does nothing.
    await expectRejection(
      callAs(
        fns.setConsent,
        member.uid,
        payload({ purpose: 'membership_record', granted: false }),
      ),
      'failed-precondition',
      'use_delete_account',
    );

    expect(
      (await db.doc(`users/${member.uid}/consents/membership_record`).get())
        .exists,
    ).toBe(false);
  });

  it('computes the notice hash on the server and ignores any hash the client sends', async () => {
    const member = await seedMember({ approved: true });

    await callAs(
      fns.setConsent,
      member.uid,
      payload({
        // A patched client claiming the member agreed to some other notice.
        noticeVersionHash: 'deadbeef',
      }),
    );

    const consent = await db
      .doc(`users/${member.uid}/consents/push_notifications`)
      .get();
    expect(consent.get('noticeVersionHash')).toBe(sha256(NOTICE));
    expect(consent.get('noticeVersionHash')).not.toBe('deadbeef');
  });

  it('records a different hash for a different notice text', async () => {
    const member = await seedMember({ approved: true });

    await callAs(fns.setConsent, member.uid, payload());
    const first = (
      await db.doc(`users/${member.uid}/consents/push_notifications`).get()
    ).get('noticeVersionHash');

    await callAs(
      fns.setConsent,
      member.uid,
      payload({ noticeText: `${NOTICE} Revised for version 2.`, version: 2 }),
    );
    const second = (
      await db.doc(`users/${member.uid}/consents/push_notifications`).get()
    ).get('noticeVersionHash');

    expect(second).not.toBe(first);
  });

  it('appends to the history rather than replacing it', async () => {
    const member = await seedMember({ approved: true });
    const ref = db.doc(`users/${member.uid}/consents/push_notifications`);

    await callAs(fns.setConsent, member.uid, payload({ granted: true }));
    await callAs(fns.setConsent, member.uid, payload({ granted: false }));
    await callAs(
      fns.setConsent,
      member.uid,
      payload({ granted: true, locale: 'ur' }),
    );

    const consent = await ref.get();
    const history = consent.get('history') as Array<Record<string, unknown>>;

    // A withdrawal is as significant as a grant and must survive the next
    // grant. Newest last.
    expect(history).toHaveLength(3);
    expect(history.map((e) => e.granted)).toEqual([true, false, true]);
    expect(history[2].locale).toBe('ur');
    // The top-level fields track the latest entry.
    expect(consent.get('granted')).toBe(true);
    expect(consent.get('locale')).toBe('ur');
    expect(consent.get('grantedAt')).toBeTruthy();
  });

  it('caps the history at 50 entries, dropping the oldest', async () => {
    const member = await seedMember({ approved: true });
    const ref = db.doc(`users/${member.uid}/consents/push_notifications`);

    // Seeded rather than driven through 51 calls: the cap is what is under
    // test, not the emulator's transaction throughput.
    const seeded = Array.from({ length: 49 }, (_, i) => ({
      granted: true,
      at: new Date(),
      version: 1,
      locale: 'en',
      noticeVersionHash: `seed-${i + 1}`,
    }));
    await ref.set({ history: seeded });

    await callAs(fns.setConsent, member.uid, payload());
    expect(
      ((await ref.get()).get('history') as unknown[]).length,
    ).toBe(50);

    await callAs(fns.setConsent, member.uid, payload({ granted: false }));
    const history = (await ref.get()).get('history') as Array<
      Record<string, unknown>
    >;

    expect(history).toHaveLength(50);
    // seed-1 fell off the front; the newest entry is still at the back.
    expect(history[0].noticeVersionHash).toBe('seed-2');
    expect(history[49].granted).toBe(false);
  });

  it('keeps each member in their own register', async () => {
    const first = await seedMember({ approved: true });
    const second = await seedMember({ approved: true });

    await callAs(fns.setConsent, first.uid, payload({ granted: true }));
    await callAs(fns.setConsent, second.uid, payload({ granted: false }));

    expect(
      (
        await db.doc(`users/${first.uid}/consents/push_notifications`).get()
      ).get('granted'),
    ).toBe(true);
    expect(
      (
        await db.doc(`users/${second.uid}/consents/push_notifications`).get()
      ).get('granted'),
    ).toBe(false);
  });
});
