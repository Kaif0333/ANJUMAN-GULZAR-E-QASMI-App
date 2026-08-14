import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'auth_state.dart';

/// The ONLY place the app touches Firebase Auth (contract §6 repository
/// rule). Every screen reads [AppAuthState]; none of them import a Firebase
/// type, which is what keeps the UI testable and the backend swappable.
class AuthRepository {
  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? db,
    FirebaseFunctions? functions,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _db = db ?? FirebaseFirestore.instance,
       _fns = functions ?? FirebaseFunctions.instanceFor(region: _region);

  /// One region for everything — Firestore is pinned to Mumbai (docs/04 §1)
  /// and a callable elsewhere would pay a cross-region hop per call.
  static const _region = 'asia-south1';

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseFunctions _fns;

  User? get currentUser => _auth.currentUser;

  /// Resolves the member's tier from the two sources that can carry it.
  ///
  /// The `roles/{uid}` mirror is checked as well as the token claim, and
  /// deliberately wins when it is ahead: the mirror updates the instant the
  /// committee decides, while the claim can be up to an hour stale. Reading
  /// only the claim here would reintroduce constraint C7 in the UI even
  /// though the Security Rules were already correct.
  Future<AppAuthState> resolveState(User user) async {
    if (!user.emailVerified) return AppAuthState.otpPending;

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
  Stream<AppAuthState> watch() async* {
    await for (final user in _auth.idTokenChanges()) {
      yield user == null
          ? AppAuthState.unauthenticated
          : await resolveState(user);
    }
  }

  // ── registration (ADR-0019: no email code here) ───────────────────────────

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
    await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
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

  // ── login (ADR-0019: the code lives HERE) ─────────────────────────────────

  Future<void> signIn({required String email, required String password}) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  /// Asks the server for a login code. Returns true when this device was
  /// remembered and no code was sent — the caller should proceed straight in.
  Future<bool> requestLoginCode({
    required String deviceId,
    String? deviceSecret,
  }) async {
    final res = await _fns.httpsCallable('requestLoginCode').call<Map>({
      'deviceId': deviceId,
      'deviceSecret': ?deviceSecret,
    });
    return res.data['trusted'] == true;
  }

  /// Verifies the code. When [remember] is set the server returns a device
  /// secret to store — that is what lets this phone skip the code for the
  /// next 90 days. Returns null when nothing is to be remembered.
  Future<String?> verifyLoginCode({
    required String code,
    required bool remember,
    required String deviceId,
    required String platform,
  }) async {
    final res = await _fns.httpsCallable('verifyLoginCode').call<Map>({
      'code': code,
      'remember': remember,
      'deviceId': deviceId,
      'platform': platform,
    });
    // The token now carries email_verified; refresh so the app sees it
    // without waiting for the hourly rollover.
    await _auth.currentUser?.getIdToken(true);
    return res.data['deviceSecret'] as String?;
  }

  Future<void> signOut() => _auth.signOut();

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
