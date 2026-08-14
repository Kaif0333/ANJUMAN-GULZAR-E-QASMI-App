import { getFirestore, FieldValue, Timestamp } from 'firebase-admin/firestore';
import { getAuth } from 'firebase-admin/auth';
import { HttpsError, type CallableRequest } from 'firebase-functions/v2/https';
import * as logger from 'firebase-functions/logger';

export const db = () => getFirestore();
export const auth = () => getAuth();

/**
 * Everything the app runs in one region — docs/04 §1 fixes Firestore to
 * asia-south1 (Mumbai), and a Function in another region would pay a
 * cross-region round trip on every call for members sitting in Allahabad.
 */
export const REGION = 'asia-south1';

/**
 * The authorization ladder, server side. Mirrors the tiers in
 * docs/05-SECURITY.md §3 — claim OR the roles/{uid} mirror, because a claim
 * takes up to an hour to reach a client but the mirror is immediate.
 */
/// ADR-0020 removed every email-verification step, so `email_verified` is
/// false on every account forever. This used to test it — which made the
/// predicate fail unconditionally and killed the whole approval pipeline:
/// no application could be approved, so no member could ever reach tier 2,
/// and `deleteAccount` (a Play requirement) always errored.
///
/// The name says what it now checks, deliberately: a helper called
/// `requireVerified` that only proves sign-in is the kind of lie that made
/// this defect survive review in the first place.
export function requireSignedIn(req: CallableRequest): string {
  const uid = req.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'sign_in_required');
  return uid;
}

export async function requireAdmin(req: CallableRequest): Promise<string> {
  const uid = requireSignedIn(req);
  if (req.auth?.token.admin === true) return uid;
  const mirror = await db().doc(`roles/${uid}`).get();
  if (mirror.get('admin') === true) return uid;
  throw new HttpsError('permission-denied', 'admin_required');
}

/**
 * Writes a privilege change the ONLY way it may be written (docs/05 §3.2).
 * Order matters and is not stylistic:
 *
 *  1. custom claims first — they are what the client's own routing reads;
 *  2. then one atomic batch carrying the mirror (which Security Rules read,
 *     so access changes the same second), the `refreshTime` heartbeat the
 *     client watches to force `getIdToken(true)`, and the user's status;
 *  3. on any privilege REMOVAL, revoke refresh tokens — otherwise a demoted
 *     admin keeps their old token for up to an hour.
 *
 * Without the mirror an approved member waits up to an hour behind the lock
 * screen after being told they are in. That is constraint C7.
 */
export async function applyPrivileges(params: {
  uid: string;
  approved: boolean;
  admin: boolean;
  status: 'approved' | 'rejected' | 'applicationPending';
  removal: boolean;
}): Promise<void> {
  const { uid, approved, admin, status, removal } = params;

  // THE MIRROR IS WRITTEN FIRST, AND THE ORDER IS A SAFETY PROPERTY.
  //
  // Security Rules grant on `claim OR mirror`, so a partial failure between
  // these two writes must never leave the permissive half standing alone.
  // Claims-first fails OPEN on a demotion: the claim drops to admin:false,
  // the batch then fails, and the mirror still says admin:true — so the
  // demoted admin keeps admin rights. Mirror-first fails CLOSED in that
  // case, and on a promotion it merely grants access a moment early, which
  // is the mirror's entire purpose (constraint C7).
  const batch = db().batch();
  batch.set(db().doc(`roles/${uid}`), { approved, admin }, { merge: true });
  batch.set(
    db().doc(`users/${uid}/private/meta`),
    { refreshTime: FieldValue.serverTimestamp() },
    { merge: true },
  );
  batch.set(
    db().doc(`users/${uid}`),
    { status, updatedAt: FieldValue.serverTimestamp() },
    { merge: true },
  );
  await batch.commit();

  await auth().setCustomUserClaims(uid, { approved, admin });

  if (removal) await auth().revokeRefreshTokens(uid);
}

/**
 * Structured audit line. docs/05 §11 names the events and which of them
 * alert; `role.changed` alerts on EVERY occurrence, because privilege
 * escalation is the one thing that must never happen quietly.
 */
export function audit(event: string, fields: Record<string, unknown>): void {
  logger.info('AUDIT', { event, ...fields });
}

/** Only ASCII digits are ever stored (docs/04 §1 — budget-device locales. */
export function toAsciiDigits(s: string): string {
  return s.replace(/[٠-٩۰-۹]/g, (d) =>
    String(
      d.charCodeAt(0) >= 0x06f0
        ? d.charCodeAt(0) - 0x06f0
        : d.charCodeAt(0) - 0x0660,
    ),
  );
}

/**
 * Bidi controls are a render-time concern and are never persisted
 * (docs/04 §1): stored text must compare equal regardless of who typed it.
 */
export function stripBidi(s: string): string {
  return s.replace(/[‎‏؜⁦-⁩]/g, '');
}

export function cleanString(s: unknown, max: number): string {
  if (typeof s !== 'string') throw new HttpsError('invalid-argument', 'bad_field');
  const v = stripBidi(toAsciiDigits(s)).trim();
  if (v.length === 0 || v.length > max) {
    throw new HttpsError('invalid-argument', 'bad_field');
  }
  return v;
}

export { FieldValue, Timestamp };
