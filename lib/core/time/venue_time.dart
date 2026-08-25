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
