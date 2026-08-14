/// What a notification tap means, once it has been proved safe.
///
/// FR-044: every notification carries `{type, refId}` and a route, and the
/// route is **validated against a whitelist before navigation**. A push
/// payload is attacker-influenced data in the general case — it arrives from
/// the network and is handed straight to a navigator — so nothing in this file
/// trusts it. An unrecognised type, a malformed id or a route that is not one
/// of ours resolves to `null` and the app opens normally.
///
/// Deliberately free of Flutter and Firebase imports: it is the seam between
/// the messaging plugin and the UI, and it stays testable without either.
library;

/// `users/{uid}/notifications.type` — docs/04 §3.2.
///
/// Deliberately NOT the same enum as `NotificationKind` in
/// `lib/features/notifications/domain/`, which reads the same field out of
/// Firestore. This one validates a payload arriving over the network and lives
/// in `core/`, so it cannot import from a feature without inverting the layer
/// rule (docs/03 §1). They must stay in step; neither may be deleted for the
/// other.
enum PushType {
  event,
  announcement,
  application,
  system;

  static PushType? parse(String? raw) => switch (raw) {
    'event' => PushType.event,
    'announcement' => PushType.announcement,
    'application' => PushType.application,
    'system' => PushType.system,
    _ => null,
  };

  /// Whether opening this needs an approved membership. Nohas, Gallery and a
  /// member's own application updates are open to every signed-in tier
  /// (ADR-0001); majalis and announcements are not.
  bool get isGated => this == PushType.event || this == PushType.announcement;
}

/// A validated tap target.
class PushIntent {
  const PushIntent({required this.type, required this.route, this.refId});

  final PushType type;

  /// One of the whitelisted patterns in [PushRoutes], never the raw payload.
  final String route;

  /// The target document, when the route has one.
  final String? refId;

  @override
  String toString() => 'PushIntent($type, $route)';

  @override
  bool operator ==(Object other) =>
      other is PushIntent &&
      other.type == type &&
      other.route == route &&
      other.refId == refId;

  @override
  int get hashCode => Object.hash(type, route, refId);
}

/// The route-pattern whitelist. Adding a pattern here is the ONLY way a push
/// can reach a new screen.
abstract final class PushRoutes {
  static const home = '/home';
  static const notifications = '/notifications';

  /// Firestore auto-ids are 20 chars of `[A-Za-z0-9]`; admin-chosen ids are
  /// not a thing in this app. Bounded and character-classed so a crafted id
  /// can never carry a path segment, a query string or a traversal.
  static final _id = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  static bool isValidId(String? id) => id != null && _id.hasMatch(id);

  /// Resolves a payload to an intent, or null if anything about it is wrong.
  ///
  /// The `route` field of the payload is checked for AGREEMENT with the type
  /// and id rather than trusted: the route we navigate to is always one this
  /// function builds, never one the message supplied.
  static PushIntent? resolve({String? type, String? refId, String? route}) {
    final parsed = PushType.parse(type);
    if (parsed == null) return null;

    switch (parsed) {
      case PushType.event:
        if (!isValidId(refId)) return null;
        final built = '/events/$refId';
        if (route != null && route != built) return null;
        return PushIntent(type: parsed, route: built, refId: refId);

      case PushType.announcement:
        if (!isValidId(refId)) return null;
        final built = '/announcements/$refId';
        if (route != null && route != built) return null;
        return PushIntent(type: parsed, route: built, refId: refId);

      case PushType.application:
        // Always home: the status card is where a decision is explained, and
        // it is the one screen every tier can reach.
        return PushIntent(type: parsed, route: home, refId: refId);

      case PushType.system:
        return PushIntent(type: parsed, route: notifications, refId: refId);
    }
  }
}
