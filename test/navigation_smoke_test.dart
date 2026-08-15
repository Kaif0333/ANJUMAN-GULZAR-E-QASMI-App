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
    // The collection is read from the bundled asset over a REAL async gap,
    // which the fake-async test clock cannot advance past on its own.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await beat();
    expect(find.text(l10n.nohaLibraryTitle), findsOneWidget);

    // Debounced search (250 ms) over the Anjuman's own collection.
    await tester.enterText(find.byType(TextField), 'ghareebi');
    await beat(4);
    expect(find.text('Zainab Ki Ghareebi'), findsOneWidget);
    expect(find.text('Sakina Hai Tanha'), findsNothing);

    // Open the one match while the filter still holds it in view.
    await tester.tap(find.text('Zainab Ki Ghareebi'));
    await beat();
    expect(
      find.textContaining('Zainab ki ghareebi par thoda to taras khaao'),
      findsOneWidget,
      reason:
          'the reader opens on the text EXACTLY as the committee '
          'supplied it, whatever the app language is',
    );
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await beat();

    await tester.tap(find.byIcon(Icons.favorite_border).first);
    await beat(2);
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close)); // the search clear affordance
    await beat(4);
    expect(
      find.text('Mere Be Zabaan Asghar'),
      findsOneWidget,
      reason: 'clearing the query restores the full collection',
    );

    Future<void> pushAndReturn(Finder target, String label) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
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

    // ── The two Home header actions: one tap from launch, and back ──
    await tester.tap(navLabel(l10n.navHome));
    await beat();
    for (final label in [l10n.notificationsTitle, l10n.moreDonation]) {
      // `.first`: Home now carries the Free-resources tiles and the quick
      // rows for EVERY tier, so a label such as Donation legitimately appears
      // twice — once as the header glyph plate and once as a labelled row.
      // The header plate is first in tree order.
      await pushAndReturn(find.bySemanticsLabel(label).first, label);
    }

    // ── Every pushed screen in More must offer the back chevron ──
    await tester.tap(navLabel(l10n.navMore));
    await beat();
    for (final label in [
      l10n.moreVideos,
      l10n.moreCommittee,
      l10n.moreAbout,
      l10n.moreProfile,
    ]) {
      await pushAndReturn(find.text(label), label);
    }

    // Profile opens for every tier — a member still under review is exactly
    // who needs to check what the committee received.
    //
    // This harness has no Firebase app, so there is genuinely no session and
    // the screen correctly shows its invitation rather than a member card.
    // That the SIGN-OUT row survives a backend which cannot classify anyone
    // is the load-bearing case, and it is pinned in test/profile_test.dart
    // where the session can be supplied independently of the tier.
    await tester.tap(find.text(l10n.moreProfile));
    await beat();
    expect(find.text(l10n.profileTitle), findsOneWidget);
    expect(find.text(l10n.profileNotSignedIn), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await beat();

    // ── Gallery and Majalis carry NO demo content by client direction
    // (2026-08-14): the committee's own photographs and programme arrive
    // through the admin CMS. Both must show their designed empty state
    // rather than a broken or blank screen.
    //
    // Both now read from Firestore, and this harness has no Firebase app at
    // all — so each renders the empty state it was designed to render when
    // there is nothing to show.
    for (final (tab, empty) in [
      (l10n.navMajalis, l10n.emptyContentSoon),
      (l10n.navGallery, l10n.galleryEmpty),
    ]) {
      await tester.tap(navLabel(tab));
      await beat();
      expect(
        find.text(empty),
        findsWidgets,
        reason: '$tab must show its designed empty state, not nothing',
      );
    }
  });
}
