/// The ONLY place the admin portal touches Firebase (contract §6 repository
/// rule). Screens read the providers at the foot of this file and never
/// import a Firebase type, which is what keeps them testable.
///
/// Authority: `docs/02-SPECIFICATION.md` §6.3 (`ADA`), `docs/04-DATA-MODEL.md`
/// §5 (`applications/{uid}`) and §3.1 (`users/{uid}`), `docs/05-SECURITY.md`
/// §10 (invariant I4 — no self-decision), `docs/14-ADMIN-GUIDE.md` §4.
///
/// Nothing here is a security boundary. Firestore rules (`05 §5`) admit only
/// `t3()` to `applications` and the whole `users` collection, and
/// `decideApplication` re-asserts the admin role server-side. This class only
/// decides what the committee is *shown*.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'admin_text.dart';

/// One row in the pending queue.
@immutable
class PendingApplication {
  const PendingApplication({
    required this.uid,
    required this.displayName,
    required this.submittedAt,
  });

  /// The document ID of `applications/{uid}` — which IS the applicant uid.
  final String uid;

  /// May be empty when the record predates the field; the queue then falls
  /// back to the uid so a row is never a blank, untappable line.
  final String displayName;

  /// Null in the window between a local write and the server timestamp
  /// landing. Rendered as "no date yet" rather than as an epoch.
  final DateTime? submittedAt;
}

/// The pending queue plus the one fact that decides whether the decision
/// controls may be enabled: whether Firestore served this from its cache.
///
/// `02 §6.1` disables every admin write control offline, deliberately — a
/// queued approval that silently applies hours later is worse than a blocked
/// button. We read that state from snapshot metadata rather than a
/// connectivity plugin: `isFromCache` is the true answer to "did this reach
/// the server", and it needs no dependency that is not already approved.
@immutable
class PendingQueue {
  const PendingQueue({required this.items, required this.fromCache});

  final List<PendingApplication> items;
  final bool fromCache;
}

/// Everything an admin must see before deciding (`docs/14 §4.3`): the member
/// record they filed, plus the application envelope around it.
@immutable
class ApplicantDossier {
  const ApplicantDossier({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.phoneE164,
    required this.phoneRaw,
    required this.address,
    required this.yearOfBirth,
    required this.localePref,
    required this.submittedAt,
    required this.remarks,
    required this.isSelf,
    required this.fromCache,
  });

  final String uid;
  final String displayName;
  final String email;
  final String phoneE164;
  final String phoneRaw;
  final String address;
  final int? yearOfBirth;

  /// `en` · `ur` · `urLatn` — decides the language of the decision email.
  final String localePref;

  final DateTime? submittedAt;

  /// Remarks from a PREVIOUS decision, when this is a re-application.
  /// `docs/14 §4.3` tells the admin to read the earlier reason first.
  final String remarks;

  /// True when the signed-in admin is looking at their own application.
  /// Invariant I4 (`05 §10`) refuses that decision server-side; surfacing it
  /// here turns a rejected call into an explanation before the admin holds
  /// a button for three seconds for nothing.
  final bool isSelf;

  final bool fromCache;

  /// Year of birth only — never a full date of birth (`04 §3.1`). The age is
  /// derived for the admin as a sanity check (`14 §4.3`: "a very unlikely
  /// year is a typing mistake"), from the device clock, which is why it is
  /// shown as approximate and never written anywhere.
  int? get approximateAge {
    final year = yearOfBirth;
    if (year == null) return null;
    final age = DateTime.now().year - year;
    return (age < 0 || age > 130) ? null : age;
  }
}

/// Why a decision did not go through, in terms the UI can translate.
/// The raw callable code travels alongside for the honest-error requirement
/// in `02 §6.3` ("the failure is shown with its code").
enum AdminDecisionError {
  /// `permission-denied` / `no_self_decision` — invariant I4.
  selfDecision,

  /// `permission-denied` / `admin_required`.
  notAdmin,

  /// `not-found` / `no_application`.
  noApplication,

  /// `invalid-argument` / `rejection_needs_reason`. The UI blocks this too,
  /// but the callable is the authority and its refusal is surfaced verbatim.
  reasonRequired,

  /// `unauthenticated` / `sign_in_required`.
  signInRequired,

  /// The call never reached the server.
  unreachable,

  /// Anything else — shown with its code rather than swallowed.
  unknown,
}

/// Thrown by [AdminRepository.decide]. Carries no Firebase type.
@immutable
class AdminDecisionException implements Exception {
  const AdminDecisionException(this.error, {this.code});

  final AdminDecisionError error;

  /// The callable status code, e.g. `permission-denied`. Null when the
  /// failure never produced one.
  final String? code;

  @override
  String toString() => 'AdminDecisionException(${error.name}, code: $code)';
}

/// Raised when the app is running without a configured Firebase project —
/// an unconfigured desktop host, or an init failure `bootstrap` swallowed.
/// The portal renders its designed unavailable state instead of crashing.
@immutable
class AdminBackendUnavailable implements Exception {
  const AdminBackendUnavailable();

  @override
  String toString() => 'AdminBackendUnavailable';
}

class AdminRepository {
  AdminRepository({
    FirebaseFirestore? db,
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
  }) : _db = db ?? FirebaseFirestore.instance,
       _fns = functions ?? FirebaseFunctions.instanceFor(region: _region),
       _auth = auth ?? FirebaseAuth.instance;

  /// Firestore is pinned to Mumbai (`04 §1`); a callable anywhere else would
  /// pay a cross-region hop on every approval.
  static const _region = 'asia-south1';

  static const _pending = 'pending';

  final FirebaseFirestore _db;
  final FirebaseFunctions _fns;
  final FirebaseAuth _auth;

  String? get currentUid => _auth.currentUser?.uid;

  /// The queue: `applications` where `status == 'pending'`, oldest first.
  ///
  /// `submittedAt asc` is not a preference — `02 §6.3` orders the pending
  /// segment that way so nobody waits longest simply because they applied
  /// first. Served by composite index #25 (`04 §9`), which is committed to
  /// `firestore.indexes.json`; without it this query fails loudly rather
  /// than silently returning a partial queue.
  ///
  /// Every stream carries a `limit()` (FR-278).
  Stream<PendingQueue> watchPending({required int limit}) => _db
      .collection('applications')
      .where('status', isEqualTo: _pending)
      .orderBy('submittedAt')
      .limit(limit)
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
        (snap) => PendingQueue(
          items: snap.docs.map(_toPendingApplication).toList(growable: false),
          fromCache: snap.metadata.isFromCache,
        ),
      );

  /// The true number waiting, via an aggregation query (FR-280) — a naive
  /// count would bill one read per document every time the More tab opens.
  Future<int> pendingCount() async {
    final snap = await _db
        .collection('applications')
        .where('status', isEqualTo: _pending)
        .count()
        .get();
    return snap.count ?? 0;
  }

  /// The full record an admin reads before deciding (`14 §4.3`): two gets,
  /// `users/{uid}` for the person and `applications/{uid}` for the envelope.
  ///
  /// Returns null when the application is gone — another admin decided it
  /// while this one was reading, which the detail screen states plainly.
  Future<ApplicantDossier?> loadApplicant(String uid) async {
    final userSnap = await _db.doc('users/$uid').get();
    final appSnap = await _db.doc('applications/$uid').get();
    if (!userSnap.exists && !appSnap.exists) return null;

    final user = userSnap.data() ?? const <String, dynamic>{};
    final app = appSnap.data() ?? const <String, dynamic>{};
    // `04 §5` freezes the submitted values in `formData`; the deployed
    // `submitRegistration` writes the live shape without it. Read the
    // snapshot first when present — it is what the committee is deciding on
    // — and fall back to the member record, which stays editable.
    final form = app['formData'];
    final frozen = form is Map ? form : const <Object?, Object?>{};

    String field(String key) =>
        _string(frozen[key]) ?? _string(user[key]) ?? '';

    return ApplicantDossier(
      uid: uid,
      displayName:
          _string(app['displayName']) ??
          _string(frozen['displayName']) ??
          _string(user['displayName']) ??
          '',
      email: field('email'),
      phoneE164: field('phoneE164'),
      phoneRaw: field('phoneRaw'),
      address: field('address'),
      yearOfBirth: _int(frozen['yearOfBirth']) ?? _int(user['yearOfBirth']),
      localePref: _string(app['locale']) ?? _string(user['localePref']) ?? 'en',
      submittedAt: _dateTime(app['submittedAt']),
      remarks: _string(app['remarks']) ?? '',
      isSelf: currentUid != null && currentUid == uid,
      fromCache: userSnap.metadata.isFromCache || appSnap.metadata.isFromCache,
    );
  }

  /// The approval moment. `decideApplication` is the only sanctioned path:
  /// the client may never write `users/{uid}.status`, `roles/{uid}` or
  /// `applications/{uid}` itself, and the rules deny it (FR-285).
  ///
  /// Payload shape read from `functions/src/membership.ts`, not guessed:
  /// `{uid, approve: bool, remarks?: string}`. A rejection with no remarks is
  /// refused server-side with `rejection_needs_reason`, because the applicant
  /// reads those words verbatim (`14 §4.5`).
  Future<void> decide({
    required String uid,
    required bool approve,
    String? remarks,
  }) async {
    // `04 §1`: bidi controls are never persisted and every stored string
    // carries ASCII digits only — an Urdu keyboard emits U+06F0–U+06F9, and a
    // rejection reason is stored, emailed and rendered back to the applicant.
    // [AdminText.block] keeps the paragraph breaks an admin typed.
    final reason = AdminText.block(remarks ?? '');
    try {
      await _fns.httpsCallable('decideApplication').call<void>({
        'uid': uid,
        'approve': approve,
        if (reason.isNotEmpty) 'remarks': reason,
      });
    } on FirebaseFunctionsException catch (e) {
      throw AdminDecisionException(_mapDecisionError(e), code: e.code);
    } on FirebaseException catch (e) {
      throw AdminDecisionException(AdminDecisionError.unknown, code: e.code);
    }
  }

  /// The callable puts the specific reason in `message` and the transport
  /// class in `code`; both are read, message first, because two different
  /// refusals share `permission-denied`.
  AdminDecisionError _mapDecisionError(FirebaseFunctionsException e) {
    switch (e.message) {
      case 'no_self_decision':
        return AdminDecisionError.selfDecision;
      case 'admin_required':
        return AdminDecisionError.notAdmin;
      case 'no_application':
        return AdminDecisionError.noApplication;
      case 'rejection_needs_reason':
        return AdminDecisionError.reasonRequired;
      case 'sign_in_required':
        return AdminDecisionError.signInRequired;
    }
    switch (e.code) {
      case 'permission-denied':
        return AdminDecisionError.notAdmin;
      case 'not-found':
        return AdminDecisionError.noApplication;
      case 'unauthenticated':
        return AdminDecisionError.signInRequired;
      case 'unavailable':
      case 'deadline-exceeded':
        return AdminDecisionError.unreachable;
    }
    return AdminDecisionError.unknown;
  }

  static PendingApplication _toPendingApplication(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final form = data['formData'];
    final frozen = form is Map ? form : const <Object?, Object?>{};
    return PendingApplication(
      uid: doc.id,
      displayName:
          _string(data['displayName']) ?? _string(frozen['displayName']) ?? '',
      submittedAt: _dateTime(data['submittedAt']),
    );
  }

  static String? _string(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _int(Object? value) => switch (value) {
    final int v => v,
    final num v => v.toInt(),
    _ => null,
  };

  static DateTime? _dateTime(Object? value) =>
      value is Timestamp ? value.toDate() : null;
}

/// Null when no Firebase app exists, so every admin surface can render its
/// designed unavailable state instead of throwing on construction. Failing
/// this way round is deliberate: an admin portal that cannot reach the
/// backend must say so, not appear to work.
final adminRepositoryProvider = Provider<AdminRepository?>((ref) {
  try {
    Firebase.app();
  } catch (_) {
    return null;
  }
  return AdminRepository();
});

/// How many rows the queue currently streams. Starts at one page (FR-278)
/// and grows in page-sized steps when the admin asks for more, so the
/// listener never becomes unbounded.
class PendingQueueLimit extends Notifier<int> {
  /// `02 §6.1` FR-278: admin lists paginate 25 per page.
  static const page = 25;

  @override
  int build() => page;

  void showMore() => state = state + page;
}

final pendingQueueLimitProvider = NotifierProvider<PendingQueueLimit, int>(
  PendingQueueLimit.new,
);

/// Riverpod 3 retries a failing provider by default — ten times, backing off
/// to 6.4 s, and it reports `AsyncLoading` the whole while. On this screen
/// that would mean roughly half a minute of skeleton rows and no explanation
/// before the designed error state ever appeared, which is exactly the silent
/// failure the contract forbids (`15 §6`: every screen has a designed error
/// state; errors are honest and actionable).
///
/// The Firestore SDK already reconnects its own listeners, so the retry buys
/// nothing here and costs the truth. Every admin surface therefore surfaces
/// the failure at once and offers an explicit Retry, which is a plain
/// `ref.invalidate` — a decision the committee makes, not one made for them.
Duration? _noAutoRetry(int retryCount, Object error) => null;

/// The live pending queue. Auto-disposed, so leaving the portal closes the
/// Firestore listener rather than billing for it in the background.
final pendingApplicationsProvider = StreamProvider.autoDispose<PendingQueue>((
  ref,
) {
  final repo = ref.watch(adminRepositoryProvider);
  if (repo == null) {
    return Stream<PendingQueue>.error(const AdminBackendUnavailable());
  }
  return repo.watchPending(limit: ref.watch(pendingQueueLimitProvider));
}, retry: _noAutoRetry);

/// The badge on the More row and the portal card. A failure here is silent
/// by design — the queue itself reports the truth; a decorative counter must
/// never become a second error surface.
final pendingApplicationsCountProvider = FutureProvider.autoDispose<int>((ref) {
  final repo = ref.watch(adminRepositoryProvider);
  if (repo == null) throw const AdminBackendUnavailable();
  return repo.pendingCount();
}, retry: _noAutoRetry);

/// One applicant dossier, keyed by uid.
final applicantDossierProvider = FutureProvider.autoDispose
    .family<ApplicantDossier?, String>((ref, uid) {
      final repo = ref.watch(adminRepositoryProvider);
      if (repo == null) throw const AdminBackendUnavailable();
      return repo.loadApplicant(uid);
    }, retry: _noAutoRetry);
