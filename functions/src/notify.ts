/**
 * PUSH NOTIFICATIONS — the fan-out half.
 *
 * Three triggers, one shared pipeline:
 *
 *   onEventPublished        events/{id}         draft → published, or created published
 *   onAnnouncementPublished announcements/{id}  draft → published, or created published
 *   onMemberDecided         users/{uid}         status → approved | rejected
 *
 * The first two listen to WRITES, not updates. The admin editors' primary
 * action is Publish (ADR-0021 D3), and a brand-new entry that is published in
 * one tap is CREATED with `status: 'published'` — an update trigger never sees
 * it, and that was exactly the defect the first device round surfaced: "the
 * announcement was published and nobody's phone rang".
 *
 * The first two are COMMUNITY notifications and are subject to the daily
 * ceiling in docs/14-ADMIN-GUIDE.md §6.2. The third is TRANSACTIONAL — one
 * person, about their own membership — and is deliberately exempt: a member
 * waiting on the committee is never made to wait longer because somebody
 * else published a majlis first.
 *
 * Everything a member is pushed is ALSO written to `users/{uid}/notifications`
 * (FR-045), for every approved member, whether or not they have a device
 * token and whether or not the push was suppressed. A notification that
 * exists only as a transient banner is a notification the community cannot
 * go back and read.
 *
 * Model: docs/04-DATA-MODEL.md §3.2 (tokens, notifications), §6 (events),
 * §7.3 (announcements), §7.7 (admin_notifications), §7.8 (notify_ledger).
 */
import { onCall, HttpsError } from 'firebase-functions/v2/https';
import {
  onDocumentUpdated,
  onDocumentWritten,
} from 'firebase-functions/v2/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import type {
  BatchResponse,
  MulticastMessage,
} from 'firebase-admin/messaging';
import type {
  DocumentData,
  DocumentSnapshot,
  Transaction,
} from 'firebase-admin/firestore';

import { audit, db, FieldValue, Timestamp, REGION } from './shared';

// ─────────────────────────────────────────────────────────────────────────────
// Types
// ─────────────────────────────────────────────────────────────────────────────

/** The three locales, in the exact key spelling docs/04 §2 fixes. */
export type LocaleKey = 'en' | 'ur' | 'urLatn';
export const LOCALES: readonly LocaleKey[] = ['en', 'ur', 'urLatn'];

/** An `L10n` map as stored: at least one locale, never all three guaranteed. */
export type L10n = Partial<Record<LocaleKey, string>>;

/** `users/{uid}/notifications.type` — docs/04 §3.2. */
export type NotificationType =
  | 'event'
  | 'announcement'
  | 'application'
  | 'system';

export interface Recipient {
  uid: string;
  locale: LocaleKey;
}

export interface DeviceToken {
  uid: string;
  token: string;
}

/**
 * One notification, resolved but not yet localised. `title` and `body` stay
 * L10n maps all the way to the wire: the feed row stores every locale (the
 * client resolves per docs/04 §2) and the push picks the recipient's own.
 */
export interface Publication {
  type: NotificationType;
  refId: string;
  route: string;
  title: L10n;
  body: L10n;
  /** Android channel — FR-043. Null means the app's default channel. */
  channelId: string | null;
}

/** Everything the pipeline touches that a test needs to stand in for. */
export interface NotifyDeps {
  /** FCM. Injected because there is no FCM emulator to test against. */
  send: (message: MulticastMessage) => Promise<BatchResponse>;
  /** The clock. Injected so the Muharram window is testable off-season. */
  now: () => Date;
}

export const liveDeps: NotifyDeps = {
  send: (message) => getMessaging().sendEachForMulticast(message),
  now: () => new Date(),
};

// ─────────────────────────────────────────────────────────────────────────────
// Constants
// ─────────────────────────────────────────────────────────────────────────────

/** docs/04 §6 — the venue zone is a field, but this is its only default. */
export const VENUE_TZ = 'Asia/Kolkata';

/**
 * docs/14 §6.2. During Muharram ONE community notification a day is the
 * ceiling — "this is exactly when members switch notifications off, and they
 * stay off for the rest of the year". Outside Muharram the guide's five-a-day
 * limit applies, for the same reason and with more headroom.
 *
 * Both are enforced in a transaction on `notify_ledger/{dayKey}`, not in the
 * admin UI: an admin who does not know the rule, or a second admin publishing
 * from another phone at the same moment, must still be caught.
 */
export const MUHARRAM_DAILY_CEILING = 1;
export const ORDINARY_DAILY_CEILING = 5;

/** docs/02 FR-050 — Muharram mode is Hijri 1–10 Muharram, ten days. */
export const MUHARRAM_MODE_DAYS = 10;

/** FCM caps a multicast at 500 tokens. */
const MULTICAST_CHUNK = 500;

/** docs/04 §3.2 — the feed row's TTL. */
const FEED_TTL_DAYS = 180;

/** docs/04 §7.7 — admin_notifications TTL. */
const ADMIN_NOTICE_TTL_DAYS = 365;

/**
 * The ledger only has to outlive the day it governs. 90 days is kept so a
 * post-Muharram review can answer "how many notifications did we send on the
 * 9th" without keeping a permanent log of committee activity.
 */
const LEDGER_TTL_DAYS = 90;

/** Firestore batches cap at 500 writes; stay well clear of the edge. */
const WRITE_CHUNK = 400;

/**
 * FCM error codes that mean THIS TOKEN IS DEAD — the app was uninstalled, the
 * data cleared, or the token rotated. docs/04 §11 gives `scheduledJanitor` the
 * same remit on a daily sweep; doing it here as well means a dead token costs
 * at most one failed send rather than a day of them.
 *
 * `messaging/mismatched-credential` is deliberately NOT here: that is a
 * misconfigured server, and deleting every token in response would empty the
 * whole community's registry over one bad deploy.
 */
const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
  'messaging/invalid-argument',
]);

// ─────────────────────────────────────────────────────────────────────────────
// Time — the community day
// ─────────────────────────────────────────────────────────────────────────────

/**
 * The community day key, docs/04 §6.2, verbatim in its reasoning: format
 * FIRST in the venue zone, shift the civil date SECOND. Subtracting four
 * hours from the instant is not equivalent across a DST boundary, and `tzId`
 * is a field rather than a constant.
 *
 * The 04:00 boundary is what makes the daily ceiling behave the way a human
 * expects during Muharram: a notification sent at 01:00 belongs to the night
 * that is still in progress, not to a fresh allowance.
 */
export function localDayKey(instant: Date, tzId: string = VENUE_TZ): string {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: tzId,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    hour12: false,
  }).formatToParts(instant);
  const get = (t: string) => parts.find((x) => x.type === t)!.value;
  const y = +get('year');
  const m = +get('month');
  const d = +get('day');
  const hour = +get('hour') % 24; // some ICU builds emit 24 for midnight
  const utcNoon = Date.UTC(y, m - 1, d, 12); // noon anchor: DST-proof
  return new Date(utcNoon - (hour < 4 ? 86_400_000 : 0))
    .toISOString()
    .slice(0, 10);
}

/** Days between two `YYYY-MM-DD` keys; NaN if either is malformed. */
export function daysBetween(fromKey: string, toKey: string): number {
  const from = Date.parse(`${fromKey}T12:00:00Z`);
  const to = Date.parse(`${toKey}T12:00:00Z`);
  if (Number.isNaN(from) || Number.isNaN(to)) return Number.NaN;
  return Math.round((to - from) / 86_400_000);
}

/**
 * Is today inside Muharram mode?
 *
 * `config/calendar.seasonStart` IS 1 Muharram (docs/04 §7.6) and is entered by
 * the committee, so it follows the local moon sighting rather than a
 * calculation — which is the whole point of ADR-0011. Muharram mode then runs
 * ten days from it (FR-050). Deriving the window from the one date the
 * committee already maintains means there is exactly ONE definition of
 * "Muharram" in the system, and no Hijri library on the server to disagree
 * with the one on the client.
 *
 * Unreadable or unset config fails OPEN to the ordinary ceiling, never closed:
 * a missing configuration document must not silence the community.
 */
export function isMuharramMode(
  todayKey: string,
  seasonStart: unknown,
): boolean {
  if (typeof seasonStart !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(seasonStart)) {
    return false;
  }
  const elapsed = daysBetween(seasonStart, todayKey);
  return !Number.isNaN(elapsed) && elapsed >= 0 && elapsed < MUHARRAM_MODE_DAYS;
}

// ─────────────────────────────────────────────────────────────────────────────
// Locale resolution
// ─────────────────────────────────────────────────────────────────────────────

export function asLocaleKey(value: unknown): LocaleKey {
  return value === 'ur' || value === 'urLatn' || value === 'en'
    ? value
    : 'en';
}

/**
 * The three fallback chains fixed by docs/04 §2, character for character the
 * same as `LocalizedText._chain` in `lib/core/l10n/localized_text.dart` — a
 * push and the feed row behind it must never resolve to different text.
 *
 * Roman Urdu is the universal bridge: an English reader can read it and an
 * Urdu reader can decode it, so Nastaliq is always last for `en`.
 *
 * Never invents text. If the admin filled in only one locale, every member
 * gets that one, exactly as typed.
 */
export function pickLocale(map: L10n, locale: LocaleKey): string {
  const order: LocaleKey[] =
    locale === 'ur'
      ? ['ur', 'urLatn', 'en']
      : locale === 'urLatn'
        ? ['urLatn', 'en', 'ur']
        : ['en', 'urLatn', 'ur'];
  for (const key of order) {
    const value = map[key];
    if (typeof value === 'string' && value.trim().length > 0) return value.trim();
  }
  return '';
}

/** Normalises a stored L10n map: known keys only, trimmed, empties dropped. */
export function readL10n(value: unknown): L10n {
  const out: L10n = {};
  if (!value || typeof value !== 'object') return out;
  const raw = value as Record<string, unknown>;
  for (const key of LOCALES) {
    const v = raw[key];
    if (typeof v === 'string' && v.trim().length > 0) out[key] = v.trim();
  }
  return out;
}

export function hasAnyLocale(map: L10n): boolean {
  return LOCALES.some((k) => (map[k] ?? '').length > 0);
}

/**
 * FCM rejects a data payload value that is not a string, and silently drops a
 * notification body over 4 KB. 1000 characters is far more than any lock
 * screen shows and far less than the limit — and it is a HARD cut with no
 * ellipsis added, because appending a character to somebody's Urdu is
 * inventing content, however small.
 */
export const PUSH_TEXT_MAX = 1000;

export function clampForPush(text: string): string {
  return text.length <= PUSH_TEXT_MAX ? text : text.slice(0, PUSH_TEXT_MAX);
}

/**
 * The wire message for ONE locale bucket of devices — pure, so the shape the
 * phone receives is unit-testable without FCM.
 *
 * Two blocks, both load-bearing:
 *
 *  * `notification` — title and body. This is what makes Android and iOS draw
 *    the banner from the system tray while the app is backgrounded or killed,
 *    with no Dart running. A data-only message shows NOTHING on a killed app;
 *    the first device round proved that the hard way.
 *  * `data` — `{type, refId, route}`, strings only (FCM rejects anything
 *    else). FR-044: the tap payload the client validates against its route
 *    whitelist before it navigates anywhere.
 *
 * Returns null when there is no title in any locale the reader could be
 * offered: a notification with an empty title is a notification that says
 * nothing, and saying nothing is better than saying something invented.
 */
export function buildPushMessage(
  publication: Publication,
  locale: LocaleKey,
  tokens: readonly string[],
): MulticastMessage | null {
  const title = pickLocale(publication.title, locale);
  if (title.length === 0) return null;
  const body = pickLocale(publication.body, locale);

  return {
    tokens: [...tokens],
    notification: {
      title: clampForPush(title),
      ...(body.length > 0 ? { body: clampForPush(body) } : {}),
    },
    data: {
      type: publication.type,
      refId: publication.refId,
      route: publication.route,
    },
    android: {
      // FCM DELIVERY priority, not presentation: `high` is what wakes a phone
      // in Doze so the banner appears when the committee publishes rather
      // than at the next maintenance window (2026-08-25: "the notification
      // should land on the device"). It cannot bypass a member's channel
      // settings — FR-311 is about the announcement's own priority field,
      // which is never mapped to this.
      priority: 'high',
      notification: {
        // FR-043 — the category a member can switch off on its own. The app
        // creates every channel at launch (MainActivity.kt); a channel the
        // app never created would fall back to the manifest default, and
        // from there to FCM's own "Miscellaneous".
        ...(publication.channelId ? { channelId: publication.channelId } : {}),
        // Android collapses by tag: a re-delivered trigger replaces its own
        // banner instead of stacking a second one.
        tag: `${publication.type}:${publication.refId}`,
      },
    },
    apns: {
      payload: { aps: { sound: 'default', threadId: publication.type } },
    },
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// Audience
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Every approved member who is not recorded deceased (FR-291: a deceased
 * member is removed from the next fan-out — the committee should never have
 * to explain to a family why the app messaged them).
 *
 * One query, one equality filter, which is the cheapest index in Firestore.
 * `deceased` is filtered in memory rather than in the query so no composite
 * index is required for a path that runs a handful of times a week.
 */
export async function approvedRecipients(): Promise<Recipient[]> {
  const snap = await db()
    .collection('users')
    .where('status', '==', 'approved')
    .get();
  return snap.docs
    .filter((d) => d.get('deceased') !== true)
    .map((d) => ({ uid: d.id, locale: asLocaleKey(d.get('localePref')) }));
}

/**
 * Every registered device for these members.
 *
 * A token document's mere EXISTENCE is the consent signal: withdrawing
 * `push_notifications` deletes it (docs/02 §5.13), and sign-out deletes it.
 * So there is no consent read here — the registry is the consent register for
 * this purpose, and a second source of truth could only disagree with it.
 *
 * Two strategies, because the two callers are nothing alike. A community
 * fan-out wants ONE collection-group query for the whole project rather than
 * a thousand subcollection reads; a single-member decision wants that one
 * member's subcollection rather than a scan of everybody's.
 */
const COLLECTION_GROUP_THRESHOLD = 8;

export async function tokensFor(uids: Set<string>): Promise<DeviceToken[]> {
  if (uids.size === 0) return [];

  if (uids.size <= COLLECTION_GROUP_THRESHOLD) {
    const out: DeviceToken[] = [];
    for (const uid of uids) {
      const snap = await db().collection(`users/${uid}/tokens`).get();
      for (const doc of snap.docs) out.push({ uid, token: doc.id });
    }
    return out;
  }

  const snap = await db().collectionGroup('tokens').get();
  const out: DeviceToken[] = [];
  for (const doc of snap.docs) {
    const uid = doc.ref.parent.parent?.id;
    if (!uid || !uids.has(uid)) continue;
    out.push({ uid, token: doc.id });
  }
  return out;
}

// ─────────────────────────────────────────────────────────────────────────────
// The daily ceiling
// ─────────────────────────────────────────────────────────────────────────────

export interface LedgerVerdict {
  allowed: boolean;
  muharram: boolean;
  ceiling: number;
  sentToday: number;
  /** True when this refId was already counted — a retry, not a new send. */
  duplicate: boolean;
}

/**
 * Claims one slot in today's allowance, or refuses.
 *
 * Runs in a transaction because Cloud Functions retry and two admins publish
 * from two phones. A read-then-write would let both through and put two
 * notifications on the community's lock screens during Ashura, which is the
 * exact failure docs/14 §6.2 is written to prevent.
 *
 * `refs` also makes the claim IDEMPOTENT: an at-least-once trigger delivery
 * for a document already counted returns `duplicate` and sends nothing again.
 */
export async function claimDailySlot(
  refId: string,
  deps: NotifyDeps,
): Promise<LedgerVerdict> {
  const now = deps.now();
  const dayKey = localDayKey(now);
  const ledgerRef = db().doc(`notify_ledger/${dayKey}`);
  const calendarRef = db().doc('config/calendar');

  const calendar = await calendarRef.get().catch(() => null);
  const muharram = isMuharramMode(dayKey, calendar?.get('seasonStart'));
  const ceiling = muharram ? MUHARRAM_DAILY_CEILING : ORDINARY_DAILY_CEILING;

  return db().runTransaction(async (tx: Transaction) => {
    const snap = await tx.get(ledgerRef);
    const refs = (snap.get('refs') as string[] | undefined) ?? [];
    const sentToday = refs.length;

    if (refs.includes(refId)) {
      return { allowed: false, muharram, ceiling, sentToday, duplicate: true };
    }
    if (sentToday >= ceiling) {
      return { allowed: false, muharram, ceiling, sentToday, duplicate: false };
    }

    tx.set(
      ledgerRef,
      {
        dayKey,
        muharram,
        ceiling,
        refs: FieldValue.arrayUnion(refId),
        firstSentAt: snap.get('firstSentAt') ?? FieldValue.serverTimestamp(),
        lastSentAt: FieldValue.serverTimestamp(),
        expireAt: Timestamp.fromDate(addDays(now, LEDGER_TTL_DAYS)),
      },
      { merge: true },
    );
    return { allowed: true, muharram, ceiling, sentToday, duplicate: false };
  });
}

function addDays(from: Date, days: number): Date {
  return new Date(from.getTime() + days * 86_400_000);
}

/**
 * Tells the committee, inside the app they are already looking at, that the
 * content went live but the notification did not — and why.
 *
 * `admin_notifications` is where every other "an admin needs to know this"
 * message already lands (docs/04 §7.7), it is readable by every admin and by
 * nobody else, and the ADM portal already renders it. The alternative — a
 * field on the content document — would have to be added to the rules'
 * `hasOnly()` allow-list on `events` and `announcements`, i.e. a change to the
 * authorization boundary in order to display a sentence.
 */
async function recordSuppression(
  refId: string,
  collection: 'events' | 'announcements',
  verdict: LedgerVerdict,
  deps: NotifyDeps,
): Promise<void> {
  await db().collection('admin_notifications').add({
    type: 'notify_suppressed',
    refId,
    collection,
    reason: verdict.muharram ? 'muharram_daily_ceiling' : 'daily_ceiling',
    ceiling: verdict.ceiling,
    sentToday: verdict.sentToday,
    readBy: [],
    createdAt: FieldValue.serverTimestamp(),
    expireAt: Timestamp.fromDate(addDays(deps.now(), ADMIN_NOTICE_TTL_DAYS)),
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Delivery
// ─────────────────────────────────────────────────────────────────────────────

export interface DeliveryReport {
  feedRows: number;
  tokensTargeted: number;
  delivered: number;
  pruned: number;
}

/**
 * Writes the in-app feed row for every recipient, then pushes to whatever
 * devices they have registered.
 *
 * The order matters. The feed row is the durable record and is written FIRST,
 * so a member whose push fails — no permission, no token, no signal, a
 * crashed FCM call — still finds the message when they next open the app
 * (FR-045). Losing a push is a nuisance; losing the record is the committee
 * believing the community was told when it was not.
 */
export async function deliver(
  publication: Publication,
  recipients: Recipient[],
  deps: NotifyDeps,
): Promise<DeliveryReport> {
  const feedRows = await writeFeedRows(publication, recipients, deps);

  const uids = new Set(recipients.map((r) => r.uid));
  const localeOf = new Map(recipients.map((r) => [r.uid, r.locale]));
  const tokens = await tokensFor(uids);

  const { delivered, pruned } = await pushToTokens(
    publication,
    tokens,
    localeOf,
    deps,
  );

  return {
    feedRows,
    tokensTargeted: tokens.length,
    delivered,
    pruned,
  };
}

/** `users/{uid}/notifications/{id}` — all three locales, client resolves. */
async function writeFeedRows(
  publication: Publication,
  recipients: Recipient[],
  deps: NotifyDeps,
): Promise<number> {
  const expireAt = Timestamp.fromDate(addDays(deps.now(), FEED_TTL_DAYS));
  let written = 0;

  for (let i = 0; i < recipients.length; i += WRITE_CHUNK) {
    const batch = db().batch();
    for (const recipient of recipients.slice(i, i + WRITE_CHUNK)) {
      const ref = db().collection(`users/${recipient.uid}/notifications`).doc();
      batch.set(ref, {
        type: publication.type,
        refId: publication.refId,
        title: publication.title,
        body: publication.body,
        route: publication.route,
        read: false,
        createdAt: FieldValue.serverTimestamp(),
        expireAt,
      });
      written += 1;
    }
    await batch.commit();
  }
  return written;
}

export async function pushToTokens(
  publication: Publication,
  tokens: DeviceToken[],
  localeOf: Map<string, LocaleKey>,
  deps: NotifyDeps,
): Promise<{ delivered: number; pruned: number }> {
  // Grouped by locale, because the notification body is the locale — one
  // multicast per language rather than one send per device.
  const byLocale = new Map<LocaleKey, DeviceToken[]>();
  for (const entry of tokens) {
    const locale = localeOf.get(entry.uid) ?? 'en';
    const bucket = byLocale.get(locale);
    if (bucket) bucket.push(entry);
    else byLocale.set(locale, [entry]);
  }

  let delivered = 0;
  const dead: DeviceToken[] = [];

  for (const [locale, bucket] of byLocale) {
    for (let i = 0; i < bucket.length; i += MULTICAST_CHUNK) {
      const chunk = bucket.slice(i, i + MULTICAST_CHUNK);
      const message = buildPushMessage(
        publication,
        locale,
        chunk.map((t) => t.token),
      );
      if (message === null) break; // nothing real to say; say nothing

      let response: BatchResponse;
      try {
        response = await deps.send(message);
      } catch (error) {
        // A whole-batch failure is a transport or credential problem, never a
        // verdict on these tokens. Log it and keep the registry intact.
        audit('push.batch_failed', {
          refId: publication.refId,
          locale,
          size: chunk.length,
          error: String(error),
        });
        continue;
      }

      delivered += response.successCount;
      response.responses.forEach((result, index) => {
        if (result.success) return;
        const code = result.error?.code ?? '';
        if (DEAD_TOKEN_CODES.has(code)) dead.push(chunk[index]);
        else {
          audit('push.send_failed', {
            refId: publication.refId,
            code,
          });
        }
      });
    }
  }

  await pruneTokens(dead);
  return { delivered, pruned: dead.length };
}

/** Deletes the token documents FCM has just told us are dead. */
export async function pruneTokens(dead: DeviceToken[]): Promise<void> {
  for (let i = 0; i < dead.length; i += WRITE_CHUNK) {
    const batch = db().batch();
    for (const entry of dead.slice(i, i + WRITE_CHUNK)) {
      batch.delete(db().doc(`users/${entry.uid}/tokens/${entry.token}`));
    }
    await batch.commit();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// The publication pipeline
// ─────────────────────────────────────────────────────────────────────────────

export interface PublishOutcome {
  sent: boolean;
  reason?:
    | 'not_a_publish_transition'
    | 'notify_off'
    | 'no_title'
    | 'duplicate'
    | 'daily_ceiling'
    | 'no_recipients';
  report?: DeliveryReport;
  verdict?: LedgerVerdict;
}

/**
 * FR-301 — a push is sent ONLY on a `draft → published` transition with
 * `notifyOnPublish == true`. Re-publishing never re-notifies; editing a
 * published entry never notifies.
 *
 * A document that is CREATED already published counts as the same
 * transition: `before` is undefined because there was no document, and the
 * community has never been told about it. That is the one-tap Publish path
 * of ADR-0021 D3 — the editor writes the new entry with `status: 'published'`
 * in a single `add()`, and there is never a draft version to move from.
 *
 * Note what is NOT a publish transition: `cancelled → published` and
 * `archived → published`. A cancellation that is reinstated is an edit to
 * something the community has already been told about, and re-announcing it
 * would read as a second majlis.
 */
export function isPublishTransition(
  before: DocumentData | undefined,
  after: DocumentData | undefined,
): boolean {
  if (after?.status !== 'published') return false;
  return before === undefined || before.status === 'draft';
}

/**
 * The shared body of `onEventPublished` and `onAnnouncementPublished`.
 *
 * `notifyOnPublish` is cleared ONLY on a send that actually happened
 * (docs/04 §6: "consumed once"). If the daily ceiling refuses, the switch is
 * left ON — nothing was consumed — so the committee can return the entry to
 * draft and publish it again tomorrow, and that republish will notify. A
 * suppression that also silently disarmed the switch would be a second,
 * invisible penalty for hitting a limit they did not know about.
 */
export async function publishNotification(
  collection: 'events' | 'announcements',
  refId: string,
  publication: Publication,
  deps: NotifyDeps,
): Promise<PublishOutcome> {
  if (!hasAnyLocale(publication.title)) {
    audit('push.skipped', { refId, collection, reason: 'no_title' });
    return { sent: false, reason: 'no_title' };
  }

  // The audience is resolved BEFORE the ledger slot is claimed. Publishing to
  // an empty community must not spend an allowance that a real announcement
  // an hour later then cannot have.
  const recipients = await approvedRecipients();
  if (recipients.length === 0) {
    audit('push.no_recipients', { refId, collection });
    await db()
      .doc(`${collection}/${refId}`)
      .set({ notifyOnPublish: false }, { merge: true });
    return { sent: false, reason: 'no_recipients' };
  }

  const verdict = await claimDailySlot(`${collection}/${refId}`, deps);
  if (!verdict.allowed) {
    if (verdict.duplicate) {
      audit('push.duplicate', { refId, collection });
      return { sent: false, reason: 'duplicate', verdict };
    }
    await recordSuppression(refId, collection, verdict, deps);
    audit('push.suppressed', {
      refId,
      collection,
      muharram: verdict.muharram,
      ceiling: verdict.ceiling,
      sentToday: verdict.sentToday,
    });
    return { sent: false, reason: 'daily_ceiling', verdict };
  }

  const report = await deliver(publication, recipients, deps);

  await db()
    .doc(`${collection}/${refId}`)
    .set({ notifyOnPublish: false }, { merge: true });

  audit('push.sent', {
    refId,
    collection,
    type: publication.type,
    recipients: recipients.length,
    ...report,
  });
  return { sent: true, report, verdict };
}

// ─────────────────────────────────────────────────────────────────────────────
// Publication builders — admin text only, never a generated sentence
// ─────────────────────────────────────────────────────────────────────────────

/**
 * A majlis. Title is the majlis title; body is the venue, both exactly as the
 * committee typed them in that locale.
 *
 * Nothing is composed here — no "New majlis announced", no formatted date. The
 * app never invents content, and a machine-assembled sentence in a mourning
 * context is exactly the kind of content it must not invent. The date and time
 * are on the screen the tap opens.
 */
export function eventPublication(id: string, data: DocumentData): Publication {
  return {
    type: 'event',
    refId: id,
    route: `/events/${id}`,
    title: readL10n(data.title),
    body: readL10n(data.venueName),
    // FR-043 — the category a member can switch off on its own.
    channelId: 'majlis_reminders',
  };
}

export function announcementPublication(
  id: string,
  data: DocumentData,
): Publication {
  return {
    type: 'announcement',
    refId: id,
    route: `/announcements/${id}`,
    title: readL10n(data.title),
    body: readL10n(data.body),
    channelId: 'announcements',
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// Triggers
// ─────────────────────────────────────────────────────────────────────────────

/**
 * `undefined` for a snapshot that does not exist — the `before` of a create
 * and the `after` of a delete, which `onDocumentWritten` delivers as
 * non-existent snapshots rather than as missing ones.
 */
function dataOf(snap: DocumentSnapshot | undefined): DocumentData | undefined {
  return snap?.exists ? snap.data() : undefined;
}

/**
 * `onDocumentWritten`, not `onDocumentUpdated`: a create is a write, and a
 * brand-new entry published in one tap is created already published.
 */
export const onEventPublished = onDocumentWritten(
  'events/{eventId}',
  async (event) => {
    const before = dataOf(event.data?.before);
    const after = dataOf(event.data?.after);
    if (!after || !isPublishTransition(before, after)) return;
    if (after.notifyOnPublish !== true) return;

    await publishNotification(
      'events',
      event.params.eventId,
      eventPublication(event.params.eventId, after),
      liveDeps,
    );
  },
);

export const onAnnouncementPublished = onDocumentWritten(
  'announcements/{announcementId}',
  async (event) => {
    const before = dataOf(event.data?.before);
    const after = dataOf(event.data?.after);
    if (!after || !isPublishTransition(before, after)) return;
    if (after.notifyOnPublish !== true) return;

    await publishNotification(
      'announcements',
      event.params.announcementId,
      announcementPublication(event.params.announcementId, after),
      liveDeps,
    );
  },
);

/**
 * The decision a member is actually waiting for.
 *
 * A Firestore trigger rather than a call inside `decideApplication`, so the
 * member is told however the status moved — the callable, a console fix, a
 * future admin tool. `applyPrivileges` writes `users/{uid}.status` last in its
 * batch, so by the time this fires the mirror and the claims are already in
 * place and the tap lands on an app that has genuinely unlocked.
 *
 * Exempt from the daily ceiling on purpose: docs/14 §6.2 governs what the
 * committee broadcasts to the community, not what the app tells one person
 * about their own application. FR-043 says the same thing in the other
 * direction — `application_updates` is non-optional while a member is pending,
 * because it is transactional, not marketing.
 *
 * This is the one place a Function has to carry user-facing sentences, because
 * a push has no client to render it. They are not authored here: they are a
 * MIRROR of the ARB strings, and `functions/test/notify.test.ts` reads the ARB
 * files and fails if the two ever drift.
 */
export interface DecisionCopy {
  approved: { title: L10n; body: L10n };
  rejected: { title: L10n; body: L10n };
}

/**
 * Mirror of `pushApplicationApprovedTitle` / `…Body` and the rejected pair in
 * `lib/l10n/app_{en,ur,ur_Latn}.arb`. A server cannot read an ARB file, and
 * the alternative — a Function composing its own Urdu — is worse. The parity
 * is asserted in `functions/test/notify.test.ts` against the ARB files
 * themselves, so a change to one side fails the build rather than drifting.
 */
export const DECISION_COPY: DecisionCopy = {
  approved: {
    title: {
      en: 'Your membership is approved',
      ur: 'آپ کی رکنیت منظور ہو گئی',
      urLatn: 'Aap ki rukniyat manzoor ho gayi',
    },
    body: {
      en: 'The committee has approved your application. The whole app is open to you now.',
      ur: 'کمیٹی نے آپ کی درخواست منظور کر لی ہے۔ اب پوری ایپ آپ کے لیے کھلی ہے۔',
      urLatn:
        'Committee ne aap ki darkhwast manzoor kar li hai. Ab poori app aap ke liye khuli hai.',
    },
  },
  rejected: {
    title: {
      en: 'The committee has reviewed your application',
      ur: 'کمیٹی نے آپ کی درخواست دیکھ لی ہے',
      urLatn: 'Committee ne aap ki darkhwast dekh li hai',
    },
    body: {
      en: 'Open the app to read the committee decision. You can apply again.',
      ur: 'کمیٹی کا فیصلہ پڑھنے کے لیے ایپ کھولیے۔ آپ دوبارہ درخواست دے سکتے ہیں۔',
      urLatn:
        'Committee ka faisla parhne ke liye app kholiye. Aap dobara darkhwast de sakte hain.',
    },
  },
};

export async function notifyMemberDecided(
  uid: string,
  status: 'approved' | 'rejected',
  locale: LocaleKey,
  deps: NotifyDeps,
): Promise<DeliveryReport> {
  const copy = status === 'approved'
    ? DECISION_COPY.approved
    : DECISION_COPY.rejected;

  const publication: Publication = {
    type: 'application',
    refId: uid,
    route: '/home',
    title: copy.title,
    body: copy.body,
    channelId: 'application_updates',
  };

  const report = await deliver(publication, [{ uid, locale }], deps);
  audit('push.application_decided', { uid, status, ...report });
  return report;
}

export const onMemberDecided = onDocumentUpdated(
  'users/{uid}',
  async (event) => {
    const before = dataOf(event.data?.before);
    const after = dataOf(event.data?.after);
    if (!before || !after) return;

    const status = after.status;
    if (before.status === status) return;
    if (status !== 'approved' && status !== 'rejected') return;

    await notifyMemberDecided(
      event.params.uid,
      status,
      asLocaleKey(after.localePref),
      liveDeps,
    );
  },
);

/**
 * One notification to the CALLER's own devices, through the same pipeline
 * announcements use — no feed row, no ledger slot, nobody else. A member or
 * a committee member can prove the whole chain on a phone in ten seconds
 * instead of publishing a test announcement to the community.
 */
export const sendTestNotification = onCall(
  { region: REGION, enforceAppCheck: false },
  async (req) => {
    const uid = req.auth?.uid;
    if (!uid) throw new HttpsError('unauthenticated', 'sign_in_required');
    const publication: Publication = {
      type: 'announcement',
      refId: `test-${uid}`,
      route: '/notifications',
      title: {
        en: 'Notifications are working',
        ur: 'اطلاعات کام کر رہی ہیں',
        urLatn: 'Ittilaat kaam kar rahi hain',
      },
      body: {
        en: 'This is a test from your own phone. Announcements will arrive like this.',
        ur: 'یہ آپ کے اپنے فون سے ایک آزمائش ہے۔ اعلانات اسی طرح آئیں گے۔',
        urLatn: 'Yeh aap ke apne phone se ek aazmaish hai. Elaanaat isi tarah aayenge.',
      },
      channelId: 'announcements',
    };
    const tokens = await tokensFor(new Set([uid]));
    const localeOf = new Map<string, LocaleKey>();
    const me = await db().doc(`users/${uid}`).get();
    localeOf.set(uid, asLocaleKey(me.get('localePref')));
    const { delivered } = await pushToTokens(publication, tokens, localeOf, liveDeps);
    return { devices: tokens.length, delivered };
  },
);
