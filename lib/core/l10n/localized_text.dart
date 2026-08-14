import '../../ui/ui.dart';
import 'app_language.dart';
import 'bidi.dart';

/// The member-side reader for an `L10n` map — `{en?, ur?, urLatn?}` — exactly
/// as `docs/04-DATA-MODEL.md` §2 defines it.
///
/// Two properties of that section are load-bearing and easy to lose:
///
///  1. **Whitespace-only counts as absent.** An admin who typed a space into
///     the Urdu box has not supplied an Urdu title, and the fallback chain
///     must still run.
///  2. **The resolver reports which locale actually supplied the string.**
///     Direction and font are properties of the *snippet*, not of the app: an
///     Urdu title inside an English UI is RTL Nastaliq, and a Roman fallback
///     inside an Urdu UI is LTR Latin. Callers therefore render a
///     [ResolvedText] through `ScriptTitle` / `ScriptBody` / `Eyebrow`, which
///     branch on script, rather than through a bare `Text`.
///
/// A fallback shows **no badge and no error** — it is silently correct for the
/// reader. The gap surfaces to admins through `missingLocales`.
///
/// `docs/04` §2 names the locale enum `AppLocale`. This file resolves against
/// [AppLanguage] instead, because the app already owns that enum, its three
/// values are the same three locale keys, and its `direction` already encodes
/// the Roman-Urdu-is-LTR trap (`docs/16` §E). A second, parallel enum would be
/// one more place for those two facts to disagree.
class LocalizedText {
  const LocalizedText({this.en, this.ur, this.urLatn});

  /// Reads a stored map. Anything that is not a non-empty string is dropped,
  /// and bidi controls are stripped on the way in — they are never persisted
  /// and never survive a read (`04 §1`).
  factory LocalizedText.fromMap(Object? raw) {
    if (raw is! Map) return empty;
    String? pick(String key) {
      final value = raw[key];
      if (value is! String) return null;
      final clean = AgqBidi.strip(value).trim();
      return clean.isEmpty ? null : clean;
    }

    return LocalizedText(
      en: pick('en'),
      ur: pick('ur'),
      urLatn: pick('urLatn'),
    );
  }

  static const empty = LocalizedText();

  final String? en;
  final String? ur;
  final String? urLatn;

  String? operator [](AppLanguage language) => switch (language) {
    AppLanguage.en => en,
    AppLanguage.ur => ur,
    AppLanguage.urLatn => urLatn,
  };

  bool get isEmpty => en == null && ur == null && urLatn == null;

  bool get isNotEmpty => !isEmpty;

  /// The fixed fallback chains from `04 §2`. Roman Urdu is the universal
  /// bridge — an English reader can *read* it and an Urdu reader can *decode*
  /// it — so Nastaliq is always last for `en`.
  static const _chain = <AppLanguage, List<AppLanguage>>{
    AppLanguage.en: [AppLanguage.en, AppLanguage.urLatn, AppLanguage.ur],
    AppLanguage.ur: [AppLanguage.ur, AppLanguage.urLatn, AppLanguage.en],
    AppLanguage.urLatn: [AppLanguage.urLatn, AppLanguage.en, AppLanguage.ur],
  };

  /// Null only when every locale is empty — which the CMS refuses to save,
  /// but which a hand-written document could still produce.
  ResolvedText? resolve(AppLanguage want) {
    for (final language in _chain[want]!) {
      final value = this[language];
      if (value != null) return ResolvedText(value, language, want);
    }
    return null;
  }

  /// The resolved string, or `null` when the field carries nothing at all.
  /// Callers that need direction as well use [resolve].
  String? text(AppLanguage want) => resolve(want)?.value;
}

/// A string plus the locale that actually supplied it.
class ResolvedText {
  const ResolvedText(this.value, this.resolved, this.requested);

  final String value;

  /// The locale the text came from — what decides script, font and direction.
  final AppLanguage resolved;

  /// What the reader asked for.
  final AppLanguage requested;

  bool get isFallback => resolved != requested;

  /// Per snippet, never per app.
  TextDirection get direction => resolved.direction;
}

/// The language content should be resolved into, derived from the resolved
/// [Localizations] locale rather than from the stored preference.
///
/// They agree once a member has chosen — `MaterialApp.locale` is driven by the
/// preference — but before that choice the preference is null and the system
/// locale is what the UI is actually speaking. Reading the resolved locale
/// keeps admin-authored content in the same language as the app chrome around
/// it in both cases.
AppLanguage contentLanguageOf(BuildContext context) {
  final locale = Localizations.localeOf(context);
  if (locale.languageCode != 'ur') return AppLanguage.en;
  return locale.scriptCode == 'Latn' ? AppLanguage.urLatn : AppLanguage.ur;
}
