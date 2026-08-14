import '../../../core/l10n/localized_text.dart';

/// `users/{uid}/notifications/{id}.type` (`04 §3.2`).
///
/// Drives the row glyph and, with `refId`, the route. `system` is the
/// feed-only kind: a message with no push behind it.
enum NotificationKind {
  event('event'),
  announcement('announcement'),
  application('application'),
  system('system');

  const NotificationKind(this.key);

  final String key;

  static NotificationKind fromKey(String? key) {
    for (final kind in NotificationKind.values) {
      if (kind.key == key) return kind;
    }
    return NotificationKind.system;
  }
}

/// One row of the in-app feed.
///
/// Named `MemberNotification` rather than `Notification` because the Material
/// barrel already exports Flutter's own `Notification`, and a screen that
/// shadows it silently breaks every `NotificationListener` beneath it.
class MemberNotification {
  const MemberNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.route,
    required this.read,
    this.refId,
    this.createdAt,
  });

  final String id;
  final NotificationKind kind;
  final LocalizedText title;
  final LocalizedText body;

  /// A `go_router`-shaped path written by the Function. **Never navigated to
  /// directly** — it is matched against the whitelist in
  /// [NotificationRoutes] first (FR-240).
  final String route;

  final bool read;
  final String? refId;

  /// Null for the instant between an optimistic local write and the server
  /// timestamp landing — Firestore reports `serverTimestamp()` as null in the
  /// local snapshot that precedes the round trip.
  final DateTime? createdAt;
}

/// A page of the feed plus whether it came from the local cache.
class NotificationFeed {
  const NotificationFeed({
    required this.items,
    this.fromCache = false,
    this.hasMore = false,
  });

  static const empty = NotificationFeed(items: <MemberNotification>[]);

  final List<MemberNotification> items;
  final bool fromCache;
  final bool hasMore;

  bool get isEmpty => items.isEmpty;

  Iterable<MemberNotification> get unread => items.where((n) => !n.read);

  bool get hasUnread => items.any((n) => !n.read);
}

/// FR-240 — a stored `route` is server-written, but it is still data, and data
/// is never handed straight to a navigator. Only routes this whitelist
/// recognises can move a member anywhere.
abstract final class NotificationRoutes {
  /// Firestore auto-IDs are 20 chars of `[A-Za-z0-9]`; the bound is generous
  /// and the character class is closed, so no path traversal or scheme can
  /// survive it.
  static final _event = RegExp(r'^/events/([A-Za-z0-9_-]{1,64})$');

  /// The majlis this notification points at, or null when it points anywhere
  /// else — in which case tapping the row marks it read and does nothing more.
  /// Doing nothing is a valid outcome; navigating somewhere unintended is not.
  static String? majlisId(String route) =>
      _event.firstMatch(route.trim())?.group(1);
}

/// Why the feed could not be read or written.
enum NotificationFailureKind { offline, notSignedIn, permissionDenied, unknown }

class NotificationFailure implements Exception {
  const NotificationFailure(this.kind, {this.code});

  final NotificationFailureKind kind;
  final String? code;

  @override
  String toString() => 'NotificationFailure(${kind.name}, $code)';
}
