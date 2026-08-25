import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/l10n/localized_text.dart';
import '../domain/majlis.dart';

/// The ONLY place the member-facing majalis screens touch Firestore
/// (contract §6). Every screen reads the providers at the foot of this file
/// and none of them can name a Firebase type.
///
/// Two constraints from the deployed `firestore.rules` shape every query here:
///
///  1. `events` is **tier 2**: `t2() && resource.data.status in
///     ['published','cancelled']`. Members read published AND cancelled — a
///     cancellation must stay visible (FR-142) — and never a draft.
///  2. A member who is not approved must issue **no read against `events` at
///     all** (FR-133), not even a failing one: it would bill a read and fill
///     the console with `permission-denied`. That gate lives in the providers,
///     not in the widgets, so no screen can forget it.
///
/// Every query carries a `limit()` (EC-077) and an `orderBy` that matches a
/// committed composite index in `firestore.indexes.json` — indexes are
/// deployed from git, never created by clicking a console error link.
class MajalisRepository {
  MajalisRepository({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Both statuses a member may read. Kept as one constant so a query can
  /// never drift out of step with the rule that authorises it.
  static const memberVisibleStatuses = <String>['published', 'cancelled'];

  Query<Map<String, dynamic>> get _events => _db.collection('events');

  /// Upcoming: everything from the start of the current community day
  /// onwards, ascending. The boundary is 04:00 venue-local, not midnight, so
  /// a 20:00–23:00 majlis is still "today" at 22:45 (AC-MJL-2) and an
  /// all-night programme appears exactly once (AC-MJL-3).
  ///
  /// Served by the committed `events (status ASC, startAt ASC)` index.
  Stream<MajalisFeed> watchUpcoming({int limit = 20, DateTime? now}) {
    final from = VenueTime.communityDayStart(now?.toUtc() ?? DateTime.now());
    return _watch(
      _events
          .where('status', whereIn: memberVisibleStatuses)
          .where('startAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
          .orderBy('startAt')
          .limit(limit),
      limit,
    );
  }

  /// Past: everything before the current community day, newest first.
  /// Served by `events (status ASC, startAt DESC)`.
  Stream<MajalisFeed> watchPast({int limit = 20, DateTime? now}) {
    final before = VenueTime.communityDayStart(now?.toUtc() ?? DateTime.now());
    return _watch(
      _events
          .where('status', whereIn: memberVisibleStatuses)
          .where('startAt', isLessThan: Timestamp.fromDate(before))
          .orderBy('startAt', descending: true)
          .limit(limit),
      limit,
    );
  }

  /// One majlis, live. The detail screen listens rather than reading once so
  /// that a cancellation entered by the committee while a member has the
  /// screen open appears immediately — that is the whole point of showing a
  /// cancellation at all. Emits `null` when the document is gone.
  Stream<Majlis?> watchOne(String id) => _db
      .collection('events')
      .doc(id)
      .snapshots(includeMetadataChanges: true)
      .map((doc) => doc.exists ? _majlisFrom(doc.id, doc.data()) : null)
      .handleError(_rethrowAsFailure);

  Stream<MajalisFeed> _watch(Query<Map<String, dynamic>> query, int limit) =>
      query
          .snapshots(includeMetadataChanges: true)
          .map(
            (snap) => MajalisFeed(
              items: snap.docs
                  .map((d) => _majlisFrom(d.id, d.data()))
                  .toList(growable: false),
              fromCache: snap.metadata.isFromCache,
              hasMore: snap.docs.length >= limit,
            ),
          )
          .handleError(_rethrowAsFailure);

  static Never _rethrowAsFailure(Object error) {
    if (error is FirebaseException) {
      throw MajalisFailure(switch (error.code) {
        'permission-denied' => MajalisFailureKind.permissionDenied,
        'unavailable' || 'deadline-exceeded' => MajalisFailureKind.offline,
        _ => MajalisFailureKind.unknown,
      }, code: error.code);
    }
    throw MajalisFailure(MajalisFailureKind.unknown, code: '$error');
  }

  static Majlis _majlisFrom(String id, Map<String, dynamic>? data) {
    final d = data ?? const <String, dynamic>{};
    final hijri = d['hijri'];
    final hijriMap = hijri is Map ? hijri : const <String, Object?>{};
    final geo = d['geo'];
    final start =
        _dateOf(d['startAt']) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    // `endAt` is required by the rules, but a document written before that
    // rule landed would strand the "is it live" test. Two hours is the
    // editor's own default span, so the fallback matches what the committee
    // would have typed.
    final end = _dateOf(d['endAt']) ?? start.add(const Duration(hours: 2));
    return Majlis(
      id: id,
      title: LocalizedText.fromMap(d['title']),
      description: LocalizedText.fromMap(d['description']),
      speaker: LocalizedText.fromMap(d['speaker']),
      venueName: LocalizedText.fromMap(d['venueName']),
      startAt: start,
      endAt: end,
      tzId: d['tzId'] is String ? d['tzId'] as String : VenueTime.zoneId,
      localDayKey: d['localDayKey'] is String
          ? d['localDayKey'] as String
          : VenueTime.dayKey(VenueTime.wallClock(start)),
      crossesMidnight: d['crossesMidnight'] == true,
      hijri: MajlisHijri(
        year: _intOf(hijriMap['y'], 0),
        month: _intOf(hijriMap['m'], 0),
        day: _intOf(hijriMap['d'], 0),
        label: LocalizedText.fromMap(hijriMap['label']),
        // `04 §6.3`: only `admin` renders plainly. Anything else — including a
        // missing source — must be marked approximate, because an unmarked
        // calculated date is a date a member might travel on.
        approximate: hijriMap['source'] != 'admin',
      ),
      mapUrl: _stringOrNull(d['mapUrl']),
      latitude: geo is GeoPoint ? geo.latitude : null,
      longitude: geo is GeoPoint ? geo.longitude : null,
      imageUrl: _stringOrNull(d['imageUrl']),
      thumbUrl: _stringOrNull(d['thumbUrl']),
      cancelled: d['status'] == 'cancelled',
    );
  }

  static DateTime? _dateOf(Object? value) =>
      value is Timestamp ? value.toDate().toUtc() : null;

  static int _intOf(Object? value, int fallback) =>
      value is int ? value : (value is num ? value.toInt() : fallback);

  static String? _stringOrNull(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

// ── providers ──────────────────────────────────────────────────────────────

/// Null when no Firebase app exists — an unconfigured desktop host, or an
/// init failure `bootstrap` deliberately swallowed. The screens then render
/// their designed empty state rather than an error: there is genuinely nothing
/// to show and nothing a member could do about it.
final majalisRepositoryProvider = Provider<MajalisRepository?>((ref) {
  try {
    Firebase.app(); // throws when initializeApp never ran
  } catch (_) {
    return null;
  }
  return MajalisRepository();
});

/// Riverpod 3 retries a failing provider ten times with backoff and reports
/// `AsyncLoading` throughout, which would hide the designed error state behind
/// half a minute of skeletons. The Firestore SDK already reconnects its own
/// listeners, so the retry buys nothing and costs the truth.
Duration? _noAutoRetry(int retryCount, Object error) => null;

/// FR-278-style paging: a growing window, so no listener is ever unbounded.
class MajalisPageLimit extends Notifier<int> {
  static const page = 20;

  /// "View all" on the Events screen. Still a bound (EC-077 — no listener is
  /// ever unbounded): ten pages is more than a season's programme, and a
  /// committee that exceeds it still has "Show more" underneath.
  static const all = page * 10;

  @override
  int build() => page;

  void showMore() => state = state + page;

  void showAll() => state = state < all ? all : state + page;
}

final upcomingMajalisLimitProvider = NotifierProvider<MajalisPageLimit, int>(
  MajalisPageLimit.new,
);
final pastMajalisLimitProvider = NotifierProvider<MajalisPageLimit, int>(
  MajalisPageLimit.new,
);

/// FR-133 — a member who is not approved reads nothing from `events`.
Stream<MajalisFeed>? _gate(Ref ref) {
  if (!ref.watch(authTierProvider).isApproved) {
    return Stream.value(MajalisFeed.empty);
  }
  if (ref.watch(majalisRepositoryProvider) == null) {
    return Stream.value(MajalisFeed.empty);
  }
  return null;
}

final upcomingMajalisProvider = StreamProvider.autoDispose<MajalisFeed>((ref) {
  return _gate(ref) ??
      ref
          .watch(majalisRepositoryProvider)!
          .watchUpcoming(limit: ref.watch(upcomingMajalisLimitProvider));
}, retry: _noAutoRetry);

final pastMajalisProvider = StreamProvider.autoDispose<MajalisFeed>((ref) {
  return _gate(ref) ??
      ref
          .watch(majalisRepositoryProvider)!
          .watchPast(limit: ref.watch(pastMajalisLimitProvider));
}, retry: _noAutoRetry);

/// The detail screen's live document. Keyed by ID so two majalis opened in one
/// session do not share a listener.
final majlisProvider = StreamProvider.autoDispose.family<Majlis?, String>((
  ref,
  id,
) {
  if (!ref.watch(authTierProvider).isApproved) {
    return Stream.value(null);
  }
  final repo = ref.watch(majalisRepositoryProvider);
  if (repo == null) return Stream.value(null);
  return repo.watchOne(id);
}, retry: _noAutoRetry);
