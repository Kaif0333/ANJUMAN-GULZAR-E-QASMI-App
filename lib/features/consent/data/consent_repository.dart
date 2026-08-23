import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_repository.dart';
import '../../../core/auth/auth_state.dart';
import '../domain/consent_purpose.dart';
import 'privacy_failure.dart';

/// One purpose as the UI consumes it. Deliberately NOT the whole stored
/// document: `history[]` and `noticeVersionHash` are legal evidence for a
/// dispute, not something a settings row needs.
class ConsentRecord {
  const ConsentRecord({
    required this.granted,
    required this.at,
    required this.version,
  });

  final bool granted;

  /// When the current state was recorded. Null while the server timestamp is
  /// still resolving, or when the document predates the field.
  final DateTime? at;

  /// The purpose-definition version this decision was made against. When it
  /// is behind [ConsentPurpose.version] the notice has materially changed and
  /// the decision must be asked again (docs/12 §4).
  final int version;

  bool isStaleFor(ConsentPurpose purpose) => version < purpose.version;
}

/// The DPDP consent register — the ONLY place the app touches it.
///
/// Reads come straight from Firestore (the rules allow a member to read their
/// own `users/{uid}/consents/**`, and Firestore serves them from cache when
/// offline). Writes go through the `setConsent` callable via [AuthRepository]
/// and never through Firestore: the rules deny every client write, because a
/// client `set()` would silently destroy the append-only `history[]` that
/// makes the record evidence (docs/12 §4, `firestore.rules` line 96).
class ConsentRepository {
  /// [db] is a *factory*, not an instance, so nothing touches Firebase until
  /// a read actually happens: `FirebaseFirestore.instance` throws when no
  /// Firebase app exists (an unconfigured desktop build, a widget test), and
  /// the guard in [consentStateProvider] depends on that laziness.
  ConsentRepository(this._auth, {FirebaseFirestore Function()? db})
    : _db = db ?? _defaultDb;

  static FirebaseFirestore _defaultDb() => FirebaseFirestore.instance;

  final AuthRepository _auth;
  final FirebaseFirestore Function() _db;

  String? get _uid => _auth.currentUser?.uid;

  /// Live state of all five purposes, keyed by [ConsentPurpose.id]. A purpose
  /// with no document has never been decided and is simply absent.
  Stream<Map<String, ConsentRecord>> watch() {
    final uid = _uid;
    if (uid == null) return Stream.value(const <String, ConsentRecord>{});
    return _db()
        .collection('users/$uid/consents')
        // Bounded, per EC-077: the register can only ever hold the five
        // purposes the callable accepts, and an unbounded snapshot listener
        // is a rule we do not want to have exceptions to.
        .limit(ConsentPurpose.values.length)
        .snapshots(includeMetadataChanges: true)
        .map(
          (snap) => {for (final doc in snap.docs) doc.id: _record(doc.data())},
        );
  }

  static ConsentRecord _record(Map<String, dynamic> data) => ConsentRecord(
    granted: data['granted'] == true,
    at: (data['grantedAt'] as Timestamp?)?.toDate(),
    version: (data['version'] as num?)?.toInt() ?? 1,
  );

  /// Records one decision. [noticeText] MUST be the text that was on screen —
  /// the server hashes it, and that hash is the answer to the only question
  /// that matters in a dispute: what did this person actually read.
  Future<void> record({
    required ConsentPurpose purpose,
    required bool granted,
    required String locale,
    required String noticeText,
  }) async {
    try {
      await _auth.setConsent(
        purpose: purpose.id,
        granted: granted,
        locale: locale,
        noticeText: noticeText,
        version: purpose.version,
      );
    } on Object catch (error) {
      throw PrivacyException(privacyFailureOf(error));
    }
  }
}

final consentRepositoryProvider = Provider<ConsentRepository>(
  (ref) => ConsentRepository(ref.watch(authRepositoryProvider)),
);

/// The live consent register.
///
/// Fails closed the same way [authStateProvider] does: with no Firebase app
/// there is nothing to read, and an empty register renders as "not agreed" —
/// never as "agreed", which would be the dangerous direction to guess in.
final consentStateProvider = StreamProvider<Map<String, ConsentRecord>>((ref) {
  // The uid is read once, when the stream is built. Without this the register
  // would stay empty for a member who signed in after the provider was first
  // touched — the stream would still be listening as nobody.
  ref.watch(authTierProvider);
  try {
    Firebase.app();
  } on Object {
    return Stream.value(const <String, ConsentRecord>{});
  }
  return ref.watch(consentRepositoryProvider).watch();
});
