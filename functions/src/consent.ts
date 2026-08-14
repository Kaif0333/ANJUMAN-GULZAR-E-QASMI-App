import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { createHash } from 'node:crypto';
import { REGION, db, FieldValue, audit } from './shared';

/**
 * DPDP consent register — docs/12-PRIVACY-COMPLIANCE.md §4, docs/04 §7.
 *
 * Three properties make this a legal record rather than a preference flag,
 * and all three are why a client may never write it directly (the Security
 * Rules deny every client write to `consents/**`):
 *
 *  1. **Unbundled.** Each purpose is agreed separately. India's DPDP Act has
 *     no legitimate-interests basis, so a single "I agree to everything" box
 *     would not be valid consent for any of them.
 *  2. **Evidenced.** We store the SHA-256 of the exact notice text shown and
 *     the locale it was shown in — proving *what* was agreed to, in which
 *     language. A consent record that cannot say what was on screen is not
 *     evidence.
 *  3. **Append-only history.** Withdrawals are as significant as grants and
 *     must survive. A client-side `set()` with the wrong shape would silently
 *     erase the history array; only a transaction can extend it safely.
 */
const PURPOSES = [
  'membership_record',
  'push_notifications',
  'gallery_appearance',
  'directory_listing',
  'age_declaration',
] as const;
type Purpose = (typeof PURPOSES)[number];

/** History is capped so one member cannot grow a document without bound. */
const HISTORY_CAP = 50;

export const setConsent = onCall(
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

    const purpose = String(req.data?.purpose ?? '') as Purpose;
    if (!PURPOSES.includes(purpose)) {
      throw new HttpsError('invalid-argument', 'unknown_purpose');
    }
    if (typeof req.data?.granted !== 'boolean') {
      throw new HttpsError('invalid-argument', 'granted_required');
    }
    const granted: boolean = req.data.granted;

    const locale = String(req.data?.locale ?? '');
    if (!['en', 'ur', 'urLatn'].includes(locale)) {
      throw new HttpsError('invalid-argument', 'bad_locale');
    }

    // The client sends the notice text it actually displayed; we hash it
    // here rather than trusting a client-computed hash, so the evidence is
    // ours and not something a patched APK can forge.
    const noticeText = String(req.data?.noticeText ?? '');
    if (noticeText.length < 8 || noticeText.length > 20000) {
      throw new HttpsError('invalid-argument', 'bad_notice');
    }
    const noticeVersionHash = createHash('sha256')
      .update(noticeText, 'utf8')
      .digest('hex');

    const version = Number(req.data?.version ?? 1);
    if (!Number.isInteger(version) || version < 1) {
      throw new HttpsError('invalid-argument', 'bad_version');
    }

    // Withdrawing the membership record is account deletion, not a toggle —
    // it is the basis on which we hold everything else. Saying so plainly is
    // kinder than letting someone flip a switch that quietly does nothing.
    if (purpose === 'membership_record' && !granted) {
      throw new HttpsError('failed-precondition', 'use_delete_account');
    }

    const ref = db().doc(`users/${uid}/consents/${purpose}`);
    await db().runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const prior = (snap.get('history') as unknown[] | undefined) ?? [];
      const entry = {
        granted,
        at: new Date(),
        version,
        locale,
        noticeVersionHash,
      };
      tx.set(
        ref,
        {
          granted,
          version,
          locale,
          noticeVersionHash,
          grantedAt: FieldValue.serverTimestamp(),
          // Newest last; the oldest entries fall off the front at the cap.
          history: [...prior, entry].slice(-HISTORY_CAP),
        },
        { merge: true },
      );
    });

    audit('consent.changed', { subject: uid, purpose, granted, version, locale });
    return { ok: true };
  },
);

/**
 * Data-principal access right (DPDP §11 / docs/12 §5): the member can see
 * everything held about them, in the app, without emailing anyone.
 */
export const exportMyData = onCall(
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

    const user = await db().doc(`users/${uid}`).get();
    const application = await db().doc(`applications/${uid}`).get();
    const consents = await db().collection(`users/${uid}/consents`).get();
    const favorites = await db().collection(`users/${uid}/favorites`).get();
    const devices = await db().collection(`users/${uid}/trustedDevices`).get();

    audit('data.exported', { subject: uid });
    return {
      user: user.data() ?? null,
      application: application.data() ?? null,
      consents: consents.docs.map((d) => ({ purpose: d.id, ...d.data() })),
      favourites: favorites.docs.map((d) => d.id),
      // Secrets are hashes on the server and never leave it.
      trustedDevices: devices.docs.map((d) => ({
        id: d.id,
        platform: d.get('platform'),
        createdAt: d.get('createdAt'),
        lastSeenAt: d.get('lastSeenAt'),
      })),
    };
  },
);
