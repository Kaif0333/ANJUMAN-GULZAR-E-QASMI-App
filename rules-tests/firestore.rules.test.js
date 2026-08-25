import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
  collection,
  collectionGroup,
  query,
  where,
  serverTimestamp,
} from 'firebase/firestore';
import { beforeAll, afterAll, beforeEach, describe, it } from 'vitest';

/**
 * The authorization boundary, tested against the emulator.
 *
 * docs/05-SECURITY.md §14: "Deployment is gated on this suite." The stake is
 * in §1 — the only thing between a scraper and ~500 members' names, phone
 * numbers and home addresses is firestore.rules, and membership in this
 * organisation reveals religious belief.
 *
 * ADR-0020 removed email verification, so the matrix in §14 shifts: its
 * `unverified` and `pending` personas are now the same principal, and tier 1
 * is open to any signed-in account BY DESIGN. What must NOT have shifted is
 * tiers 2 and 3 — that is what most of this file exists to prove.
 */
let env;

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'anjuman-rules-test',
    firestore: {
      rules: readFileSync('../firestore.rules', 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

afterAll(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  // Seed content and mirrors with rules bypassed, as the server would.
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'roles/u_pending'), { approved: false, admin: false });
    await setDoc(doc(db, 'roles/u_mirror'), { approved: true, admin: false });
    await setDoc(doc(db, 'roles/u_admin'), { approved: true, admin: true });

    await setDoc(doc(db, 'nohas/n1'), { status: 'published', title: { en: 'A' } });
    await setDoc(doc(db, 'nohas/n_draft'), { status: 'draft', title: { en: 'D' } });
    await setDoc(doc(db, 'nohaBodies/n1'), { lyricsUrdu: 'x' });
    await setDoc(doc(db, 'gallery_albums/a1'), { status: 'published', title: { en: 'A' } });
    await setDoc(doc(db, 'gallery_albums/a1/items/i1'), { type: 'youtube', url: 'u', sortOrder: 1 });
    // A staged-but-unpublished album: the committee's photographs before they
    // decide to show them. Nothing below admin may reach these.
    await setDoc(doc(db, 'gallery_albums/a_draft'), { status: 'draft', title: { en: 'Staged' } });
    await setDoc(doc(db, 'gallery_albums/a_draft/items/i2'), {
      type: 'photo',
      url: 'https://example/private.jpg',
      sortOrder: 1,
    });

    await setDoc(doc(db, 'events/e1'), { status: 'published', title: { en: 'E' } });
    await setDoc(doc(db, 'announcements/an1'), { status: 'published', title: { en: 'N' } });
    await setDoc(doc(db, 'committee/c1'), {
      status: 'published',
      name: { en: 'Office holder' },
      phoneE164: '+919000000123', // the asset this suite exists to protect
    });
    await setDoc(doc(db, 'config/app'), { minSupportedVersion: '1.0.0' });
    await setDoc(doc(db, 'config/donation'), { upiId: 'x@upi', payeeName: 'A' });

    await setDoc(doc(db, 'users/u_pending'), { displayName: 'P', phoneE164: '+919000000001' });
    await setDoc(doc(db, 'users/u_other'), { displayName: 'O', phoneE164: '+919000000002' });
    await setDoc(doc(db, 'applications/u_other'), { status: 'pending' });
  });
});

// ── personas (ADR-0020: no email_verified anywhere) ────────────────────────
const anon = () => env.unauthenticatedContext().firestore();
const pending = () => env.authenticatedContext('u_pending').firestore();
const approvedByClaim = () =>
  env.authenticatedContext('u_claim', { approved: true }).firestore();
const approvedByMirror = () => env.authenticatedContext('u_mirror').firestore();
const admin = () =>
  env.authenticatedContext('u_admin', { approved: true, admin: true }).firestore();

describe('tier 0 — anonymous sees no content', () => {
  it('reads config/app (the force-update gate must work pre-auth)', () =>
    assertSucceeds(getDoc(doc(anon(), 'config/app'))));

  for (const path of ['nohas/n1', 'nohaBodies/n1', 'gallery_albums/a1', 'events/e1',
                      'announcements/an1', 'committee/c1', 'config/donation']) {
    it(`is denied ${path}`, () => assertFails(getDoc(doc(anon(), path))));
  }

  it('cannot list users', () => assertFails(getDocs(collection(anon(), 'users'))));
});

describe('tier 1 — signed in, not approved (ADR-0020 opened this deliberately)', () => {
  it('reads a published noha', () => assertSucceeds(getDoc(doc(pending(), 'nohas/n1'))));
  it('reads the noha body', () => assertSucceeds(getDoc(doc(pending(), 'nohaBodies/n1'))));
  it('reads a published album', () =>
    assertSucceeds(getDoc(doc(pending(), 'gallery_albums/a1'))));
  it('reads album items', () =>
    assertSucceeds(getDoc(doc(pending(), 'gallery_albums/a1/items/i1'))));
  // REGRESSION GUARD. An unconstrained collectionGroup('items') read used to
  // be allowed, and it cannot see the parent album's status — so it returned
  // the items of DRAFT albums, with their Storage URLs, to anyone who could
  // make an account. Those are photographs of attendees at religious
  // gatherings (docs/05 §1.1, High). The rule is removed until albumStatus is
  // denormalised onto each item; this test fails the moment it comes back
  // unguarded.
  it('CANNOT run an unconstrained collection-group query over items', () =>
    assertFails(getDocs(collectionGroup(pending(), 'items'))));
  it('CANNOT reach draft album items via a filtered collection-group query', () =>
    assertFails(
      getDocs(query(collectionGroup(pending(), 'items'), where('type', '==', 'youtube'))),
    ));
  it('CANNOT list albums at all (which is what hides draft album IDs)', () =>
    assertFails(getDocs(collection(pending(), 'gallery_albums'))));

  // RECORDED RESIDUAL, asserted so it stays a decision rather than a
  // surprise. A draft album's items ARE readable by direct path, because the
  // items rule carries no status of its own. That is tolerable only because
  // the album id is an unguessable 20-char auto-id and draft albums cannot be
  // listed (the two tests above). It is the same residual docs/05 §5 records
  // for nohaBodies — but note gallery items are rated HIGHER sensitivity
  // there (faces at religious gatherings), so if the committee ever stages
  // sensitive albums for long periods, close this by denormalising
  // albumStatus onto items rather than relying on id entropy.
  it('draft album items remain readable BY DIRECT ID — recorded residual', () =>
    assertSucceeds(getDoc(doc(pending(), 'gallery_albums/a_draft/items/i2'))));

  it('CANNOT read a draft noha', () => assertFails(getDoc(doc(pending(), 'nohas/n_draft'))));
  it('CANNOT write a noha', () =>
    assertFails(setDoc(doc(pending(), 'nohas/n1'), { status: 'published' })));
});

describe('tier 2 REGRESSION GUARD — removing email verification must NOT have opened these', () => {
  for (const path of ['events/e1', 'announcements/an1', 'committee/c1',
                      'config/donation', 'config/calendar']) {
    it(`denies a signed-in non-approved account: ${path}`, () =>
      assertFails(getDoc(doc(pending(), path))));
  }

  it('denies the committee phone directory to a non-approved account', () =>
    assertFails(getDocs(collection(pending(), 'committee'))));

  it('allows an approved account (by claim) to read events', () =>
    assertSucceeds(getDoc(doc(approvedByClaim(), 'events/e1'))));
  // Proves docs/05 §3.1 — approval works through the mirror alone, which is
  // what makes approval land in seconds instead of at token expiry.
  it('allows an approved account (by MIRROR only) to read events', () =>
    assertSucceeds(getDoc(doc(approvedByMirror(), 'events/e1'))));
  it('allows an approved account to read the committee', () =>
    assertSucceeds(getDoc(doc(approvedByMirror(), 'committee/c1'))));
});

describe('PII — the roster is the crown jewel (threats T1, T2)', () => {
  it('a signed-in account cannot LIST users', () =>
    assertFails(getDocs(collection(pending(), 'users'))));
  it('an APPROVED account cannot LIST users', () =>
    assertFails(getDocs(collection(approvedByMirror(), 'users'))));
  it('an approved account cannot read ANOTHER member', () =>
    assertFails(getDoc(doc(approvedByMirror(), 'users/u_other'))));
  it('a member can read their own record', () =>
    assertSucceeds(getDoc(doc(pending(), 'users/u_pending'))));
  it('only an admin may list users', () =>
    assertSucceeds(getDocs(collection(admin(), 'users'))));
  it('an approved account cannot read another member application', () =>
    assertFails(getDoc(doc(approvedByMirror(), 'applications/u_other'))));
});

describe('privilege escalation (threat T4)', () => {
  it('nobody may write the roles mirror — not even an admin', () =>
    assertFails(setDoc(doc(admin(), 'roles/u_pending'), { approved: true, admin: true })));
  it('a member cannot promote themselves via their own user doc', () =>
    assertFails(
      updateDoc(doc(pending(), 'users/u_pending'), {
        role: 'admin',
        updatedAt: serverTimestamp(),
      }),
    ));
  it('a member cannot approve themselves via status', () =>
    assertFails(
      updateDoc(doc(pending(), 'users/u_pending'), {
        status: 'approved',
        updatedAt: serverTimestamp(),
      }),
    ));
  it('a member cannot change their own phone number', () =>
    assertFails(
      updateDoc(doc(pending(), 'users/u_pending'), {
        phoneE164: '+919999999999',
        updatedAt: serverTimestamp(),
      }),
    ));
  it('a member CAN edit the five whitelisted fields', () =>
    assertSucceeds(
      updateDoc(doc(pending(), 'users/u_pending'), {
        displayName: 'New Name',
        address: 'Somewhere',
        localePref: 'ur',
        updatedAt: serverTimestamp(),
      }),
    ));
});

describe('server-only zones stay sealed', () => {
  for (const path of ['otp_verifications/x', 'mail/m1', 'phoneIndex/+919000000001',
                      'emailIndex/a@b.com']) {
    it(`denies admin read of ${path}`, () => assertFails(getDoc(doc(admin(), path))));
    it(`denies admin write of ${path}`, () =>
      assertFails(setDoc(doc(admin(), path), { x: 1 })));
  }
  it('consent records are never client-writable — they are legal evidence', () =>
    assertFails(
      setDoc(doc(pending(), 'users/u_pending/consents/push_notifications'), { granted: true }),
    ));
  it('a member can READ their own consent record', () =>
    assertSucceeds(getDoc(doc(pending(), 'users/u_pending/consents/push_notifications'))));
  it('the refreshTime heartbeat is readable by its owner but not writable', async () => {
    await assertSucceeds(getDoc(doc(pending(), 'users/u_pending/private/meta')));
    await assertFails(setDoc(doc(pending(), 'users/u_pending/private/meta'), { refreshTime: 1 }));
  });
});

describe('favourites are keyed to a real noha', () => {
  it('accepts a favourite pointing at an existing noha', () =>
    assertSucceeds(
      setDoc(doc(pending(), 'users/u_pending/favorites/n1'), {
        createdAt: serverTimestamp(),
      }),
    ));
  it('rejects a favourite pointing at nothing', () =>
    assertFails(
      setDoc(doc(pending(), 'users/u_pending/favorites/does_not_exist'), {
        createdAt: serverTimestamp(),
      }),
    ));
  it('rejects a favourite carrying an unlisted field', () =>
    assertFails(
      setDoc(doc(pending(), 'users/u_pending/favorites/n1'), {
        createdAt: serverTimestamp(),
        injected: 'x',
      }),
    ));
  it('lets a member delete their own favourite', async () => {
    await env.withSecurityRulesDisabled(async (ctx) =>
      setDoc(doc(ctx.firestore(), 'users/u_pending/favorites/n1'), { createdAt: new Date() }),
    );
    await assertSucceeds(deleteDoc(doc(pending(), 'users/u_pending/favorites/n1')));
  });
});

// ── admin content writes, with the payloads the editors ACTUALLY send ──────
//
// Every object below is copied from the Dart repository that writes it, and
// says so. This block exists because the album rule was tightened to require
// `photoCount` while lib/features/videos/data/video_repository.dart kept
// sending an album without it — and nothing here noticed, because the suite
// only ever tested READS. The committee then saw "the server refused this
// change" on every video they tried to publish (2026-08-19).
describe('admin content writes use the payloads the editors send', () => {
  const stamp = () => serverTimestamp();
  const asAdmin = (path) => doc(admin(), path);

  // lib/features/videos/data/video_repository.dart `_albumPayload`
  const videoAlbum = () => ({
    title: { en: 'Noha' },
    coverUrl: 'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
    itemCount: 1,
    photoCount: 0,
    status: 'published',
    searchTokens: ['noha'],
    missingLocales: ['ur', 'urLatn'],
    createdAt: stamp(),
    updatedAt: stamp(),
    updatedBy: 'u_admin',
    schemaVersion: 1,
  });

  it('a video-only album (photoCount: 0) is accepted', () =>
    assertSucceeds(setDoc(asAdmin('gallery_albums/v1'), videoAlbum())));

  it('the SAME album without photoCount is refused — the 2026-08-19 defect', () => {
    const { photoCount, ...withoutPhotoCount } = videoAlbum();
    return assertFails(setDoc(asAdmin('gallery_albums/v2'), withoutPhotoCount));
  });

  // lib/features/videos/data/video_repository.dart `itemPayload`
  it('a youtube item is accepted', async () => {
    await assertSucceeds(setDoc(asAdmin('gallery_albums/v1'), videoAlbum()));
    await assertSucceeds(
      setDoc(asAdmin('gallery_albums/v1/items/i1'), {
        type: 'youtube',
        url: 'dQw4w9WgXcQ',
        thumbUrl: 'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
        caption: { en: 'Noha' },
        sortOrder: 1000,
      }),
    );
  });

  // lib/features/gallery/data/gallery_repository.dart `addPhoto`
  it('a photo item is accepted', async () => {
    await assertSucceeds(setDoc(asAdmin('gallery_albums/p1'), { ...videoAlbum(), itemCount: 0 }));
    await assertSucceeds(
      setDoc(asAdmin('gallery_albums/p1/items/i1'), {
        type: 'photo',
        url: 'https://firebasestorage.example/o/gallery%2Fp1%2Fi1.jpg',
        thumbUrl: 'https://firebasestorage.example/o/gallery%2Fp1%2Fi1_480.jpg',
        sortOrder: 1,
      }),
    );
  });

  // ADR-0021 — lib/features/gallery/data/gallery_repository.dart `addDocument`
  it('a document item needs a name and no thumbnail', async () => {
    await assertSucceeds(setDoc(asAdmin('gallery_albums/d1'), { ...videoAlbum(), itemCount: 0 }));
    await assertSucceeds(
      setDoc(asAdmin('gallery_albums/d1/items/i1'), {
        type: 'document',
        url: 'https://firebasestorage.example/o/gallery%2Fd1%2Fi1.pdf',
        name: 'Muharram programme 1448.pdf',
        sortOrder: 1,
      }),
    );
    await assertFails(
      setDoc(asAdmin('gallery_albums/d1/items/i2'), {
        type: 'document',
        url: 'https://firebasestorage.example/o/gallery%2Fd1%2Fi2.pdf',
        sortOrder: 2, // no name
      }),
    );
  });

  // ADR-0021 D4 — documentCount, so a programme PDF alone makes an album
  // visible; bounded by itemCount together with photoCount.
  it('documentCount is accepted when bounded, refused when it exceeds the items', async () => {
    await assertSucceeds(
      setDoc(asAdmin('gallery_albums/dc1'), { ...videoAlbum(), itemCount: 1, photoCount: 0, documentCount: 1 }),
    );
    await assertFails(
      setDoc(asAdmin('gallery_albums/dc2'), { ...videoAlbum(), itemCount: 1, photoCount: 1, documentCount: 1 }),
    );
  });

  // lib/features/admin/data/admin_content_repository.dart `saveMajlis` +
  // `setMajlisImage` — the event image is optional and bounded.
  it('an event with a cover image is accepted; an unbounded one is not', async () => {
    const event = (extra) => ({
      title: { en: 'Majlis-e-Aza' }, venueName: { en: 'Imambargah' },
      startAt: new Date('2026-09-01T14:30:00Z'), endAt: new Date('2026-09-01T17:00:00Z'),
      tzId: 'Asia/Kolkata', localDayKey: '2026-09-01', crossesMidnight: false,
      hijri: { y: 1448, m: 3, d: 18, source: 'admin' }, status: 'published',
      notifyOnPublish: true, searchTokens: ['majlis'], missingLocales: ['ur', 'urLatn'],
      createdAt: stamp(), updatedAt: stamp(), updatedBy: 'u_admin', schemaVersion: 1,
      ...extra,
    });
    await assertSucceeds(setDoc(asAdmin('events/e_img'), event({
      imageUrl: 'https://firebasestorage.example/o/events%2Fe_img%2Fcover_1.jpg',
      thumbUrl: 'https://firebasestorage.example/o/events%2Fe_img%2Fcover_1_480.jpg',
    })));
    await assertSucceeds(setDoc(asAdmin('events/e_plain'), event({})));
    await assertFails(setDoc(asAdmin('events/e_bad'), event({ imageUrl: 'x'.repeat(801) })));
  });

  it('an approved member still cannot write any of it', () =>
    assertFails(setDoc(doc(approvedByClaim(), 'gallery_albums/x'), videoAlbum())));
});
