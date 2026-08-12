/// Bidi isolation — docs/06-DESIGN-SYSTEM.md §9.4 rule 4.
///
/// `intl`'s BidiFormatter.wrapWithUnicode emits the deprecated Unicode-6.2
/// embeddings (LRE/RLE/PDF), so the app writes its own isolates. Code points
/// are built with fromCharCode rather than written into source — invisible
/// characters in literals are a lint error and an editing hazard.
abstract final class AgqBidi {
  /// U+2068 FIRST STRONG ISOLATE.
  static final fsi = String.fromCharCode(0x2068);

  /// U+2069 POP DIRECTIONAL ISOLATE.
  static final pdi = String.fromCharCode(0x2069);

  /// U+200E LEFT-TO-RIGHT MARK — before a leading `+` in phone numbers.
  static final lrm = String.fromCharCode(0x200E);

  static final _controls = RegExp(
    '[${String.fromCharCodes([0x2066, 0x2067, 0x2068, 0x2069, 0x200E, 0x200F])}]',
  );

  /// Wraps a technical run (email, phone, URL, UPI ID, unknown-script user
  /// content) so the surrounding paragraph's bidi algorithm cannot reorder it.
  static String isolate(String run) => '$fsi$run$pdi';

  /// Removes every bidi control. MUST run before any Uri.parse, tel:/wa.me
  /// link, UPI string, searchTokens entry or persisted value — bidi controls
  /// are never stored and never leave the presentation layer (06 §9.4).
  static String strip(String value) => value.replaceAll(_controls, '');
}
