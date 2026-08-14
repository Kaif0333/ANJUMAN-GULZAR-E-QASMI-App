import '../../../core/l10n/localized_text.dart';

/// Venue time — `docs/04-DATA-MODEL.md` §6/§6.2.
///
/// **All displayed times are venue times, never the viewer's.** A member in
/// Dubai reading "20:00" must understand the majlis begins at 20:00 in
/// Allahabad, because that is the only time anybody at the imambargah will
/// ever say out loud.
///
/// **Phase 1 supports one zone: `Asia/Kolkata`.** `tzId` is a real field and a
/// diaspora branch is a Phase 2 certainty, but converting a wall clock in an
/// arbitrary IANA zone needs the `timezone` package — approved in `15 §4`, not
/// installed. Hard-coding offsets for other zones from memory is exactly the
/// invented-fact failure `15 §2.3` exists to prevent. India has had no DST
/// since 1945 (`16 §F`), so the fixed offset below is exact rather than an
/// approximation.
///
/// The admin editor carries its own copy of these constants in
/// `features/admin/data/admin_time.dart`; a feature may not import another
/// feature's `data/` (`03 §1`), and this is the member-side half. If a second
/// zone is ever added, both move to `core/time/` together.
abstract final class VenueTime {
  /// Written to `events.tzId` on every majlis.
  static const zoneId = 'Asia/Kolkata';

  /// IST. Fixed since 1945 — read the class note before touching this.
  static const offset = Duration(hours: 5, minutes: 30);

  /// The community day runs **04:00 venue-local → 03:59:59** the next morning
  /// (`04 §6.2`), so an all-night Shab-e-Ashur programme files under the
  /// evening it began rather than the morning it ended.
  static const dayBoundaryHour = 4;

  /// A stored instant → the civil date and time at the venue. The result
  /// carries no zone of its own and must never be formatted through the
  /// device's offset.
  static DateTime wallClock(DateTime instant) {
    final shifted = instant.toUtc().add(offset);
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
    );
  }

  /// A venue wall clock → the UTC instant it denotes.
  static DateTime instantOf(DateTime wall) => DateTime.utc(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
  ).subtract(offset);

  /// `localDayKey` — `^\d{4}-\d{2}-\d{2}$` (`04 §6.2`).
  static String dayKey(DateTime wall) {
    var day = DateTime.utc(wall.year, wall.month, wall.day);
    if (wall.hour < dayBoundaryHour) {
      day = day.subtract(const Duration(days: 1));
    }
    return '${_pad(day.year, 4)}-${_pad(day.month, 2)}-${_pad(day.day, 2)}';
  }

  /// The instant the CURRENT community day began — 04:00 venue-local on the
  /// day `now` files under. This is the `Upcoming`/`Past` boundary, and it is
  /// why a 20:00–23:00 majlis is still "today" at 22:45 (AC-MJL-2).
  static DateTime communityDayStart(DateTime nowUtc) {
    final wall = wallClock(nowUtc);
    var day = DateTime(wall.year, wall.month, wall.day, dayBoundaryHour);
    if (wall.hour < dayBoundaryHour) {
      day = day.subtract(const Duration(days: 1));
    }
    return instantOf(day);
  }

  /// `HH:mm`, 24-hour. Deliberately not `DateFormat`: the app never
  /// initialises `intl`'s locale date symbols and `ur_Latn` has no CLDR data
  /// at all (`16 §E`). 24-hour also removes the AM/PM strings, which have no
  /// settled Roman-Urdu form.
  static String time(DateTime wall) =>
      '${_pad(wall.hour, 2)}:${_pad(wall.minute, 2)}';

  static String _pad(int value, int width) =>
      value.toString().padLeft(width, '0');
}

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
