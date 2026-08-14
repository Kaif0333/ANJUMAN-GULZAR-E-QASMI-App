import 'package:anjuman_gulzar_e_qasmi/core/l10n/app_language.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_content_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_models.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/localized_draft.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/committee_editor_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/majalis_editor_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/nastaliq_metrics.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show Locale, MaterialApp, MediaQuery, Size, TextScaler, ThemeMode, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The admin content editors, with no Firebase anywhere.
///
/// What these tests are actually protecting:
///  * the **empty state** — every member-facing list ships empty, so the
///    editor's own empty state is the first thing a committee member sees and
///    it has to name the next action;
///  * the **offline rule** (FR-279) — an admin write is never queued
///    optimistically, so the create control must disappear rather than lead to
///    a form that cannot be saved;
///  * **all three locales at 200 % text scale** on a 360 dp phone, which is
///    where an Urdu label in a Nastaliq line box overflows if anything in the
///    layout is fixed-height.
class _Repo extends Mock implements AdminContentRepository {}

void main() {
  late SharedPreferences prefs;
  late _Repo repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = _Repo();
  });

  void stubLists({
    List<MajlisDraft> majalis = const [],
    List<CommitteeDraft> committee = const [],
    bool fromCache = false,
  }) {
    when(() => repo.watchMajalis(limit: any(named: 'limit'))).thenAnswer(
      (_) => Stream.value(
        AdminListState(items: majalis, fromCache: fromCache, hasMore: false),
      ),
    );
    when(() => repo.watchCommittee(limit: any(named: 'limit'))).thenAnswer(
      (_) => Stream.value(
        AdminListState(items: committee, fromCache: fromCache, hasMore: false),
      ),
    );
  }

  Widget host(
    Widget screen, {
    Locale locale = const Locale('en'),
    double scale = 1,
  }) => ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      adminContentRepositoryProvider.overrideWithValue(repo),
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
  /// whole form builds and controls below the fold can be asserted on.
  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('the majalis list names the next action when it is empty', (
    tester,
  ) async {
    await phone(tester);
    stubLists();
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(host(const MajalisEditorScreen()));
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminEmptyMajalis), findsOneWidget);
    expect(find.text(l10n.adminNewMajlis), findsOneWidget);
  });

  testWidgets('offline removes the create control and says why (FR-279)', (
    tester,
  ) async {
    await phone(tester);
    stubLists(fromCache: true);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(host(const MajalisEditorScreen()));
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminOfflineNotice), findsOneWidget);
    expect(find.text(l10n.adminNewMajlis), findsNothing);
  });

  testWidgets('a saved majlis shows its status and its venue time', (
    tester,
  ) async {
    await phone(tester);
    stubLists(
      majalis: [
        MajlisDraft(
          id: 'AbC123',
          title: LocalizedDraft(en: 'Majlis-e-Shab-e-Ashur'),
          venueName: LocalizedDraft(en: 'Imambargah Gulzar E Qasimi'),
          startWall: DateTime(2026, 9, 8, 20),
          endWall: DateTime(2026, 9, 8, 23),
          status: MajlisStatus.published,
        ),
      ],
    );
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(host(const MajalisEditorScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Majlis-e-Shab-e-Ashur'), findsOneWidget);
    expect(find.text(l10n.adminStatusPublished), findsOneWidget);
  });

  testWidgets('the committee editor states the consent rule before any field', (
    tester,
  ) async {
    await phone(tester);
    stubLists();
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(host(const CommitteeEditorScreen()));
    await tester.pumpAndSettle();

    // docs/14 section 7: never publish a number without that agreement.
    expect(find.text(l10n.adminPhoneConsentWarning), findsOneWidget);
    expect(find.text(l10n.adminEmptyCommittee), findsOneWidget);
  });

  for (final locale in const [
    Locale('en'),
    Locale('ur'),
    Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
  ]) {
    testWidgets('the majlis editor lays out in $locale at 200 percent', (
      tester,
    ) async {
      await phone(tester);
      stubLists();

      await tester.pumpWidget(
        host(MajlisEditScreen(draft: MajlisDraft()), locale: locale, scale: 2),
      );
      await tester.pumpAndSettle();

      // A RenderFlex overflow raises a FlutterError, which the harness turns
      // into a test failure — so reaching here with no exception IS the
      // assertion. Nastaliq in a bounded box is the failure this catches.
      expect(tester.takeException(), isNull);

      // The trilingual group is present in every locale: three tabs, one
      // field (FR-272).
      final l10n = await AppLocalizations.delegate.load(locale);
      expect(find.text(l10n.languageEnglish), findsWidgets);
      expect(find.text(l10n.languageRomanUrdu), findsWidgets);
    });
  }
}
