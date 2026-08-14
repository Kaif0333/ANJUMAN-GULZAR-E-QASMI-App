/// Text hygiene for every value the admin CMS persists.
///
/// `docs/04-DATA-MODEL.md` §1 makes two of these non-negotiable:
///   * **Bidi controls are never persisted** — U+2066–2069 / U+200E / U+200F /
///     U+202A–202E are applied at the render boundary and stripped on write.
///   * **ASCII `0-9` only in every stored string** — `toAsciiDigits()` runs
///     before every write, because an Urdu keyboard emits U+06F0–U+06F9 and a
///     stored `۹` never matches a typed `9` again.
///
/// Nothing here truncates. Silently dropping the tail of a majlis description
/// at save time is worse than refusing the save, so length is a validator's
/// job (`admin_validation.dart`), never a sanitiser's.
library;

abstract final class AdminText {
  /// Every bidi control the model forbids. Built with `fromCharCode` rather
  /// than written into the source: invisible characters in a string literal
  /// are an editing hazard (the house rule in `lib/core/l10n/bidi.dart`).
  static final _bidiControls = RegExp(
    '[${String.fromCharCodes(const [
      0x200E, 0x200F, // LRM, RLM
      0x202A, 0x202B, 0x202C, 0x202D, 0x202E, // deprecated embeddings
      0x2066, 0x2067, 0x2068, 0x2069, // isolates
    ])}]',
  );

  /// ZWNJ / ZWJ. Meaningful to a typist, meaningless to a search index
  /// (`02-SPECIFICATION.md` §9.2 step 2) — stripped for tokens, **kept** in
  /// stored Urdu text, where they carry real orthography.
  static final _joiners = RegExp(
    '[${String.fromCharCodes(const [0x200C, 0x200D])}]',
  );

  /// Whitespace that is not a line break, so [block] can collapse runs of
  /// spaces without flattening the paragraph structure.
  static final _horizontalSpace = RegExp(r'[^\S\n]+');
  static final _blankRuns = RegExp(r'\n{3,}');
  static final _phoneSeparators = RegExp(r'[\s\-().]');
  static final _e164 = RegExp(r'^\+[1-9][0-9]{7,14}$');
  static final _indianNational = RegExp(r'^[6-9][0-9]{9}$');
  static final _indianWithCode = RegExp(r'^91[6-9][0-9]{9}$');

  static String stripBidi(String value) => value.replaceAll(_bidiControls, '');

  static String stripJoiners(String value) => value.replaceAll(_joiners, '');

  /// Persian and Arabic-Indic digits → ASCII (`04 §1`, research §E).
  static String toAsciiDigits(String value) {
    final out = StringBuffer();
    for (final rune in value.runes) {
      if (rune >= 0x06F0 && rune <= 0x06F9) {
        out.writeCharCode(0x30 + rune - 0x06F0); // Extended Arabic-Indic
      } else if (rune >= 0x0660 && rune <= 0x0669) {
        out.writeCharCode(0x30 + rune - 0x0660); // Arabic-Indic
      } else {
        out.writeCharCode(rune);
      }
    }
    return out.toString();
  }

  /// A single-line value on its way into Firestore: titles, names, venues.
  static String line(String value) => toAsciiDigits(
    stripBidi(value),
  ).replaceAll('\n', ' ').replaceAll(_horizontalSpace, ' ').trim();

  /// A multi-line value: descriptions, announcement bodies. Paragraph breaks
  /// survive; runs of three or more blank lines collapse to one break, so a
  /// paste out of WhatsApp does not arrive with a screen of empty space.
  static String block(String value) => toAsciiDigits(stripBidi(value))
      .replaceAll('\r\n', '\n')
      .replaceAll(_horizontalSpace, ' ')
      .replaceAll(_blankRuns, '\n\n')
      .split('\n')
      // Both ends of every line: a paste out of a chat app arrives with a
      // leading space on half its lines, and a stored indent would show up
      // as a ragged left edge in the reader.
      .map((line) => line.trim())
      .join('\n')
      .trim();

  /// Normalises a typed phone number to E.164, or returns null when it cannot
  /// be one. Identical to the enrollment rule (`02 §10` field 6, FR-331):
  /// ASCII digits, separators removed, one leading `0` dropped, a bare Indian
  /// mobile assumed to be `+91`. The committee editor deliberately runs **no**
  /// uniqueness check — a shared office number is legitimate (FR-331).
  static String? toE164(String input) {
    var s = toAsciiDigits(stripBidi(input)).replaceAll(_phoneSeparators, '');
    if (s.isEmpty) return null;
    if (s.startsWith('+')) return _e164.hasMatch(s) ? s : null;
    if (s.startsWith('0')) s = s.substring(1);
    if (_indianNational.hasMatch(s)) return '+91$s';
    if (_indianWithCode.hasMatch(s)) return '+$s';
    return null;
  }

  /// True when the string carries Arabic script — the switch between the
  /// Urdu and the Roman folding tables, and between Nastaliq and Latin type.
  static bool isArabicScript(String value) {
    for (final rune in value.runes) {
      if (isArabicRune(rune)) return true;
    }
    return false;
  }

  static bool isArabicRune(int r) =>
      (r >= 0x0600 && r <= 0x06FF) || // Arabic
      (r >= 0x0750 && r <= 0x077F) || // Arabic Supplement
      (r >= 0x08A0 && r <= 0x08FF) || // Arabic Extended-A
      (r >= 0xFB50 && r <= 0xFDFF) || // Presentation Forms-A
      (r >= 0xFE70 && r <= 0xFEFF); // Presentation Forms-B
}
