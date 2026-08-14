import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';

/// Why a privacy action failed, in terms a screen can act on.
///
/// The screens never see a `FirebaseFunctionsException` (contract §6): they
/// see this enum and pick honest copy for it. Shared by the consent register
/// and by the export/erasure rights, which fail in exactly the same ways.
enum PrivacyFailure {
  /// No connection, or the callable timed out. Consent, export and deletion
  /// are all callables and cannot be queued — nothing was written.
  offline,

  /// The session ended underneath the action.
  signedOut,

  /// `membership_record` cannot be withdrawn: the server answers
  /// `failed-precondition / use_delete_account` because withdrawing the basis
  /// on which we hold the account IS deleting the account.
  useDeleteAccount,

  unknown,
}

/// The one exception type the privacy screens catch.
class PrivacyException implements Exception {
  const PrivacyException(this.failure);

  final PrivacyFailure failure;

  @override
  String toString() => 'PrivacyException(${failure.name})';
}

/// Maps a raw backend error onto [PrivacyFailure].
///
/// `code` is the gRPC status the callable threw; `message` is the second
/// argument to `HttpsError`, which is where our own reason strings live
/// (`functions/src/consent.ts`). Anything unrecognised stays [unknown] rather
/// than being guessed at — a wrong explanation is worse than a general one.
PrivacyFailure privacyFailureOf(Object error) {
  if (error is FirebaseFunctionsException) {
    switch (error.code) {
      case 'unauthenticated':
        return PrivacyFailure.signedOut;
      case 'unavailable':
      case 'deadline-exceeded':
      case 'internal': // the client emits this for a dead socket too
        return PrivacyFailure.offline;
      case 'failed-precondition':
        return error.message == 'use_delete_account'
            ? PrivacyFailure.useDeleteAccount
            : PrivacyFailure.unknown;
      default:
        return PrivacyFailure.unknown;
    }
  }
  if (error is FirebaseException) {
    return error.code == 'unavailable'
        ? PrivacyFailure.offline
        : PrivacyFailure.unknown;
  }
  return PrivacyFailure.unknown;
}
