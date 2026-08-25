/**
 * notify.ts — the fan-out.
 *
 * The failure this suite exists to prevent is the one the switch already had:
 * an admin flips `notifyOnPublish`, the app says nothing, and the committee
 * believes the community was told. So the assertions are about what actually
 * reached a member — feed rows, tokens, localised text — not about whether a
 * function returned.
 *
 * FCM has no emulator, so `deps.send` is injected. Everything else is the real
 * admin SDK against the real Firestore emulator: real transactions, real
 * collection-group queries, real batches.
 */
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { beforeEach, describe, expect, it } from 'vitest';
import type {
  BatchResponse,
  MulticastMessage,
} from 'firebase-admin/messaging';

import { clearEmulatorData, db, seedMember } from './support/emulators';
import {
  DECISION_COPY,
  MUHARRAM_MODE_DAYS,
  ORDINARY_DAILY_CEILING,
  announcementPublication,
  approvedRecipients,
  claimDailySlot,
  daysBetween,
  eventPublication,
  isMuharramMode,
  isPublishTransition,
  localDayKey,
  notifyMemberDecided,
  pickLocale,
  publishNotification,
  readL10n,
  type LocaleKey,
  type NotifyDeps,
} from '../src/notify';

// ── harness ─────────────────────────────────────────────────────────────────

/** A fake FCM that records what it was asked to send. */
function recorder(
  failures: Record<string, string> = {},
): { sent: MulticastMessage[]; deps: (now: Date) => NotifyDeps } {
  const sent: MulticastMessage[] = [];
  const send = async (message: MulticastMessage): Promise<BatchResponse> => {
    sent.push(message);
    const responses = message.tokens.map((token) => {
      const code = failures[token];
      return code
        ? { success: false, error: { code } as never }
        : { success: true, messageId: `mock/${token}` };
    });
    return {
      responses: responses as BatchResponse['responses'],
      successCount: responses.filter((r) => r.success).length,
      failureCount: responses.filter((r) => !r.success).length,
    };
  };
  return { sent, deps: (now: Date) => ({ send, now: () => now }) };
}

async function addToken(
  uid: string,
  token: string,
  platform = 'android',
): Promise<void> {
  await db.doc(`users/${uid}/tokens/${token}`).set({
    createdAt: new Date(),
    lastSeenAt: new Date(),
    platform,
    appVersion: '0.1.0+1',
  });
}

async function feedOf(uid: string): Promise<FirebaseFirestore.DocumentData[]> {
  const snap = await db.collection(`users/${uid}/notifications`).get();
  return snap.docs.map((d) => d.data());
}

const EVENT = {
  title: {
    en: 'Majlis-e-Shab-e-Ashur',
    ur: 'مجلسِ شبِ عاشور',
    urLatn: 'Majlis-e-Shab-e-Ashur',
  },
  venueName: {
    en: 'Imambargah Gulzar E Qasimi, Chowk',
    ur: 'امام بارگاہ گلزار قاسمی، چوک',
  },
  status: 'published',
  notifyOnPublish: true,
};

async function seedEvent(id: string): Promise<void> {
  await db.doc(`events/${id}`).set(EVENT);
}

/** A day the Muharram window definitely does not cover. */
const OFF_SEASON = new Date('2026-11-20T10:00:00Z');

// ── the community day ───────────────────────────────────────────────────────

describe('localDayKey', () => {
  it('uses the venue civil date, not UTC', () => {
    // 20:00 UTC on 8 Sep is 01:30 on 9 Sep in Kolkata — but the community day
    // does not turn over until 04:00, so it is still the 8th.
    expect(localDayKey(new Date('2026-09-08T20:00:00Z'))).toBe('2026-09-08');
  });

  it('turns the day over at 04:00 venue-local, not at midnight', () => {
    // 22:20 UTC = 03:50 IST — still the previous community day.
    expect(localDayKey(new Date('2026-09-08T22:20:00Z'))).toBe('2026-09-08');
    // 22:40 UTC = 04:10 IST — the new one.
    expect(localDayKey(new Date('2026-09-08T22:40:00Z'))).toBe('2026-09-09');
  });

  it('measures whole days between two keys', () => {
    expect(daysBetween('2026-09-08', '2026-09-18')).toBe(10);
    expect(daysBetween('2026-09-08', '2026-09-08')).toBe(0);
    expect(daysBetween('nonsense', '2026-09-08')).toBeNaN();
  });
});

describe('isMuharramMode', () => {
  const start = '2026-06-16';

  it('covers exactly the ten days of Muharram mode (FR-050)', () => {
    expect(isMuharramMode(start, start)).toBe(true);
    expect(isMuharramMode('2026-06-25', start)).toBe(true); // day 10
    expect(isMuharramMode('2026-06-26', start)).toBe(false); // day 11
    expect(daysBetween(start, '2026-06-25')).toBe(MUHARRAM_MODE_DAYS - 1);
  });

  it('is false before the season starts', () => {
    expect(isMuharramMode('2026-06-15', start)).toBe(false);
  });

  it('fails OPEN when the calendar is missing or malformed', () => {
    // A missing config document must never silence the community.
    expect(isMuharramMode('2026-06-17', undefined)).toBe(false);
    expect(isMuharramMode('2026-06-17', '16 June')).toBe(false);
    expect(isMuharramMode('2026-06-17', 12345)).toBe(false);
  });
});

// ── locale ──────────────────────────────────────────────────────────────────

describe('pickLocale', () => {
  const full = { en: 'English', ur: 'اردو', urLatn: 'Roman' };

  it('prefers the reader own locale', () => {
    expect(pickLocale(full, 'ur')).toBe('اردو');
    expect(pickLocale(full, 'urLatn')).toBe('Roman');
    expect(pickLocale(full, 'en')).toBe('English');
  });

  it('falls back away from a script the reader may not read', () => {
    // A Roman-Urdu reader gets English before Arabic script.
    expect(pickLocale({ en: 'English', ur: 'اردو' }, 'urLatn')).toBe('English');
    // An Urdu reader gets Roman Urdu before English — same language.
    expect(pickLocale({ en: 'English', urLatn: 'Roman' }, 'ur')).toBe('Roman');
  });

  it('never invents text', () => {
    expect(pickLocale({}, 'en')).toBe('');
    expect(pickLocale({ en: '   ' }, 'en')).toBe('');
  });

  it('drops foreign keys and empties when reading a stored map', () => {
    expect(readL10n({ en: 'a', fr: 'b', ur: '' })).toEqual({ en: 'a' });
    expect(readL10n('not a map')).toEqual({});
  });
});

// ── the publish transition ──────────────────────────────────────────────────

describe('isPublishTransition', () => {
  it('is draft to published (FR-301)', () => {
    expect(isPublishTransition({ status: 'draft' }, { status: 'published' })).toBe(true);
  });

  it('counts an entry CREATED already published (ADR-0021 D3)', () => {
    // The one-tap Publish path: a new announcement is `add()`ed with
    // `status: 'published'`, so there is no `before` at all. This was the
    // missing link in the first device round — `onDocumentUpdated` never
    // fires for a create, and nobody's phone rang.
    expect(isPublishTransition(undefined, { status: 'published' })).toBe(true);
  });

  it('ignores a draft that is created as a draft', () => {
    expect(isPublishTransition(undefined, { status: 'draft' })).toBe(false);
  });

  it('ignores a delete', () => {
    expect(isPublishTransition({ status: 'published' }, undefined)).toBe(false);
  });

  it('never re-notifies a re-publish or an edit', () => {
    expect(
      isPublishTransition({ status: 'published' }, { status: 'published' }),
    ).toBe(false);
    expect(
      isPublishTransition({ status: 'archived' }, { status: 'published' }),
    ).toBe(false);
  });

  it('does not treat a reinstated cancellation as an announcement', () => {
    // The community has already been told about this majlis; announcing it
    // again would read as a second one.
    expect(
      isPublishTransition({ status: 'cancelled' }, { status: 'published' }),
    ).toBe(false);
  });
});

// ── the audience ────────────────────────────────────────────────────────────

describe('approvedRecipients', () => {
  beforeEach(clearEmulatorData);

  it('is approved members only, and never a member recorded deceased', async () => {
    const approved = await seedMember({ approved: true });
    const pending = await seedMember();
    const gone = await seedMember({ approved: true });
    await db.doc(`users/${gone.uid}`).update({ deceased: true });

    const uids = (await approvedRecipients()).map((r) => r.uid);
    expect(uids).toEqual([approved.uid]);
    expect(uids).not.toContain(pending.uid);
    expect(uids).not.toContain(gone.uid);
  });

  it('carries each member own localePref', async () => {
    const member = await seedMember({ approved: true });
    await db.doc(`users/${member.uid}`).update({ localePref: 'ur' });
    expect((await approvedRecipients())[0].locale).toBe('ur');
  });
});

// ── the pipeline ────────────────────────────────────────────────────────────

describe('publishNotification', () => {
  beforeEach(clearEmulatorData);

  it('writes a feed row for every approved member and pushes to their devices', async () => {
    const a = await seedMember({ approved: true });
    const b = await seedMember({ approved: true });
    const pending = await seedMember();
    await addToken(a.uid, 'tok-a1');
    await addToken(a.uid, 'tok-a2'); // multi-device
    await addToken(b.uid, 'tok-b1');
    await addToken(pending.uid, 'tok-p1'); // never targeted
    await seedEvent('Ev1');

    const { sent, deps } = recorder();
    const outcome = await publishNotification(
      'events',
      'Ev1',
      eventPublication('Ev1', EVENT),
      deps(OFF_SEASON),
    );

    expect(outcome.sent).toBe(true);
    expect(outcome.report?.feedRows).toBe(2);
    expect(outcome.report?.tokensTargeted).toBe(3);
    expect(outcome.report?.delivered).toBe(3);

    const rows = await feedOf(a.uid);
    expect(rows).toHaveLength(1);
    expect(rows[0].type).toBe('event');
    expect(rows[0].refId).toBe('Ev1');
    expect(rows[0].route).toBe('/events/Ev1');
    expect(rows[0].read).toBe(false);
    // All three locales stored — the client resolves, so switching language
    // must re-render the feed rather than re-fetch it.
    expect(rows[0].title).toEqual(EVENT.title);

    // The pending member is not in the fan-out at all.
    expect(await feedOf(pending.uid)).toHaveLength(0);
    const targeted = sent.flatMap((m) => m.tokens);
    expect(targeted).not.toContain('tok-p1');
  });

  it('sends each member their own language', async () => {
    const urdu = await seedMember({ approved: true });
    const roman = await seedMember({ approved: true });
    await db.doc(`users/${urdu.uid}`).update({ localePref: 'ur' });
    await db.doc(`users/${roman.uid}`).update({ localePref: 'urLatn' });
    await addToken(urdu.uid, 'tok-ur');
    await addToken(roman.uid, 'tok-latn');
    await seedEvent('Ev2');

    const { sent, deps } = recorder();
    await publishNotification(
      'events',
      'Ev2',
      eventPublication('Ev2', EVENT),
      deps(OFF_SEASON),
    );

    const byToken = new Map<string, MulticastMessage>();
    for (const message of sent) {
      for (const token of message.tokens) byToken.set(token, message);
    }
    expect(byToken.get('tok-ur')?.notification?.title).toBe(EVENT.title.ur);
    expect(byToken.get('tok-ur')?.notification?.body).toBe(EVENT.venueName.ur);
    expect(byToken.get('tok-latn')?.notification?.title).toBe(
      EVENT.title.urLatn,
    );
    // No Roman venue was entered, so it falls back to English — never to a
    // script this reader may not read, and never to invented text.
    expect(byToken.get('tok-latn')?.notification?.body).toBe(
      EVENT.venueName.en,
    );
  });

  it('carries the tap payload FR-044 specifies', async () => {
    const member = await seedMember({ approved: true });
    await addToken(member.uid, 'tok-1');
    await db.doc('announcements/An1').set({ status: 'published' });

    const { sent, deps } = recorder();
    await publishNotification(
      'announcements',
      'An1',
      announcementPublication('An1', {
        title: { en: 'Juloos route change' },
        body: { en: 'The juloos will proceed via Bakshi Bazar.' },
      }),
      deps(OFF_SEASON),
    );

    expect(sent[0].data).toEqual({
      type: 'announcement',
      refId: 'An1',
      route: '/announcements/An1',
    });
    // High DELIVERY priority (Doze); channel settings still govern display.
    expect(sent[0].android?.priority).toBe('high');
  });

  it('consumes notifyOnPublish so a re-publish cannot re-notify', async () => {
    await seedMember({ approved: true });
    await seedEvent('Ev3');

    const { deps } = recorder();
    await publishNotification(
      'events',
      'Ev3',
      eventPublication('Ev3', EVENT),
      deps(OFF_SEASON),
    );

    expect((await db.doc('events/Ev3').get()).get('notifyOnPublish')).toBe(
      false,
    );
  });

  it('refuses to send an entry with no title in any locale', async () => {
    await seedMember({ approved: true });
    await seedEvent('Ev4');

    const { sent, deps } = recorder();
    const outcome = await publishNotification(
      'events',
      'Ev4',
      eventPublication('Ev4', { title: {}, venueName: { en: 'Chowk' } }),
      deps(OFF_SEASON),
    );

    expect(outcome.reason).toBe('no_title');
    expect(sent).toHaveLength(0);
    // The switch is untouched: nothing was consumed.
    expect((await db.doc('events/Ev4').get()).get('notifyOnPublish')).toBe(true);
  });

  it('does not spend a daily allowance on an empty community', async () => {
    await seedEvent('Ev5');
    const { sent, deps } = recorder();
    const outcome = await publishNotification(
      'events',
      'Ev5',
      eventPublication('Ev5', EVENT),
      deps(OFF_SEASON),
    );

    expect(outcome.reason).toBe('no_recipients');
    expect(sent).toHaveLength(0);
    const ledger = await db.doc(`notify_ledger/${localDayKey(OFF_SEASON)}`).get();
    expect(ledger.exists).toBe(false);
  });

  it('prunes the tokens FCM reports dead, and only those', async () => {
    const member = await seedMember({ approved: true });
    await addToken(member.uid, 'tok-live');
    await addToken(member.uid, 'tok-dead');
    await addToken(member.uid, 'tok-transient');
    await seedEvent('Ev6');

    const { deps } = recorder({
      'tok-dead': 'messaging/registration-token-not-registered',
      // A server misconfiguration is NOT a verdict on a member device.
      'tok-transient': 'messaging/mismatched-credential',
    });
    const outcome = await publishNotification(
      'events',
      'Ev6',
      eventPublication('Ev6', EVENT),
      deps(OFF_SEASON),
    );

    expect(outcome.report?.pruned).toBe(1);
    const left = (await db.collection(`users/${member.uid}/tokens`).get()).docs
      .map((d) => d.id)
      .sort();
    expect(left).toEqual(['tok-live', 'tok-transient']);
  });
});

// ── the daily ceiling ───────────────────────────────────────────────────────

describe('the daily ceiling (docs/14 §6.2)', () => {
  beforeEach(clearEmulatorData);

  /** Puts `now` inside Muharram mode by setting seasonStart to that day. */
  async function enterMuharram(now: Date): Promise<void> {
    await db.doc('config/calendar').set({
      hijriOffsetDays: 0,
      seasonStart: localDayKey(now),
      seasonEnd: '2026-08-24',
    });
  }

  it('allows exactly one notification a day during Muharram', async () => {
    const now = new Date('2026-06-16T14:00:00Z');
    await enterMuharram(now);
    const member = await seedMember({ approved: true });
    await addToken(member.uid, 'tok-1');
    await seedEvent('Ev1');
    await seedEvent('Ev2');

    const { sent, deps } = recorder();
    const first = await publishNotification(
      'events',
      'Ev1',
      eventPublication('Ev1', EVENT),
      deps(now),
    );
    const second = await publishNotification(
      'events',
      'Ev2',
      eventPublication('Ev2', EVENT),
      deps(now),
    );

    expect(first.sent).toBe(true);
    expect(second.sent).toBe(false);
    expect(second.reason).toBe('daily_ceiling');
    expect(second.verdict?.muharram).toBe(true);
    expect(second.verdict?.ceiling).toBe(1);
    expect(sent).toHaveLength(1);

    // The member has exactly one feed row, not two.
    expect(await feedOf(member.uid)).toHaveLength(1);
  });

  it('tells the committee why, in admin_notifications', async () => {
    const now = new Date('2026-06-16T14:00:00Z');
    await enterMuharram(now);
    await seedMember({ approved: true });
    await seedEvent('Ev1');
    await seedEvent('Ev2');

    const { deps } = recorder();
    await publishNotification('events', 'Ev1', eventPublication('Ev1', EVENT), deps(now));
    await publishNotification('events', 'Ev2', eventPublication('Ev2', EVENT), deps(now));

    const alerts = await db
      .collection('admin_notifications')
      .where('type', '==', 'notify_suppressed')
      .get();
    expect(alerts.docs).toHaveLength(1);
    expect(alerts.docs[0].get('refId')).toBe('Ev2');
    expect(alerts.docs[0].get('reason')).toBe('muharram_daily_ceiling');
    expect(alerts.docs[0].get('ceiling')).toBe(1);
    expect(alerts.docs[0].get('readBy')).toEqual([]);
  });

  it('leaves the switch ON when it refuses, so tomorrow can still notify', async () => {
    const now = new Date('2026-06-16T14:00:00Z');
    await enterMuharram(now);
    await seedMember({ approved: true });
    await seedEvent('Ev1');
    await seedEvent('Ev2');

    const { deps } = recorder();
    await publishNotification('events', 'Ev1', eventPublication('Ev1', EVENT), deps(now));
    await publishNotification('events', 'Ev2', eventPublication('Ev2', EVENT), deps(now));

    expect((await db.doc('events/Ev1').get()).get('notifyOnPublish')).toBe(false);
    expect((await db.doc('events/Ev2').get()).get('notifyOnPublish')).toBe(true);
  });

  it('allows five outside Muharram and refuses the sixth', async () => {
    const now = OFF_SEASON;
    await seedMember({ approved: true });

    const { deps } = recorder();
    const results = [];
    for (let i = 0; i < ORDINARY_DAILY_CEILING + 1; i += 1) {
      await seedEvent(`Ev${i}`);
      results.push(
        await publishNotification(
          'events',
          `Ev${i}`,
          eventPublication(`Ev${i}`, EVENT),
          deps(now),
        ),
      );
    }

    expect(results.filter((r) => r.sent)).toHaveLength(ORDINARY_DAILY_CEILING);
    expect(results[ORDINARY_DAILY_CEILING].reason).toBe('daily_ceiling');
    expect(results[ORDINARY_DAILY_CEILING].verdict?.muharram).toBe(false);
  });

  it('is idempotent — a retried delivery of the same document sends nothing twice', async () => {
    const now = OFF_SEASON;
    const member = await seedMember({ approved: true });
    await addToken(member.uid, 'tok-1');
    await seedEvent('Ev1');

    const { sent, deps } = recorder();
    await publishNotification('events', 'Ev1', eventPublication('Ev1', EVENT), deps(now));
    const retry = await publishNotification(
      'events',
      'Ev1',
      eventPublication('Ev1', EVENT),
      deps(now),
    );

    expect(retry.reason).toBe('duplicate');
    expect(sent).toHaveLength(1);
    expect(await feedOf(member.uid)).toHaveLength(1);
    // A retry is not a refusal — it must not raise a suppression alert.
    expect((await db.collection('admin_notifications').get()).docs).toHaveLength(0);
  });

  it('counts per community day, so the ceiling resets', async () => {
    await seedMember({ approved: true });
    await seedEvent('Ev1');
    await seedEvent('Ev2');
    const day1 = new Date('2026-06-16T14:00:00Z');
    const day2 = new Date('2026-06-17T14:00:00Z');
    await db.doc('config/calendar').set({ seasonStart: localDayKey(day1) });

    const { deps } = recorder();
    const first = await publishNotification('events', 'Ev1', eventPublication('Ev1', EVENT), deps(day1));
    const next = await publishNotification('events', 'Ev2', eventPublication('Ev2', EVENT), deps(day2));

    expect(first.sent).toBe(true);
    expect(next.sent).toBe(true);
  });

  it('claims the slot atomically', async () => {
    // Two admins, two phones, the same second. Only one may get through.
    const now = new Date('2026-06-16T14:00:00Z');
    await db.doc('config/calendar').set({ seasonStart: localDayKey(now) });
    const { deps } = recorder();

    const verdicts = await Promise.all([
      claimDailySlot('events/A', deps(now)),
      claimDailySlot('events/B', deps(now)),
    ]);

    expect(verdicts.filter((v) => v.allowed)).toHaveLength(1);
  });
});

// ── the decision a member is waiting for ────────────────────────────────────

describe('notifyMemberDecided', () => {
  beforeEach(clearEmulatorData);

  it('reaches one member, in their own language, exempt from the ceiling', async () => {
    const now = new Date('2026-06-16T14:00:00Z');
    await db.doc('config/calendar').set({ seasonStart: localDayKey(now) });
    const member = await seedMember({ approved: true });
    await addToken(member.uid, 'tok-1');

    const { sent, deps } = recorder();
    // Spend the whole Muharram allowance first.
    await seedEvent('Ev1');
    await publishNotification('events', 'Ev1', eventPublication('Ev1', EVENT), deps(now));

    await notifyMemberDecided(member.uid, 'approved', 'ur', deps(now));

    const decision = sent.at(-1)!;
    expect(decision.notification?.title).toBe(DECISION_COPY.approved.title.ur);
    expect(decision.data?.type).toBe('application');
    expect(decision.data?.route).toBe('/home');

    const rows = await feedOf(member.uid);
    expect(rows.map((r) => r.type).sort()).toEqual(['application', 'event']);
  });

  it('writes the feed row even when the member has no device registered', async () => {
    const member = await seedMember({ approved: true });
    const { sent, deps } = recorder();

    await notifyMemberDecided(member.uid, 'rejected', 'en', deps(OFF_SEASON));

    // FR-045 — the record exists whether or not a push could be delivered.
    expect(sent).toHaveLength(0);
    const rows = await feedOf(member.uid);
    expect(rows).toHaveLength(1);
    expect(rows[0].title).toEqual(DECISION_COPY.rejected.title);
  });
});

// ── the copy the server carries ─────────────────────────────────────────────

describe('DECISION_COPY', () => {
  const here = dirname(fileURLToPath(import.meta.url));
  const arb = (name: string) =>
    JSON.parse(
      readFileSync(resolve(here, '../../lib/l10n', name), 'utf8'),
    ) as Record<string, string>;

  const files: Record<LocaleKey, Record<string, string>> = {
    en: arb('app_en.arb'),
    ur: arb('app_ur.arb'),
    urLatn: arb('app_ur_Latn.arb'),
  };

  const pairs: Array<[string, LocaleKey extends never ? never : string]> = [
    ['approved.title', 'pushApplicationApprovedTitle'],
    ['approved.body', 'pushApplicationApprovedBody'],
    ['rejected.title', 'pushApplicationRejectedTitle'],
    ['rejected.body', 'pushApplicationRejectedBody'],
  ];

  /**
   * A push has no client to render it, so these four sentences are the one
   * place a Function carries user-facing text. They are a MIRROR of the ARB
   * files, and this is what stops the mirror going stale: change one side and
   * the build fails, rather than a member receiving last month wording in a
   * language they did not choose.
   */
  it.each(pairs)('matches the ARB files for %s', (path, key) => {
    const [status, field] = path.split('.') as [
      'approved' | 'rejected',
      'title' | 'body',
    ];
    for (const locale of ['en', 'ur', 'urLatn'] as LocaleKey[]) {
      expect(DECISION_COPY[status][field][locale]).toBe(files[locale][key]);
    }
  });
});
