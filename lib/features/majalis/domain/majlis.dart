import '../../../core/l10n/localized_text.dart';
import '../../../core/time/venue_time.dart';

// Kept for every existing importer; VenueTime now lives in core/time so any
// feature (the Gallery's dates, for one) may use it without importing the
// majalis domain.
export '../../../core/time/venue_time.dart';

/// `events.hijri` (`04 §6.3`).
///
/// Hijri dates in India follow **local moon sighting**, not calculation, so
/// `source: 'admin'` is authoritative and renders plainly. Anything else must
/// be visibly marked approximate and may never be acted on.
class MajlisHijri {
  const MajlisHijri({
    required this.year,
    required this.month,
    required this.day,
    this.label = LocalizedText.empty,
    this.approximate = false,
  });

  final int year;
  final int month;
  final int day;

  /// The occasion name — "Shab-e-Ashur", "Chehlum", "Sham-e-Ghareeban".
  final LocalizedText label;

  /// True when `source != 'admin'`.
  final bool approximate;

  /// Month numbers outside 1–12 would index past the localised month names.
  bool get isUsable => month >= 1 && month <= 12 && day >= 1 && day <= 30;
}

/// One majlis, as every member-facing screen consumes it.
///
/// **No Firebase type appears here** (contract §6). The repository maps a
/// snapshot into this, so the list, the detail screen and the Home countdown
/// are all testable with plain data.
class Majlis {
  const Majlis({
    required this.id,
    required this.title,
    required this.venueName,
    required this.startAt,
    required this.endAt,
    required this.hijri,
    this.description = LocalizedText.empty,
    this.speaker = LocalizedText.empty,
    this.tzId = VenueTime.zoneId,
    this.localDayKey = '',
    this.crossesMidnight = false,
    this.mapUrl,
    this.latitude,
    this.longitude,
    this.imageUrl,
    this.thumbUrl,
    this.cancelled = false,
  });

  final String id;
  final LocalizedText title;
  final LocalizedText description;
  final LocalizedText speaker;
  final LocalizedText venueName;

  /// UTC instants, exactly as stored.
  final DateTime startAt;
  final DateTime endAt;

  final String tzId;
  final String localDayKey;
  final bool crossesMidnight;
  final MajlisHijri hijri;

  /// `https://` only, opened verbatim (FR-151).
  final String? mapUrl;

  /// `events.geo`, flattened out of the Firestore `GeoPoint`.
  final double? latitude;
  final double? longitude;

  final String? imageUrl;

  /// The 480 px derivative of [imageUrl], for cards. Absent on events whose
  /// image was set before it existed; [cardImage] falls back.
  final String? thumbUrl;

  String? get cardImage => thumbUrl ?? imageUrl;

  /// `status == 'cancelled'`. A cancellation stays visible; it is never
  /// silently removed (FR-142).
  final bool cancelled;

  DateTime get startWall => VenueTime.wallClock(startAt);
  DateTime get endWall => VenueTime.wallClock(endAt);

  /// FR-132 — computed from an instant the caller supplies, so the caller can
  /// pass a server-corrected clock rather than the raw device clock.
  bool isLiveAt(DateTime nowUtc) =>
      !cancelled &&
      !nowUtc.isBefore(startAt.toUtc()) &&
      !nowUtc.isAfter(endAt.toUtc());

  bool hasEndedAt(DateTime nowUtc) => nowUtc.isAfter(endAt.toUtc());

  /// FR-151 — the Directions button is hidden entirely when neither exists,
  /// never shown disabled.
  bool get hasDirections =>
      (mapUrl != null && mapUrl!.isNotEmpty) ||
      (latitude != null && longitude != null);
}

/// A page of majalis plus the two facts the UI needs about the page itself.
class MajalisFeed {
  const MajalisFeed({
    required this.items,
    this.fromCache = false,
    this.hasMore = false,
  });

  static const empty = MajalisFeed(items: <Majlis>[]);

  final List<Majlis> items;

  /// Whether THIS query reached the server. Snapshot metadata is a truer
  /// offline signal than a radio check: it reports whether the data on screen
  /// is live or remembered.
  final bool fromCache;

  final bool hasMore;

  bool get isEmpty => items.isEmpty;
}

/// Why a read failed, in terms a member can act on.
enum MajalisFailureKind {
  /// No connection, or the query never reached the server.
  offline,

  /// The rules refused it — almost always an approval that was withdrawn
  /// while the screen was open.
  permissionDenied,

  unknown,
}

class MajalisFailure implements Exception {
  const MajalisFailure(this.kind, {this.code});

  final MajalisFailureKind kind;

  /// The provider's own code, shown beside the message. A member reporting
  /// `permission-denied` to the committee is worth more than a tidy sentence.
  final String? code;

  @override
  String toString() => 'MajalisFailure(${kind.name}, $code)';
}
