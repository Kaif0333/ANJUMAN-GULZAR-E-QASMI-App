import '../../../core/l10n/bidi.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/majlis.dart';

/// Date, time and Hijri formatting for every majlis surface.
///
/// Deliberately NOT `intl.DateFormat`: the app never initialises `intl`'s
/// locale date symbols, and `ur_Latn` has no CLDR data at all (`docs/16 §E`),
/// so `DateFormat('d MMMM y', 'ur_Latn')` throws rather than degrades. Month
/// names therefore come from the ARB files like every other user-facing
/// string, which also means the Urdu reader gets Urdu months instead of the
/// English ones CLDR would hand back for a locale it does not know.
abstract final class MajlisFormat {
  /// `8 September 2026`, in the reader's language, at the VENUE date — never
  /// the device's.
  static String gregorian(AppLocalizations l10n, DateTime wall) =>
      '${wall.day} ${gregorianMonth(l10n, wall.month)} ${wall.year}';

  static String gregorianMonth(AppLocalizations l10n, int month) =>
      switch (month) {
        1 => l10n.gregMonth1,
        2 => l10n.gregMonth2,
        3 => l10n.gregMonth3,
        4 => l10n.gregMonth4,
        5 => l10n.gregMonth5,
        6 => l10n.gregMonth6,
        7 => l10n.gregMonth7,
        8 => l10n.gregMonth8,
        9 => l10n.gregMonth9,
        10 => l10n.gregMonth10,
        11 => l10n.gregMonth11,
        _ => l10n.gregMonth12,
      };

  static String hijriMonth(AppLocalizations l10n, int month) => switch (month) {
    1 => l10n.hijriMonth1,
    2 => l10n.hijriMonth2,
    3 => l10n.hijriMonth3,
    4 => l10n.hijriMonth4,
    5 => l10n.hijriMonth5,
    6 => l10n.hijriMonth6,
    7 => l10n.hijriMonth7,
    8 => l10n.hijriMonth8,
    9 => l10n.hijriMonth9,
    10 => l10n.hijriMonth10,
    11 => l10n.hijriMonth11,
    _ => l10n.hijriMonth12,
  };

  /// `10 Muharram 1448`. Null when the committee has not entered a usable
  /// Hijri date — better absent than wrong, since this is the date members
  /// actually plan around.
  static String? hijri(AppLocalizations l10n, MajlisHijri h) {
    if (!h.isUsable) return null;
    final line = '${h.day} ${hijriMonth(l10n, h.month)} ${h.year}';
    // `04 §6.3`: a calculated date must be VISIBLY marked approximate in all
    // three locales and never used for anything a member acts on.
    return h.approximate ? '$line (${l10n.majlisHijriApprox})' : line;
  }

  /// `20:00 - 22:30`, venue clock, 24-hour. The en dash is a real dash rather
  /// than a hyphen; the whole run is bidi-isolated because it is a technical
  /// run that must not reorder inside an Urdu paragraph (`06 §9.4` rule 4).
  static String timeRange(Majlis majlis) => AgqBidi.isolate(
    '${VenueTime.time(majlis.startWall)} – '
    '${VenueTime.time(majlis.endWall)}',
  );

  /// The leading date block on a list row: `08.09` at the venue.
  static String dayAndMonth(Majlis majlis) {
    final wall = majlis.startWall;
    return AgqBidi.isolate(
      '${wall.day.toString().padLeft(2, '0')}.'
      '${wall.month.toString().padLeft(2, '0')}',
    );
  }
}
