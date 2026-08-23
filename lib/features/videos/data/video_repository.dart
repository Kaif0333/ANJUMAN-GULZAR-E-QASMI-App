import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../admin/data/admin_models.dart';
import '../../admin/data/admin_search_tokens.dart';
import '../../admin/data/localized_draft.dart';
import 'video_models.dart';
import 'youtube_link.dart';

/// The ONLY place the Videos feature touches Firestore (contract §6). No
/// screen in `features/videos` imports a Firebase type.
///
/// ## Why this reads album-by-album instead of one collection-group query
///
/// `02 §5.7` specifies `collectionGroup('items') where type == 'youtube'`, and
/// index **#24** in `04 §9` is declared for it. **That query is denied by the
/// deployed rules and must stay denied.** `firestore.rules` (generated from
/// `05 §5`) removed `match /{path=**}/items/{itemId}` because a
/// collection-group rule cannot see the parent album, and `items` carries no
/// `status`: the rule returned the items of every album — including albums
/// still in `status: 'draft'`, with their Storage URLs — to anyone who could
/// make an account. Those are photographs of attendees at religious
/// gatherings, the High-sensitivity asset in `05 §1.1`.
/// `rules-tests/firestore.rules.test.js` asserts both the unconstrained and
/// the `type == 'youtube'` collection-group reads FAIL, and that guard is not
/// something to route around from the client.
///
/// So this repository does what the deployed rules do allow:
///
///  1. `gallery_albums where status == 'published' order by createdAt desc`
///     — index #17, and the rule `t1() && resource.data.status == 'published'`
///     passes because the constraint is in the query. Admins drop the filter;
///     `t3()` short-circuits the same rule.
///  2. For each album, `items where type == 'youtube'` — a single equality,
///     served by Firestore's automatic single-field index, so **no new
///     composite index and no deploy is required**. There is deliberately no
///     `orderBy` on that query: `type` + `sortOrder` would need a
///     COLLECTION-scoped composite index that does not exist (#24 is
///     COLLECTION_GROUP, which does not serve a collection-scoped query).
///     Ordering is done in memory over a list this size.
///
/// **Cost.** One album read per published album plus one read per video
/// (Firestore bills a minimum of one read for a query that matches nothing).
/// At [_albumScanLimit] that is at most ~30 reads plus the videos — the same
/// order as the Gallery grid's 24 in `04 §12`. The queries are issued together
/// and multiplexed over one connection, so the wall-clock cost is one round
/// trip, not thirty.
///
/// The proper fix is the one `05 §5` names itself: denormalise `albumStatus`
/// onto each item, add it to `04 §7.4`, reinstate the collection-group rule
/// guarded on it, and this whole fan-out collapses into one query. That is a
/// **rules and data-model change**, which means editing `docs/05` first — not
/// a client decision.
///
/// ## Why each video gets its own album
///
/// The item rules validate `hasOnly(['type','url','thumbUrl','caption',
/// 'sortOrder'])`, so a per-video publish flag cannot be written; draft/publish
/// only exists as `gallery_albums.status`. A video created here therefore owns
/// a single-item album, and publishing the video publishes that album. A video
/// an admin filed into a *shared* album (through the gallery editor) is still
/// listed and still editable, but its visibility follows that album and this
/// repository will not change or delete it — see [saveVideo] and
/// [deleteVideo].
class VideoRepository {
  VideoRepository({FirebaseFirestore? db, FirebaseAuth? auth})
    : _db = db ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// `04 §10` — every content document carries one.
  static const schemaVersion = 1;

  /// The album scan ceiling. 30 keeps the worst-case read count beside the
  /// Gallery grid's 24 (`04 §12`) on a screen a member may open several times
  /// a session. When it bites, [VideoListState.moreAlbumsExist] says so out
  /// loud rather than quietly showing a short list.
  static const _albumScanLimit = 30;

  /// Per-album ceiling. An album holding more than this many videos is not a
  /// shape this product produces; the bound exists so one bad import cannot
  /// turn a screen open into an unbounded read.
  static const _videosPerAlbum = 50;

  /// A write that has not reached the server by now is reported as not saved.
  /// Firestore's write future does not complete while offline, and an admin
  /// staring at a spinner cannot tell a slow network from a lost edit.
  static const _writeTimeout = Duration(seconds: 20);

  static const _albums = 'gallery_albums';
  static const _items = 'items';
  static const _youtube = 'youtube';

  // ── reads ────────────────────────────────────────────────────────────────

  /// Every video the caller is allowed to see, ordered by `sortOrder`.
  ///
  /// [includeDrafts] is an admin-only path: members must never issue the
  /// unfiltered album query, which rules would deny outright rather than
  /// silently trim.
  Future<VideoListState> fetchVideos({bool includeDrafts = false}) async {
    try {
      final base = _db.collection(_albums);
      final albumQuery =
          (includeDrafts ? base : base.where('status', isEqualTo: 'published'))
              .orderBy('createdAt', descending: true)
              .limit(_albumScanLimit);

      final albumSnap = await albumQuery.get();
      if (albumSnap.docs.isEmpty) {
        return VideoListState(
          videos: const [],
          fromCache: albumSnap.metadata.isFromCache,
          moreAlbumsExist: false,
        );
      }

      final itemSnaps = await Future.wait([
        for (final album in albumSnap.docs)
          album.reference
              .collection(_items)
              .where('type', isEqualTo: _youtube)
              .limit(_videosPerAlbum)
              .get(),
      ]);

      final videos = <CommunityVideo>[];
      var fromCache = albumSnap.metadata.isFromCache;
      for (var i = 0; i < albumSnap.docs.length; i++) {
        final album = albumSnap.docs[i];
        final snap = itemSnaps[i];
        fromCache = fromCache || snap.metadata.isFromCache;
        final data = album.data();
        final published = data['status'] == 'published';
        final itemCount = _intOf(data['itemCount'], snap.docs.length);
        for (final item in snap.docs) {
          final video = _videoFrom(
            albumId: album.id,
            published: published,
            albumItemCount: itemCount,
            doc: item,
          );
          if (video != null) videos.add(video);
        }
      }

      // Ascending `sortOrder`, then the ID so the order is stable across
      // fetches when a committee member leaves two entries on the default.
      videos.sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0 ? byOrder : a.itemId.compareTo(b.itemId);
      });

      return VideoListState(
        videos: videos,
        fromCache: fromCache,
        moreAlbumsExist: albumSnap.docs.length >= _albumScanLimit,
      );
    } on FirebaseException catch (e) {
      throw AdminFailure(_kindOf(e.code), code: e.code);
    }
  }

  /// One stored item → one video, or null when the document cannot be
  /// rendered honestly.
  ///
  /// A missing or malformed `url` is DROPPED rather than shown: `04 §7.4`
  /// requires the 11-char ID there, and a tile that cannot open anything is
  /// worse than a tile that is not drawn. A missing `caption` is not fatal —
  /// the row falls back to the untitled label — because losing a real
  /// recording over a blank title field would be the wrong trade.
  CommunityVideo? _videoFrom({
    required String albumId,
    required bool published,
    required int albumItemCount,
    required QueryDocumentSnapshot<Map<String, dynamic>> doc,
  }) {
    final data = doc.data();
    final raw = data['url'];
    if (raw is! String) return null;
    // Stored values are IDs (FR-191). A watch URL here means a document
    // written before that rule or by hand, so parse defensively rather than
    // drop a real recording.
    final id = YouTubeLink.idFrom(raw);
    if (id == null) return null;

    final stored = data['thumbUrl'];
    final thumb = stored is String && stored.startsWith('https://')
        ? stored
        : YouTubeLink.thumbnailUrl(id);

    return CommunityVideo(
      albumId: albumId,
      itemId: doc.id,
      videoId: id,
      title: LocalizedDraft.fromMap(data['caption']),
      thumbnailUrl: thumb,
      sortOrder: _intOf(data['sortOrder'], 1000),
      published: published,
      albumItemCount: albumItemCount,
    );
  }

  // ── writes ───────────────────────────────────────────────────────────────

  /// Creates or updates one video.
  ///
  /// A create writes the album and its single item **in one `WriteBatch`**,
  /// which is what `04 §7.4` requires of `itemCount`: one writer, no triggers,
  /// so the counter can never drift from the item it counts.
  Future<void> saveVideo(VideoDraft draft) async {
    final uid = _requireUid();
    final problems = draft.validate();
    if (problems.isNotEmpty) {
      throw AdminFailure(AdminFailureKind.invalidDraft, problems: problems);
    }
    final id = draft.videoId;
    if (id == null) {
      throw const AdminFailure(AdminFailureKind.invalidDraft);
    }

    final batch = _db.batch();
    final itemPayload = <String, Object?>{
      'type': _youtube,
      // The 11-char ID, never the pasted URL (`04 §7.4`, FR-191).
      'url': id,
      'thumbUrl': YouTubeLink.thumbnailUrl(id),
      'caption': draft.title.toMap(),
      'sortOrder': draft.sortOrder,
    };

    if (draft.isNew) {
      final albumRef = _db.collection(_albums).doc();
      final itemRef = albumRef.collection(_items).doc();
      batch
        ..set(albumRef, _albumPayload(draft, id, uid, isCreate: true))
        ..set(itemRef, itemPayload);
    } else {
      final albumRef = _db.collection(_albums).doc(draft.albumId);
      batch.update(albumRef.collection(_items).doc(draft.itemId), itemPayload);
      // A shared album belongs to the Gallery. Its title, cover and — above
      // all — its status describe everything inside it, so this editor
      // touches only the item it owns.
      if (draft.ownsAlbum) {
        batch.update(albumRef, _albumPayload(draft, id, uid, isCreate: false));
      }
    }
    await _run(batch.commit());
  }

  /// Removes one video.
  ///
  /// When the video owns its album, both documents go. When it does not, only
  /// the item goes and the album's `itemCount` is decremented in the same
  /// batch — deleting a photo album because it happened to contain one video
  /// would destroy community record that cannot be re-created.
  Future<void> deleteVideo(VideoDraft draft) async {
    final uid = _requireUid();
    final albumId = draft.albumId;
    final itemId = draft.itemId;
    if (albumId == null || itemId == null) return;

    final albumRef = _db.collection(_albums).doc(albumId);
    final batch = _db.batch()..delete(albumRef.collection(_items).doc(itemId));
    if (draft.ownsAlbum) {
      batch.delete(albumRef);
    } else {
      batch.update(albumRef, <String, Object?>{
        'itemCount': FieldValue.increment(-1),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': uid,
        'schemaVersion': schemaVersion,
      });
    }
    await _run(batch.commit());
  }

  /// The album document for a video that owns its album.
  ///
  /// Every key is taken from the deployed `gallery_albums` rule, which is
  /// stricter than it looks: `hasAll` and `hasOnly` are evaluated against the
  /// **resulting** document, so a create must carry all nine required keys
  /// while an update may send only what changed and let `update()`s merge
  /// preserve `createdAt`.
  Map<String, Object?> _albumPayload(
    VideoDraft draft,
    String videoId,
    String uid, {
    required bool isCreate,
  }) {
    final payload = <String, Object?>{
      'title': draft.title.toMap(),
      // The album cover is the video still, so the Gallery — which shows
      // these albums too — draws the same picture the Videos list does.
      'coverUrl': YouTubeLink.thumbnailUrl(videoId),
      'itemCount': 1,
      // REQUIRED by the album rule (`hasAll` includes it): photoCount counts
      // only `type == 'photo'` items, and a video owns none. Its absence made
      // the rules refuse EVERY video publish with "the server refused this
      // change" -- the rule was tightened after this payload was written.
      'photoCount': 0,
      'status': draft.status.key,
      'searchTokens': AdminSearchTokens.build([draft.title.values]),
      'missingLocales': AdminLocale.values
          .where((l) => !draft.title.has(l))
          .map((l) => l.key)
          .toList(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
      'schemaVersion': schemaVersion,
    };
    if (isCreate) payload['createdAt'] = FieldValue.serverTimestamp();
    return payload;
  }

  // ── plumbing ─────────────────────────────────────────────────────────────

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const AdminFailure(AdminFailureKind.notSignedIn);
    }
    return uid;
  }

  Future<void> _run(Future<Object?> write) async {
    try {
      await write.timeout(_writeTimeout);
    } on TimeoutException {
      // The write is still queued locally and will reach the server when the
      // connection returns; the copy shown to the admin says exactly that
      // rather than claiming the edit was lost.
      throw const AdminFailure(AdminFailureKind.offline);
    } on FirebaseException catch (e) {
      throw AdminFailure(_kindOf(e.code), code: e.code);
    }
  }

  static AdminFailureKind _kindOf(String code) => switch (code) {
    'permission-denied' => AdminFailureKind.permissionDenied,
    'unavailable' || 'deadline-exceeded' => AdminFailureKind.offline,
    'unauthenticated' => AdminFailureKind.notSignedIn,
    _ => AdminFailureKind.unknown,
  };

  static int _intOf(Object? value, int fallback) =>
      value is int ? value : (value is num ? value.toInt() : fallback);
}

// ── providers ──────────────────────────────────────────────────────────────

/// Null when no Firebase app exists, so both screens render their designed
/// unavailable state instead of throwing while they are being constructed.
final videoRepositoryProvider = Provider<VideoRepository?>((ref) {
  try {
    Firebase.app(); // throws when initializeApp never ran
  } catch (_) {
    return null;
  }
  return VideoRepository();
});

/// Riverpod 3 retries a failing provider ten times with backoff and reports
/// `AsyncLoading` throughout — which would hide the designed error state
/// behind about thirty seconds of skeleton rows. The failure is surfaced at
/// once with an explicit Try again instead.
Duration? _noAutoRetry(int retryCount, Object error) => null;

Future<VideoListState> _fetch(Ref ref, {required bool includeDrafts}) {
  final repo = ref.watch(videoRepositoryProvider);
  if (repo == null) {
    return Future.error(
      const AdminFailure(AdminFailureKind.backendUnavailable),
    );
  }
  return repo.fetchVideos(includeDrafts: includeDrafts);
}

/// `VID` — what a member sees. Published albums only.
///
/// Auto-disposed: leaving the screen drops the result rather than holding a
/// list of thumbnails alive behind the rest of the app.
final communityVideosProvider = FutureProvider.autoDispose<VideoListState>(
  (ref) => _fetch(ref, includeDrafts: false),
  retry: _noAutoRetry,
);

/// The admin list — drafts included, which is the whole point of it.
final adminVideosProvider = FutureProvider.autoDispose<VideoListState>(
  (ref) => _fetch(ref, includeDrafts: true),
  retry: _noAutoRetry,
);
