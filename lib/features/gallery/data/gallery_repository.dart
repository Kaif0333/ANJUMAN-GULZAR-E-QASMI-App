import 'dart:async';
import 'dart:io' show File;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../admin/data/admin_search_tokens.dart';
import '../../admin/data/admin_text.dart';
import '../../admin/data/localized_draft.dart';
import 'gallery_models.dart';
import 'gallery_photo_pipeline.dart';

/// The ONLY place gallery code touches Firebase (contract §6) — for the
/// member grid and for the admin editor alike, because both sides must agree
/// about what a published album is.
///
/// Three properties of the deployed rules drive the whole design:
///
///  1. **`hasAll` / `hasOnly` are evaluated against the RESULTING document.**
///     A create must therefore carry every required key, while an edit may
///     send only what changed: `update()` merges first, and the merged
///     document is what the rules see. That is what lets [addPhoto] bump
///     `itemCount` without restating the title.
///  2. **`updatedAt == request.time`.** Only `FieldValue.serverTimestamp()`
///     satisfies it; a device clock never does and on budget Android is
///     frequently wrong (`04 §1`).
///  3. **`itemCount >= 0`.** A decrement below zero is refused outright, so
///     [deletePhoto] floors it and [recount] exists to repair a counter that
///     drifted because a batch half-failed (`04 §7.4`).
class GalleryRepository {
  GalleryRepository({
    FirebaseFirestore? db,
    FirebaseAuth? auth,
    FirebaseStorage? storage,
  }) : _db = db ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final FirebaseStorage _storage;

  /// `04 §10` — every content document carries one.
  static const schemaVersion = 1;

  /// `04 §7.4` — the collection name is one of the three fixed by the brief.
  /// Do not "tidy" it to `galleryAlbums`.
  static const albums = 'gallery_albums';

  /// A write that has not reached the server by now is reported as not saved.
  /// Firestore's write future never completes while offline, and an admin
  /// staring at a spinner cannot tell a slow network from a lost edit.
  static const _writeTimeout = Duration(seconds: 20);

  /// The transfer is the slow half of an upload but not the whole of it, so
  /// the progress bar treats preparation as the first fifth. Without this the
  /// row sits at zero through a five-second resize and then leaps.
  static const _prepareShare = 0.2;

  CollectionReference<Map<String, dynamic>> get _albums =>
      _db.collection(albums);

  CollectionReference<Map<String, dynamic>> _items(String albumId) =>
      _albums.doc(albumId).collection('items');

  // ── member reads ─────────────────────────────────────────────────────────

  /// FR-545 — `status == 'published'` ordered by `createdAt` descending, 24
  /// per page. The `status + createdAt` composite index for this query is
  /// already declared in `04 §9`.
  ///
  /// Empty albums are **not** filtered here: FR-180 is a display rule and
  /// hiding them in the repository would make the admin preview lie.
  Stream<GalleryListState<GalleryAlbum>> watchPublishedAlbums({
    int limit = 24,
  }) => _watch(
    _albums
        .where('status', isEqualTo: GalleryStatus.published.key)
        .orderBy('createdAt', descending: true)
        .limit(limit),
    _albumFrom,
    limit,
  );

  /// Items in the order the committee arranged them (`04 §7.4`, step 10).
  Stream<GalleryListState<GalleryItem>> watchItems(
    String albumId, {
    int limit = 120,
  }) => _watch(_items(albumId).orderBy('sortOrder').limit(limit), (doc) {
    final d = doc.data();
    return GalleryItem(
      id: doc.id,
      kind:
          GalleryItemKind.fromKey(d['type'] as String?) ??
          GalleryItemKind.photo,
      url: d['url'] is String ? d['url'] as String : '',
      thumbUrl: d['thumbUrl'] is String ? d['thumbUrl'] as String : '',
      caption: LocalizedDraft.fromMap(d['caption']),
      sortOrder: _intOf(d['sortOrder'], 1000),
      name: d['name'] is String ? d['name'] as String : '',
    );
  }, limit);

  // ── admin reads ──────────────────────────────────────────────────────────

  /// Every album, draft included. Admins see what members cannot; the rules
  /// allow this read only for `t3()`.
  Stream<GalleryListState<GalleryAlbum>> watchAllAlbums({int limit = 25}) =>
      _watch(
        _albums.orderBy('createdAt', descending: true).limit(limit),
        _albumFrom,
        limit,
      );

  Stream<GalleryListState<T>> _watch<T>(
    Query<Map<String, dynamic>> query,
    T Function(QueryDocumentSnapshot<Map<String, dynamic>>) map,
    int limit,
  ) => query
      .snapshots(
        // includeMetadataChanges is LOAD-BEARING, not a tuning flag. The
        // offline state is read from `isFromCache`, and a plain snapshots()
        // stream does NOT re-emit when only metadata changes. So the first
        // snapshot arrives from cache with isFromCache true, the server
        // answers a moment later, the document set is identical — and the
        // listener stays silent. Every admin write control then stays
        // disabled behind "you are offline" for the whole session, on a
        // perfect connection.
        includeMetadataChanges: true,
      )
      .map(
        (snap) => GalleryListState<T>(
          items: snap.docs.map(map).toList(),
          // `isFromCache` is the honest offline signal: it says whether THIS query
          // reached the server, which is what a write is about to need.
          fromCache: snap.metadata.isFromCache,
          hasMore: snap.docs.length >= limit,
        ),
      );

  GalleryAlbum _albumFrom(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    return GalleryAlbum(
      id: doc.id,
      title: LocalizedDraft.fromMap(d['title']),
      coverUrl: d['coverUrl'] is String ? d['coverUrl'] as String : '',
      itemCount: _intOf(d['itemCount'], 0),
      photoCount: _intOf(d['photoCount'], 0),
      documentCount: _intOf(d['documentCount'], 0),
      eventId: d['eventId'] is String ? d['eventId'] as String : null,
      status: GalleryStatus.fromKey(d['status'] as String?),
      createdAt: _dateOf(d['createdAt']),
    );
  }

  // ── album writes ─────────────────────────────────────────────────────────

  /// Creates or updates one album. Returns its id, so a freshly created album
  /// can be opened for photographs without a round trip through the list.
  Future<String> saveAlbum(GalleryAlbum album) async {
    final uid = _requireUid();
    final problems = album.validate();
    if (problems.isNotEmpty) {
      throw GalleryFailure(GalleryFailureKind.invalidDraft, problems: problems);
    }

    final payload = <String, Object?>{
      'title': album.title.toMap(),
      'status': album.status.key,
      // FR-392: an album has no free text but its title, so that is the whole
      // token source (`04 §7.4`).
      'searchTokens': AdminSearchTokens.build([album.title.values]),
      'missingLocales': AdminLocale.values
          .where((l) => !album.title.has(l))
          .map((l) => l.key)
          .toList(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
      'schemaVersion': schemaVersion,
    };

    // `coverUrl` is written on EVERY album write, empty string included.
    //
    // Rules quirk, deliberately mirrored — the same one `04 §7.5` has for
    // `committee.photoUrl`. The deployed rule validates
    // `opt(d().coverUrl, 800)` with **no `has()` guard**, unlike `eventId`
    // beside it. Reading an absent key in a rules expression is an evaluation
    // error that fails the whole condition, so omitting the key — which is
    // what `04 §7.4` reads as its default — would make every album create
    // come back as a bare `permission-denied`. The reader treats empty as
    // absent, exactly as the committee reader does.
    // On CREATE only. The rules' unguarded `opt(d().coverUrl, 800)` reads the
    // MERGED document on update, so the stored cover already satisfies it —
    // and writing the editor's stale copy here wiped a cover that addPhoto
    // had set moments earlier (review finding, 2026-08-23).
    if (album.isNew) payload['coverUrl'] = AdminText.line(album.coverUrl);

    if (album.isNew) {
      // `itemCount` starts at 0 and is never rewritten wholesale afterwards —
      // every later change is an increment inside the item's own batch.
      payload['itemCount'] = 0;
      payload['photoCount'] = 0;
      payload['documentCount'] = 0;
      payload['createdAt'] = FieldValue.serverTimestamp();
      final ref = _albums.doc();
      await _run(ref.set(payload));
      return ref.id;
    }
    final id = album.id!;
    await _run(_albums.doc(id).update(payload));
    return id;
  }

  /// **FR-327** — an album is deleted only when it is empty, so a delete can
  /// never orphan the Storage objects of the photographs inside it.
  Future<void> deleteAlbum(String id) async {
    _requireUid();
    final remaining = await _run(_items(id).limit(1).get());
    if (remaining != null && remaining.docs.isNotEmpty) {
      throw const GalleryFailure(GalleryFailureKind.albumNotEmpty);
    }
    await _run(_albums.doc(id).delete());
  }

  /// Repairs a counter that drifted because a batch half-failed (`04 §7.4`).
  /// A `count()` aggregation, so it costs one read rather than one per item.
  Future<int> recount(String albumId) async {
    final uid = _requireUid();
    final snap = await _run(_items(albumId).count().get());
    final count = snap?.count ?? 0;
    await _run(
      _albums.doc(albumId).update({
        'itemCount': count,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': uid,
      }),
    );
    return count;
  }

  // ── item writes ──────────────────────────────────────────────────────────

  /// Mints the document id for a photograph **before** anything is written.
  ///
  /// The id is the Storage object name (`02 §6.8`), and a Firestore auto-ID is
  /// twenty characters of `[A-Za-z0-9]`, which satisfies `safeName()` in
  /// `storage.rules` by construction. Minting it up front is also what lets a
  /// failed upload be retried against the same object instead of leaving a
  /// second copy behind.
  String newItemId(String albumId) => _items(albumId).doc().id;

  /// Uploads one photograph and commits its item document.
  ///
  /// **Storage first, Firestore second, deliberately** (AC-ADG-3): a
  /// cancelled or failed upload must leave neither a document nor an object,
  /// and the only order that can guarantee it is to write the bytes first and
  /// clean them up if the document never lands. The reverse order would leave
  /// a member-visible tile pointing at nothing.
  ///
  /// [onProgress] receives 0…1 across preparation and transfer together.
  ///
  /// [asCover] — ADR-0021 D3: an album is now published in the same motion
  /// that uploads its first photographs, so nobody is left to choose a cover
  /// before members see the card. The editor passes true for the first
  /// photograph into an album that has no cover, and the cover lands in the
  /// same batch as the item it points at.
  Future<void> addPhoto({
    required String albumId,
    required String itemId,
    required String sourcePath,
    required int sortOrder,
    bool asCover = false,
    void Function(double fraction)? onProgress,
    Future<Uint8List> Function(String path)? readFile,
  }) async {
    final uid = _requireUid();

    onProgress?.call(0);
    final PreparedPhoto prepared;
    try {
      final bytes = await (readFile ?? _readFile)(sourcePath);
      prepared = await GalleryPhotoPipeline.prepare(bytes);
    } on PhotoPreparationException {
      rethrow;
    } catch (_) {
      throw const PhotoPreparationException(GalleryUploadError.unreadable);
    }
    onProgress?.call(_prepareShare);

    final fullRef = _storage.ref(
      'gallery/$albumId/${GalleryPhotoPipeline.objectName(itemId)}',
    );
    final thumbRef = _storage.ref(
      'gallery/$albumId/${GalleryPhotoPipeline.thumbObjectName(itemId)}',
    );
    // Only ever `image/jpeg`: the pipeline re-encodes everything, so this is
    // a fact about the bytes rather than a guess about the picker.
    final metadata = SettableMetadata(
      contentType: GalleryPhotoPipeline.contentType,
    );

    try {
      final thumbUrl = await _upload(thumbRef, prepared.thumb, metadata);
      // The full image is the long transfer, so it owns the visible part of
      // the bar; the thumbnail is a rounding error beside it.
      final fullUrl = await _upload(
        fullRef,
        prepared.full,
        metadata,
        onProgress: (fraction) =>
            onProgress?.call(_prepareShare + (1 - _prepareShare) * fraction),
      );

      // One batch: the item and the counter move together or not at all
      // (`04 §7.4` — one writer, no triggers).
      final album = <String, Object?>{
        'itemCount': FieldValue.increment(1),
        'photoCount': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': uid,
      };
      // The 480 px derivative: a cover renders at card size, and docs/04 §7.4
      // caps it at 800 px. The full image would be decoded for every card.
      if (asCover) album['coverUrl'] = thumbUrl;
      final batch = _db.batch()
        ..set(_items(albumId).doc(itemId), <String, Object?>{
          'type': GalleryItemKind.photo.key,
          'url': fullUrl,
          'thumbUrl': thumbUrl,
          'sortOrder': sortOrder,
        })
        ..update(_albums.doc(albumId), album);
      await _run(batch.commit());
      onProgress?.call(1);
    } catch (_) {
      // The document never landed, so the objects are unreferenced. Removing
      // them here is what makes AC-ADG-3 true.
      await _deleteObjectQuietly(fullRef);
      await _deleteObjectQuietly(thumbRef);
      rethrow;
    }
  }

  /// Uploads one PDF and commits its `document` item (ADR-0021 D4).
  ///
  /// The same order and the same cleanup as [addPhoto]: bytes first, then
  /// the item and the counter in one batch, and the object removed if the
  /// batch never lands. Only `itemCount` moves — `photoCount` counts
  /// photographs alone, and the rules hold `photoCount <= itemCount`.
  ///
  /// The content type is a constant, not a guess about the picker: the
  /// picker is restricted to `.pdf` and `storage.rules` accepts nothing but
  /// `application/pdf` on this path. Size is checked here as well as in the
  /// editor, because a 20 MB refusal from Storage arrives as a bare
  /// `unauthorized` naming nothing.
  Future<void> addDocument({
    required String albumId,
    required String itemId,
    required String sourcePath,
    required String name,
    required int sortOrder,
    void Function(double fraction)? onProgress,
    Future<Uint8List> Function(String path)? readFile,
  }) async {
    final uid = _requireUid();
    final displayName = AdminText.line(name);
    if (displayName.isEmpty || displayName.length > GalleryItem.nameMaxChars) {
      throw const GalleryFailure(
        GalleryFailureKind.invalidDraft,
        problems: {GalleryProblem.tooLong},
      );
    }

    onProgress?.call(0);
    final Uint8List bytes;
    try {
      bytes = await (readFile ?? _readFile)(sourcePath);
    } catch (_) {
      throw const PhotoPreparationException(GalleryUploadError.unreadable);
    }
    if (bytes.isEmpty) {
      throw const PhotoPreparationException(GalleryUploadError.unreadable);
    }
    // The bytes must BE a PDF: the contentType is declared by this client,
    // and the storage rule trusts it. `%PDF-` is the format's mandatory
    // first line; anything else is refused before a byte leaves the phone.
    if (bytes.lengthInBytes < 5 ||
        String.fromCharCodes(bytes.sublist(0, 5)) != '%PDF-') {
      throw const PhotoPreparationException(GalleryUploadError.unreadable);
    }
    if (bytes.lengthInBytes >= documentMaxBytes) {
      throw const PhotoPreparationException(GalleryUploadError.tooLarge);
    }

    final ref = _storage.ref('gallery/$albumId/${documentObjectName(itemId)}');
    try {
      final url = await _upload(
        ref,
        bytes,
        SettableMetadata(contentType: documentContentType),
        onProgress: onProgress,
      );
      final batch = _db.batch()
        ..set(_items(albumId).doc(itemId), <String, Object?>{
          'type': GalleryItemKind.document.key,
          'url': url,
          'name': displayName,
          'sortOrder': sortOrder,
        })
        ..update(_albums.doc(albumId), <String, Object?>{
          'itemCount': FieldValue.increment(1),
          'documentCount': FieldValue.increment(1),
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': uid,
        });
      await _run(batch.commit());
      onProgress?.call(1);
    } catch (_) {
      await _deleteObjectQuietly(ref);
      rethrow;
    }
  }

  /// ADR-0021 D4 — the Storage cap for a document, mirrored from
  /// `storage.rules` `isDocument(20 * 1024 * 1024)`.
  static const documentMaxBytes = 20 * 1024 * 1024;

  /// The one content type `storage.rules` accepts for a document.
  static const documentContentType = 'application/pdf';

  /// `gallery/{albumId}/{itemId}.pdf` — a Firestore auto-ID plus the
  /// extension satisfies `safeName()` by construction, exactly as the
  /// photograph derivatives do.
  static String documentObjectName(String itemId) => '$itemId.pdf';

  /// Renames a document. `update()`, so `type`, `url` and `sortOrder`
  /// survive untouched.
  Future<void> renameDocument({
    required String albumId,
    required GalleryItem item,
    required String name,
  }) async {
    _requireUid();
    final displayName = AdminText.line(name);
    if (displayName.isEmpty || displayName.length > GalleryItem.nameMaxChars) {
      throw const GalleryFailure(
        GalleryFailureKind.invalidDraft,
        problems: {GalleryProblem.tooLong},
      );
    }
    await _run(
      _items(
        albumId,
      ).doc(item.id).update(<String, Object?>{'name': displayName}),
    );
  }

  /// **FR-327** — the object and the document go together, and `itemCount`
  /// comes down in the same batch.
  ///
  /// Firestore first, Storage second — the opposite order from an upload, and
  /// for the same reason. A leftover object is invisible and costs a fraction
  /// of a paisa; a document pointing at a deleted object is a broken tile in
  /// front of the whole community.
  ///
  /// A `document` decrements `itemCount` only — it was never counted in
  /// `photoCount` — and removes the single PDF object.
  Future<void> deleteItem({
    required String albumId,
    required GalleryItem item,
    required int knownItemCount,
    required bool wasCover,
  }) async {
    final uid = _requireUid();

    final album = <String, Object?>{
      // Floored: the rules refuse `itemCount < 0` outright, so a counter that
      // already drifted to zero must not be pushed below it. `recount()`
      // repairs the drift itself.
      'itemCount': knownItemCount > 0 ? FieldValue.increment(-1) : 0,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
    };
    if (item.isDocument) {
      album['documentCount'] = knownItemCount > 0
          ? FieldValue.increment(-1)
          : 0;
    } else {
      album['photoCount'] = knownItemCount > 0 ? FieldValue.increment(-1) : 0;
    }
    // A cover pointing at a deleted photograph would paint the broken tile on
    // the member grid, so it is cleared in the same batch. Cleared to `''`
    // and not deleted — see [saveAlbum] on the unguarded `opt()`.
    if (wasCover) album['coverUrl'] = '';

    final batch = _db.batch()
      ..delete(_items(albumId).doc(item.id))
      ..update(_albums.doc(albumId), album);
    await _run(batch.commit());

    if (item.isDocument) {
      await _deleteObjectQuietly(
        _storage.ref('gallery/$albumId/${documentObjectName(item.id)}'),
      );
      return;
    }
    await _deleteObjectQuietly(
      _storage.ref(
        'gallery/$albumId/${GalleryPhotoPipeline.objectName(item.id)}',
      ),
    );
    await _deleteObjectQuietly(
      _storage.ref(
        'gallery/$albumId/${GalleryPhotoPipeline.thumbObjectName(item.id)}',
      ),
    );
  }

  /// Caption edit. `update()`, not `set()`: the rules validate the merged
  /// document, so `type`, `url` and `thumbUrl` survive without this file
  /// having to restate — and therefore risk rewriting — them.
  Future<void> saveCaption({
    required String albumId,
    required GalleryItem item,
    required LocalizedDraft caption,
  }) async {
    _requireUid();
    if (caption.longest > GalleryItem.captionMaxChars) {
      throw const GalleryFailure(
        GalleryFailureKind.invalidDraft,
        problems: {GalleryProblem.tooLong},
      );
    }
    await _run(
      _items(albumId).doc(item.id).update(<String, Object?>{
        // An empty `{}` fails the `i18n()` rule, which requires at least one
        // locale key — so clearing a caption removes the field.
        'caption': caption.isEmpty ? FieldValue.delete() : caption.toMap(),
      }),
    );
  }

  /// **AC-ADG-4** — every affected item's `sortOrder` is persisted in ONE
  /// batch, so a half-applied reorder cannot exist.
  ///
  /// The whole visible order is rewritten rather than the moved item alone:
  /// re-deriving from index × 10 also repairs any collision an earlier
  /// half-failure left behind.
  Future<void> saveOrder({
    required String albumId,
    required List<GalleryItem> ordered,
  }) async {
    _requireUid();
    final batch = _db.batch();
    var wrote = 0;
    for (var i = 0; i < ordered.length; i++) {
      final want = (i + 1) * GalleryItem.sortStep;
      if (ordered[i].sortOrder == want) continue;
      batch.update(_items(albumId).doc(ordered[i].id), <String, Object?>{
        'sortOrder': want,
      });
      wrote++;
    }
    if (wrote == 0) return;
    await _run(batch.commit());
  }

  /// Points `coverUrl` at one of the album's own photographs. Passing an
  /// empty string clears it.
  Future<void> setCover({required String albumId, required String url}) async {
    final uid = _requireUid();
    await _run(
      _albums.doc(albumId).update(<String, Object?>{
        // `''` clears it, never `FieldValue.delete()` — see [saveAlbum] on
        // the unguarded `opt()` in the deployed rule.
        'coverUrl': url,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': uid,
      }),
    );
  }

  // ── plumbing ─────────────────────────────────────────────────────────────

  static Future<Uint8List> _readFile(String path) => File(path).readAsBytes();

  Future<String> _upload(
    Reference ref,
    Uint8List bytes,
    SettableMetadata metadata, {
    void Function(double fraction)? onProgress,
  }) async {
    final task = ref.putData(bytes, metadata);
    StreamSubscription<TaskSnapshot>? sub;
    if (onProgress != null) {
      sub = task.snapshotEvents.listen((snap) {
        final total = snap.totalBytes;
        if (total > 0) {
          onProgress((snap.bytesTransferred / total).clamp(0.0, 1.0));
        }
      }, onError: (_) {});
    }
    try {
      await task;
      return await ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw PhotoPreparationException(switch (e.code) {
        'unauthorized' => GalleryUploadError.refused,
        'canceled' => GalleryUploadError.cancelled,
        'retry-limit-exceeded' => GalleryUploadError.offline,
        _ => GalleryUploadError.unknown,
      });
    } finally {
      await sub?.cancel();
    }
  }

  /// A missing object is the state we wanted; anything else is logged by the
  /// SDK and deliberately not surfaced — the admin already has the outcome
  /// that matters, and a second failure message about cleanup would only
  /// confuse it.
  Future<void> _deleteObjectQuietly(Reference ref) async {
    try {
      await ref.delete().timeout(_writeTimeout);
    } catch (_) {
      // Intentionally swallowed. See above.
    }
  }

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const GalleryFailure(GalleryFailureKind.notSignedIn);
    }
    return uid;
  }

  Future<T?> _run<T>(Future<T> write) async {
    try {
      return await write.timeout(_writeTimeout);
    } on TimeoutException {
      // The write is still queued locally and will reach the server when the
      // connection returns; the copy shown to the admin says exactly that
      // rather than claiming the edit was lost.
      throw const GalleryFailure(GalleryFailureKind.offline);
    } on FirebaseException catch (e) {
      throw GalleryFailure(switch (e.code) {
        'permission-denied' => GalleryFailureKind.permissionDenied,
        'unavailable' || 'deadline-exceeded' => GalleryFailureKind.offline,
        'unauthenticated' => GalleryFailureKind.notSignedIn,
        _ => GalleryFailureKind.unknown,
      }, code: e.code);
    }
  }

  static DateTime? _dateOf(Object? value) =>
      value is Timestamp ? value.toDate() : null;

  static int _intOf(Object? value, int fallback) =>
      value is int ? value : (value is num ? value.toInt() : fallback);
}

// ── providers ──────────────────────────────────────────────────────────────

/// Null when no Firebase app exists, so every gallery surface can render its
/// designed unavailable state instead of throwing while it is constructed.
final galleryRepositoryProvider = Provider<GalleryRepository?>((ref) {
  try {
    Firebase.app(); // throws when initializeApp never ran
  } catch (_) {
    return null;
  }
  return GalleryRepository();
});

/// Riverpod 3 retries a failing provider ten times with backoff and reports
/// `AsyncLoading` throughout — which would hide every designed error state
/// behind roughly thirty seconds of skeleton tiles. The Firestore SDK already
/// reconnects its own listeners, so the retry buys nothing and costs the
/// truth.
Duration? _noAutoRetry(int retryCount, Object error) => null;

Stream<T> _unavailable<T>() => Stream<T>.error(
  const GalleryFailure(GalleryFailureKind.backendUnavailable),
);

/// A growing page window, shared by both sides of the feature.
class GalleryPageLimit extends Notifier<int> {
  GalleryPageLimit(this._page);

  final int _page;

  @override
  int build() => _page;

  void showMore() => state = state + _page;
}

/// FR-545 — 24 albums per page on the member grid.
final memberAlbumLimitProvider = NotifierProvider<GalleryPageLimit, int>(
  () => GalleryPageLimit(24),
);

/// FR-278 — 25 per page in the portal.
final adminAlbumLimitProvider = NotifierProvider<GalleryPageLimit, int>(
  () => GalleryPageLimit(25),
);

/// The member album grid. Auto-disposed, so leaving the tab closes the
/// Firestore listener rather than billing for it in the background.
final publishedAlbumsProvider =
    StreamProvider.autoDispose<GalleryListState<GalleryAlbum>>((ref) {
      final repo = ref.watch(galleryRepositoryProvider);
      if (repo == null) return _unavailable();
      return repo.watchPublishedAlbums(
        limit: ref.watch(memberAlbumLimitProvider),
      );
    }, retry: _noAutoRetry);

/// Every album including drafts — admin only; the rules refuse this read to
/// anybody else.
final adminAlbumsProvider =
    StreamProvider.autoDispose<GalleryListState<GalleryAlbum>>((ref) {
      final repo = ref.watch(galleryRepositoryProvider);
      if (repo == null) return _unavailable();
      return repo.watchAllAlbums(limit: ref.watch(adminAlbumLimitProvider));
    }, retry: _noAutoRetry);

/// One album's items, keyed by album id. Used by the member drill-down and by
/// the editor, which is what keeps the two in step while photographs upload.
final albumItemsProvider = StreamProvider.autoDispose
    .family<GalleryListState<GalleryItem>, String>((ref, albumId) {
      final repo = ref.watch(galleryRepositoryProvider);
      if (repo == null) return _unavailable();
      return repo.watchItems(albumId);
    }, retry: _noAutoRetry);
