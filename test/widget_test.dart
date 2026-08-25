import 'package:anjuman_gulzar_e_qasmi/app/app.dart';
import 'package:anjuman_gulzar_e_qasmi/core/brand/brand_wordmark.dart';
import 'package:anjuman_gulzar_e_qasmi/core/env/flavor.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show Locale, VoidCallback, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    Env.debugReset();
    Env.init(Flavor.dev);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(Env.debugReset);

  Widget app({VoidCallback? onReady}) => ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: AgqApp(onReady: onReady),
  );

  testWidgets('splash renders the wordmark, then first run lands on '
      'onboarding', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 1000));

    // Assert against the ARB strings, never a hardcoded copy of them — the
    // identity is client-supplied fact and must have exactly one source. The
    // splash lockup mirrors the logo plate: the Urdu name badge over the
    // identity line.
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    // ADR-0021 D6: the Nastaliq wordmark renders only for `ur`; the
    // default locale here is `en`, so the assertion is on the wordmark
    // widget itself, not its Urdu text.
    expect(find.byType(BrandWordmark), findsWidgets);
    expect(
      find.textContaining(l10n.establishedLine.toUpperCase()),
      findsOneWidget,
    );

    // Splash completes → onboardingSeen is false → the welcome page, whose
    // hero is the organisation's Urdu name with the app title as an eyebrow.
    await tester.pumpAndSettle();
    // ADR-0021 D6: the Nastaliq wordmark renders only for `ur`; the
    // default locale here is `en`, so the assertion is on the wordmark
    // widget itself, not its Urdu text.
    expect(find.byType(BrandWordmark), findsWidgets);
    expect(find.text(l10n.alreadyHaveAccount), findsOneWidget);
  });

  testWidgets('releases the deferred first frame via onReady', (tester) async {
    var ready = false;
    await tester.pumpWidget(app(onReady: () => ready = true));
    await tester.pump();
    expect(
      ready,
      isTrue,
      reason: 'onReady must fire or the splash never clears',
    );
    await tester.pumpAndSettle();
  });

  test(
    'Env.init cross-checks the entrypoint flavor against the build flavor',
    () {
      Env.debugReset();
      expect(
        () => Env.init(Flavor.prod, buildFlavor: 'dev'),
        throwsA(isA<AssertionError>()),
        reason: 'a prod entrypoint built with --flavor dev must fail loudly',
      );
    },
  );
}
