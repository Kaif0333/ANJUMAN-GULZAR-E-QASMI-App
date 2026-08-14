import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/ui.dart';
import '../prefs/prefs.dart';

/// The app's own language setting — NOT the raw locale.
///
/// The distinction is the trap documented in docs/16 §E: Flutter derives text
/// direction from the language code, and `ur` means RTL — so Roman Urdu
/// (`ur_Latn`, an LTR script) would inherit RTL unless direction is forced at
/// the localisation layer. Everything direction-related therefore flows from
/// this enum, never from `Localizations.localeOf` alone.
enum AppLanguage {
  en(Locale('en')),
  ur(Locale('ur')),
  urLatn(Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'));

  const AppLanguage(this.locale);

  final Locale locale;

  /// Roman Urdu reads left-to-right despite its `ur` language code.
  TextDirection get direction =>
      this == AppLanguage.ur ? TextDirection.rtl : TextDirection.ltr;

  static AppLanguage fromName(String? name) =>
      values.asNameMap()[name] ?? AppLanguage.en;
}

/// Persisted language choice. `null` state means "not chosen yet" — the
/// language chooser screen is shown and the system locale resolves until then.
class LocaleController extends Notifier<AppLanguage?> {
  static const _key = 'localePref';

  @override
  AppLanguage? build() {
    final stored = ref.read(sharedPreferencesProvider).getString(_key);
    return stored == null ? null : AppLanguage.fromName(stored);
  }

  /// One-tap switch, persisted immediately (FR: language switch anywhere).
  void set(AppLanguage language) {
    state = language;
    ref.read(sharedPreferencesProvider).setString(_key, language.name);
  }
}

final localeControllerProvider =
    NotifierProvider<LocaleController, AppLanguage?>(LocaleController.new);

/// Roman Urdu carries the `ur` language code but a Latin script, and every
/// delegate below intercepts exactly that one locale.
bool _isUrLatn(Locale locale) =>
    locale.languageCode == 'ur' && locale.scriptCode == 'Latn';

/// Forces LTR for `ur_Latn` at the source.
///
/// Listed BEFORE `GlobalWidgetsLocalizations.delegate` — the first delegate
/// whose [isSupported] returns true wins, so this intercepts only the Roman
/// Urdu locale and every other locale falls through to the global delegate.
class UrLatnWidgetsLocalizationsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const UrLatnWidgetsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _isUrLatn(locale);

  @override
  Future<WidgetsLocalizations> load(Locale locale) async =>
      const _LtrWidgetsLocalizations();

  @override
  bool shouldReload(UrLatnWidgetsLocalizationsDelegate old) => false;
}

class _LtrWidgetsLocalizations extends DefaultWidgetsLocalizations {
  const _LtrWidgetsLocalizations();

  @override
  TextDirection get textDirection => TextDirection.ltr;
}

/// CLDR has no `ur_Latn` data, so Material/Cupertino strings and DateFormat
/// would throw on the raw locale. Date/number formatting uses `en_IN`
/// patterns for Roman Urdu; the app's own strings still come from
/// `app_ur_Latn.arb`. (docs/16 §E)
const kMaterialLocaleForUrLatn = Locale('en', 'IN');

/// Gives Roman Urdu the Material chrome of [kMaterialLocaleForUrLatn].
///
/// Without it `GlobalMaterialLocalizations` matches on the language code
/// alone — `ur` — and every string Flutter itself supplies arrives in
/// Nastaliq for a member who deliberately chose the Latin script: the date
/// picker header, OK and Cancel in a dialog, and the semantics labels a
/// screen reader reads out (which is worse than cosmetic, because a
/// screen reader set to English will not pronounce Urdu script at all).
///
/// It cannot change our own copy: that comes from `app_ur_Latn.arb` through
/// `AppLocalizations`, a different delegate for a different type.
class UrLatnMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const UrLatnMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _isUrLatn(locale);

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      GlobalMaterialLocalizations.delegate.load(kMaterialLocaleForUrLatn);

  @override
  bool shouldReload(UrLatnMaterialLocalizationsDelegate old) => false;
}

/// The same interception for Cupertino.
///
/// Material draws this app, but Material still reaches for
/// `CupertinoLocalizations` on iOS — the text-selection toolbar's Cut, Copy
/// and Paste come from here — and the codebase stays iOS-ready by contract.
class UrLatnCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const UrLatnCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _isUrLatn(locale);

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      GlobalCupertinoLocalizations.delegate.load(kMaterialLocaleForUrLatn);

  @override
  bool shouldReload(UrLatnCupertinoLocalizationsDelegate old) => false;
}

/// The three delegates that make Roman Urdu behave like a Latin locale.
///
/// They MUST be spread before `AppLocalizations.localizationsDelegates`:
/// `Localizations` keeps the first delegate that supports the locale for each
/// type, so ours only win by sitting ahead of the global ones. Shipped as one
/// list because omitting any of the three reintroduces the same defect on a
/// different surface.
const kUrLatnLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  UrLatnWidgetsLocalizationsDelegate(),
  UrLatnMaterialLocalizationsDelegate(),
  UrLatnCupertinoLocalizationsDelegate(),
];
