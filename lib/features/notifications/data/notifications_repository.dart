import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/l10n/localized_text.dart';
import '../domain/member_notification.dart';

/// The ONLY place the notifications feed touches Firestore (contract §6).
///
/// The deployed rule for `users/{userId}/notifications/{notifId}` is narrow and
/// this file is written against it, key for key:
///
/// ```
/// allow read, list: if signedIn() && userId == uid();
/// allow update: if signedIn() && userId == uid()
///   && chg().hasOnly(['read','readAt']) && d().read is bool && stamp('readAt');
/// allow create, delete: if false;   // FCM triggers only
/// ```
///
/// Three consequences that decide the whole implementation:
///
///  1. **`chg().hasOnly(['read','readAt'])`** — mark-as-read may touch those
///     two fields and nothing else. Not `updatedAt`, not a local echo of
///     anything. So [markRead] writes exactly two keys.
///  2. **`stamp('readAt')`** is `d().readAt == request.time`, which only
///     `FieldValue.serverTimestamp()` can satisfy. A device clock is refused
///     outright, and budget Android clocks drift (`04 §1`).
///  3. **The client may not create or delete.** Nothing here writes a
///     notification; the feed is whatever the Functions put there.
///
/// The feed is readable by **every signed-in account**, including
/// `applicationPending` — that is where an applicant learns their application
/// was received and later decided, so gating it on approval would silence the
/// one message a pending member is waiting for.
class NotificationsRepository {
  NotificationsRepository({FirebaseFirestore? db, FirebaseAuth? auth})
    : _db = db ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// FR-241 — Firestore commits at most 500 writes per batch.
  static const _batchLimit = 500;

  /// A guard, not a policy: even a pathological account cannot spin this
  /// loop forever on a phone the member is holding.
  static const _maxBatches = 10;

  CollectionReference<Map<String, dynamic>>? _feed() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    return _db.collection('users').doc(uid).collection('notifications');
  }

  /// Newest first, paged (spec §5.14 pages 30). `unreadOnly` is the Unread
  /// chip; it is a **server-side** filter served by the committed
  /// `notifications (read ASC, createdAt DESC)` index, so the chip narrows the
  /// query rather than hiding rows the app already paid to download.
  Stream<NotificationFeed> watch({int limit = 30, bool unreadOnly = false}) {
    final feed = _feed();
    if (feed == null) {
      return Stream<NotificationFeed>.error(
        const NotificationFailure(NotificationFailureKind.notSignedIn),
      );
    }
    Query<Map<String, dynamic>> query = feed;
    if (unreadOnly) query = query.where('read', isEqualTo: false);
    return query
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map(
          (snap) => NotificationFeed(
            items: snap.docs
                .map((doc) => _from(doc.id, doc.data()))
                .toList(growable: false),
            fromCache: snap.metadata.isFromCache,
            hasMore: snap.docs.length >= limit,
          ),
        )
        .handleError(_rethrowAsFailure);
  }

  /// FR-240. Exactly the two fields the rule permits, with the server clock.
  ///
  /// Not awaited to a server round trip by the caller: Firestore applies the
  /// write locally first, so the dot disappears on the frame of the tap and
  /// the write drains when the connection returns. That is the one place an
  /// optimistic write is right — losing a read marker is harmless, whereas an
  /// optimistic *approval* would not be.
  Future<void> markRead(String id) async {
    final feed = _feed();
    if (feed == null) {
      throw const NotificationFailure(NotificationFailureKind.notSignedIn);
    }
    try {
      await feed.doc(id).update({
        'read': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw NotificationFailure(_kindOf(e.code), code: e.code);
    }
  }

  /// FR-241 — batched at 500 writes per commit, looping until the unread
  /// query comes back short. AC-NTC-3 asks for 400 items without an ANR;
  /// batching keeps the main isolate free between commits.
  Future<void> markAllRead() async {
    final feed = _feed();
    if (feed == null) {
      throw const NotificationFailure(NotificationFailureKind.notSignedIn);
    }
    try {
      for (var pass = 0; pass < _maxBatches; pass++) {
        final unread = await feed
            .where('read', isEqualTo: false)
            .limit(_batchLimit)
            .get();
        if (unread.docs.isEmpty) return;
        final batch = _db.batch();
        for (final doc in unread.docs) {
          batch.update(doc.reference, {
            'read': true,
            'readAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
        if (unread.docs.length < _batchLimit) return;
      }
    } on FirebaseException catch (e) {
      throw NotificationFailure(_kindOf(e.code), code: e.code);
    }
  }

  static NotificationFailureKind _kindOf(String code) => switch (code) {
    'permission-denied' => NotificationFailureKind.permissionDenied,
    'unavailable' || 'deadline-exceeded' => NotificationFailureKind.offline,
    'unauthenticated' => NotificationFailureKind.notSignedIn,
    _ => NotificationFailureKind.unknown,
  };

  static Never _rethrowAsFailure(Object error) {
    if (error is NotificationFailure) throw error;
    if (error is FirebaseException) {
      throw NotificationFailure(_kindOf(error.code), code: error.code);
    }
    throw NotificationFailure(NotificationFailureKind.unknown, code: '$error');
  }

  static MemberNotification _from(String id, Map<String, dynamic> d) {
    return MemberNotification(
      id: id,
      kind: NotificationKind.fromKey(d['type'] as String?),
      title: LocalizedText.fromMap(d['title']),
      body: LocalizedText.fromMap(d['body']),
      route: d['route'] is String ? d['route'] as String : '',
      read: d['read'] == true,
      refId: d['refId'] is String ? d['refId'] as String : null,
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate().toUtc()
          : null,
    );
  }
}

// ── providers ──────────────────────────────────────────────────────────────

/// Null when no Firebase app exists.
final notificationsRepositoryProvider = Provider<NotificationsRepository?>((
  ref,
) {
  try {
    Firebase.app();
  } catch (_) {
    return null;
  }
  return NotificationsRepository();
});

Duration? _noAutoRetry(int retryCount, Object error) => null;

/// The Unread chip. A real query filter, not a decoration.
class NotificationFilter extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool unreadOnly) => state = unreadOnly;
}

final notificationUnreadOnlyProvider =
    NotifierProvider<NotificationFilter, bool>(NotificationFilter.new);

class NotificationsPageLimit extends Notifier<int> {
  static const page = 30;

  @override
  int build() => page;

  void showMore() => state = state + page;
}

final notificationsLimitProvider =
    NotifierProvider<NotificationsPageLimit, int>(NotificationsPageLimit.new);

/// The filtered feed the screen renders.
final notificationsProvider = StreamProvider.autoDispose<NotificationFeed>((
  ref,
) {
  final repo = ref.watch(notificationsRepositoryProvider);
  // Signed out, or no backend on this host: the designed empty state, not an
  // error. A member who is not signed in has no feed to fail at reading.
  if (repo == null ||
      ref.watch(authTierProvider) == AppAuthState.unauthenticated) {
    return Stream.value(NotificationFeed.empty);
  }
  return repo.watch(
    limit: ref.watch(notificationsLimitProvider),
    unreadOnly: ref.watch(notificationUnreadOnlyProvider),
  );
}, retry: _noAutoRetry);

/// FR-243 — there is no badge COUNT anywhere. One dot on the Home bell, and
/// this is what lights it.
///
/// Deliberately its own unfiltered listener rather than a read of
/// [notificationsProvider]: that one narrows to unread when the chip is on,
/// which would make the dot depend on which chip the member last tapped.
final hasUnreadNotificationsProvider = StreamProvider.autoDispose<bool>((ref) {
  final repo = ref.watch(notificationsRepositoryProvider);
  if (repo == null ||
      ref.watch(authTierProvider) == AppAuthState.unauthenticated) {
    return Stream.value(false);
  }
  // One document is enough to answer "is there anything unread".
  return repo
      .watch(limit: 1, unreadOnly: true)
      .map((feed) => feed.items.isNotEmpty)
      .handleError((Object _) {});
}, retry: _noAutoRetry);
