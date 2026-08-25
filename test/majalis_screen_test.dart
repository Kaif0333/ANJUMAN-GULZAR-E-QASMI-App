import 'package:anjuman_gulzar_e_qasmi/core/l10n/app_language.dart';
import 'package:anjuman_gulzar_e_qasmi/core/l10n/localized_text.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/features/majalis/data/majalis_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/majalis/domain/majlis.dart';
import 'package:anjuman_gulzar_e_qasmi/features/majalis/presentation/majalis_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/features/majalis/presentation/majlis_format.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/nastaliq_metrics.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show
        Locale,
        MaterialApp,
        MediaQuery,
        Scaffold,
        Size,
        TextScaler,
        ThemeMode,
        Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Events screen (ADR-0021 D11), with no Firebase anywhere.
///
/// What these protect:
///  * the **empty state** is a sentence, and the right one: "content is on
///    its way" when there is no backend at all, "nothing scheduled yet"
///    when the committee simply has not entered a programme;
///  * the **date block** renders the venue date — month, day, weekday — in
///    the reference's `JUN · 05 · THU` shape, from the ARB files, with the
///    12-hour venue clock beside it;
///  * the **offline banner** appears when the feed came from the cache;
///  * the segmented control switches the section heading;
///  * **View all** is present only while the server holds more than the
///    page, and raises the page limit when tapped;
///  * **all three locales at 200 % text scale** on a 360 dp phone lay out
///    without overflow — the Urdu date block is Naskh in a sunken well, and
///    the title is Nastaliq over a photograph.
void main() {
  late SharedPreferences prefs;
  late _Repo repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = _Repo();
  });

  /// Thursday 5 June 2025, 19:30 at the venue (IST) — 14:00 UTC.
  final thursdayEvening = DateTime.utc(2025, 6, 5, 14, 0);

  Majlis majlis({
    required String id,
    String en = 'Majlis-e-Aza',
    String? ur,
    String venue = 'Imambargah Gulzar e Qasimi',
    DateTime? startAt,
    String? imageUrl,
    bool cancelled = false,
  }) {
    final start = startAt ?? thursdayEvening;
    return Majlis(
      id: id,
      title: LocalizedText(en: en, ur: ur),
      venueName: LocalizedText(en: venue, ur: 'امام بارگاہ گلزارِ قاسمی'),
      startAt: start,
      endAt: start.add(const Duration(hours: 2)),
      hijri: const MajlisHijri(year: 1447, month: 1, day: 9),
      imageUrl: imageUrl,
      cancelled: cancelled,
    );
  }

  ProviderContainer container({
    required AsyncValue<MajalisFeed> upcoming,
    AsyncValue<MajalisFeed> past = const AsyncValue.data(MajalisFeed.empty),
    bool backend = true,
  }) {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        // A backend exists (the mock) unless the test says otherwise; the
        // feeds themselves are always supplied directly.
        majalisRepositoryProvider.overrideWithValue(backend ? repo : null),
        upcomingMajalisProvider.overrideWith((ref) => _stream(upcoming)),
        pastMajalisProvider.overrideWith((ref) => _stream(past)),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Widget host(
    ProviderContainer c, {
    Locale locale = const Locale('en'),
    double scale = 1,
  }) => UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      themeMode: ThemeMode.dark,
      darkTheme: AgqTheme.dark(metrics: AGQNastaliqMetrics.fallback),
      localizationsDelegates: const [
        UrLatnWidgetsLocalizationsDelegate(),
        ...AppLocalizations.localizationsDelegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: MotionScope(reduced: true, tier: DeviceTier.b, child: child!),
      ),
      home: const Scaffold(body: MajalisScreen()),
    ),
  );

  /// A 360 dp phone — the real budget Android — made absurdly tall so that
  /// every card builds and can be asserted on, even at 200 % in the test
  /// font (which draws every glyph as a one-em square and so stretches
  /// every line far beyond what the bundled faces do).
  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  const empty = AsyncValue<MajalisFeed>.data(MajalisFeed.empty);

  testWidgets(
    'with no backend at all, the empty state says content is coming',
    (tester) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(host(container(upcoming: empty, backend: false)));
      await tester.pumpAndSettle();

      expect(find.text(l10n.eventsTitle), findsOneWidget);
      expect(find.text(l10n.eventsSubtitle), findsOneWidget);
      expect(find.text(l10n.emptyContentSoon), findsOneWidget);
      expect(find.text(l10n.majalisEmptyUpcoming), findsNothing);
    },
  );

  testWidgets('with a backend and no programme, the empty state promises a '
      'notification', (tester) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(host(container(upcoming: empty)));
    await tester.pumpAndSettle();

    expect(find.text(l10n.majalisEmptyUpcoming), findsOneWidget);
    expect(find.text(l10n.eventsSectionUpcoming), findsOneWidget);
    // Nothing more on the server, so no link that could do nothing.
    expect(find.text(l10n.viewAll), findsNothing);
  });

  testWidgets('two events render the reference date block and clock', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      host(
        container(
          upcoming: AsyncValue.data(
            MajalisFeed(
              items: [
                majlis(id: 'a'),
                majlis(
                  id: 'b',
                  en: 'Shab-e-Ashur',
                  // Sunday 29 June 2025, 21:15 IST.
                  startAt: DateTime.utc(2025, 6, 29, 15, 45),
                  imageUrl: 'https://example.invalid/cover.jpg',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The date block: month in small caps, the day, the weekday — the
    // venue date, never the device's.
    expect(find.text('JUN'), findsNWidgets(2));
    expect(find.text('05'), findsOneWidget);
    expect(find.text('THU'), findsOneWidget);
    expect(find.text('29'), findsOneWidget);
    expect(find.text('SUN'), findsOneWidget);

    // The 12-hour venue clock, and the titles and venue.
    expect(
      find.text(MajlisFormat.clock12(l10n, DateTime(2025, 6, 5, 19, 30))),
      findsOneWidget,
    );
    expect(find.text('Majlis-e-Aza'), findsOneWidget);
    expect(find.text('Shab-e-Ashur'), findsOneWidget);
    expect(find.text('Imambargah Gulzar e Qasimi'), findsNWidgets(2));

    // Every card carries a thumbnail slot; the one without a photograph
    // shows the brand placeholder rather than nothing.
    expect(find.byType(EventThumbnail), findsNWidgets(2));
    expect(find.byType(EventDateBlock), findsNWidgets(2));
    expect(find.text(l10n.offlineNotice), findsNothing);
  });

  testWidgets('the 12-hour clock rolls noon and midnight correctly', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    String at(int h, int m) =>
        MajlisFormat.clock12(l10n, DateTime(2025, 6, 5, h, m));
    expect(at(19, 30), contains('07:30 ${l10n.eventsMeridiemPm}'));
    expect(at(0, 5), contains('12:05 ${l10n.eventsMeridiemAm}'));
    expect(at(12, 0), contains('12:00 ${l10n.eventsMeridiemPm}'));
    expect(at(9, 0), contains('09:00 ${l10n.eventsMeridiemAm}'));
  });

  testWidgets('a cached feed shows the offline banner above the list', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      host(
        container(
          upcoming: AsyncValue.data(
            MajalisFeed(items: [majlis(id: 'a')], fromCache: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.offlineNotice), findsOneWidget);
    expect(find.text('Majlis-e-Aza'), findsOneWidget);
  });

  testWidgets('the segmented control switches to the past programme', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      host(
        container(
          upcoming: AsyncValue.data(MajalisFeed(items: [majlis(id: 'a')])),
          past: AsyncValue.data(
            MajalisFeed(
              items: [majlis(id: 'z', en: 'Chehlum 1446')],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.eventsSectionUpcoming), findsOneWidget);
    expect(find.text('Chehlum 1446'), findsNothing);

    await tester.tap(find.text(l10n.majalisSegmentPast));
    await tester.pumpAndSettle();

    expect(find.text(l10n.eventsSectionPast), findsOneWidget);
    expect(find.text('Chehlum 1446'), findsOneWidget);
    expect(find.text('Majlis-e-Aza'), findsNothing);
  });

  testWidgets('View all appears only with more on the server and raises '
      'the page', (tester) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final c = container(
      upcoming: AsyncValue.data(
        MajalisFeed(items: [majlis(id: 'a')], hasMore: true),
      ),
    );

    await tester.pumpWidget(host(c));
    await tester.pumpAndSettle();

    expect(find.text(l10n.viewAll), findsOneWidget);
    expect(c.read(upcomingMajalisLimitProvider), MajalisPageLimit.page);

    await tester.tap(find.text(l10n.viewAll));
    await tester.pumpAndSettle();

    expect(c.read(upcomingMajalisLimitProvider), MajalisPageLimit.all);
  });

  testWidgets('a cancelled majlis is stated on its card', (tester) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      host(
        container(
          upcoming: AsyncValue.data(
            MajalisFeed(items: [majlis(id: 'a', cancelled: true)]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.majlisCancelledChip.toUpperCase()), findsOneWidget);
  });

  for (final locale in const [
    Locale('en'),
    Locale('ur'),
    Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
  ]) {
    testWidgets('the Events screen lays out in $locale at 200 percent', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(locale);

      await tester.pumpWidget(
        host(
          container(
            upcoming: AsyncValue.data(
              MajalisFeed(
                items: [
                  majlis(id: 'a', ur: 'مجلسِ عزا'),
                  majlis(id: 'b', en: 'Shab-e-Ashur', ur: 'شبِ عاشور'),
                ],
                hasMore: true,
              ),
            ),
          ),
          locale: locale,
          scale: 2,
        ),
      );
      await tester.pumpAndSettle();

      // A RenderFlex overflow raises a FlutterError, which the harness turns
      // into a test failure — so reaching here with no exception IS the
      // assertion. Naskh in a fixed-height date block is what this catches.
      expect(tester.takeException(), isNull);
      expect(find.text(l10n.eventsTitle), findsOneWidget);
      expect(find.text(l10n.eventsSectionUpcoming), findsOneWidget);
      expect(find.byType(EventDateBlock), findsNWidgets(2));
    });
  }
}

class _Repo extends Mock implements MajalisRepository {}

Stream<MajalisFeed> _stream(AsyncValue<MajalisFeed> value) => switch (value) {
  AsyncData(value: final data) => Stream.value(data),
  AsyncError(:final error) => Stream<MajalisFeed>.error(error),
  _ => const Stream<MajalisFeed>.empty(),
};
