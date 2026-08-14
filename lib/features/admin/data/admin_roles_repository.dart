/// The ONLY place the admin-roles surface touches Firebase (contract §6
/// repository rule). `admin_roles_screen.dart` reads the providers at the foot
/// of this file and never imports a Firebase type.
///
/// Authority: `docs/02-SPECIFICATION.md` §6.13 (`ADL`, FR-350…FR-353),
/// `docs/05-SECURITY.md` §10 (invariants I1, I2, I3, I5, I6),
/// `docs/14-ADMIN-GUIDE.md` §9, and `functions/src/membership.ts`
/// (`setAdminRole`) — whose payload and refusal strings are read from the
/// deployed source, never guessed.
///
/// **Nothing here is a security boundary.** `firestore.rules` admits only
/// `t3()` to `roles` (list) and to the whole `users` collection, and
/// `setAdminRole` re-asserts the admin role server-side inside a transaction.
/// This class only decides what the committee is *shown*, and shows every
/// invariant *before* it can be tripped rather than after.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'admin_text.dart';

/// `users/{uid}.status` (`04 §3.1`) — the one fact that decides whether a
/// member may be promoted at all (invariant I5).
enum MemberStanding {
  approved,
  pending,
  rejected,

  /// The record carries no status, or one this build does not know. Treated
  /// exactly as "not approved": the callable is the authority and would refuse.
  unknown;

  static MemberStanding fromKey(Object? value) => switch (value) {
    'approved' => MemberStanding.approved,
    'pending' => MemberStanding.pending,
    'rejected' => MemberStanding.rejected,
    _ => MemberStanding.unknown,
  };
}

/// One person, as the roles screen holds them: enough to recognise a
/// neighbour, and nothing that belongs only on the full record.
@immutable
class AdminRoleMember {
  const AdminRoleMember({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.standing,
    required this.deceased,
    required this.isSelf,
  });

  final String uid;

  /// May be empty when a record predates the field; the row then falls back to
  /// the email, and to the uid, so a line is never blank and untappable.
  final String displayName;

  final String email;
  final MemberStanding standing;

  /// `04 §3.1` — a deceased member is kept as community history and excluded
  /// from every fan-out (FR-255). Promoting one would be both wrong and
  /// grotesque, so the control is withheld rather than left to be refused.
  final bool deceased;

  /// Invariants I2/I3 (`05 §10`): the callable refuses `target == caller` in
  /// both directions. Known here so the refusal is an explanation on screen
  /// rather than an error after a three-second hold.
  final bool isSelf;

  /// The name to put on the row. Never empty.
  String get label =>
      displayName.isNotEmpty ? displayName : (email.isNotEmpty ? email : uid);
}

/// The current admins, plus the two facts every control on the screen depends
/// on: how many there are (invariant I1) and whether this list reached the
/// server at all.
@immutable
class AdminRoster {
  const AdminRoster({required this.admins, required this.fromCache});

  final List<AdminRoleMember> admins;

  /// `02 §6.1` disables every admin write control offline, deliberately.
  /// Snapshot metadata is the honest signal: it answers "did this query reach
  /// the server", which is exactly what the next write needs.
  final bool fromCache;

  int get count => admins.length;

  /// Invariant I1 — `setAdminRole` refuses any demotion that would leave fewer
  /// than two admins. With exactly two, neither of them can be removed, and
  /// `docs/14 §9` asks the committee to keep **three**.
  bool get canRemoveAnAdmin => count > 2;

  bool get belowRecommended => count < 3;

  Set<String> get uids => {for (final admin in admins) admin.uid};
}

/// Why a role change did not go through, in terms the UI can translate.
///
/// Every one of these is a *deliberate* server refusal from
/// `functions/src/membership.ts`, not a fault — which is why `02 §6.13` says
/// the min-two refusal is shown as an explanatory panel and never as a red
/// error.
enum AdminRoleError {
  /// `failed-precondition` / `min_two_admins` — invariant I1.
  minTwoAdmins,

  /// `permission-denied` / `no_self_change` — invariants I2 and I3.
  selfChange,

  /// `failed-precondition` / `target_not_approved` — invariant I5.
  targetNotApproved,

  /// `permission-denied` / `admin_required`.
  notAdmin,

  /// `unauthenticated` / `sign_in_required`.
  signInRequired,

  /// The call never reached the server.
  unreachable,

  /// Anything else — shown with its code rather than swallowed.
  unknown,
}

@immutable
class AdminRoleException implements Exception {
  const AdminRoleException(this.error, {this.code});

  final AdminRoleError error;

  /// The callable status code, e.g. `failed-precondition`. Null when the
  /// failure never produced one.
  final String? code;

  @override
  String toString() => 'AdminRoleException(${error.name}, code: $code)';
}

/// Raised when the app is running without a configured Firebase project, so
/// the screen renders its designed unavailable state instead of throwing on
/// construction.
@immutable
class AdminRolesUnavailable implements Exception {
  const AdminRolesUnavailable();

  @override
  String toString() => 'AdminRolesUnavailable';
}

class AdminRolesRepository {
  AdminRolesRepository({
    FirebaseFirestore? db,
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
  }) : _db = db ?? FirebaseFirestore.instance,
       _fns = functions ?? FirebaseFunctions.instanceFor(region: _region),
       _auth = auth ?? FirebaseAuth.instance;

  /// Firestore is pinned to Mumbai (`04 §1`); a callable anywhere else would
  /// pay a cross-region hop on every role change.
  static const _region = 'asia-south1';

  /// Every stream carries a `limit()` (FR-278). A committee that has reached
  /// fifty admins has a governance problem, not a pagination one — but the
  /// limit is here so the listener can never become unbounded.
  static const rosterLimit = 50;

  /// One page of search results (FR-278).
  static const searchLimit = 25;

  /// Below this the search does not run at all: a one-letter prefix over the
  /// whole membership is a scan, not a search.
  static const minQueryLength = 2;

  /// U+F8FF - a private-use code point that sorts above every character a
  /// stored name contains, so `[q, q + this]` is exactly the prefix range and
  /// nothing beyond it. Written as an escape and never as a literal: an
  /// invisible character inside a string literal is an editing hazard (the
  /// house rule in `lib/core/l10n/bidi.dart`).
  static const _prefixCeiling = '\uF8FF';

  final FirebaseFirestore _db;
  final FirebaseFunctions _fns;
  final FirebaseAuth _auth;

  String? get currentUid => _auth.currentUser?.uid;

  /// The live roster: `roles` where `admin == true`, hydrated with each
  /// person's `users/{uid}` record so the list reads as names rather than uids.
  ///
  /// `roles/{uid}` carries only `{approved, admin}` (`functions/src/shared.ts`
  /// `applyPrivileges`) — there is **no** `since` timestamp on it, so this
  /// screen does not claim one. `02 §6.13` asks for one; inventing a date is
  /// worse than omitting it.
  Stream<AdminRoster> watchAdmins() => _db
      .collection('roles')
      .where('admin', isEqualTo: true)
      .limit(rosterLimit)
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
      .asyncMap(_hydrate);

  Future<AdminRoster> _hydrate(QuerySnapshot<Map<String, dynamic>> snap) async {
    final uids = snap.docs.map((doc) => doc.id).toList(growable: false);
    final people = await Future.wait(
      uids.map((uid) => _db.doc('users/$uid').get()),
    );
    final admins = [
      for (var i = 0; i < uids.length; i++)
        _member(uids[i], people[i].data() ?? const <String, dynamic>{}),
    ]..sort(_byLabel);
    return AdminRoster(admins: admins, fromCache: snap.metadata.isFromCache);
  }

  /// FR-399, within what the deployed rules actually permit.
  ///
  /// `users` carries **no `searchTokens`** (`04 §3.1`), so this is exact-plus-
  /// prefix and never cross-script — the screen says so rather than leaving an
  /// admin to conclude the member is not registered.
  ///
  /// Two lookups, chosen by the query itself:
  ///  * an address (`@`) → an equality on `email`, which is stored lower-cased;
  ///  * anything else → a prefix range on `displayName`.
  ///
  /// **No `status` filter.** Filtering to `approved` would need a composite
  /// index that is not in `firestore.indexes.json`, and would also *hide* the
  /// pending member the admin is looking for — leaving them to conclude the
  /// person never registered. The row is shown instead, with promotion
  /// withheld and invariant I5 stated on it (`14 §9`: approve them first).
  Future<List<AdminRoleMember>> searchMembers(String rawQuery) async {
    final query = AdminText.line(rawQuery);
    if (query.length < minQueryLength) return const [];

    final users = _db.collection('users');
    final Query<Map<String, dynamic>> search = query.contains('@')
        ? users.where('email', isEqualTo: query.toLowerCase())
        : users.orderBy('displayName').startAt([query]).endAt([
            '$query$_prefixCeiling',
          ]);

    final snap = await search.limit(searchLimit).get();
    return [for (final doc in snap.docs) _member(doc.id, doc.data())]
      ..sort(_byLabel);
  }

  /// The promotion and the demotion. `setAdminRole` is the only sanctioned
  /// path: the client may never write `roles/{uid}` or a custom claim, and the
  /// rules deny it outright (`allow write: if false`).
  ///
  /// Payload shape read from `functions/src/membership.ts`, not guessed:
  /// `{uid, admin: bool}`. Every refusal below is a server-side invariant,
  /// and each is mapped to a sentence rather than shown as a raw code.
  Future<void> setAdmin({required String uid, required bool admin}) async {
    try {
      await _fns.httpsCallable('setAdminRole').call<void>({
        'uid': uid,
        'admin': admin,
      });
    } on FirebaseFunctionsException catch (e) {
      throw AdminRoleException(_mapError(e), code: e.code);
    } on FirebaseException catch (e) {
      throw AdminRoleException(AdminRoleError.unknown, code: e.code);
    }
  }

  /// The callable puts the specific reason in `message` and the transport
  /// class in `code`; both are read, message first, because two different
  /// refusals share `failed-precondition` and two more share
  /// `permission-denied`.
  AdminRoleError _mapError(FirebaseFunctionsException e) {
    switch (e.message) {
      case 'min_two_admins':
        return AdminRoleError.minTwoAdmins;
      case 'no_self_change':
        return AdminRoleError.selfChange;
      case 'target_not_approved':
        return AdminRoleError.targetNotApproved;
      case 'admin_required':
        return AdminRoleError.notAdmin;
      case 'sign_in_required':
        return AdminRoleError.signInRequired;
    }
    switch (e.code) {
      case 'permission-denied':
        return AdminRoleError.notAdmin;
      case 'unauthenticated':
        return AdminRoleError.signInRequired;
      case 'unavailable':
      case 'deadline-exceeded':
        return AdminRoleError.unreachable;
    }
    return AdminRoleError.unknown;
  }

  AdminRoleMember _member(String uid, Map<String, dynamic> data) =>
      AdminRoleMember(
        uid: uid,
        displayName: _string(data['displayName']) ?? '',
        email: _string(data['email']) ?? '',
        standing: MemberStanding.fromKey(data['status']),
        deceased: data['deceased'] == true,
        isSelf: currentUid != null && currentUid == uid,
      );

  /// Alphabetical by the label actually rendered, case-folded. Not by uid:
  /// a list of people is read by name.
  static int _byLabel(AdminRoleMember a, AdminRoleMember b) =>
      a.label.toLowerCase().compareTo(b.label.toLowerCase());

  static String? _string(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

// ── providers ──────────────────────────────────────────────────────────────

/// Null when no Firebase app exists, so the screen can render its designed
/// unavailable state instead of throwing on construction.
final adminRolesRepositoryProvider = Provider<AdminRolesRepository?>((ref) {
  try {
    Firebase.app();
  } catch (_) {
    return null;
  }
  return AdminRolesRepository();
});

/// Riverpod 3 retries a failing provider ten times with backoff and reports
/// `AsyncLoading` throughout, which would hide the designed error state behind
/// half a minute of skeleton rows. The Firestore SDK already reconnects its
/// own listeners, so the retry buys nothing and costs the truth.
Duration? _noAutoRetry(int retryCount, Object error) => null;

/// The live list of admins. Auto-disposed, so leaving the screen closes the
/// listener rather than billing for it in the background.
final adminRosterProvider = StreamProvider.autoDispose<AdminRoster>((ref) {
  final repo = ref.watch(adminRolesRepositoryProvider);
  if (repo == null) {
    return Stream<AdminRoster>.error(const AdminRolesUnavailable());
  }
  return repo.watchAdmins();
}, retry: _noAutoRetry);

/// One search, keyed by the query. Auto-disposed and family-keyed, so an
/// abandoned query is collected instead of held for the session.
final memberSearchProvider = FutureProvider.autoDispose
    .family<List<AdminRoleMember>, String>((ref, query) {
      final repo = ref.watch(adminRolesRepositoryProvider);
      if (repo == null) throw const AdminRolesUnavailable();
      return repo.searchMembers(query);
    }, retry: _noAutoRetry);
