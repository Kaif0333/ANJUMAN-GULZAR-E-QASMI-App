import 'admin_text.dart';

/// The three locales an admin authors in. Keys are `docs/04-DATA-MODEL.md` §2
/// verbatim: **`urLatn`** — no hyphen, no underscore. `ur_Latn` appears only in
/// ARB filenames and `Locale()` construction, never in Firestore.
enum AdminLocale {
  en('en'),
  ur('ur'),
  urLatn('urLatn');

  const AdminLocale(this.key);

  final String key;

  /// Roman Urdu reads left to right despite its `ur` language code — the trap
  /// documented in `docs/16-RESEARCH-FINDINGS.md` §E. Only Arabic-script Urdu
  /// is RTL.
  bool get isRtl => this == AdminLocale.ur;

  static AdminLocale? fromKey(String key) {
    for (final locale in AdminLocale.values) {
      if (locale.key == key) return locale;
    }
    return null;
  }
}

/// One `L10n` map (`04 §2`) as the editor holds it: three optional strings,
/// at least one of which must be non-empty before it may be written.
///
/// Whitespace-only counts as absent, exactly as the read side treats it, so
/// an admin who types a space into the Urdu box does not create a document
/// that claims to have an Urdu title and renders nothing.
class LocalizedDraft {
  LocalizedDraft({String? en, String? ur, String? urLatn})
    : _values = {
        AdminLocale.en: en ?? '',
        AdminLocale.ur: ur ?? '',
        AdminLocale.urLatn: urLatn ?? '',
      };

  /// Reads a stored map back into an editable draft. Anything that is not a
  /// string, and any locale key the model does not define, is dropped.
  factory LocalizedDraft.fromMap(Object? raw) {
    if (raw is! Map) return LocalizedDraft();
    String read(String key) {
      final value = raw[key];
      return value is String ? value : '';
    }

    return LocalizedDraft(
      en: read('en'),
      ur: read('ur'),
      urLatn: read('urLatn'),
    );
  }

  final Map<AdminLocale, String> _values;

  String operator [](AdminLocale locale) => _values[locale] ?? '';

  void set(AdminLocale locale, String value) => _values[locale] = value;

  bool has(AdminLocale locale) => this[locale].trim().isNotEmpty;

  bool get isEmpty => AdminLocale.values.every((l) => !has(l));

  bool get isNotEmpty => !isEmpty;

  /// Drives `missingLocales` (`04 §6.4`) and the completeness pips (FR-272).
  Set<AdminLocale> get missing =>
      AdminLocale.values.where((l) => !has(l)).toSet();

  /// The longest locale value, in characters — what a per-locale length cap
  /// is actually checked against.
  int get longest => AdminLocale.values
      .map((l) => this[l].trim().length)
      .fold(0, (a, b) => a > b ? a : b);

  LocalizedDraft copy() => LocalizedDraft(
    en: this[AdminLocale.en],
    ur: this[AdminLocale.ur],
    urLatn: this[AdminLocale.urLatn],
  );

  /// Every non-empty locale, sanitised for storage.
  ///
  /// Empty locales are **omitted rather than written as `""`**: the deployed
  /// `i18n()` rule accepts an empty string, but a stored empty string makes
  /// the reader's fallback chain (`04 §2`) resolve to nothing at all, and it
  /// would put the document in a state its own `missingLocales` denies.
  Map<String, String> toMap({bool multiline = false}) {
    final out = <String, String>{};
    for (final locale in AdminLocale.values) {
      final raw = this[locale];
      final clean = multiline ? AdminText.block(raw) : AdminText.line(raw);
      if (clean.isNotEmpty) out[locale.key] = clean;
    }
    return out;
  }

  /// The fixed fallback chains from `04 §2`. Roman Urdu is the universal
  /// bridge — an English reader can *read* it and an Urdu reader can *decode*
  /// it — so Nastaliq is always last for `en`.
  static const _fallbackChain = <AdminLocale, List<AdminLocale>>{
    AdminLocale.en: [AdminLocale.en, AdminLocale.urLatn, AdminLocale.ur],
    AdminLocale.ur: [AdminLocale.ur, AdminLocale.urLatn, AdminLocale.en],
    AdminLocale.urLatn: [AdminLocale.urLatn, AdminLocale.en, AdminLocale.ur],
  };

  /// The text a reader of [want] actually sees. Null only when every locale
  /// is empty — which the editors refuse to save.
  String? resolve(AdminLocale want) {
    for (final locale in _fallbackChain[want]!) {
      if (has(locale)) return this[locale].trim();
    }
    return null;
  }

  /// Every locale's text, for the search tokeniser.
  List<String> get values => AdminLocale.values
      .map((l) => this[l])
      .where((v) => v.isNotEmpty)
      .toList();
}
