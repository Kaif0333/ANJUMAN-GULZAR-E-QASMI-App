import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../gallery/data/gallery_photo_pipeline.dart';

/// The member's own record, as `PRF` needs it (docs/02 §5.13, docs/04 §3.1).
///
/// Every field is nullable-safe rather than required: this document is read
/// from the cache the moment the app opens, and a half-written record from an
/// interrupted registration must render as a profile with gaps, not as a
/// crash on the one screen a member opens to check what the committee holds.
class MemberProfile {
  const MemberProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.phoneRaw,
    required this.phoneE164,
    required this.address,
    required this.yearOfBirth,
    required this.photoUrl,
    required this.status,
    required this.role,
    required this.createdAt,
    required this.fromCache,
  });

  factory MemberProfile.fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snap,
  ) {
    final d = snap.data() ?? const <String, dynamic>{};
    String? str(String key) {
      final v = d[key];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    return MemberProfile(
      uid: snap.id,
      displayName: str('displayName'),
      email: str('email'),
      phoneRaw: str('phoneRaw'),
      phoneE164: str('phoneE164'),
      address: str('address'),
      yearOfBirth: d['yearOfBirth'] is int ? d['yearOfBirth'] as int : null,
      photoUrl: str('photoUrl'),
      status: str('status') ?? 'pending',
      role: str('role') ?? 'member',
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate()
          : null,
      fromCache: snap.metadata.isFromCache,
    );
  }

  final String uid;
  final String? displayName;
  final String? email;
  final String? phoneRaw;
  final String? phoneE164;
  final String? address;
  final int? yearOfBirth;
  final String? photoUrl;
  final String status;
  final String role;
  final DateTime? createdAt;
  final bool fromCache;

  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';

  /// The two letters the avatar falls back to when there is no photograph.
  ///
  /// Takes the first character of the first two words, so a name in any of
  /// the three scripts produces something readable rather than the Latin
  /// assumption that a name is `First Last`.
  String get initials {
    final parts = (displayName ?? '')
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) return '—';
    if (parts.length == 1) return parts.first.characters2;
    return '${parts.first.characters1}${parts[1].characters1}';
  }
}

extension on String {
  String get characters1 =>
      runes.isEmpty ? '' : String.fromCharCode(runes.first).toUpperCase();
  String get characters2 {
    final r = runes.take(2).toList(growable: false);
    return String.fromCharCodes(r).toUpperCase();
  }
}

/// What went wrong, in terms the screen can translate. Never a raw exception:
/// `permission-denied` on this screen almost always means the member tried to
/// touch a field the committee owns, and that deserves its own sentence.
enum ProfileError { offline, refused, tooLarge, unreadable, unknown }

class ProfileFailure implements Exception {
  const ProfileFailure(this.error);
  final ProfileError error;
}

/// Reads and writes `users/{uid}` — but only the four fields the rules let the
/// owner touch (`firestore.rules`, docs/04 §3.1).
///
/// `status`, `role`, `email`, `phoneE164`, `phoneRaw`, `yearOfBirth`,
/// `isAdult`, `deceased` and `createdAt` are deliberately absent from every
/// write here. FR-234 makes them server-only, and the rules refuse a client
/// write that so much as mentions them — so the editor does not offer them
/// and this repository cannot send them by accident.
class ProfileRepository {
  ProfileRepository({
    FirebaseFirestore? db,
    FirebaseAuth? auth,
    FirebaseStorage? storage,
  }) : _db = db ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final FirebaseStorage _storage;

  /// A write that has not reached the server by now is reported as not saved
  /// — Firestore's future never completes while offline, and a member cannot
  /// tell a slow network from a lost edit (the same rule the gallery uses).
  static const _writeTimeout = Duration(seconds: 20);

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const ProfileFailure(ProfileError.refused);
    return uid;
  }

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.doc('users/$uid');

  /// `includeMetadataChanges` is load-bearing here for the same reason it is
  /// on the admin listeners: without it the screen never learns that a write
  /// it made offline has since reached the server, and the "saved on this
  /// device only" line stays up forever.
  Stream<MemberProfile> watch() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const Stream<MemberProfile>.empty();
    return _doc(
      uid,
    ).snapshots(includeMetadataChanges: true).map(MemberProfile.fromSnapshot);
  }

  /// FR-235 — a profile edit never re-opens the application, so `status` is
  /// not touched and the member stays exactly where they were.
  Future<void> save({required String displayName, required String address}) {
    final uid = _requireUid();
    return _run(
      _doc(uid).update(<String, Object?>{
        'displayName': displayName.trim(),
        'address': address.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  /// The member's chosen language, so server email and push arrive in it
  /// (docs/04 §3.1). Silent by design: this rides along with the language
  /// switch, and a member changing the app's language has not asked to be
  /// told anything about their profile record.
  Future<void> saveLanguage(AppLanguage language) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _doc(uid)
          .update(<String, Object?>{
            // `name` is `en` / `ur` / `urLatn` — the exact three values the
            // rules allow, so the enum IS the wire format.
            'localePref': language.name,
            'updatedAt': FieldValue.serverTimestamp(),
          })
          .timeout(_writeTimeout);
    } catch (_) {
      // The app's own language already changed locally; failing to mirror it
      // for email delivery is not worth interrupting anyone over.
    }
  }

  /// FR-233 — upload the new object, write `photoUrl`, **then** delete the
  /// old one. In that order, a failure anywhere leaves at most one orphaned
  /// object and never a profile pointing at a file that no longer exists.
  Future<void> setPhoto(
    String sourcePath, {
    Future<Uint8List> Function(String path)? readFile,
    DateTime Function()? now,
  }) async {
    final uid = _requireUid();
    final previous = await _currentPhotoUrl(uid);

    final Uint8List bytes;
    try {
      final source = await (readFile ?? _readFile)(sourcePath);
      final prepared = await GalleryPhotoPipeline.prepare(source);
      bytes = prepared.thumb;
    } on ProfileFailure {
      rethrow;
    } catch (_) {
      throw const ProfileFailure(ProfileError.unreadable);
    }
    if (bytes.lengthInBytes >= 2 * 1024 * 1024) {
      // The storage rule refuses at 2 MB; a 480 px JPEG never reaches it, so
      // this is a guard against a future change to the pipeline, not a case
      // a member can actually hit.
      throw const ProfileFailure(ProfileError.tooLarge);
    }

    final stamp = (now ?? DateTime.now).call().millisecondsSinceEpoch;
    // `safeName` in storage.rules: letters, digits, dot, underscore, hyphen.
    final ref = _storage.ref('profile_photos/$uid/avatar_$stamp.jpg');
    final String url;
    try {
      await ref.putData(
        bytes,
        SettableMetadata(contentType: GalleryPhotoPipeline.contentType),
      );
      url = await ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw ProfileFailure(switch (e.code) {
        'unauthorized' => ProfileError.refused,
        'retry-limit-exceeded' => ProfileError.offline,
        _ => ProfileError.unknown,
      });
    }

    try {
      await _run(
        _doc(uid).update(<String, Object?>{
          'photoUrl': url,
          'updatedAt': FieldValue.serverTimestamp(),
        }),
      );
    } catch (_) {
      // The document never took the new URL, so the object is unreferenced.
      await _deleteQuietly(ref);
      rethrow;
    }
    await _deleteUrlQuietly(previous);
  }

  /// Clearing the photograph writes an empty string rather than deleting the
  /// key: `chg().hasOnly([...])` permits `photoUrl`, and an empty string is
  /// what `opt()` accepts. The object goes afterwards, same order as above.
  Future<void> removePhoto() async {
    final uid = _requireUid();
    final previous = await _currentPhotoUrl(uid);
    await _run(
      _doc(uid).update(<String, Object?>{
        'photoUrl': '',
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
    await _deleteUrlQuietly(previous);
  }

  Future<String?> _currentPhotoUrl(String uid) async {
    try {
      final snap = await _doc(uid).get();
      final v = snap.data()?['photoUrl'];
      return v is String && v.isNotEmpty ? v : null;
    } catch (_) {
      // Not knowing the old URL costs one orphaned object, which is a far
      // better outcome than refusing to let a member change their picture.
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
      // member must never hear about.
    }
  }

  static Future<Uint8List> _readFile(String path) => File(path).readAsBytes();

  Future<void> _run(Future<void> write) async {
    try {
      await write.timeout(_writeTimeout);
    } on FirebaseException catch (e) {
      throw ProfileFailure(switch (e.code) {
        'permission-denied' => ProfileError.refused,
        'unavailable' => ProfileError.offline,
        _ => ProfileError.unknown,
      });
    } catch (_) {
      throw const ProfileFailure(ProfileError.offline);
    }
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository();
});

/// Null while there is no backend at all, so a widget test and a review build
/// with no Firebase app both render the screen instead of throwing.
final myProfileProvider = StreamProvider<MemberProfile?>((ref) {
  try {
    Firebase.app();
  } catch (_) {
    return Stream<MemberProfile?>.value(null);
  }
  return ref.watch(profileRepositoryProvider).watch();
});
