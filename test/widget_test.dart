import 'package:anjuman_gulzar_e_qasmi/app/app.dart';
import 'package:anjuman_gulzar_e_qasmi/core/env/flavor.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    Env.debugReset();
    Env.init(Flavor.dev);
  });

  tearDown(Env.debugReset);

  testWidgets('boots and renders the wordmark and identity line', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: AgqApp()));
    await tester.pumpAndSettle();

    // Assert against the ARB strings, never a hardcoded copy of them — the
    // identity line is client-supplied fact and must have exactly one source.
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.textContaining(l10n.appTitle.toUpperCase()), findsOneWidget);
    expect(
      find.textContaining(l10n.establishedLine.toUpperCase()),
      findsOneWidget,
    );
  });

  testWidgets('releases the deferred first frame via onReady', (tester) async {
    var ready = false;
    await tester.pumpWidget(
      ProviderScope(child: AgqApp(onReady: () => ready = true)),
    );
    await tester.pumpAndSettle();

    expect(
      ready,
      isTrue,
      reason: 'onReady must fire or the splash never clears',
    );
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
