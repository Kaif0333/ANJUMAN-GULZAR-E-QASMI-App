import { onCall, HttpsError } from 'firebase-functions/v2/https';
import {
  REGION,
  db,
  auth,
  FieldValue,
  applyPrivileges,
  requireAdmin,
  requireSignedIn,
  audit,
  cleanString,
  toAsciiDigits,
} from './shared';

const E164 = /^\+[1-9][0-9]{7,14}$/;

/**
 * Registration IS the membership application (client decision 1, ADR-0001).
 * The account already exists in Auth by the time this runs — the client
 * creates it, then calls this to file the application.
 *
 * Year of birth only, never a full date (client decision 9 / ADR-0007).
 */
export const submitRegistration = onCall(
  {
    region: REGION,
    // docs/05 §7 stages App Check: integrate (1), MONITOR with all
    // enforcement off (2), flip services one per day (3), and only then
    // enforceAppCheck on callables (4). We are at stage 0 — the app sends
    // no token yet — so enforcing here rejects every call from our own
    // app and the whole backend is unreachable. Flip to true at stage 4,
    // together with the client change, never before.
    enforceAppCheck: false,
  },
  async (req) => {
    const uid = req.auth?.uid;
    if (!uid) throw new HttpsError('unauthenticated', 'sign_in_required');

    const data = req.data ?? {};
    const displayName = cleanString(data.displayName, 60);
    const address = cleanString(data.address, 300);
    const phoneRaw = cleanString(data.phoneRaw, 32);
    const phoneE164 = toAsciiDigits(String(data.phoneE164 ?? '')).trim();
    if (!E164.test(phoneE164)) {
      throw new HttpsError('invalid-argument', 'bad_phone');
    }

    const yearOfBirth = Number(data.yearOfBirth);
    const thisYear = new Date().getUTCFullYear();
    if (
      !Number.isInteger(yearOfBirth) ||
      yearOfBirth < thisYear - 120 ||
      yearOfBirth > thisYear
    ) {
      throw new HttpsError('invalid-argument', 'bad_year_of_birth');
    }
    // The 18+ self-declaration gates account creation; minors are recorded as
    // family members on a parent's record, never as their own account.
    if (data.isAdult !== true) {
      throw new HttpsError('failed-precondition', 'adult_declaration_required');
    }

    const localePref = data.localePref;
    if (!['en', 'ur', 'urLatn'].includes(localePref)) {
      throw new HttpsError('invalid-argument', 'bad_locale');
    }

    const user = await auth().getUser(uid);
    const email = (user.email ?? '').toLowerCase();
    if (!email) throw new HttpsError('failed-precondition', 'no_email');

    const existing = await db().doc(`users/${uid}`).get();
    if (existing.exists && existing.get('status') !== 'rejected') {
      // Re-submitting is only meaningful after a rejection (the re-apply path).
      throw new HttpsError('already-exists', 'already_registered');
    }

    const now = FieldValue.serverTimestamp();
    const batch = db().batch();
    batch.set(
      db().doc(`users/${uid}`),
      {
        displayName,
        email,
        phoneE164,
        phoneRaw,
        address,
        yearOfBirth,
        isAdult: true,
        localePref,
        role: 'member',
        status: 'applicationPending',
        deceased: false,
        createdAt: existing.exists ? existing.get('createdAt') : now,
        updatedAt: now,
        schemaVersion: 1,
      },
      { merge: true },
    );
    batch.set(
      db().doc(`applications/${uid}`),
      {
        uid,
        displayName,
        status: 'pending',
        submittedAt: now,
        decidedAt: null,
        decidedBy: null,
        remarks: null,
        schemaVersion: 1,
      },
      { merge: true },
    );
    // Mirror written false/false explicitly: absence of a mirror doc and a
    // mirror saying "not approved" must not be distinguishable to the rules.
    batch.set(
      db().doc(`roles/${uid}`),
      { approved: false, admin: false },
      { merge: true },
    );
    // Index docs are server-only (rules deny all client access) and exist so
    // an admin can spot a duplicate person behind two accounts.
    batch.set(
      db().doc(`emailIndex/${email}`),
      { uid, updatedAt: now },
      { merge: true },
    );
    batch.set(
      db().doc(`phoneIndex/${phoneE164}`),
      { uid, updatedAt: now },
      { merge: true },
    );
    await batch.commit();

    audit('application.submitted', { subject: uid });
    return { ok: true };
  },
);

/**
 * The approval moment. Enforces I4 (no self-decision) and writes privileges
 * through the one sanctioned path, so approval reaches the member in
 * seconds rather than at token expiry.
 */
export const decideApplication = onCall(
  {
    region: REGION,
    // docs/05 §7 stages App Check: integrate (1), MONITOR with all
    // enforcement off (2), flip services one per day (3), and only then
    // enforceAppCheck on callables (4). We are at stage 0 — the app sends
    // no token yet — so enforcing here rejects every call from our own
    // app and the whole backend is unreachable. Flip to true at stage 4,
    // together with the client change, never before.
    enforceAppCheck: false,
  },
  async (req) => {
    const caller = await requireAdmin(req);
    const target = String(req.data?.uid ?? '');
    const approve = req.data?.approve === true;
    const remarks =
      typeof req.data?.remarks === 'string' && req.data.remarks.trim().length > 0
        ? req.data.remarks.trim().slice(0, 1000)
        : null;

    if (!target) throw new HttpsError('invalid-argument', 'uid_required');
    // I4 — an admin may never decide their own application.
    if (target === caller) {
      throw new HttpsError('permission-denied', 'no_self_decision');
    }
    if (!approve && !remarks) {
      // A rejection the applicant reads word for word must say something.
      throw new HttpsError('invalid-argument', 'rejection_needs_reason');
    }

    const appRef = db().doc(`applications/${target}`);
    if (!(await appRef.get()).exists) {
      throw new HttpsError('not-found', 'no_application');
    }

    await applyPrivileges({
      uid: target,
      approved: approve,
      admin: false,
      status: approve ? 'approved' : 'rejected',
      // A rejection removes standing: kill the refresh token so a previously
      // approved account cannot coast on an old ID token.
      removal: !approve,
    });

    await appRef.set(
      {
        status: approve ? 'approved' : 'rejected',
        decidedAt: FieldValue.serverTimestamp(),
        decidedBy: caller,
        remarks,
      },
      { merge: true },
    );

    audit('application.decided', {
      actor: caller,
      subject: target,
      outcome: approve ? 'approved' : 'rejected',
      remarksPresent: remarks !== null,
    });
    return { ok: true };
  },
);

/**
 * The highest-privilege action in the app. Every invariant here exists
 * because of a specific way a committee can lock itself out or be attacked —
 * docs/05-SECURITY.md §10, I1 through I6.
 */
export const setAdminRole = onCall(
  {
    region: REGION,
    // docs/05 §7 stages App Check: integrate (1), MONITOR with all
    // enforcement off (2), flip services one per day (3), and only then
    // enforceAppCheck on callables (4). We are at stage 0 — the app sends
    // no token yet — so enforcing here rejects every call from our own
    // app and the whole backend is unreachable. Flip to true at stage 4,
    // together with the client change, never before.
    enforceAppCheck: false,
  },
  async (req) => {
    const caller = await requireAdmin(req);
    const target = String(req.data?.uid ?? '');
    const makeAdmin = req.data?.admin === true;
    if (!target) throw new HttpsError('invalid-argument', 'uid_required');

    // I2 / I3 — no self-demotion, no self-promotion. One rule, both ways.
    if (target === caller) {
      throw new HttpsError('permission-denied', 'no_self_change');
    }

    const rolesCol = db().collection('roles');
    await db().runTransaction(async (tx) => {
      const targetRole = await tx.get(rolesCol.doc(target));
      // I5 — only an already-approved member may become an admin.
      if (makeAdmin && targetRole.get('approved') !== true) {
        throw new HttpsError('failed-precondition', 'target_not_approved');
      }
      if (!makeAdmin) {
        const admins = await tx.get(rolesCol.where('admin', '==', true));
        const targetIsAdmin = admins.docs.some((d) => d.id === target);
        // I1 — never fewer than two admins. One admin is one forgotten
        // password away from a frozen membership queue.
        if (targetIsAdmin && admins.size <= 2) {
          throw new HttpsError('failed-precondition', 'min_two_admins');
        }
      }
    });

    await applyPrivileges({
      uid: target,
      approved: true,
      admin: makeAdmin,
      status: 'approved',
      removal: !makeAdmin, // I6 — demotion revokes immediately
    });

    const after = await rolesCol.where('admin', '==', true).count().get();
    audit('role.changed', {
      actor: caller,
      subject: target,
      to: makeAdmin ? 'admin' : 'member',
      adminCountAfter: after.data().count,
    });
    return { ok: true };
  },
);

/**
 * In-app account deletion (Play A3 / privacy requirement PRIVACY-3). Cascades,
 * and is the member's own action — an admin can never delete an account for
 * somebody else.
 */
export const deleteAccount = onCall(
  {
    region: REGION,
    // docs/05 §7 stages App Check: integrate (1), MONITOR with all
    // enforcement off (2), flip services one per day (3), and only then
    // enforceAppCheck on callables (4). We are at stage 0 — the app sends
    // no token yet — so enforcing here rejects every call from our own
    // app and the whole backend is unreachable. Flip to true at stage 4,
    // together with the client change, never before.
    enforceAppCheck: false,
  },
  async (req) => {
    const uid = requireSignedIn(req);
    // An administrator is demoted first (setAdminRole, which enforces the
    // two-admin floor), never deleted in place: otherwise the last admin
    // can leave, and the first-admin door quietly reopens.
    const role = await db().doc(`roles/${uid}`).get();
    if (role.get('admin') === true) {
      throw new HttpsError('failed-precondition', 'admin_must_be_demoted');
    }
    const userSnap = await db().doc(`users/${uid}`).get();
    const email = (userSnap.get('email') as string | undefined)?.toLowerCase();
    const phone = userSnap.get('phoneE164') as string | undefined;

    const counts: Record<string, number> = {};
    for (const sub of ['tokens', 'favorites', 'notifications', 'private']) {
      const docs = await db().collection(`users/${uid}/${sub}`).listDocuments();
      counts[sub] = docs.length;
      // Consents are deliberately NOT deleted here: DPDP consent records are
      // legal evidence with their own retention rule (docs/12).
      for (const d of docs) await d.delete();
    }

    const batch = db().batch();
    batch.delete(db().doc(`users/${uid}`));
    batch.delete(db().doc(`roles/${uid}`));
    batch.delete(db().doc(`applications/${uid}`));
    if (email) batch.delete(db().doc(`emailIndex/${email}`));
    if (phone) batch.delete(db().doc(`phoneIndex/${phone}`));
    await batch.commit();

    await auth().deleteUser(uid);

    audit('account.deleted', {
      subject: uid,
      initiatedBy: uid,
      cascadeCounts: counts,
    });
    return { ok: true };
  },
);

/**
 * The ONE way the first administrator comes into existence.
 *
 * Every other path to admin (`setAdminRole`) requires an admin caller, so a
 * brand-new deployment is a chicken-and-egg: somebody has to be first. The
 * alternative -- editing `roles/{uid}` by hand in the Firestore console --
 * is what was tried on 2026-08-19, and it does not work: the console can
 * write the mirror but cannot set the custom CLAIM, and Storage rules then
 * have to fall back to a cross-service Firestore read for every upload. On a
 * fresh project that fallback is not guaranteed, and the committee's first
 * photograph was refused with "the server refused this change".
 *
 * Three locks, all server-side:
 *   1. The caller's verified sign-in address must be on FIRST_ADMINS.
 *   2. It only works while no OTHER admin exists. The moment one does --
 *      through this call or any other -- it refuses forever. (A mirror that
 *      names only the caller, written by hand in the console, is the very
 *      state this repairs: it carries no claim.)
 *   3. It runs in a transaction, so two simultaneous callers cannot both win.
 *
 * After it succeeds the caller is approved and admin with a real claim, and
 * every later admin is made through `setAdminRole` from inside the app.
 */
const FIRST_ADMINS = new Set(['razaair01@gmail.com', 'zedsam704@gmail.com']);

export const claimFirstAdmin = onCall(
  { region: REGION, enforceAppCheck: false },
  async (req) => {
    const uid = requireSignedIn(req);
    const email = String(req.auth?.token?.email ?? '').toLowerCase();
    if (!FIRST_ADMINS.has(email)) {
      throw new HttpsError('permission-denied', 'not_eligible');
    }

    const rolesCol = db().collection('roles');
    await db().runTransaction(async (tx) => {
      const admins = await tx.get(rolesCol.where('admin', '==', true));
      // "No admin exists" includes the case where the only admin on record
      // is the caller -- a mirror written by hand in the console carries no
      // claim, and this call is precisely the repair for that. Any OTHER
      // admin on record closes the door for good.
      if (admins.docs.some((d) => d.id !== uid)) {
        throw new HttpsError('failed-precondition', 'admin_exists');
      }
      // A membership record must exist: this is a committee member who
      // registered through the app like anyone else, not a bare Auth user.
      const me = await tx.get(db().doc(`users/${uid}`));
      if (!me.exists) {
        throw new HttpsError('failed-precondition', 'register_first');
      }
      // Written inside the transaction so a racing second caller sees it.
      tx.set(rolesCol.doc(uid), { approved: true, admin: true }, { merge: true });
    });

    await applyPrivileges({
      uid,
      approved: true,
      admin: true,
      status: 'approved',
      removal: false,
    });
    await db().doc(`users/${uid}`).set({ role: 'admin' }, { merge: true });
    audit('role.changed', {
      actor: uid,
      subject: uid,
      by: 'claimFirstAdmin',
      from: 'member',
      to: 'admin',
      adminCountAfter: 1,
    });
    return { ok: true };
  },
);

/**
 * Re-applies the caller's custom claims from the `roles/{uid}` mirror.
 *
 * The mirror is server-written only (rules deny every client write), so it is
 * a trustworthy source — and it is the ONE place a privilege can exist without
 * a matching claim: an account promoted by hand in the console. Storage rules
 * then have to consult Firestore cross-service for every upload, which a
 * fresh project may not permit (2026-08-25: every admin upload refused).
 *
 * Idempotent and cheap. The client calls it only when it can see the mirror
 * ahead of its own token. Never widens: a mirror that says false clears the
 * claim too.
 */
export const syncMyClaims = onCall(
  { region: REGION, enforceAppCheck: false },
  async (req) => {
    const uid = requireSignedIn(req);
    const role = await db().doc(`roles/${uid}`).get();
    const approved = role.get('approved') === true;
    const admin = role.get('admin') === true;
    const current = (req.auth?.token ?? {}) as Record<string, unknown>;
    if (current.approved === approved && current.admin === admin) {
      return { changed: false, approved, admin };
    }
    await auth().setCustomUserClaims(uid, { approved, admin });
    await db()
      .doc(`users/${uid}/private/meta`)
      .set({ refreshTime: FieldValue.serverTimestamp() }, { merge: true });
    audit('claims.synced', { actor: uid, subject: uid, approved, admin });
    return { changed: true, approved, admin };
  },
);
