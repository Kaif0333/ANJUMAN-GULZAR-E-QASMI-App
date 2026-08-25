import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gallery/data/gallery_models.dart';
import '../../gallery/data/gallery_photo_pipeline.dart';
import 'admin_models.dart';
import 'admin_search_tokens.dart';
import 'admin_text.dart';
import 'admin_time.dart';
import 'localized_draft.dart';

/// The ONLY place the admin CMS touches Firestore (contract §6).
///
/// Every map this file builds is written against `firestore.rules` — the
/// deployed contract — key for key. Three properties of those rules drive the
/// whole design and are worth stating once:
///
///  1. **`hasAll` / `hasOnly` are evaluated against the resulting document,
///     not the payload.** So a create must carry every required key, while an
///     edit may send only what changed: `update()` merges first, and the merged
///     document is what the rules see. That is why edits use `update()` — it
///     preserves `imageUrl`, `geo` and `createdAt` without this file having to
///     model them.
///  2. **`updatedAt == request.time`.** Only `FieldValue.serverTimestamp()`
///     satisfies it. A device clock is never acceptable and on budget Android
///     is frequently wrong (`04 §1`).
///  3. **An unguarded `opt()` makes a key mandatory.** Reading an absent key
///     in a rules expression is an evaluation error that fails the whole
///     condition, so `committee.photoUrl` — validated without a `has()` guard
///     — must be present on every committee write even when there is no
///     photograph. See [_committeePayload].
///
/// A write that violates any of this comes back as a bare `permission-denied`
/// naming no field, which is why [saveMajlis], [saveAnnouncement] and
/// [saveCommitteeMember] re-run the draft's own validation first.
class AdminContentRepository {
  AdminContentRepository({
    FirebaseFirestore? db,
    FirebaseAuth? auth,
    FirebaseStorage? storage,
  }) : _db = db ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _storageOverride = storage;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// Resolved on first use rather than in the initialiser: only the event
  /// image touches Storage, and a host with no Firebase app must still be
  /// able to construct this repository for everything else.
  final FirebaseStorage? _storageOverride;
  FirebaseStorage get _storage => _storageOverride ?? FirebaseStorage.instance;

  /// `04 §10` — every content document carries one.
  static const schemaVersion = 1;

  /// A write that has not reached the server by now is reported as not saved.
  /// Firestore's write future does not complete while offline, and an admin
  /// staring at a spinner cannot tell a slow network from a lost edit.
  static const _writeTimeout = Duration(seconds: 20);

  // ── reads ────────────────────────────────────────────────────────────────

  /// Majalis, newest first. Admins see every status; members never see a
  /// draft (rules).
  Stream<AdminListState<MajlisDraft>> watchMajalis({int limit = 25}) => _watch(
    _db.collection('events').orderBy('startAt', descending: true).limit(limit),
    _majlisFrom,
    limit,
  );

  Stream<AdminListState<AnnouncementDraft>> watchAnnouncements({
    int limit = 25,
  }) => _watch(
    _db
        .collection('announcements')
        .orderBy('createdAt', descending: true)
        .limit(limit),
    _announcementFrom,
    limit,
  );

  /// Protocol order, not alphabetical (`04 §7.5`).
  Stream<AdminListState<CommitteeDraft>> watchCommittee({int limit = 50}) =>
      _watch(
        _db.collection('committee').orderBy('sortOrder').limit(limit),
        _committeeFrom,
        limit,
      );

  Stream<AdminListState<T>> _watch<T>(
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
        (snap) => AdminListState<T>(
          items: snap.docs.map(map).toList(),
          // `isFromCache` is the honest offline signal: it says whether THIS query
          // reached the server, which is what a write is about to need.
          fromCache: snap.metadata.isFromCache,
          hasMore: snap.docs.length >= limit,
        ),
      );

  // ── majalis ──────────────────────────────────────────────────────────────

  /// Returns the document id — the Firestore auto-ID on a create — because
  /// the event image is stored under `events/{eventId}/` and a photograph
  /// chosen before the first save needs that id to be uploaded at all.
  Future<String> saveMajlis(MajlisDraft draft) async {
    final uid = _requireUid();
    _requireValid(draft.validate());

    final tokens = AdminSearchTokens.build([
      draft.title.values, // FR-392: title{3}, speaker{3}, venueName{3}, label
      draft.speaker.values,
      draft.venueName.values,
      draft.hijriLabel.values,
    ]);
    final missing = _missingLocales([draft.title, draft.venueName]);

    final hijri = <String, Object?>{
      'y': draft.hijriYear,
      'm': draft.hijriMonth,
      'd': draft.hijriDay,
      // `admin` means the committee entered it, and the member UI renders it
      // plainly. `calculated` would have to be marked approximate everywhere
      // (`04 §6.3`) — and Hijri dates in India follow local moon sighting, not
      // calculation, so the committee is the only authority the app has.
      'source': 'admin',
      if (draft.hijriLabel.isNotEmpty) 'label': draft.hijriLabel.toMap(),
    };

    final payload = <String, Object?>{
      'title': draft.title.toMap(),
      'venueName': draft.venueName.toMap(),
      'startAt': Timestamp.fromDate(draft.startInstant),
      'endAt': Timestamp.fromDate(draft.endInstant),
      'tzId': AdminTime.venueZoneId,
      'localDayKey': draft.localDayKey,
      'crossesMidnight': draft.crossesMidnight,
      'hijri': hijri,
      'status': draft.status.key,
      'notifyOnPublish': draft.notifyOnPublish,
      'searchTokens': tokens,
      'missingLocales': missing,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
      'schemaVersion': schemaVersion,
    };

    // Optional localised fields: written when they carry text, DELETED when
    // the admin clears them. An empty `{}` would fail the `i18n()` rule, which
    // requires at least one locale key.
    _putOrDelete(
      payload,
      'description',
      draft.description.isNotEmpty
          ? draft.description.toMap(multiline: true)
          : null,
      isCreate: draft.isNew,
    );
    _putOrDelete(
      payload,
      'speaker',
      draft.speaker.isNotEmpty ? draft.speaker.toMap() : null,
      isCreate: draft.isNew,
    );
    final mapUrl = AdminText.line(draft.mapUrl);
    _putOrDelete(
      payload,
      'mapUrl',
      mapUrl.isEmpty ? null : mapUrl,
      isCreate: draft.isNew,
    );
    // The venue / cover photograph (ADR-0021 D11). The draft carries the
    // URL the document already holds, so a plain save preserves it and a
    // cleared one removes it — same shape as every optional field here.
    final imageUrl = draft.imageUrl?.trim();
    _putOrDelete(
      payload,
      'imageUrl',
      imageUrl == null || imageUrl.isEmpty ? null : imageUrl,
      isCreate: draft.isNew,
    );

    if (draft.isNew) {
      payload['createdAt'] = FieldValue.serverTimestamp();
      // Meaningful null: the reminder scheduler selects on `== null`, which
      // matches an explicit null and not a missing field (`04 §6`).
      payload['reminderSentAt'] = null;
      final ref = _db.collection('events').doc();
      await _run(ref.set(payload));
      return ref.id;
    }
    // Moving the start re-arms the 24 h reminder (EC-067) — the one client
    // write that field permits.
    if (draft.reminderNeedsRearm) payload['reminderSentAt'] = null;
    final id = draft.id!;
    await _run(_db.collection('events').doc(id).update(payload));
    return id;
  }

  /// FR-233's order, applied to the event image: upload the new object,
  /// write `imageUrl`, **then** delete the old one. A failure anywhere leaves
  /// at most one orphaned object and never an event pointing at a file that
  /// no longer exists.
  ///
  /// The object lives at `events/{eventId}/cover_{millis}.jpg`: the id is a
  /// Firestore auto-ID and the name is ASCII by construction, which is what
  /// `safeName` in `storage.rules` demands. The bytes are the pipeline's
  /// full derivative — 1920 px long edge, JPEG, at most 2 MB against the
  /// rule's 8 MB — so the detail hero has enough picture and the list tile
  /// decodes it down at display size.
  Future<String> setMajlisImage(
    String eventId,
    String sourcePath, {
    Future<Uint8List> Function(String path)? readFile,
    DateTime Function()? now,
  }) async {
    final uid = _requireUid();
    final previous = await _currentImageUrl(eventId);

    final Uint8List bytes;
    final Uint8List thumb;
    try {
      final source = await (readFile ?? _readFile)(sourcePath);
      final prepared = await GalleryPhotoPipeline.prepare(source);
      bytes = prepared.full;
      // The 480 px derivative is what every 80 dp card decodes (FR-181).
      thumb = prepared.thumb;
    } on PhotoPreparationException catch (e) {
      throw AdminImageFailure(switch (e.reason) {
        GalleryUploadError.tooLarge => AdminImageError.tooLarge,
        _ => AdminImageError.unreadable,
      });
    } catch (_) {
      throw const AdminImageFailure(AdminImageError.unreadable);
    }
    if (bytes.lengthInBytes >= _imageMaxBytes) {
      throw const AdminImageFailure(AdminImageError.tooLarge);
    }

    final stamp = (now ?? DateTime.now).call().millisecondsSinceEpoch;
    final ref = _storage.ref('events/$eventId/cover_$stamp.jpg');
    final thumbRef = _storage.ref('events/$eventId/cover_${stamp}_480.jpg');
    final String url;
    final String thumbUrl;
    try {
      await thumbRef.putData(
        thumb,
        SettableMetadata(contentType: GalleryPhotoPipeline.contentType),
      );
      thumbUrl = await thumbRef.getDownloadURL();
      await ref.putData(
        bytes,
        SettableMetadata(contentType: GalleryPhotoPipeline.contentType),
      );
      url = await ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw AdminImageFailure(switch (e.code) {
        'unauthorized' => AdminImageError.refused,
        'retry-limit-exceeded' => AdminImageError.offline,
        _ => AdminImageError.unknown,
      }, code: e.code);
    }

    try {
      await _run(
        _db.collection('events').doc(eventId).update(<String, Object?>{
          'imageUrl': url,
          'thumbUrl': thumbUrl,
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': uid,
        }),
      );
    } catch (_) {
      // The document never took the new URL, so the object is unreferenced.
      await _deleteQuietly(ref);
      rethrow;
    }
    await _deleteUrlQuietly(previous);
    return url;
  }

  /// Removes the key (the rules list `imageUrl` in `hasOnly`, never in
  /// `hasAll`) and only then the object, in the same order as above.
  Future<void> removeMajlisImage(String eventId) async {
    final uid = _requireUid();
    final previous = await _currentImageUrl(eventId);
    await _run(
      _db.collection('events').doc(eventId).update(<String, Object?>{
        'imageUrl': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': uid,
      }),
    );
    await _deleteUrlQuietly(previous);
  }

  /// The Storage rule refuses at 8 MB; the pipeline never produces more than
  /// 2 MB, so this guards a future change to the pipeline, not a case an
  /// admin can hit.
  static const _imageMaxBytes = 8 * 1024 * 1024;

  Future<String?> _currentImageUrl(String eventId) async {
    try {
      final snap = await _db.collection('events').doc(eventId).get();
      final v = snap.data()?['imageUrl'];
      return v is String && v.isNotEmpty ? v : null;
    } catch (_) {
      // Not knowing the old URL costs one orphaned object, which is a far
      // better outcome than refusing to let the committee change a picture.
      return null;
    }
  }

  Future<void> _deleteUrlQuietly(String? url) async {
    if (url == null || url.isEmpty) return;
    try {
      await _deleteQuietly(_storage.refFromURL(url));
    } catch (_) {
      // A URL from an older shape, or from another bucket. Nothing to do.
    }
  }

  Future<void> _deleteQuietly(Reference ref) async {
    try {
      await ref.delete();
    } catch (_) {
      // Already gone is the state we wanted; anything else is an orphan the
      // committee must never hear about.
    }
  }

  static Future<Uint8List> _readFile(String path) => File(path).readAsBytes();

  Future<void> deleteMajlis(String id) async {
    _requireUid();
    await _run(_db.collection('events').doc(id).delete());
  }

  MajlisDraft _majlisFrom(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    final hijri = d['hijri'];
    final hijriMap = hijri is Map ? hijri : const <String, Object?>{};
    final start = _dateOf(d['startAt']);
    final end = _dateOf(d['endAt']);
    return MajlisDraft(
      id: doc.id,
      title: LocalizedDraft.fromMap(d['title']),
      description: LocalizedDraft.fromMap(d['description']),
      speaker: LocalizedDraft.fromMap(d['speaker']),
      venueName: LocalizedDraft.fromMap(d['venueName']),
      startWall: start == null ? null : AdminTime.toWallClock(start),
      endWall: end == null ? null : AdminTime.toWallClock(end),
      hijriYear: _intOf(hijriMap['y'], 1447),
      hijriMonth: _intOf(hijriMap['m'], 1),
      hijriDay: _intOf(hijriMap['d'], 1),
      hijriLabel: LocalizedDraft.fromMap(hijriMap['label']),
      mapUrl: d['mapUrl'] is String ? d['mapUrl'] as String : '',
      imageUrl: d['imageUrl'] is String && (d['imageUrl'] as String).isNotEmpty
          ? d['imageUrl'] as String
          : null,
      status: MajlisStatus.fromKey(d['status'] as String?),
      notifyOnPublish: d['notifyOnPublish'] == true,
      createdAt: _dateOf(d['createdAt']),
      reminderSentAt: _dateOf(d['reminderSentAt']),
      storedStartInstant: start,
    );
  }

  // ── announcements ────────────────────────────────────────────────────────

  Future<void> saveAnnouncement(AnnouncementDraft draft) async {
    final uid = _requireUid();
    _requireValid(draft.validate());

    // FR-392: `title{3}` only. A 4000-character body would exhaust the
    // 120-token cap on its own.
    final tokens = AdminSearchTokens.build([draft.title.values]);

    final payload = <String, Object?>{
      'title': draft.title.toMap(),
      'body': draft.body.toMap(multiline: true),
      'priority': draft.priority,
      'status': draft.status.key,
      'notifyOnPublish': draft.notifyOnPublish,
      'searchTokens': tokens,
      'missingLocales': _missingLocales([draft.title, draft.body]),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
      'schemaVersion': schemaVersion,
    };

    // `publishedAt` is written the first time it goes live and never moved
    // afterwards — it is what members sort by (`04 §7.3`).
    final goingLive =
        draft.status == AnnouncementStatus.published &&
        draft.publishedAt == null;
    if (goingLive) payload['publishedAt'] = FieldValue.serverTimestamp();

    if (draft.isNew) {
      payload['createdAt'] = FieldValue.serverTimestamp();
      await _run(_db.collection('announcements').add(payload));
    } else {
      await _run(_db.collection('announcements').doc(draft.id).update(payload));
    }
  }

  Future<void> deleteAnnouncement(String id) async {
    _requireUid();
    await _run(_db.collection('announcements').doc(id).delete());
  }

  AnnouncementDraft _announcementFrom(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data();
    return AnnouncementDraft(
      id: doc.id,
      title: LocalizedDraft.fromMap(d['title']),
      body: LocalizedDraft.fromMap(d['body']),
      priority: _intOf(d['priority'], 0),
      status: AnnouncementStatus.fromKey(d['status'] as String?),
      notifyOnPublish: d['notifyOnPublish'] == true,
      createdAt: _dateOf(d['createdAt']),
      publishedAt: _dateOf(d['publishedAt']),
    );
  }

  // ── committee ────────────────────────────────────────────────────────────

  /// ADR-0021 D1/D2. `sortOrder` is assigned here, never typed: a new entry
  /// takes the clock so it appends after everything already entered, and an
  /// edit keeps the value it was loaded with. `whatsappE164` is never written
  /// and is DELETED on edit, so a document from before D2 loses the number
  /// the first time the committee touches it.
  Future<void> saveCommitteeMember(
    CommitteeDraft draft, {
    DateTime? now,
  }) async {
    final uid = _requireUid();
    _requireValid(draft.validate());

    draft.sortOrder = committeeSortOrderFor(draft, now ?? DateTime.now());
    final payload = _committeePayload(draft, uid);
    if (draft.isNew) {
      await _run(_db.collection('committee').add(payload));
    } else {
      await _run(_db.collection('committee').doc(draft.id).update(payload));
    }
  }

  /// ADR-0021 D1 — the order of entry. Pure, so the rule is testable: a new
  /// entry takes the clock and appends; an edit keeps what it was loaded with.
  static int committeeSortOrderFor(CommitteeDraft draft, DateTime now) =>
      draft.isNew ? now.millisecondsSinceEpoch : draft.sortOrder;

  Future<void> deleteCommitteeMember(String id) async {
    _requireUid();
    await _run(_db.collection('committee').doc(id).delete());
  }

  Map<String, Object?> _committeePayload(CommitteeDraft draft, String uid) {
    final payload = <String, Object?>{
      'name': draft.name.toMap(),
      'designation': draft.designation.toMap(),
      // See the class comment, point 3: the rules validate `photoUrl` without
      // a `has()` guard, so the key is mandatory even when empty.
      'photoUrl': AdminText.line(draft.photoUrl),
      'sortOrder': draft.sortOrder,
      'status': draft.status.key,
      'searchTokens': AdminSearchTokens.build([
        draft.name.values,
        draft.designation.values,
      ]),
      'missingLocales': _missingLocales([draft.name, draft.designation]),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
      'schemaVersion': schemaVersion,
    };
    // NOTE: `committee` documents carry NO `createdAt`. The deployed
    // `hasOnly()` omits it, so writing one is refused outright — see the
    // report note against `04 §7.5`, whose own example document agrees with
    // the rules.
    _putOrDelete(payload, 'phoneE164', draft.phoneE164, isCreate: draft.isNew);
    // ADR-0021 D2 — withdrawn. Never written; removed from an existing
    // document on its next edit. The rules still list the key, so the delete
    // is accepted and nothing else has to change.
    _putOrDelete(payload, 'whatsappE164', null, isCreate: draft.isNew);
    return payload;
  }

  CommitteeDraft _committeeFrom(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data();
    return CommitteeDraft(
      id: doc.id,
      name: LocalizedDraft.fromMap(d['name']),
      designation: LocalizedDraft.fromMap(d['designation']),
      phoneInput: d['phoneE164'] is String ? d['phoneE164'] as String : '',
      photoUrl: d['photoUrl'] is String ? d['photoUrl'] as String : '',
      sortOrder: _intOf(d['sortOrder'], 1000),
      status: CommitteeStatus.fromKey(d['status'] as String?),
    );
  }

  // ── plumbing ─────────────────────────────────────────────────────────────

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const AdminFailure(AdminFailureKind.notSignedIn);
    }
    return uid;
  }

  void _requireValid(Set<DraftProblem> problems) {
    if (problems.isNotEmpty) {
      throw AdminFailure(AdminFailureKind.invalidDraft, problems: problems);
    }
  }

  /// Locale keys for which any **required** localised field is empty
  /// (`04 §6.4`) — the admin "needs translation" queue is one
  /// `array-contains` away because of this field.
  List<String> _missingLocales(List<LocalizedDraft> required) => AdminLocale
      .values
      .where((l) => required.any((field) => !field.has(l)))
      .map((l) => l.key)
      .toList();

  /// Writes [value] when it exists; on an edit, removes the key when it does
  /// not. On a create the key is simply omitted — `FieldValue.delete()` is
  /// illegal in a `set()`.
  void _putOrDelete(
    Map<String, Object?> payload,
    String key,
    Object? value, {
    required bool isCreate,
  }) {
    if (value != null) {
      payload[key] = value;
    } else if (!isCreate) {
      payload[key] = FieldValue.delete();
    }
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
      throw AdminFailure(switch (e.code) {
        'permission-denied' => AdminFailureKind.permissionDenied,
        'unavailable' || 'deadline-exceeded' => AdminFailureKind.offline,
        'unauthenticated' => AdminFailureKind.notSignedIn,
        _ => AdminFailureKind.unknown,
      }, code: e.code);
    }
  }

  static DateTime? _dateOf(Object? value) =>
      value is Timestamp ? value.toDate() : null;

  static int _intOf(Object? value, int fallback) =>
      value is int ? value : (value is num ? value.toInt() : fallback);
}

/// Why an event image could not be set, in terms the editor can turn into a
/// sentence that names the fix. Separate from [AdminFailure] because two of
/// these — an unreadable file, a file too large even after compression — are
/// about the photograph, not about the write.
enum AdminImageError { unreadable, tooLarge, refused, offline, unknown }

class AdminImageFailure implements Exception {
  const AdminImageFailure(this.error, {this.code});

  final AdminImageError error;

  /// The provider's own code, carried for the developer (§2.7).
  final String? code;

  @override
  String toString() => 'AdminImageFailure(${error.name}, $code)';
}

// ── providers ──────────────────────────────────────────────────────────────

/// Null when no Firebase app exists, so every editor can render its designed
/// unavailable state instead of throwing while it is being constructed.
final adminContentRepositoryProvider = Provider<AdminContentRepository?>((ref) {
  try {
    Firebase.app(); // throws when initializeApp never ran
  } catch (_) {
    return null;
  }
  return AdminContentRepository();
});

/// Riverpod 3 retries a failing provider ten times with backoff and reports
/// `AsyncLoading` throughout — which would hide every designed error state
/// behind about thirty seconds of skeleton rows. The Firestore SDK already
/// reconnects its own listeners, so the retry buys nothing here and costs the
/// truth: the failure is surfaced at once with an explicit Retry, which is a
/// decision the committee makes rather than one made for them.
Duration? _noAutoRetry(int retryCount, Object error) => null;

/// Errors the list streams raise when there is no backend to talk to.
Stream<T> _unavailable<T>() =>
    Stream<T>.error(const AdminFailure(AdminFailureKind.backendUnavailable));

/// A growing page window. FR-278 asks for 25 per page; this holds the current
/// limit and every list stream carries it, so no query is ever unbounded.
class AdminPageLimit extends Notifier<int> {
  static const page = 25;

  @override
  int build() => page;

  void showMore() => state = state + page;
}

final majalisPageLimitProvider = NotifierProvider<AdminPageLimit, int>(
  AdminPageLimit.new,
);
final announcementsPageLimitProvider = NotifierProvider<AdminPageLimit, int>(
  AdminPageLimit.new,
);
final committeePageLimitProvider = NotifierProvider<AdminPageLimit, int>(
  AdminPageLimit.new,
);

/// The three content lists. Auto-disposed, so leaving the editor closes the
/// Firestore listener rather than billing for it in the background.
final adminMajalisProvider =
    StreamProvider.autoDispose<AdminListState<MajlisDraft>>((ref) {
      final repo = ref.watch(adminContentRepositoryProvider);
      if (repo == null) return _unavailable();
      return repo.watchMajalis(limit: ref.watch(majalisPageLimitProvider));
    }, retry: _noAutoRetry);

final adminAnnouncementsProvider =
    StreamProvider.autoDispose<AdminListState<AnnouncementDraft>>((ref) {
      final repo = ref.watch(adminContentRepositoryProvider);
      if (repo == null) return _unavailable();
      return repo.watchAnnouncements(
        limit: ref.watch(announcementsPageLimitProvider),
      );
    }, retry: _noAutoRetry);

final adminCommitteeProvider =
    StreamProvider.autoDispose<AdminListState<CommitteeDraft>>((ref) {
      final repo = ref.watch(adminContentRepositoryProvider);
      if (repo == null) return _unavailable();
      return repo.watchCommittee(limit: ref.watch(committeePageLimitProvider));
    }, retry: _noAutoRetry);
