import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'auth_state.dart';
import 'claims_refresh_service.dart';

/// The ONLY place the app touches Firebase Auth (contract §6 repository
/// rule). Every screen reads [AppAuthState]; none of them import a Firebase
/// type, which is what keeps the UI testable and the backend swappable.
class AuthRepository implements AuthSession {
  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? db,
    FirebaseFunctions? functions,
    this._onBeforeSignOut,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _db = db ?? FirebaseFirestore.instance,
       _fns = functions ?? FirebaseFunctions.instanceFor(region: _region);

  /// One region for everything — Firestore is pinned to Mumbai (docs/04 §1)
  /// and a callable elsewhere would pay a cross-region hop per call.
  static const _region = 'asia-south1';

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseFunctions _fns;

  /// Runs while the session is still valid, immediately before it is dropped.
  ///
  /// FR-012 requires sign-out to delete `users/{uid}/tokens/{token}`, and that
  /// write is only permitted to the signed-in owner. Done after `signOut()` it
  /// would be denied by the very rule that protects it, and the device would
  /// keep receiving a stranger notifications.
  final Future<void> Function(String uid)? _onBeforeSignOut;

  User? get currentUser => _auth.currentUser;

  /// The uid this process created, if any — see [accountJustCreated].
  String? _createdUid;

  @override
  bool get isSignedIn => _auth.currentUser != null;

  @override
  String? get signedInEmail => _auth.currentUser?.email;

  @override
  bool get accountJustCreated =>
      _createdUid != null && _createdUid == _auth.currentUser?.uid;

  /// How long the gate will wait for the server before giving up on the
  /// membership probe.
  ///
  /// It runs in front of a black screen on a cold launch, so it cannot inherit
  /// Firestore's own patience. Four seconds is long enough for event wifi on a
  /// good day and short enough that a member on a bad one is not left staring
  /// at nothing; past it the answer is [MembershipRecord.unknown] and the
  /// caller falls back to what it knows locally.
  static const _probeDeadline = Duration(seconds: 4);

  /// Whether the signed-in member's `users/{uid}` record exists (FR-013).
  ///
  /// The cache is asked first and can only ever prove PRESENCE: if the
  /// document is there it was written by the server at some point, so the
  /// application definitely reached the committee, and the common case is
  /// answered with no network at all. A cache miss proves nothing — Firestore
  /// reports "not in the cache" and "not on the server" identically — so only
  /// a real server read is allowed to return [MembershipRecord.absent].
  @override
  Future<MembershipRecord> membershipRecord() async {
    final user = _auth.currentUser;
    if (user == null) return MembershipRecord.unknown;
    final doc = _db.doc('users/${user.uid}');

    try {
      final cached = await doc.get(const GetOptions(source: Source.cache));
      if (cached.exists) return MembershipRecord.present;
    } catch (_) {
      // A cache miss throws. It says nothing either way.
    }

    try {
      final fresh = await doc
          .get(const GetOptions(source: Source.server))
          .timeout(_probeDeadline);
      return fresh.exists ? MembershipRecord.present : MembershipRecord.absent;
    } catch (_) {
      return MembershipRecord.unknown;
    }
  }

  /// Resolves the member's tier from the two sources that can carry it.
  ///
  /// The `roles/{uid}` mirror is checked as well as the token claim, and
  /// deliberately wins when it is ahead: the mirror updates the instant the
  /// committee decides, while the claim can be up to an hour stale. Reading
  /// only the claim here would reintroduce constraint C7 in the UI even
  /// though the Security Rules were already correct.
  Future<AppAuthState> resolveState(User user) async {
    // ADR-0020: no verification step exists, so `emailVerified` is false for
    // every account and testing it here would strand everyone on a screen
    // they can never leave. Signed in IS the entry condition; approval is
    // the gate that decides what they can then see.
    final claims = (await user.getIdTokenResult()).claims ?? const {};
    var approved = claims['approved'] == true;
    var admin = claims['admin'] == true;

    if (!approved || !admin) {
      final mirror = await _db.doc('roles/${user.uid}').get();
      approved = approved || mirror.data()?['approved'] == true;
      admin = admin || mirror.data()?['admin'] == true;
    }

    if (admin) return AppAuthState.admin;
    if (approved) return AppAuthState.approved;

    // Not approved: pending and rejected differ only in their copy, but the
    // difference matters enormously to the person reading it.
    final me = await _db.doc('users/${user.uid}').get();
    return me.data()?['status'] == 'rejected'
        ? AppAuthState.rejected
        : AppAuthState.applicationPending;
  }

  /// Emits on sign-in, sign-out, and token refresh. `idTokenChanges` rather
  /// than `authStateChanges`: the forced refresh after an approval is
  /// precisely a token change, and `authStateChanges` would not fire for it.
  ///
  /// The claims watcher is attached here rather than by a screen, so the
  /// approval heartbeat runs for exactly as long as somebody is signed in.
  Stream<AppAuthState> watch() async* {
    String? watching;
    await for (final user in _auth.idTokenChanges()) {
      if (user == null) {
        if (watching != null) {
          await _claims.dispose();
          watching = null;
        }
        yield AppAuthState.unauthenticated;
        continue;
      }
      if (watching != user.uid) {
        watching = user.uid;
        // Fires getIdToken(true) the instant the committee decides, which is
        // what turns "approved" from an hour-long wait into a few seconds.
        _claims.watch(user.uid);
      }
      yield await resolveState(user);
    }
  }

  final ClaimsRefreshService _claims = ClaimsRefreshService();

  Future<void> dispose() => _claims.dispose();

  // ── registration (ADR-0020: no code anywhere) ─────────────────────────────

  /// Creates the account and files the membership application in one step.
  /// The committee is the gate, not a code.
  Future<void> register({
    required String email,
    required String password,
    required String displayName,
    required String phoneE164,
    required String phoneRaw,
    required String address,
    required int yearOfBirth,
    required String localePref,
  }) async {
    final created = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    // From here the account EXISTS, and only the application can still fail.
    // The uid is recorded rather than a bare bool because the caller's real
    // question is "was the signed-in account created by this attempt" — and
    // "somebody is signed in" answers a different one.
    _createdUid = created.user?.uid ?? _auth.currentUser?.uid;
    await _fns.httpsCallable('submitRegistration').call<void>({
      'displayName': displayName,
      'phoneE164': phoneE164,
      'phoneRaw': phoneRaw,
      'address': address,
      'yearOfBirth': yearOfBirth,
      'isAdult': true,
      'localePref': localePref,
    });
  }

  // ── login (ADR-0020: email and password, nothing else) ────────────────────

  Future<void> signIn({required String email, required String password}) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  /// FR-012 — the device stops being this member's device BEFORE the session
  /// ends, because the token delete is only permitted to the signed-in owner.
  ///
  /// A failure there never blocks the sign-out: leaving somebody signed in
  /// because a delete timed out is the worse outcome, and an orphaned token is
  /// pruned by the fan-out the first time FCM reports it dead.
  Future<void> signOut() async {
    // The next account to sign in here did not just get created by us.
    _createdUid = null;
    final uid = _auth.currentUser?.uid;
    final before = _onBeforeSignOut;
    if (uid != null && before != null) {
      try {
        await before(uid);
      } catch (_) {
        // Deliberately swallowed — see above.
      }
    }
    await _auth.signOut();
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  // ── privacy rights (docs/12 §5) ───────────────────────────────────────────

  Future<void> setConsent({
    required String purpose,
    required bool granted,
    required String locale,
    required String noticeText,
    int version = 1,
  }) => _fns.httpsCallable('setConsent').call<void>({
    'purpose': purpose,
    'granted': granted,
    'locale': locale,
    'noticeText': noticeText,
    'version': version,
  });

  Future<Map<String, dynamic>> exportMyData() async {
    final res = await _fns.httpsCallable('exportMyData').call<Map>();
    return Map<String, dynamic>.from(res.data);
  }

  Future<void> deleteAccount() =>
      _fns.httpsCallable('deleteAccount').call<void>();
}
