/**
 * submitRegistration — docs/02 §4.1 (`REG`), docs/04 §2.
 *
 * Registration IS the membership application (ADR-0001), so this one call is
 * the only writer of the four documents an admin later decides on. Every
 * validation branch below rejects data that would otherwise be un-fixable from
 * inside the app: a phone number that no committee member can dial, a year of
 * birth that makes the member 400 years old, a locale the app cannot render.
 */
import { beforeEach, describe, expect, it } from 'vitest';
import {
  adminAuth,
  clearEmulatorData,
  createAuthUser,
  db,
  fns,
  seedMember,
} from './support/emulators';
import { callAs, expectRejection } from './support/invoke';

const VALID = {
  displayName: 'Mohammed Kazim',
  address: '12 Chowk, Allahabad',
  phoneRaw: '9876543210',
  phoneE164: '+919876543210',
  yearOfBirth: 1990,
  isAdult: true,
  localePref: 'en',
};

function payload(overrides: Record<string, unknown> = {}) {
  return { ...VALID, ...overrides };
}

describe('submitRegistration', () => {
  beforeEach(async () => {
    await clearEmulatorData();
  });

  it('writes users, applications, roles and both index docs', async () => {
    const { uid, email } = await createAuthUser();

    const result = await callAs(fns.submitRegistration, uid, payload());

    expect(result).toEqual({ ok: true });

    const user = await db.doc(`users/${uid}`).get();
    expect(user.data()).toMatchObject({
      displayName: 'Mohammed Kazim',
      email,
      phoneE164: '+919876543210',
      address: '12 Chowk, Allahabad',
      yearOfBirth: 1990,
      isAdult: true,
      localePref: 'en',
      role: 'member',
      status: 'applicationPending',
      deceased: false,
      schemaVersion: 1,
    });
    expect(user.get('createdAt')).toBeTruthy();

    const application = await db.doc(`applications/${uid}`).get();
    expect(application.data()).toMatchObject({
      uid,
      displayName: 'Mohammed Kazim',
      status: 'pending',
      decidedAt: null,
      decidedBy: null,
      remarks: null,
      schemaVersion: 1,
    });

    // Written false/false explicitly: "no mirror" and "mirror says no" must be
    // indistinguishable to the security rules.
    const roles = await db.doc(`roles/${uid}`).get();
    expect(roles.data()).toEqual({ approved: false, admin: false });

    expect((await db.doc(`emailIndex/${email}`).get()).get('uid')).toBe(uid);
    expect((await db.doc('phoneIndex/+919876543210').get()).get('uid')).toBe(
      uid,
    );
  });

  it('normalises Arabic-Indic digits before storing (docs/04 §1)', async () => {
    const { uid } = await createAuthUser();

    await callAs(
      fns.submitRegistration,
      uid,
      payload({ phoneRaw: '٩٨٧٦٥٤٣٢١٠', phoneE164: '+٩١٩٨٧٦٥٤٣٢١٠' }),
    );

    const user = await db.doc(`users/${uid}`).get();
    expect(user.get('phoneRaw')).toBe('9876543210');
    expect(user.get('phoneE164')).toBe('+919876543210');
  });

  it('rejects a phone number that is not E.164', async () => {
    const { uid } = await createAuthUser();

    await expectRejection(
      callAs(fns.submitRegistration, uid, payload({ phoneE164: '9876543210' })),
      'invalid-argument',
      'bad_phone',
    );
    await expectRejection(
      callAs(fns.submitRegistration, uid, payload({ phoneE164: '+0919876543' })),
      'invalid-argument',
      'bad_phone',
    );

    expect((await db.doc(`users/${uid}`).get()).exists).toBe(false);
  });

  it('rejects an impossible year of birth', async () => {
    const { uid } = await createAuthUser();
    const nextYear = new Date().getUTCFullYear() + 1;

    for (const yearOfBirth of [nextYear, 1800, 1990.5, 'nineteen-ninety']) {
      await expectRejection(
        callAs(fns.submitRegistration, uid, payload({ yearOfBirth })),
        'invalid-argument',
        'bad_year_of_birth',
      );
    }
  });

  it('rejects a registration with no adult declaration', async () => {
    const { uid } = await createAuthUser();

    await expectRejection(
      callAs(fns.submitRegistration, uid, payload({ isAdult: undefined })),
      'failed-precondition',
      'adult_declaration_required',
    );
    // Truthy-but-not-true must not slip through; minors belong on a parent's
    // record as family members, never as their own account.
    await expectRejection(
      callAs(fns.submitRegistration, uid, payload({ isAdult: 'yes' })),
      'failed-precondition',
      'adult_declaration_required',
    );
  });

  it('rejects a locale the app cannot render', async () => {
    const { uid } = await createAuthUser();

    for (const localePref of ['fr', 'ur-Latn', 'ur_Latn', '', undefined]) {
      await expectRejection(
        callAs(fns.submitRegistration, uid, payload({ localePref })),
        'invalid-argument',
        'bad_locale',
      );
    }
  });

  it('accepts each of the three shipped locales', async () => {
    for (const localePref of ['en', 'ur', 'urLatn']) {
      const { uid } = await createAuthUser();
      await callAs(fns.submitRegistration, uid, payload({ localePref }));
      expect((await db.doc(`users/${uid}`).get()).get('localePref')).toBe(
        localePref,
      );
    }
  });

  it('rejects blank and oversized free text', async () => {
    const { uid } = await createAuthUser();

    await expectRejection(
      callAs(fns.submitRegistration, uid, payload({ displayName: '   ' })),
      'invalid-argument',
      'bad_field',
    );
    await expectRejection(
      callAs(fns.submitRegistration, uid, payload({ address: 'x'.repeat(301) })),
      'invalid-argument',
      'bad_field',
    );
    await expectRejection(
      callAs(fns.submitRegistration, uid, payload({ displayName: 42 })),
      'invalid-argument',
      'bad_field',
    );
  });

  it('refuses a second application while one is pending', async () => {
    const member = await seedMember({ status: 'applicationPending' });

    await expectRejection(
      callAs(fns.submitRegistration, member.uid, payload()),
      'already-exists',
      'already_registered',
    );
  });

  it('allows a rejected applicant to re-apply, keeping the original createdAt', async () => {
    const { uid } = await createAuthUser();
    await callAs(fns.submitRegistration, uid, payload());
    const firstCreatedAt = (await db.doc(`users/${uid}`).get()).get('createdAt');

    await db.doc(`users/${uid}`).set({ status: 'rejected' }, { merge: true });

    const result = await callAs(
      fns.submitRegistration,
      uid,
      payload({ displayName: 'Mohammed Kazim Rizvi' }),
    );

    expect(result).toEqual({ ok: true });
    const user = await db.doc(`users/${uid}`).get();
    expect(user.get('status')).toBe('applicationPending');
    expect(user.get('displayName')).toBe('Mohammed Kazim Rizvi');
    expect(user.get('createdAt')).toEqual(firstCreatedAt);
  });

  it('refuses an account with no email address', async () => {
    const uid = 'no-email-account';
    // Created through the admin SDK without an email, which the app itself
    // cannot produce — but the callable must not assume that.
    await adminAuth.createUser({ uid, phoneNumber: '+919000000001' });

    await expectRejection(
      callAs(fns.submitRegistration, uid, payload()),
      'failed-precondition',
      'no_email',
    );
  });
});
