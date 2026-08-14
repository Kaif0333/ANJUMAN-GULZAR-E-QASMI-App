import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { defineSecret } from 'firebase-functions/params';
import { createHash, randomBytes, randomInt, timingSafeEqual } from 'node:crypto';
import { REGION, db, auth, FieldValue, Timestamp, audit } from './shared';

/**
 * Brevo's transactional API key. A secret, not config: it never appears in
 * source, in the repo, or in a deployed environment variable listing.
 * Set with:  firebase functions:secrets:set BREVO_API_KEY
 */
const BREVO_API_KEY = defineSecret('BREVO_API_KEY');

/** Peppers the stored OTP hash so a Firestore leak alone cannot verify codes. */
const OTP_PEPPER = defineSecret('OTP_PEPPER');

const CODE_TTL_MS = 10 * 60 * 1000; // 10 minutes
const RESEND_COOLDOWN_MS = 60 * 1000; // 60 seconds
const MAX_ATTEMPTS = 5;
const TRUSTED_DEVICE_TTL_DAYS = 90;

/** ADR-0019: the code is 6 digits, generated from a CSPRNG, never Math.random. */
function generateCode(): string {
  return String(randomInt(0, 1_000_000)).padStart(6, '0');
}

function hashCode(code: string, uid: string, pepper: string): string {
  return createHash('sha256').update(`${uid}:${code}:${pepper}`).digest('hex');
}

/** Constant-time compare — a length-or-content early return leaks the code. */
function hashesEqual(a: string, b: string): boolean {
  const ab = Buffer.from(a, 'utf8');
  const bb = Buffer.from(b, 'utf8');
  if (ab.length !== bb.length) return false;
  return timingSafeEqual(ab, bb);
}

async function sendCodeEmail(params: {
  apiKey: string;
  to: string;
  name: string;
  code: string;
}): Promise<void> {
  const { apiKey, to, name, code } = params;
  // Plain, unbranded-but-dignified. No marketing, no tracking pixel, no
  // links at all — a login email containing a link trains members to click
  // links in login emails, which is exactly how phishing succeeds.
  const res = await fetch('https://api.brevo.com/v3/smtp/email', {
    method: 'POST',
    headers: {
      'api-key': apiKey,
      'content-type': 'application/json',
      accept: 'application/json',
    },
    body: JSON.stringify({
      sender: { name: 'Anjuman Gulzar E Qasimi', email: 'noreply@anjumangulzareqasmi.org' },
      to: [{ email: to, name }],
      subject: `${code} — Anjuman Gulzar E Qasimi sign-in code`,
      textContent:
        `Assalamu Alaikum${name ? ' ' + name : ''},\n\n` +
        `Your sign-in code is ${code}\n\n` +
        `It expires in 10 minutes and can be used once.\n\n` +
        `If you did not try to sign in, ignore this email and change your ` +
        `password.\n\n` +
        `Anjuman Gulzar E Qasimi, Allahabad`,
    }),
  });
  if (!res.ok) {
    // Never surface the provider's body to the caller — it can echo the
    // address and turn this into an enumeration oracle.
    const body = await res.text().catch(() => '');
    audit('mail.failed', { provider: 'brevo', status: res.status, body: body.slice(0, 200) });
    throw new HttpsError('internal', 'mail_failed');
  }
}

/**
 * Step 1 of login. The caller is ALREADY authenticated with email+password —
 * Firebase has verified the credential — but holds no verified session yet.
 *
 * Returns `{ trusted: true }` when this device was remembered, in which case
 * no code is sent and the client proceeds straight in.
 */
export const requestLoginCode = onCall(
  {
    region: REGION,
    enforceAppCheck: true,
    consumeAppCheckToken: true,
    secrets: [BREVO_API_KEY, OTP_PEPPER],
  },
  async (req) => {
    const uid = req.auth?.uid;
    if (!uid) throw new HttpsError('unauthenticated', 'sign_in_required');

    const deviceId = String(req.data?.deviceId ?? '').slice(0, 128);
    if (!/^[A-Za-z0-9_-]{16,128}$/.test(deviceId)) {
      throw new HttpsError('invalid-argument', 'bad_device_id');
    }
    const deviceSecret = String(req.data?.deviceSecret ?? '');

    // ── remembered device: skip the code entirely (ADR-0019) ──
    const devRef = db().doc(`users/${uid}/trustedDevices/${deviceId}`);
    const dev = await devRef.get();
    if (dev.exists && deviceSecret) {
      const storedHash = dev.get('secretHash') as string | undefined;
      const createdAt = dev.get('createdAt') as Timestamp | undefined;
      const fresh =
        createdAt !== undefined &&
        Date.now() - createdAt.toMillis() <
          TRUSTED_DEVICE_TTL_DAYS * 24 * 60 * 60 * 1000;
      const given = createHash('sha256').update(deviceSecret).digest('hex');
      if (storedHash && fresh && hashesEqual(storedHash, given)) {
        await devRef.set({ lastSeenAt: FieldValue.serverTimestamp() }, { merge: true });
        await auth().updateUser(uid, { emailVerified: true });
        audit('login.trusted_device', { subject: uid });
        return { trusted: true };
      }
    }

    const user = await auth().getUser(uid);
    const email = user.email;
    if (!email) throw new HttpsError('failed-precondition', 'no_email');

    const otpRef = db().doc(`otp_verifications/${uid}`);
    const existing = await otpRef.get();
    if (existing.exists) {
      const sentAt = existing.get('sentAt') as Timestamp | undefined;
      if (sentAt && Date.now() - sentAt.toMillis() < RESEND_COOLDOWN_MS) {
        throw new HttpsError('resource-exhausted', 'cooldown');
      }
      // Per-hour cap: resending is how an attacker turns a mailbox into a
      // flood, and how a bill becomes a surprise.
      const hourly = (existing.get('sentThisHour') as number | undefined) ?? 0;
      const windowStart = existing.get('windowStart') as Timestamp | undefined;
      const sameWindow =
        windowStart && Date.now() - windowStart.toMillis() < 60 * 60 * 1000;
      if (sameWindow && hourly >= 6) {
        throw new HttpsError('resource-exhausted', 'too_many_codes');
      }
    }

    const code = generateCode();
    const now = Date.now();
    const windowStart = existing.get?.('windowStart') as Timestamp | undefined;
    const sameWindow =
      windowStart && now - windowStart.toMillis() < 60 * 60 * 1000;

    await otpRef.set({
      codeHash: hashCode(code, uid, OTP_PEPPER.value()),
      sentAt: FieldValue.serverTimestamp(),
      expiresAt: Timestamp.fromMillis(now + CODE_TTL_MS),
      attempts: 0,
      windowStart: sameWindow ? windowStart : FieldValue.serverTimestamp(),
      sentThisHour: sameWindow
        ? ((existing.get('sentThisHour') as number | undefined) ?? 0) + 1
        : 1,
    });

    await sendCodeEmail({
      apiKey: BREVO_API_KEY.value(),
      to: email,
      name: (user.displayName ?? '').slice(0, 60),
      code,
    });

    audit('login.code_sent', { subject: uid });
    return { trusted: false };
  },
);

/**
 * Step 2 of login. A correct code marks the email verified — which is what
 * unlocks tier 1 in the Security Rules — and, if asked, remembers the device
 * so the member is not asked again for 90 days.
 */
export const verifyLoginCode = onCall(
  { region: REGION, enforceAppCheck: true, secrets: [OTP_PEPPER] },
  async (req) => {
    const uid = req.auth?.uid;
    if (!uid) throw new HttpsError('unauthenticated', 'sign_in_required');

    const code = String(req.data?.code ?? '').trim();
    if (!/^[0-9]{6}$/.test(code)) {
      throw new HttpsError('invalid-argument', 'bad_code');
    }
    const remember = req.data?.remember === true;
    const deviceId = String(req.data?.deviceId ?? '');
    if (remember && !/^[A-Za-z0-9_-]{16,128}$/.test(deviceId)) {
      throw new HttpsError('invalid-argument', 'bad_device_id');
    }

    const otpRef = db().doc(`otp_verifications/${uid}`);
    const snap = await otpRef.get();
    if (!snap.exists) throw new HttpsError('not-found', 'no_code');

    const expiresAt = snap.get('expiresAt') as Timestamp | undefined;
    if (!expiresAt || expiresAt.toMillis() < Date.now()) {
      await otpRef.delete();
      throw new HttpsError('deadline-exceeded', 'code_expired');
    }

    const attempts = (snap.get('attempts') as number | undefined) ?? 0;
    if (attempts >= MAX_ATTEMPTS) {
      await otpRef.delete();
      audit('otp.failed', { subject: uid, attempts, reason: 'locked_out' });
      throw new HttpsError('resource-exhausted', 'too_many_attempts');
    }

    const expected = snap.get('codeHash') as string;
    if (!hashesEqual(expected, hashCode(code, uid, OTP_PEPPER.value()))) {
      await otpRef.set({ attempts: attempts + 1 }, { merge: true });
      audit('otp.failed', { subject: uid, attempts: attempts + 1 });
      throw new HttpsError('permission-denied', 'wrong_code');
    }

    // Single use, always: consumed before anything else can go wrong.
    await otpRef.delete();
    await auth().updateUser(uid, { emailVerified: true });

    let deviceSecret: string | undefined;
    if (remember) {
      deviceSecret = randomBytes(32).toString('base64url');
      await db().doc(`users/${uid}/trustedDevices/${deviceId}`).set({
        secretHash: createHash('sha256').update(deviceSecret).digest('hex'),
        createdAt: FieldValue.serverTimestamp(),
        lastSeenAt: FieldValue.serverTimestamp(),
        platform: String(req.data?.platform ?? '').slice(0, 16),
      });
    }

    audit('login.verified', { subject: uid, remembered: remember });
    return { ok: true, deviceSecret };
  },
);

/**
 * A device list nobody can revoke is worse than no device list (ADR-0019).
 */
export const revokeTrustedDevice = onCall(
  { region: REGION, enforceAppCheck: true },
  async (req) => {
    const uid = req.auth?.uid;
    if (!uid) throw new HttpsError('unauthenticated', 'sign_in_required');
    const deviceId = String(req.data?.deviceId ?? '');
    if (!deviceId) throw new HttpsError('invalid-argument', 'bad_device_id');
    await db().doc(`users/${uid}/trustedDevices/${deviceId}`).delete();
    audit('login.device_revoked', { subject: uid });
    return { ok: true };
  },
);
