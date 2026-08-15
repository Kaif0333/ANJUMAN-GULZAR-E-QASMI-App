import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_repository.dart';
import '../../../core/auth/auth_state.dart';

/// Set when the Auth account exists but `submitRegistration` never landed, and
/// cleared the moment it does (FR-086).
///
/// Without it, a member whose connection dropped between the two halves of
/// registration would relaunch into the shell as `applicationPending` — a
/// state the committee can never see, because no `applications/{uid}` was ever
/// written. The flag is what lets the splash gate send them back to finish.
/// It records only that a step is outstanding; nothing they typed is stored.
const kApplicationNotSentPref = 'applicationNotSent';

/// Every way registration, sign-in and password reset can fail, expressed as a
/// value the screens can switch on.
///
/// This enum is the whole point of this file: `lib/core/auth/auth_repository`
/// lets `FirebaseAuthException` and `FirebaseFunctionsException` escape, and a
/// screen that caught them would be importing a Firebase type — which the
/// repository rule forbids, and which would put the mapping from wire codes to
/// human sentences inside a widget where nobody can test it.
enum AuthFailure {
  /// `email-already-in-use`.
  emailInUse,

  /// `weak-password` — Firebase rejected it, not our own length check.
  weakPassword,

  /// `invalid-email` from the server. Client-side validation catches almost
  /// all of these first.
  invalidEmail,

  /// No route to the backend. This IS the offline state of every auth form:
  /// registration and sign-in are live calls and cannot be queued.
  network,

  /// `too-many-requests` — Firebase's own abuse throttle.
  tooManyRequests,

  /// The backend refuses EVERYONE — a suspended project, a disabled service,
  /// rules denying every request. Distinct from [network] because the phone's
  /// connection is fine and telling a member to check it wastes their time,
  /// and distinct from [unknown] because "try again" is bad advice for a
  /// failure that cannot succeed on a retry.
  ///
  /// Added after 2026-08-15, when a project suspension surfaced on the sign-in
  /// screen as "Email or password is not correct" and "Something went wrong".
  backendDown,

  /// `invalid-credential` / `wrong-password` / `user-not-found`, collapsed into
  /// ONE value on purpose (FR-103): the screen must not be able to tell the
  /// member which of the three it was, or the form becomes an account
  /// existence oracle.
  wrongCredentials,

  /// `user-disabled`.
  userDisabled,

  /// The callable rejected `phoneE164` against `^\+[1-9][0-9]{7,14}$`.
  badPhone,

  /// The callable rejected `yearOfBirth`.
  badYearOfBirth,

  /// The callable saw `isAdult != true`.
  adultRequired,

  /// The callable found an existing, non-rejected `users/{uid}`.
  alreadyApplied,

  /// Anything we have no specific sentence for. Never silent — the screen
  /// still shows a message and keeps everything the member typed.
  unknown,
}

/// The auth feature's own repository: it wraps [AuthRepository] and turns
/// every thrown Firebase type into an [AuthFailure] before it can reach a
/// widget.
///
/// It also owns the ONE call `AuthRepository` does not expose separately —
/// `submitRegistration` on its own — which the FR-086 recovery needs. The
/// payload below must stay in step with `AuthRepository.register` and with
/// `functions/src/membership.ts`; both are the same five fields plus
/// `isAdult`.
class AuthFormRepository {
  AuthFormRepository(this._auth, {FirebaseFunctions? functions})
    : _injected = functions;

  /// Firestore is pinned to Mumbai (docs/04 §1) and every callable lives
  /// beside it; a call to the default region would pay a cross-region hop.
  static const _region = 'asia-south1';

  final AuthRepository _auth;
  final FirebaseFunctions? _injected;
  FirebaseFunctions? _cached;

  /// Resolved lazily, never in the constructor: `instanceFor` needs an
  /// initialised Firebase app, and this repository is constructed by a
  /// provider that widget tests read without one.
  FirebaseFunctions get _fns =>
      _injected ?? (_cached ??= FirebaseFunctions.instanceFor(region: _region));

  /// Synchronous and offline-safe — no token refresh, no network.
  ///
  /// Two callers depend on that: the splash gate, which must decide where a
  /// returning member lands even when the auth stream has errored; and
  /// registration, where this is the authority on whether the Auth account
  /// half of the flow completed.
  bool get isSignedIn => _auth.currentUser != null;

  String? get signedInEmail => _auth.currentUser?.email;

  /// Creates the account and files the application. Returns `null` on
  /// success, otherwise the reason.
  ///
  /// The caller must read [isSignedIn] afterwards: it is the only reliable
  /// signal for WHICH half failed. If it is true and this returned a failure,
  /// the Auth account exists and only the application is missing — the caller
  /// must not try to create the account again (FR-086).
  Future<AuthFailure?> register({
    required String email,
    required String password,
    required String displayName,
    required String phoneE164,
    required String phoneRaw,
    required String address,
    required int yearOfBirth,
    required String localePref,
  }) async {
    try {
      await _auth.register(
        email: email,
        password: password,
        displayName: displayName,
        phoneE164: phoneE164,
        phoneRaw: phoneRaw,
        address: address,
        yearOfBirth: yearOfBirth,
        localePref: localePref,
      );
      return null;
    } catch (error) {
      return _translate(error);
    }
  }

  /// Records one DPDP consent. Returns null on success, a failure otherwise.
  ///
  /// Swallows its errors like the rest of this repository, because a consent
  /// write must never be the thing that fails a registration: the member has
  /// already agreed on screen, and Settings reconciles anything the network
  /// lost. What must NOT happen is the reverse — processing without having
  /// asked — and that is prevented by the block sitting before submit.
  Future<AuthFailure?> recordConsent({
    required String purpose,
    required bool granted,
    required String locale,
    required String noticeText,
    required int version,
  }) async {
    try {
      await _auth.setConsent(
        purpose: purpose,
        granted: granted,
        locale: locale,
        noticeText: noticeText,
        version: version,
      );
      return null;
    } on FirebaseFunctionsException catch (e) {
      return _translate(e);
    } catch (_) {
      return AuthFailure.unknown;
    }
  }

  /// The FR-086 recovery: the account exists, only the application has to be
  /// sent. Calls `submitRegistration` alone — retrying [register] would fail
  /// at account creation with `email-already-in-use` and strand the member.
  Future<AuthFailure?> sendApplication({
    required String displayName,
    required String phoneE164,
    required String phoneRaw,
    required String address,
    required int yearOfBirth,
    required String localePref,
  }) async {
    try {
      await _fns.httpsCallable('submitRegistration').call<void>({
        'displayName': displayName,
        'phoneE164': phoneE164,
        'phoneRaw': phoneRaw,
        'address': address,
        'yearOfBirth': yearOfBirth,
        'isAdult': true,
        'localePref': localePref,
      });
      return null;
    } catch (error) {
      return _translate(error);
    }
  }

  Future<AuthFailure?> signIn({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.signIn(email: email, password: password);
      return null;
    } catch (error) {
      return _translate(error);
    }
  }

  /// FR-105: the answer is the SAME whether or not the address has an
  /// account, so a stranger cannot use this form to discover who is a member.
  ///
  /// Only failures that say nothing about the account are surfaced: a
  /// malformed address, no connection, and Firebase's own throttle. Everything
  /// else — `user-not-found` above all — is reported as success.
  Future<AuthFailure?> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordReset(email);
      return null;
    } catch (error) {
      final failure = _translate(error);
      return switch (failure) {
        AuthFailure.invalidEmail ||
        AuthFailure.network ||
        AuthFailure.tooManyRequests ||
        // FR-105 deliberately reports the same thing whether or not the
        // address is registered — but an outage is not that, and reporting
        // "check your email" for a mail that will never be sent is the one
        // outcome worse than saying nothing.
        AuthFailure.backendDown => failure,
        _ => null,
      };
    }
  }

  /// True when the failure is the BACKEND being unavailable to everyone,
  /// rather than anything about this member or what they typed.
  ///
  /// Firebase reports a suspended or disabled project through the ordinary
  /// error channel with codes that mean nothing to a member. Left unmapped
  /// they all fall to `AuthFailure.unknown`, and on the sign-in screen that
  /// reads as "Something went wrong. Please try again." — an instruction to
  /// keep retrying something that cannot succeed. Worse, a member who has
  /// just typed a correct password concludes they forgot it.
  static bool _isBackendDown(Object error) {
    final code = switch (error) {
      FirebaseAuthException e => e.code,
      FirebaseFunctionsException e => e.code,
      FirebaseException e => e.code,
      _ => '',
    };
    return const {
      // Auth's mapping of a 403 from identitytoolkit.
      'operation-not-allowed',
      'app-not-authorized',
      'api-key-not-valid',
      'internal-error',
      // Firestore / Functions / Storage saying the project refuses everyone.
      'permission-denied',
      'permission_denied',
      'unauthenticated',
      // The whole service is gone rather than merely unreachable.
      'not-found',
      'failed-precondition',
    }.contains(code);
  }

  AuthFailure _translate(Object error) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'email-already-in-use' => AuthFailure.emailInUse,
        'weak-password' => AuthFailure.weakPassword,
        'invalid-email' => AuthFailure.invalidEmail,
        'network-request-failed' => AuthFailure.network,
        'too-many-requests' => AuthFailure.tooManyRequests,
        'user-disabled' => AuthFailure.userDisabled,
        // FR-103 — three codes, one answer.
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' ||
        'invalid-login-credentials' => AuthFailure.wrongCredentials,
        _ =>
          _isBackendDown(error) ? AuthFailure.backendDown : AuthFailure.unknown,
      };
    }
    if (error is FirebaseFunctionsException) {
      // The callable throws `HttpsError(status, code)`, so OUR vocabulary
      // arrives in `message` and the transport status in `code`
      // (functions/src/membership.ts).
      return switch (error.message) {
        'bad_phone' => AuthFailure.badPhone,
        'bad_year_of_birth' => AuthFailure.badYearOfBirth,
        'adult_declaration_required' => AuthFailure.adultRequired,
        'already_registered' => AuthFailure.alreadyApplied,
        _ => switch (error.code) {
          'unavailable' || 'deadline-exceeded' => AuthFailure.network,
          _ =>
            _isBackendDown(error)
                ? AuthFailure.backendDown
                : AuthFailure.unknown,
        },
      };
    }
    // Firestore and the other plugins report a dead network the same way.
    if (error is FirebaseException && error.code == 'unavailable') {
      return AuthFailure.network;
    }
    if (_isBackendDown(error)) return AuthFailure.backendDown;
    return AuthFailure.unknown;
  }
}

final authFormRepositoryProvider = Provider<AuthFormRepository>(
  (ref) => AuthFormRepository(ref.watch(authRepositoryProvider)),
);
