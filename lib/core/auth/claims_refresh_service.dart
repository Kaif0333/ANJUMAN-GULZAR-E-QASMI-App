import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Watches the server's `refreshTime` heartbeat and forces a token refresh
/// the moment it moves — docs/05-SECURITY.md §3.2, constraint C7.
///
/// **Why this exists at all.** Custom claims ride inside the ID token, which
/// lives one hour. When the committee approves a member, the claim changes
/// server-side but the client keeps its stale token until expiry. Without
/// this the member sits behind the lock screen for up to an hour after being
/// told "you're in" — the worst failure available to us, and the one the
/// whole approval ceremony would land on top of.
///
/// Security Rules are already correct without it, because they read the
/// `roles/{uid}` mirror rather than the claim. This service exists for the
/// *client's* own routing and for callables, which do read the claim.
///
/// Lives in the repository layer, never in a widget (contract §6): nothing
/// here imports Flutter, so it is unit-testable against fakes.
class ClaimsRefreshService {
  ClaimsRefreshService({FirebaseFirestore? db, FirebaseAuth? auth})
    : _db = db ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  Timestamp? _lastSeen;

  /// Starts watching for [uid]. Safe to call again — the previous watch is
  /// cancelled, so a re-login never leaves two listeners refreshing tokens.
  void watch(String uid, {void Function(IdTokenResult)? onClaims}) {
    _sub?.cancel();
    _lastSeen = null;
    _sub = _db.doc('users/$uid/private/meta').snapshots().listen((snap) async {
      final t = snap.data()?['refreshTime'] as Timestamp?;
      // The first snapshot carries whatever the value already was; only a
      // CHANGE means the server has something new for us.
      if (t == null || t == _lastSeen) {
        _lastSeen ??= t;
        return;
      }
      _lastSeen = t;
      final user = _auth.currentUser;
      if (user == null) return;
      await user.getIdToken(true); // the new claims land now, not in an hour
      final result = await user.getIdTokenResult();
      onClaims?.call(result);
    });
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
  }
}
