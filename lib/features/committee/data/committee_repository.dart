import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/l10n/localized_text.dart';

/// One office-holder as the roster renders them (`04 §7.5`).
///
/// ADR-0021 D2: a committee entry is a name, a designation and optionally a
/// phone. `whatsappE164` is not read — the field survives in the rules so
/// older documents stay valid, but nothing member-facing shows it.
class CommitteeMember {
  const CommitteeMember({
    required this.id,
    required this.name,
    required this.designation,
    this.phoneE164,
    this.photoUrl,
  });

  final String id;
  final LocalizedText name;
  final LocalizedText designation;

  /// E.164, exactly as stored. Published only with the person's agreement
  /// (docs/14 §7), which the editor states above the field every time.
  final String? phoneE164;

  final String? photoUrl;
}

class CommitteeRoster {
  const CommitteeRoster({required this.members, required this.fromCache});

  static const empty = CommitteeRoster(members: [], fromCache: false);

  final List<CommitteeMember> members;

  /// Whether THIS snapshot came from the on-device cache — the honest offline
  /// signal, read from metadata rather than from a connectivity plugin.
  final bool fromCache;

  bool get isEmpty => members.isEmpty;
}

enum CommitteeFailureKind { permissionDenied, offline, unknown }

class CommitteeFailure implements Exception {
  const CommitteeFailure(this.kind, {this.code});

  final CommitteeFailureKind kind;
  final String? code;

  @override
  String toString() => 'CommitteeFailure($kind, $code)';
}

/// The ONLY place the member-facing roster touches Firestore (contract §6).
///
/// `committee` is tier 2 in the rules: `t2() && resource.data.status ==
/// 'published'`. The query therefore filters on `status` — a list that did
/// not would be refused outright — and orders by `sortOrder`, served by the
/// committed `committee (status ASC, sortOrder ASC)` index.
class CommitteeRepository {
  CommitteeRepository({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<CommitteeRoster> watchPublished({int limit = 50}) => _db
      .collection('committee')
      .where('status', isEqualTo: 'published')
      .orderBy('sortOrder')
      .limit(limit)
      .snapshots(includeMetadataChanges: true)
      .map(
        (snap) => CommitteeRoster(
          members: snap.docs
              .map((d) => _memberFrom(d.id, d.data()))
              .toList(growable: false),
          fromCache: snap.metadata.isFromCache,
        ),
      )
      .handleError(_rethrowAsFailure);

  static Never _rethrowAsFailure(Object error) {
    if (error is FirebaseException) {
      throw CommitteeFailure(switch (error.code) {
        'permission-denied' => CommitteeFailureKind.permissionDenied,
        'unavailable' || 'deadline-exceeded' => CommitteeFailureKind.offline,
        _ => CommitteeFailureKind.unknown,
      }, code: error.code);
    }
    throw CommitteeFailure(CommitteeFailureKind.unknown, code: '$error');
  }

  static CommitteeMember _memberFrom(String id, Map<String, dynamic> d) =>
      CommitteeMember(
        id: id,
        name: LocalizedText.fromMap(d['name']),
        designation: LocalizedText.fromMap(d['designation']),
        phoneE164: _e164OrNull(d['phoneE164']),
        photoUrl: _stringOrNull(d['photoUrl']),
      );

  /// The rules' own pattern. A stored value that does not match is not
  /// dialled: the `tel:` handler receives exactly the shape `04 §3.1` fixes.
  static final _e164 = RegExp(r'^\+[1-9]\d{7,14}$');

  static String? _e164OrNull(Object? value) {
    final text = _stringOrNull(value);
    return text != null && _e164.hasMatch(text) ? text : null;
  }

  static String? _stringOrNull(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

/// The one platform hand-off the roster offers: a call.
///
/// `tel:` rather than `whatsapp://` (ADR-0021 D2): one number per person, and
/// the dialler is the app every phone has. Returns false rather than
/// throwing, so a tablet with no dialler gets a sentence, not a crash.
abstract final class CommitteeLinks {
  static Uri dial(String phoneE164) => Uri(scheme: 'tel', path: phoneE164);

  static Future<bool> call(String phoneE164) async {
    try {
      return await launchUrl(
        dial(phoneE164),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}

// ── providers ──────────────────────────────────────────────────────────────

/// Null when no Firebase app exists, so the screen renders its designed empty
/// state rather than an error.
final committeeRepositoryProvider = Provider<CommitteeRepository?>((ref) {
  try {
    Firebase.app(); // throws when initializeApp never ran
  } catch (_) {
    return null;
  }
  return CommitteeRepository();
});

/// Riverpod 3 retries a failing provider ten times with backoff and reports
/// `AsyncLoading` throughout, which would hide the designed error state. The
/// Firestore SDK reconnects its own listeners; the retry buys nothing.
Duration? _noAutoRetry(int retryCount, Object error) => null;

/// The published roster. A member who is not approved issues NO read against
/// `committee` — the rules would refuse it, and a refused read is a billed
/// read and a console full of `permission-denied`.
final committeeRosterProvider = StreamProvider.autoDispose<CommitteeRoster>((
  ref,
) {
  if (!ref.watch(authTierProvider).isApproved) {
    return Stream.value(CommitteeRoster.empty);
  }
  final repo = ref.watch(committeeRepositoryProvider);
  if (repo == null) return Stream.value(CommitteeRoster.empty);
  return repo.watchPublished();
}, retry: _noAutoRetry);
