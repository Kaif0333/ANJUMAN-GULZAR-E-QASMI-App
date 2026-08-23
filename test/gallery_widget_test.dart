import 'package:anjuman_gulzar_e_qasmi/core/l10n/app_language.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/localized_draft.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/gallery_editor_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/data/gallery_models.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/data/gallery_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/presentation/gallery_photo.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/presentation/gallery_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/nastaliq_metrics.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show Locale, MaterialApp, MediaQuery, Size, TextScaler, ThemeMode, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The gallery screens, with no Firebase anywhere.
///
/// What these protect:
///  * the **empty state** — the gallery ships empty and stays empty until the
///    committee publishes an album, so that state is what most members see
///    first and it must be a sentence rather than a blank screen;
///  * **FR-180** — an album with no photographs is hidden from members, which
///    is only observable from the outside by the card not being drawn;
///  * the **error and offline states**, which must name the next action;
///  * **all three locales at 200 % text scale** on a 360 dp phone, where an
///    Urdu title in a Nastaliq line box overflows if anything in the card is
///    fixed-height.
void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  GalleryAlbum album({
    required String id,
    String en = 'Ashura Juloos 1447',
    String? ur,
    int itemCount = 4,
    int? photoCount,
  }) => GalleryAlbum(
    id: id,
    title: LocalizedDraft(en: en, ur: ur),
    itemCount: itemCount,
    photoCount: photoCount ?? itemCount,
    status: GalleryStatus.published,
  );

  Widget host(
    Widget screen, {
    required AsyncValue<GalleryListState<GalleryAlbum>> albums,
    Locale locale = const Locale('en'),
    double scale = 1,
  }) => ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      publishedAlbumsProvider.overrideWith((ref) => _stream(albums)),
      // The editor reads the admin stream, which includes drafts. Both are
      // overridden from one value so a test never has to say which side of
      // the feature it is on.
      adminAlbumsProvider.overrideWith((ref) => _stream(albums)),
    ],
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
      home: screen,
    ),
  );

  /// A 360 dp phone — the real budget Android — made absurdly tall so the
  /// whole grid builds and cards below the fold can be asserted on.
  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  const empty = AsyncValue<GalleryListState<GalleryAlbum>>.data(
    GalleryListState(items: [], fromCache: false, hasMore: false),
  );

  testWidgets('an empty gallery says so rather than showing nothing', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(host(const GalleryScreen(), albums: empty));
    await tester.pumpAndSettle();

    expect(find.text(l10n.galleryEmpty), findsOneWidget);
  });

  testWidgets('FR-180: an album with no photographs is not drawn', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      host(
        const GalleryScreen(),
        albums: AsyncValue.data(
          GalleryListState(
            items: [album(id: 'a1', en: 'Staged album', itemCount: 0)],
            fromCache: false,
            hasMore: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Staged album'), findsNothing);
    // …and the screen still explains itself rather than going blank.
    expect(find.text(l10n.galleryEmpty), findsOneWidget);
  });

  testWidgets('a published album with photographs shows its title and count', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      host(
        const GalleryScreen(),
        albums: AsyncValue.data(
          GalleryListState(
            items: [album(id: 'a1', itemCount: 42)],
            fromCache: false,
            hasMore: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Twice, by design (ADR-0021 D11): once as a By Events card — with no
    // event-linked albums the most recent ones fill that rail — and once as
    // an All Albums row.
    expect(find.text('Ashura Juloos 1447'), findsNWidgets(2));
    expect(
      find.textContaining(galleryPhotoCountLabel(l10n, 42)),
      findsNWidgets(2),
    );
  });

  testWidgets('a failed query names the next action and offers a retry', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      host(
        const GalleryScreen(),
        albums: AsyncValue.error(
          const GalleryFailure(GalleryFailureKind.offline, code: 'unavailable'),
          StackTrace.empty,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.galleryLoadFailed), findsOneWidget);
    expect(find.text(l10n.actionRetry), findsOneWidget);
  });

  testWidgets('no backend at all reads as empty, with no useless retry', (
    tester,
  ) async {
    // A Retry that provably cannot work is a small lie. This is the state the
    // navigation smoke test walks into, because that harness has no Firebase
    // app.
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      host(
        const GalleryScreen(),
        albums: AsyncValue.error(
          const GalleryFailure(GalleryFailureKind.backendUnavailable),
          StackTrace.empty,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.galleryEmpty), findsOneWidget);
    expect(find.text(l10n.actionRetry), findsNothing);
  });

  testWidgets('offline says which photographs are being shown', (tester) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      host(
        const GalleryScreen(),
        albums: AsyncValue.data(
          GalleryListState(
            items: [album(id: 'a1')],
            fromCache: true,
            hasMore: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.galleryOffline), findsOneWidget);
  });

  testWidgets('the album editor names the consent rule before anything else', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(host(const GalleryEditorScreen(), albums: empty));
    await tester.pumpAndSettle();

    // docs/13 §8 lives in the UI, not only in a document nobody opens.
    expect(find.text(l10n.adminPhotoConsentWarning), findsOneWidget);
  });

  for (final locale in const [
    Locale('en'),
    Locale('ur'),
    Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
  ]) {
    testWidgets('$locale renders the album grid at 200 % text scale', (
      tester,
    ) async {
      await phone(tester);
      await tester.pumpWidget(
        host(
          const GalleryScreen(),
          locale: locale,
          scale: 2,
          albums: AsyncValue.data(
            GalleryListState(
              items: [
                album(id: 'a1', ur: 'عاشورہ جلوس ۱۴۴۷', itemCount: 42),
                album(id: 'a2', en: 'Chehlum 1447', itemCount: 7),
              ],
              fromCache: false,
              hasMore: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // A RenderFlex overflow arrives here as a caught exception, which is
      // exactly what a fixed-height Nastaliq line box would produce.
      expect(tester.takeException(), isNull);
    });
  }
}

/// One `AsyncValue` turned into the stream a `StreamProvider` override wants.
/// `AsyncLoading` becomes a stream that never emits, which is exactly what a
/// listener waiting on its first snapshot looks like.
Stream<GalleryListState<GalleryAlbum>> _stream(
  AsyncValue<GalleryListState<GalleryAlbum>> value,
) => switch (value) {
  AsyncData(value: final data) => Stream.value(data),
  AsyncError(:final error) => Stream<GalleryListState<GalleryAlbum>>.error(
    error,
  ),
  _ => const Stream<GalleryListState<GalleryAlbum>>.empty(),
};
