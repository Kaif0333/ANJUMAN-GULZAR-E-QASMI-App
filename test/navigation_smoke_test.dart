import 'package:anjuman_gulzar_e_qasmi/app/app.dart';
import 'package:anjuman_gulzar_e_qasmi/core/env/flavor.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show BackButton, Icons, Locale, NavigationBar, TextField, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The operational walk a first-time member takes on launch day: through the
/// dev fast-lane into the shell, across every tab, into every pushed screen,
/// and — critically — back out of each one. A dead end here is a launch bug.
void main() {
  late SharedPreferences prefs;

  setUp(() async {
    Env.debugReset();
    Env.init(Flavor.dev);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(Env.debugReset);

  Widget app() => ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: const AgqApp(),
  );

  testWidgets('a member can reach every screen and always find the way back', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    // The shell owns live tickers (the majlis countdown, the ember), so
    // pumpAndSettle would never settle once inside — bounded pumps only.
    Future<void> beat([int frames = 6]) async {
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    // Nav labels can legitimately repeat inside tab content (resource
    // tiles, quick rows) — always address the pill itself.
    Finder navLabel(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle(); // splash → welcome (first run)

    // Dev fast-lane straight into the approved shell.
    final devSkip = find.textContaining('Developer:');
    await tester.ensureVisible(devSkip);
    await tester.tap(devSkip);
    await beat();
    expect(find.byType(NavigationBar), findsOneWidget);

    // ── Nohas: live search narrows, reader opens and returns, hearts hold ──
    await tester.tap(navLabel(l10n.navNohas));
    await beat();
    expect(find.text(l10n.nohaLibraryTitle), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'karbala');
    await beat(3);
    expect(find.text('Chalo Chalein Karbala'), findsOneWidget);
    expect(find.text('Ali Akbar (a.s.)'), findsNothing);

    await tester.tap(find.byIcon(Icons.close)); // the search clear affordance
    await beat(3);

    await tester.tap(find.text('Ali Akbar (a.s.)'));
    await beat();
    expect(
      find.text(l10n.nohaLyricsPending),
      findsOneWidget,
      reason: 'a noha without committee text shows the pending panel, '
          'never invented verse',
    );
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await beat();

    await tester.tap(find.byIcon(Icons.favorite_border).first);
    await beat(2);
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    // ── Every pushed utility screen must offer the back chevron ──
    await tester.tap(navLabel(l10n.navMore));
    await beat();

    for (final label in [
      l10n.moreVideos,
      l10n.notificationsTitle,
      l10n.moreCommittee,
      l10n.moreDonation,
    ]) {
      final row = find.text(label);
      await tester.ensureVisible(row);
      await tester.tap(row);
      await beat();
      expect(
        find.byType(BackButton),
        findsOneWidget,
        reason: '$label must be escapable without a system back gesture',
      );
      await tester.tap(find.byType(BackButton));
      await beat();
      expect(
        find.byType(NavigationBar),
        findsOneWidget,
        reason: 'back from $label must land on the shell',
      );
    }

    // ── Gallery: tile → viewer → the visible close affordance ──
    await tester.tap(navLabel(l10n.navGallery));
    await beat();
    await tester.tap(find.bySemanticsLabel('${l10n.navGallery} 1'));
    await beat();
    expect(find.byIcon(Icons.close), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await beat();
    expect(find.byType(NavigationBar), findsOneWidget);

    // ── Majalis renders its programme for the approved member ──
    await tester.tap(navLabel(l10n.navMajalis));
    await beat();
    expect(find.textContaining('Majlis-e-Aza'), findsWidgets);
  });
}
