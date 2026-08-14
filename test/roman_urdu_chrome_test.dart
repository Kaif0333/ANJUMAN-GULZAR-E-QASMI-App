import 'package:anjuman_gulzar_e_qasmi/app/app.dart';
import 'package:anjuman_gulzar_e_qasmi/core/env/flavor.dart';
import 'package:anjuman_gulzar_e_qasmi/core/l10n/app_language.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show
        BuildContext,
        CupertinoLocalizations,
        MaterialLocalizations,
        Navigator,
        TextDirection,
        Directionality;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Roman Urdu is a LATIN script carrying the `ur` language code, and every
/// localisation mechanism in Flutter matches on the language code alone.
///
/// The app's own copy is safe — `app_ur_Latn.arb` is selected by script — but
/// everything Flutter itself supplies is not: `GlobalMaterialLocalizations`
/// sees `ur`, and the date picker, the dialog buttons and the semantics labels
/// a screen reader announces all come back in Nastaliq for a member who
/// deliberately chose the Latin script. A screen reader set to English will
/// not pronounce Urdu script at all, so this is an accessibility defect and
/// not only a cosmetic one.
void main() {
  setUp(() {
    Env.debugReset();
    Env.init(Flavor.dev);
  });

  tearDown(Env.debugReset);

  /// Launches the real app in one language and returns a context inside its
  /// `Localizations` scope. Asserting through [AgqApp] rather than a
  /// hand-built MaterialApp is the point: the delegates existing is worth
  /// nothing if the app does not install them.
  Future<BuildContext> launchIn(
    WidgetTester tester,
    AppLanguage language,
  ) async {
    SharedPreferences.setMockInitialValues({'localePref': language.name});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const AgqApp(),
      ),
    );
    await tester.pump();
    // The root navigator sits INSIDE the Localizations scope MaterialApp
    // builds, which is exactly where any screen of ours resolves from.
    return tester.element(find.byType(Navigator).first);
  }

  testWidgets('Roman Urdu gets Latin Material chrome', (tester) async {
    final context = await launchIn(tester, AppLanguage.urLatn);

    expect(
      MaterialLocalizations.of(context).cancelButtonLabel,
      'Cancel',
      reason:
          'kMaterialLocaleForUrLatn (en_IN) must actually be wired, or every '
          'dialog button and date picker renders in Nastaliq',
    );
    expect(MaterialLocalizations.of(context).okButtonLabel, 'OK');
    expect(
      _hasArabicScript(CupertinoLocalizations.of(context).pasteButtonLabel),
      isFalse,
      reason:
          'Material reaches for Cupertino localizations on iOS — the text '
          'selection toolbar — and the codebase stays iOS-ready by contract',
    );
    expect(
      Directionality.of(context),
      TextDirection.ltr,
      reason: 'Roman Urdu reads left to right despite its ur language code',
    );
  });

  testWidgets('real Urdu keeps its own chrome and its own direction', (
    tester,
  ) async {
    final context = await launchIn(tester, AppLanguage.ur);

    expect(
      _hasArabicScript(MaterialLocalizations.of(context).cancelButtonLabel),
      isTrue,
      reason:
          'the ur_Latn interception must be surgical — it may not take the '
          'Urdu chrome away from the members who actually read Urdu',
    );
    expect(Directionality.of(context), TextDirection.rtl);
  });

  testWidgets('English is untouched', (tester) async {
    final context = await launchIn(tester, AppLanguage.en);

    expect(MaterialLocalizations.of(context).cancelButtonLabel, 'Cancel');
    expect(Directionality.of(context), TextDirection.ltr);
  });
}

/// Arabic, Arabic Supplement and Arabic Extended-A — the ranges Urdu is
/// written in.
bool _hasArabicScript(String value) => RegExp(r'[؀-ۿݐ-ݿࢠ-ࣿ]').hasMatch(value);
