import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_repository.dart';
import '../../../core/auth/auth_state.dart';
import '../../consent/data/privacy_failure.dart';

/// The two data-principal rights that are not consent — docs/12 §5.
///
/// Access (DPDP s.11) via `exportMyData`, and erasure (s.12(3)) via
/// `deleteAccount`. Both are callables; neither is ever done from the client,
/// and no screen sees a Firebase type (contract §6).
class PrivacyRepository {
  PrivacyRepository(this._auth);

  final AuthRepository _auth;

  bool get isSignedIn => _auth.currentUser != null;

  /// The signed-in address, used as the typed confirmation on deletion. It is
  /// the one string a member can always reproduce on any keyboard, in any of
  /// the three languages — which a translated confirmation word is not.
  String? get currentEmail => _auth.currentUser?.email;

  /// Everything held about the member, already flattened to plain JSON types
  /// so the screen never has to know what a `Timestamp` is.
  Future<Map<String, Object?>> exportMyData() async {
    try {
      final data = await _auth.exportMyData();
      return Map<String, Object?>.from(_plain(data) as Map<String, Object?>);
    } on Object catch (error) {
      throw PrivacyException(privacyFailureOf(error));
    }
  }

  /// Irreversible, immediate, and cascading (`functions/src/membership.ts`).
  ///
  /// The session is signed out **on success**, because the Auth user is gone
  /// by then and a surviving session would only produce permission errors on
  /// every subsequent screen.
  ///
  /// It is deliberately NOT signed out when the call fails. The previous
  /// `finally` did exactly that, and the 2026-08-15 outage showed what it
  /// costs: with the backend refusing every callable, a member who tapped
  /// "delete my account" was signed out of an account that still fully
  /// existed, having been told the deletion failed. They are then locked out
  /// — sign-in is also down — with no way to tell whether their data was
  /// erased or not. That is the worst possible answer to give someone
  /// exercising a data right.
  ///
  /// The one exception is a failure that means the Auth user is genuinely
  /// gone already, where staying signed in is the incoherent state.
  Future<void> deleteAccount() async {
    try {
      await _auth.deleteAccount();
    } on Object catch (error) {
      final failure = privacyFailureOf(error);
      if (failure == PrivacyFailure.signedOut) {
        await _auth.signOut();
      }
      throw PrivacyException(failure);
    }
    await _auth.signOut();
  }
}

/// Normalises the platform-channel payload into `Map<String, Object?>`,
/// `List<Object?>` and primitives.
///
/// The callable result arrives as `Map<Object?, Object?>` on Android, which
/// neither `jsonEncode` nor a typed cast will accept. Doing it once, here,
/// keeps every renderer downstream simple and total.
Object? _plain(Object? value) {
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key.toString(): _plain(entry.value),
    };
  }
  if (value is List) return value.map(_plain).toList(growable: false);
  return value;
}

final privacyRepositoryProvider = Provider<PrivacyRepository>(
  (ref) => PrivacyRepository(ref.watch(authRepositoryProvider)),
);

/// The member's own copy of their data.
///
/// `autoDispose` deliberately: this is personal data and it should not sit in
/// memory after the screen closes, and re-opening should fetch afresh rather
/// than show a stale answer to a rights request.
final myDataProvider = FutureProvider.autoDispose<Map<String, Object?>>(
  (ref) => ref.watch(privacyRepositoryProvider).exportMyData(),
);
