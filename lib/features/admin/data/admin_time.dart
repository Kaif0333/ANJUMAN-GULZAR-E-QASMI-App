/// Venue time for the majalis editor — `docs/04-DATA-MODEL.md` §6.1/§6.2.
///
/// **All displayed times are venue times, never the viewer's** (`04 §6`). The
/// admin therefore types a **wall clock at the venue**; this file converts it
/// to the UTC instant Firestore stores, and derives the two denormalised
/// fields the Security Rules demand on every write.
///
/// **Phase 1 supports one zone: `Asia/Kolkata`.** That is deliberate, not an
/// oversight. `tzId` is a real field and a diaspora branch is a Phase 2
/// certainty, but converting a wall clock in an arbitrary IANA zone needs the
/// `timezone` package — approved in `15 §4`, not currently in `pubspec.yaml`.
/// The alternative, hard-coding offsets for other zones from memory, is
/// exactly the invented-fact failure `15 §2.3` exists to prevent. India has
/// had no DST since 1945 (`16 §F`), so a fixed offset here is exact rather
/// than an approximation. Adding a second zone means adding the package and
/// an ADR — not editing the constant below.
abstract final class AdminTime {
  /// Written to `events.tzId` on every majlis.
  static const venueZoneId = 'Asia/Kolkata';

  /// IST. Fixed since 1945 — see the note above before touching this.
  static const venueOffset = Duration(hours: 5, minutes: 30);

  /// The community day runs **04:00 venue-local → 03:59:59** the next
  /// morning (`04 §6.2`), so an all-night Shab-e-Ashur programme files under
  /// the evening it began.
  static const dayBoundaryHour = 4;

  /// A majlis may not run longer than this (`04 §6`: `endAt` span ≤ 18 h).
  static const maxSpan = Duration(hours: 18);

  /// Editing `startAt` by more than this re-arms the 24 h reminder by
  /// clearing `reminderSentAt` (EC-067) — the one client write that field
  /// permits.
  static const reminderRearmThreshold = Duration(minutes: 15);

  /// Venue wall clock → the UTC instant stored in `startAt` / `endAt`.
  static DateTime toInstant(DateTime wall) => DateTime.utc(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
  ).subtract(venueOffset);

  /// The stored instant → the venue wall clock the editor shows. The result
  /// carries no zone of its own: it is a civil date and time at the venue,
  /// and it must never be formatted through the device's own offset.
  static DateTime toWallClock(DateTime instant) {
    final shifted = instant.toUtc().add(venueOffset);
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
    );
  }

  /// `localDayKey` — `^\d{4}-\d{2}-\d{2}$`, the single equality filter that
  /// makes "what is on today" one cheap query (`04 §6.1`).
  ///
  /// The arithmetic runs in UTC so a device sitting in a DST zone cannot
  /// shift the answer: the civil date is formatted first and the day shifted
  /// second, which is exact across every transition (`04 §6.2`).
  static String communityDayKey(DateTime wall) {
    var day = DateTime.utc(wall.year, wall.month, wall.day);
    if (wall.hour < dayBoundaryHour) {
      day = day.subtract(const Duration(days: 1));
    }
    return formatDate(day);
  }

  /// True when the venue-local civil date of the end differs from that of the
  /// start — drives the "8 Sep 23:00 → 9 Sep 04:00" rendering (`04 §6`).
  static bool crossesMidnight(DateTime startWall, DateTime endWall) =>
      startWall.year != endWall.year ||
      startWall.month != endWall.month ||
      startWall.day != endWall.day;

  /// `yyyy-MM-dd`. Deliberately not `DateFormat`: the app never initialises
  /// `intl`'s locale date symbols, `ur_Latn` has no CLDR data at all
  /// (`16 §E`), and in an editor an unambiguous ISO date beats a pretty one —
  /// nobody should have to guess whether `09-08` is August or September when
  /// they are scheduling a majlis.
  static String formatDate(DateTime d) =>
      '${_pad(d.year, 4)}-${_pad(d.month, 2)}-${_pad(d.day, 2)}';

  /// `HH:mm`, 24-hour, for the same reason.
  static String formatTime(DateTime d) =>
      '${_pad(d.hour, 2)}:${_pad(d.minute, 2)}';

  static String formatDateTime(DateTime d) =>
      '${formatDate(d)} ${formatTime(d)}';

  static String _pad(int value, int width) =>
      value.toString().padLeft(width, '0');
}
