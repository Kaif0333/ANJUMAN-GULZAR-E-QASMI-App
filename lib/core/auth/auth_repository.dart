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
       _injectedFns = functions;

  /// Resolved on FIRST USE, not at construction.
  ///
  /// `FirebaseFunctions.instanceFor` calls `Firebase.app()`, so an eager
  /// initialiser made merely constructing this repository throw whenever no
  /// Firebase app exists — even for the reads that never touch a callable,
  /// and even when every other collaborator had been injected. Registration
  /// is the only method that needs it.
  final FirebaseFunctions? _injectedFns;
  late final FirebaseFunctions _fns =
      _injectedFns ?? FirebaseFunctions.instanceFor(region: _region);

  /// One region for everything — Firestore is pinned to Mumbai (docs/04 §1)
  /// and a callable elsewhere would pay a cross-region hop per call.
  static const _region = 'asia-south1';

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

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

  /// The ceiling on each individual step of [resolveState].
  ///
  /// Shorter than the membership probe because there are three of them and
  /// they run in front of the shell. Three seconds each is a worst case of
  /// nine, which only a member on genuinely broken wifi ever pays; the normal
  /// launch answers all three from cache in single-digit milliseconds.
  static const _resolveDeadline = Duration(seconds: 3);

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
    } on FirebaseException catch (e) {
      // A refusal is a fact about the BACKEND. `unavailable` and a timeout are
      // facts about the network. Only the latter leave the local flag as the
      // best available evidence; a refusal must not be read as "this member
      // never applied" (see MembershipRecord.refused).
      return e.code == 'permission-denied'
          ? MembershipRecord.refused
          : MembershipRecord.unknown;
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
  /// Every await below is individually guarded and individually bounded.
  ///
  /// **This method must never throw.** It is awaited inside the `async*`
  /// generator in [watch], and a generator that throws does not emit an error
  /// and carry on — it TERMINATES. The tier stream would end for the lifetime
  /// of the process, and with it every screen that reads it.
  ///
  /// That is not theoretical. On 2026-08-15 the Google Cloud project was
  /// suspended; `getIdTokenResult()` then failed for every member whose cached
  /// hour-long token had expired, this method threw, the stream died, and the
  /// app stopped being usable — including the Noha library, which is a bundled
  /// asset that needs no backend whatsoever. ADR-0001 promises that library to
  /// a member whose application has not even been reviewed, so no backend
  /// failure may stand in front of it.
  ///
  /// The failure direction is deliberate: an unreadable tier resolves to
  /// [AppAuthState.applicationPending], never to approved or admin. A member
  /// sees the tier-1 app — Nohas, Gallery, Profile, Settings — and gated
  /// destinations stay shut. Failing closed is what keeps a backend outage
  /// from becoming a privilege escalation.
  Future<AppAuthState> resolveState(User user) async {
    // ADR-0020: no verification step exists, so `emailVerified` is false for
    // every account and testing it here would strand everyone on a screen
    // they can never leave. Signed in IS the entry condition; approval is
    // the gate that decides what they can then see.
    //
    // Cached first: `getIdTokenResult()` only touches the network when the
    // token has expired, so the common launch costs nothing. When it DOES
    // need the network and cannot reach it, the claims are simply unknown.
    var approved = false;
    var admin = false;
    try {
      final claims =
          (await user.getIdTokenResult().timeout(_resolveDeadline)).claims ??
          const {};
      approved = claims['approved'] == true;
      admin = claims['admin'] == true;
    } catch (_) {
      // No claims. The mirror below may still answer, and if it cannot the
      // member lands on tier 1 rather than nowhere at all.
    }

    if (!approved || !admin) {
      try {
        final mirror = await _db
            .doc('roles/${user.uid}')
            .get()
            .timeout(_resolveDeadline);
        final mirrorApproved = mirror.data()?['approved'] == true;
        final mirrorAdmin = mirror.data()?['admin'] == true;
        // The mirror AHEAD of the token is the console-promotion signature:
        // the Security Rules honour it, but Storage has to consult Firestore
        // cross-service for every upload to do so. _syncClaimsIfBehind closes
        // the gap by asking the server to re-issue the claim.
        _mirrorAhead = (mirrorApproved && !approved) || (mirrorAdmin && !admin);
        approved = approved || mirrorApproved;
        admin = admin || mirrorAdmin;
      } catch (_) {
        // Offline with a cold cache, or a backend refusing every read.
      }
    }

    if (admin) return AppAuthState.admin;
    if (approved) return AppAuthState.approved;

    // Not approved: pending and rejected differ only in their copy, but the
    // difference matters enormously to the person reading it. An unreadable
    // record reads as pending — the kinder of the two, and the one that does
    // not accuse a member of a refusal that may not have happened.
    try {
      final me = await _db
          .doc('users/${user.uid}')
          .get()
          .timeout(_resolveDeadline);
      return me.data()?['status'] == 'rejected'
          ? AppAuthState.rejected
          : AppAuthState.applicationPending;
    } catch (_) {
      return AppAuthState.applicationPending;
    }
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
      // Belt and braces over resolveState's own guards. This generator must
      // survive anything: an error escaping here does not merely skip one
      // emission, it ENDS the stream, and Riverpod then answers every reader
      // with AsyncLoading(retrying:) through ten backoff attempts — 38 s of
      // blank screen — before finally settling on AsyncError.
      AppAuthState state;
      try {
        state = await resolveState(user);
      } catch (_) {
        state = AppAuthState.applicationPending;
      }
      yield state;

      // The committee's first administrator comes into being here, with no
      // console step and no button: an allow-listed address that is signed
      // in and not yet admin asks the server once per session. The server
      // refuses everyone else and refuses forever once another admin exists
      // (functions/src/membership.ts `claimFirstAdmin`). On success the
      // forced token refresh re-enters this loop with the real claim.
      if (!state.isAdmin && !_claimTried.contains(user.uid)) {
        _claimTried.add(user.uid);
        if (await _tryClaimFirstAdmin(user)) continue;
      }
      // A privilege the mirror grants but the token does not: have the
      // server re-issue the claim, then re-enter with the refreshed token.
      if (_mirrorAhead && !_syncTried.contains(user.uid)) {
        _syncTried.add(user.uid);
        if (await _syncClaimsIfBehind(user)) continue;
      }
    }
  }

  /// Mirrors `FIRST_ADMINS` in `functions/src/membership.ts`. The server is
  /// the boundary; this list only spares everyone else a pointless call.
  static const _firstAdmins = {'razaair01@gmail.com', 'zedsam704@gmail.com'};
  final Set<String> _claimTried = {};
  final Set<String> _syncTried = {};

  /// Set by [resolveState] when `roles/{uid}` grants more than the token.
  bool _mirrorAhead = false;

  /// `syncMyClaims` (functions/src/membership.ts): the server copies the
  /// mirror — which only the server can write — onto the token. Nothing here
  /// may throw into the generator.
  Future<bool> _syncClaimsIfBehind(User user) async {
    try {
      await _fns
          .httpsCallable('syncMyClaims')
          .call<void>()
          .timeout(const Duration(seconds: 15));
      await user.getIdToken(true);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _tryClaimFirstAdmin(User user) async {
    // Nothing in here may throw into the generator above — see resolveState.
    try {
      final email = user.email?.toLowerCase();
      if (email == null || !_firstAdmins.contains(email)) return false;
      await _fns
          .httpsCallable('claimFirstAdmin')
          .call<void>()
          .timeout(const Duration(seconds: 15));
      // The claim now exists server-side; pull it into this session's token.
      // idTokenChanges fires, and resolveState reads admin from the claim.
      await user.getIdToken(true);
      return true;
    } catch (_) {
      // not_eligible, admin_exists, register_first, or no network. Every
      // one of them means "carry on as you were".
      return false;
    }
  }

  /// Built from the SAME `db` and `auth` this repository was given.
  ///
  /// It used to be `ClaimsRefreshService()` with no arguments, which reached
  /// for `FirebaseFirestore.instance` in its own field initialiser — so
  /// merely CONSTRUCTING an AuthRepository required a live Firebase app even
  /// when both collaborators had been injected. An injected seam that a
  /// collaborator quietly ignores is not a seam at all.
  late final ClaimsRefreshService _claims = ClaimsRefreshService(
    db: _db,
    auth: _auth,
  );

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
