/**
 * The FCM wire message, in isolation.
 *
 * `notify.test.ts` proves the pipeline end to end against the emulator; this
 * file proves the SHAPE of what a phone receives, because that shape is the
 * difference between a notification that appears on a killed app and one
 * that does not. No emulator, no Firestore, no FCM — `buildPushMessage` is
 * pure and this suite runs in milliseconds.
 */
import { describe, expect, it } from 'vitest';

import {
  PUSH_TEXT_MAX,
  announcementPublication,
  buildPushMessage,
  clampForPush,
  eventPublication,
  type Publication,
} from '../src/notify';

const ANNOUNCEMENT: Publication = announcementPublication('An1', {
  title: {
    en: 'Juloos route change',
    ur: 'جلوس کے راستے میں تبدیلی',
    urLatn: 'Juloos ke raaste mein tabdeeli',
  },
  body: {
    en: 'The 10 Muharram juloos will proceed via Bakshi Bazar.',
    ur: 'دس محرم کا جلوس بخشی بازار سے گزرے گا۔',
  },
});

describe('buildPushMessage', () => {
  it('carries a notification block so a backgrounded or killed app shows it', () => {
    const message = buildPushMessage(ANNOUNCEMENT, 'en', ['tok-1', 'tok-2']);

    expect(message).not.toBeNull();
    // Without this block Android draws nothing while the app is not running:
    // a data-only message is handed to an app process that does not exist.
    expect(message?.notification).toEqual({
      title: 'Juloos route change',
      body: 'The 10 Muharram juloos will proceed via Bakshi Bazar.',
    });
    expect(message?.tokens).toEqual(['tok-1', 'tok-2']);
  });

  it('carries the FR-044 tap payload as strings only', () => {
    const message = buildPushMessage(ANNOUNCEMENT, 'en', ['tok-1']);

    expect(message?.data).toEqual({
      type: 'announcement',
      refId: 'An1',
      route: '/announcements/An1',
    });
    for (const value of Object.values(message?.data ?? {})) {
      expect(typeof value).toBe('string');
    }
  });

  it('addresses the FR-043 channel at high DELIVERY priority', () => {
    const message = buildPushMessage(ANNOUNCEMENT, 'en', ['tok-1']);

    expect(message?.android?.notification?.channelId).toBe('announcements');
    // FCM delivery priority: high wakes a Doze'd phone so the banner lands
    // when the committee publishes. It cannot bypass channel settings; FR-311
    // is about the announcement's own priority field, which is never mapped.
    expect(message?.android?.priority).toBe('high');
    // Collapse key per entry: a redelivered trigger replaces its own banner.
    expect(message?.android?.notification?.tag).toBe('announcement:An1');

    const majlis = buildPushMessage(
      eventPublication('Ev1', {
        title: { en: 'Majlis-e-Shab-e-Ashur' },
        venueName: { en: 'Imambargah Gulzar E Qasimi, Chowk' },
      }),
      'en',
      ['tok-1'],
    );
    expect(majlis?.android?.notification?.channelId).toBe('majlis_reminders');
    expect(majlis?.notification?.body).toBe('Imambargah Gulzar E Qasimi, Chowk');
  });

  it('picks the reader locale, falling back as docs/04 §2 fixes', () => {
    expect(buildPushMessage(ANNOUNCEMENT, 'ur', ['t'])?.notification).toEqual({
      title: 'جلوس کے راستے میں تبدیلی',
      body: 'دس محرم کا جلوس بخشی بازار سے گزرے گا۔',
    });
    // No Roman Urdu body was written: Roman Urdu readers get English, never
    // Nastaliq first, and never an invented sentence.
    expect(buildPushMessage(ANNOUNCEMENT, 'urLatn', ['t'])?.notification).toEqual({
      title: 'Juloos ke raaste mein tabdeeli',
      body: 'The 10 Muharram juloos will proceed via Bakshi Bazar.',
    });
  });

  it('omits the body rather than sending an empty one', () => {
    const message = buildPushMessage(
      announcementPublication('An2', { title: { en: 'Title only' }, body: {} }),
      'en',
      ['t'],
    );
    expect(message?.notification).toEqual({ title: 'Title only' });
    expect(message?.notification).not.toHaveProperty('body');
  });

  it('sends nothing at all when there is no title in any locale', () => {
    const message = buildPushMessage(
      announcementPublication('An3', { title: {}, body: { en: 'A body' } }),
      'en',
      ['t'],
    );
    expect(message).toBeNull();
  });

  it('clamps long text with a hard cut and no added ellipsis', () => {
    const long = 'x'.repeat(PUSH_TEXT_MAX + 50);
    expect(clampForPush(long)).toHaveLength(PUSH_TEXT_MAX);
    expect(clampForPush(long).endsWith('x')).toBe(true);
    expect(clampForPush('short')).toBe('short');
  });

  it('does not alias the caller token list', () => {
    const tokens = ['tok-1'];
    const message = buildPushMessage(ANNOUNCEMENT, 'en', tokens);
    tokens.push('tok-2');
    expect(message?.tokens).toEqual(['tok-1']);
  });
});
