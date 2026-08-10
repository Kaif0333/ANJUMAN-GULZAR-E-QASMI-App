import 'package:anjuman_gulzar_e_qasmi/app/app.dart';
import 'package:anjuman_gulzar_e_qasmi/core/env/flavor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    Env.debugReset();
    Env.init(Flavor.dev);
  });

  tearDown(Env.debugReset);

  testWidgets('boots and renders the wordmark and identity line', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AgqApp()));
    await tester.pumpAndSettle();

    expect(find.textContaining('ANJUMAN'), findsOneWidget);
    expect(find.textContaining('EST. 1933'), findsOneWidget);
  });

  testWidgets('releases the deferred first frame via onReady', (tester) async {
    var ready = false;
    await tester.pumpWidget(
      ProviderScope(child: AgqApp(onReady: () => ready = true)),
    );
    await tester.pumpAndSettle();

    expect(ready, isTrue, reason: 'onReady must fire or the splash never clears');
  });

  test('Env.init cross-checks the entrypoint flavor against the build flavor', () {
    Env.debugReset();
    expect(
      () => Env.init(Flavor.prod, buildFlavor: 'dev'),
      throwsA(isA<AssertionError>()),
      reason: 'a prod entrypoint built with --flavor dev must fail loudly',
    );
  });
}
