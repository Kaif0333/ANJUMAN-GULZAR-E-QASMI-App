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

/// Forces LTR for `ur_Latn` at the source.
///
/// Listed BEFORE `GlobalWidgetsLocalizations.delegate` — the first delegate
/// whose [isSupported] returns true wins, so this intercepts only the Roman
/// Urdu locale and every other locale falls through to the global delegate.
class UrLatnWidgetsLocalizationsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const UrLatnWidgetsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'ur' && locale.scriptCode == 'Latn';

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
