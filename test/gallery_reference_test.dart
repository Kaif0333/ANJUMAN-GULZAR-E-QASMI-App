import 'package:anjuman_gulzar_e_qasmi/core/l10n/app_language.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/core/widgets/agq_button.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/localized_draft.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/gallery_editor_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/data/gallery_models.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/data/gallery_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/presentation/gallery_album_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/features/gallery/presentation/gallery_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/features/videos/data/video_models.dart';
import 'package:anjuman_gulzar_e_qasmi/features/videos/data/video_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/videos/presentation/videos_editor_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/nastaliq_metrics.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show
        BoxDecoration,
        Container,
        Locale,
        MaterialApp,
        MediaQuery,
        Size,
        TextField,
        TextScaler,
        ThemeMode,
        ValueKey,
        Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Gallery after ADR-0021, with no Firebase anywhere.
///
/// What these protect:
///  * **D11** — the member Gallery is the client's reference layout: a
///    By Events rail of cards over an All Albums list of rows, and an album
///    linked to a majlis leads the rail;
///  * **D4** — a `document` item is drawn as a tile carrying its name, in an
///    album that also holds photographs and in one that holds none;
///  * **D3** — a NEW album opens on "Add photographs" as the primary action,
///    with no "Save as draft" and no "save the album first" gate; the video
///    editor opens on Publish as the primary action;
///  * **D1** — no Order field survives in the video editor.
void main() {
  late SharedPreferences prefs;
  late Perf perf;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    // Real thumbnails render here, and GalleryPhoto resolves its decode
    // width through the device tier.
    perf = await Perf.init();
  });

  GalleryAlbum album({
    required String id,
    String en = 'Ashura Juloos 1447',
    int itemCount = 4,
    int? photoCount,
    String? eventId,
    DateTime? createdAt,
  }) => GalleryAlbum(
    id: id,
    title: LocalizedDraft(en: en),
    itemCount: itemCount,
    photoCount: photoCount ?? itemCount,
    eventId: eventId,
    status: GalleryStatus.published,
    createdAt: createdAt,
  );

  GalleryItem item({
    required String id,
    GalleryItemKind kind = GalleryItemKind.photo,
    String name = '',
  }) => GalleryItem(
    id: id,
    kind: kind,
    url: 'https://example.invalid/$id',
    thumbUrl: kind == GalleryItemKind.photo
        ? 'https://example.invalid/$id-480'
        : '',
    caption: LocalizedDraft(),
    sortOrder: 1,
    name: name,
  );

  GalleryListState<T> list<T>(List<T> items) =>
      GalleryListState(items: items, fromCache: false, hasMore: false);

  Widget host(
    Widget screen, {
    List<GalleryAlbum> albums = const [],
    List<GalleryItem> items = const [],
    Locale locale = const Locale('en'),
    double scale = 1,
  }) => ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      publishedAlbumsProvider.overrideWith((ref) => Stream.value(list(albums))),
      adminAlbumsProvider.overrideWith((ref) => Stream.value(list(albums))),
      albumItemsProvider.overrideWith((ref, id) => Stream.value(list(items))),
      adminVideosProvider.overrideWith((ref) async => VideoListState.empty),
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
        child: MotionScope(
          reduced: true,
          tier: DeviceTier.b,
          child: PerfScope(perf: perf, child: child!),
        ),
      ),
      home: screen,
    ),
  );

  /// A 360 dp phone made tall enough that the whole list builds.
  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// True when [label] sits inside a primary (crimson seal) [AgqButton].
  bool isPrimary(WidgetTester tester, String label) {
    final button = find.ancestor(
      of: find.text(label),
      matching: find.byType(AgqButton),
    );
    expect(button, findsOneWidget, reason: '$label is not an AgqButton');
    final container = tester.widget<Container>(
      find.descendant(of: button, matching: find.byType(Container)).first,
    );
    return (container.decoration as BoxDecoration?)?.gradient != null;
  }

  group('member Gallery (D11)', () {
    testWidgets('the By Events rail and the All Albums list both render', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        host(
          const GalleryScreen(),
          albums: [
            album(
              id: 'a1',
              en: 'Chehlum 1447',
              createdAt: DateTime(2024, 6, 12),
            ),
            album(id: 'a2', en: 'Ashura 1447', createdAt: DateTime(2024, 7, 1)),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.navGallery), findsOneWidget);
      expect(find.text(l10n.gallerySubtitle), findsOneWidget);
      expect(find.text(l10n.galleryByEvents), findsOneWidget);
      expect(find.text(l10n.galleryViewAll), findsOneWidget);
      expect(find.text(l10n.galleryAllAlbums), findsOneWidget);
      expect(find.text(l10n.gallerySort), findsOneWidget);

      // With no event-linked album the most recent ones fill the rail, so
      // every album is both a card and a row.
      for (final id in ['a1', 'a2']) {
        expect(find.byKey(ValueKey('gallery-event-card-$id')), findsOneWidget);
        expect(find.byKey(ValueKey('gallery-album-row-$id')), findsOneWidget);
      }
      // The row carries the date — Latin digits, abbreviated month.
      expect(
        find.textContaining('12 ${l10n.galleryMonthShort6} 2024'),
        findsOneWidget,
      );
    });

    testWidgets('an album linked to a majlis leads the By Events rail', (
      tester,
    ) async {
      await phone(tester);

      await tester.pumpWidget(
        host(
          const GalleryScreen(),
          albums: [
            album(id: 'plain', en: 'Plain album'),
            album(id: 'linked', en: 'Majlis album', eventId: 'ev1'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // The linked album leads the rail even though it was listed second;
      // the plain one fills the next place. Both are rows.
      final linked = find.byKey(const ValueKey('gallery-event-card-linked'));
      final plain = find.byKey(const ValueKey('gallery-event-card-plain'));
      expect(linked, findsOneWidget);
      expect(plain, findsOneWidget);
      expect(
        tester.getTopLeft(linked).dx,
        lessThan(tester.getTopLeft(plain).dx),
      );
      expect(
        find.byKey(const ValueKey('gallery-album-row-plain')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('gallery-album-row-linked')),
        findsOneWidget,
      );
    });

    test('eventAlbums leads with linked albums and caps the rail', () {
      final linked = [
        for (var i = 0; i < 12; i++) album(id: 'l$i', eventId: 'e$i'),
      ];
      final plain = [for (var i = 0; i < 3; i++) album(id: 'p$i')];
      final rail = eventAlbums([...plain, ...linked]);
      expect(rail.length, 10);
      expect(rail.every((a) => a.eventId != null), isTrue);
      // Two linked, one plain: linked first, then the rest in list order.
      final mixed = eventAlbums([plain[0], linked[0], plain[1], linked[1]]);
      expect(mixed.map((a) => a.id), ['l0', 'l1', 'p0', 'p1']);
      expect(eventAlbums(plain), plain);
    });

    test('sortedAlbums orders by date and by name', () {
      final old = album(id: 'old', en: 'Zuljanah', createdAt: DateTime(2024));
      final recent = album(id: 'new', en: 'Alam', createdAt: DateTime(2025));
      expect(
        sortedAlbums(
          [recent, old],
          GallerySort.oldest,
          AdminLocale.en,
        ).first.id,
        'old',
      );
      expect(
        sortedAlbums([old, recent], GallerySort.name, AdminLocale.en).first.id,
        'new',
      );
      expect(
        sortedAlbums(
          [recent, old],
          GallerySort.newest,
          AdminLocale.en,
        ).first.id,
        'new',
      );
    });

    testWidgets('the search control filters the albums by title', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        host(
          const GalleryScreen(),
          albums: [
            album(id: 'a1', en: 'Chehlum 1447'),
            album(id: 'a2', en: 'Ashura 1447'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('gallery-search-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'cheh');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('gallery-album-row-a1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('gallery-album-row-a2')), findsNothing);

      await tester.enterText(find.byType(TextField), 'nothing here');
      await tester.pumpAndSettle();
      expect(find.text(l10n.galleryNoMatch('nothing here')), findsOneWidget);
    });
  });

  group('documents in an album (D4)', () {
    testWidgets('a document item renders its name beside the photographs', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        host(
          GalleryAlbumScreen(
            album: album(id: 'a1', itemCount: 2, photoCount: 1),
          ),
          items: [
            item(id: 'p1'),
            item(
              id: 'd1',
              kind: GalleryItemKind.document,
              name: 'Majlis programme 1447',
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // An Eyebrow sets a Latin label in tracked uppercase.
      expect(find.text(l10n.galleryDocuments.toUpperCase()), findsOneWidget);
      expect(find.text('Majlis programme 1447'), findsOneWidget);
      // Bidi-isolated on the tile, so a containing match.
      expect(find.textContaining(l10n.galleryFileTypePdf), findsOneWidget);
      expect(find.text(l10n.galleryAlbumEmpty), findsNothing);
    });

    testWidgets('a document-only album is not an empty album', (tester) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        host(
          GalleryAlbumScreen(
            album: album(id: 'a1', itemCount: 1, photoCount: 0),
          ),
          items: [
            item(id: 'd1', kind: GalleryItemKind.document, name: 'Notice'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Notice'), findsOneWidget);
      expect(find.text(l10n.galleryAlbumEmpty), findsNothing);
    });

    testWidgets('a video item is still not drawn as anything', (tester) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        host(
          GalleryAlbumScreen(
            album: album(id: 'a1', itemCount: 1, photoCount: 0),
          ),
          items: [item(id: 'v1', kind: GalleryItemKind.youtube)],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.galleryAlbumEmpty), findsOneWidget);
    });
  });

  group('album editor (D3, D4)', () {
    testWidgets('a new album opens on Add photographs as the primary action', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(host(AlbumEditScreen(album: GalleryAlbum())));
      await tester.pumpAndSettle();

      expect(isPrimary(tester, l10n.adminAddPhotographs), isTrue);
      expect(find.text(l10n.adminGalleryAddDocument), findsOneWidget);
      expect(isPrimary(tester, l10n.adminGalleryAddDocument), isFalse);
      expect(find.text(l10n.adminGalleryKeepPrivate), findsOneWidget);
      expect(find.text(l10n.adminGalleryQuickPublishExplains), findsOneWidget);

      // The draft-first flow is gone.
      expect(find.text(l10n.adminSaveDraft), findsNothing);
      expect(find.text(l10n.adminSaveAlbumFirst), findsNothing);
      expect(find.text(l10n.adminPublishAction), findsNothing);
    });

    testWidgets('an existing draft keeps Publish as a plain primary button', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final draft = GalleryAlbum(
        id: 'a1',
        title: LocalizedDraft(en: 'Chehlum 1447'),
        itemCount: 1,
        photoCount: 1,
      );

      await tester.pumpWidget(
        host(
          AlbumEditScreen(album: draft),
          albums: [draft],
          items: [item(id: 'p1')],
        ),
      );
      await tester.pumpAndSettle();

      expect(isPrimary(tester, l10n.adminPublishAction), isTrue);
      expect(find.text(l10n.adminAddPhotographs), findsOneWidget);
      expect(find.text(l10n.adminGalleryAddDocument), findsOneWidget);
      expect(find.text(l10n.adminSaveDraft), findsNothing);
    });

    testWidgets('a document in the album is listed by name in the editor', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final stored = GalleryAlbum(
        id: 'a1',
        title: LocalizedDraft(en: 'Chehlum 1447'),
        itemCount: 2,
        photoCount: 1,
        status: GalleryStatus.published,
      );

      await tester.pumpWidget(
        host(
          AlbumEditScreen(album: stored),
          albums: [stored],
          items: [
            item(id: 'p1'),
            item(id: 'd1', kind: GalleryItemKind.document, name: 'Programme'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Programme'), findsOneWidget);
      expect(find.text(l10n.galleryFileTypePdf), findsOneWidget);
    });

    testWidgets('the admin list says when documents alone hide an album', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        host(
          const GalleryEditorScreen(),
          albums: [album(id: 'a1', en: 'Notices', itemCount: 2, photoCount: 0)],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.adminGalleryHiddenNoPhotos), findsOneWidget);
    });
  });

  group('video editor (D1, D3)', () {
    testWidgets('a new video has no Order field and Publish as primary', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(host(VideoEditScreen(draft: VideoDraft())));
      await tester.pumpAndSettle();

      expect(find.text(l10n.adminFieldOrder), findsNothing);
      expect(isPrimary(tester, l10n.adminPublishAction), isTrue);
      expect(find.text(l10n.adminSaveDraft), findsOneWidget);
      expect(isPrimary(tester, l10n.adminSaveDraft), isFalse);
    });
  });
}
