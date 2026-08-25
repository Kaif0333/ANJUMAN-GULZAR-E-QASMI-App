import 'package:anjuman_gulzar_e_qasmi/core/auth/auth_state.dart';
import 'package:anjuman_gulzar_e_qasmi/core/l10n/app_language.dart';
import 'package:anjuman_gulzar_e_qasmi/core/l10n/localized_text.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_content_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_models.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/localized_draft.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/announcements_editor_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/committee_editor_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/features/committee/data/committee_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/committee/presentation/committee_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/nastaliq_metrics.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show
        Icons,
        Locale,
        MaterialApp,
        MediaQuery,
        Size,
        Switch,
        Text,
        TextScaler,
        ThemeMode,
        Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ADR-0021 D1, D2, D3 on the committee and announcement editors, and D2 on
/// the member-facing roster. No Firebase anywhere.
class _Repo extends Mock implements AdminContentRepository {}

void main() {
  late SharedPreferences prefs;
  late _Repo repo;

  setUpAll(() {
    registerFallbackValue(CommitteeDraft());
    registerFallbackValue(AnnouncementDraft());
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = _Repo();
    when(() => repo.watchCommittee(limit: any(named: 'limit'))).thenAnswer(
      (_) => Stream.value(
        const AdminListState<CommitteeDraft>(
          items: [],
          fromCache: false,
          hasMore: false,
        ),
      ),
    );
    when(() => repo.watchAnnouncements(limit: any(named: 'limit'))).thenAnswer(
      (_) => Stream.value(
        const AdminListState<AnnouncementDraft>(
          items: [],
          fromCache: false,
          hasMore: false,
        ),
      ),
    );
  });

  Widget host(
    Widget screen, {
    Locale locale = const Locale('en'),
    double scale = 1,
    List<Override> overrides = const [],
  }) => ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      adminContentRepositoryProvider.overrideWithValue(repo),
      ...overrides,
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

  /// Field labels render through `Eyebrow`, which uppercases Latin text, so
  /// a label is matched regardless of case.
  Finder label(String text) => find.byWidgetPredicate(
    (w) => w is Text && w.data?.toLowerCase() == text.toLowerCase(),
  );

  /// A 360 dp phone, made tall so the whole form builds.
  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('the committee editor', () {
    testWidgets('has no WhatsApp field and no Order field (D1, D2)', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        host(CommitteeEditScreen(draft: CommitteeDraft())),
      );
      await tester.pumpAndSettle();

      expect(label(l10n.adminFieldWhatsapp), findsNothing);
      expect(label(l10n.adminFieldOrder), findsNothing);
      expect(label(l10n.adminOrderHelper), findsNothing);
      // What remains: name, designation, one phone.
      expect(label(l10n.adminFieldName), findsOneWidget);
      expect(label(l10n.adminFieldDesignation), findsOneWidget);
      expect(label(l10n.adminFieldPhoneNumber), findsOneWidget);
      expect(find.text(l10n.adminCommitteePhoneHelper), findsOneWidget);
    });

    testWidgets('leads with Publish and offers the draft second (D3)', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        host(CommitteeEditScreen(draft: CommitteeDraft())),
      );
      await tester.pumpAndSettle();

      final publish = find.text(l10n.adminCommitteePublish);
      final draft = find.text(l10n.adminSaveDraft);
      expect(publish, findsOneWidget);
      expect(draft, findsOneWidget);
      expect(
        tester.getTopLeft(publish).dy,
        lessThan(tester.getTopLeft(draft).dy),
        reason: 'Publish is the primary action and sits first',
      );
      // No hold-to-publish any more.
      expect(find.text(l10n.adminPublishAction), findsNothing);
    });

    testWidgets('a published entry saves its edit and can be withdrawn', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        host(
          CommitteeEditScreen(
            draft: CommitteeDraft(
              id: 'Cm01',
              name: LocalizedDraft(en: 'Sayyid Mohammad Qasim'),
              designation: LocalizedDraft(en: 'Sadr'),
              status: CommitteeStatus.published,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.adminSaveChanges), findsOneWidget);
      expect(find.text(l10n.adminCommitteePublish), findsNothing);
      expect(find.text(l10n.adminUnpublishAction), findsOneWidget);
    });

    testWidgets('publishing hands the repository a published draft', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      when(() => repo.saveCommitteeMember(any())).thenAnswer((_) async {});

      final draft = CommitteeDraft(
        name: LocalizedDraft(en: 'Sayyid Mohammad Qasim'),
        designation: LocalizedDraft(en: 'Sadr'),
      );
      await tester.pumpWidget(host(CommitteeEditScreen(draft: draft)));
      await tester.pumpAndSettle();

      await tester.tap(find.text(l10n.adminCommitteePublish));
      await tester.pumpAndSettle();

      final saved =
          verify(() => repo.saveCommitteeMember(captureAny())).captured.single
              as CommitteeDraft;
      expect(saved.status, CommitteeStatus.published);
    });

    for (final locale in const [
      Locale('en'),
      Locale('ur'),
      Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
    ]) {
      testWidgets('lays out in $locale at 200 percent', (tester) async {
        await phone(tester);
        await tester.pumpWidget(
          host(
            CommitteeEditScreen(draft: CommitteeDraft()),
            locale: locale,
            scale: 2,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('CommitteeDraft', () {
    test('carries no WhatsApp number (D2)', () {
      final draft = CommitteeDraft(
        name: LocalizedDraft(en: 'Sayyid Mohammad Qasim'),
        designation: LocalizedDraft(en: 'Sadr'),
        phoneInput: '098765 43210',
      );
      expect(draft.validate(), isEmpty);
      expect(draft.phoneE164, '+919876543210');
    });

    test(
      'a new entry is appended by the clock, an edit keeps its place (D1)',
      () {
        final now = DateTime.utc(2026, 9, 8, 20);
        // The editor opens a bare draft; the repository assigns the clock, so
        // the newest entry sorts after everything the committee entered before.
        expect(
          AdminContentRepository.committeeSortOrderFor(CommitteeDraft(), now),
          now.millisecondsSinceEpoch,
        );
        // A stored entry keeps the value it was loaded with — including the
        // hand-chosen protocol order of entries made before ADR-0021.
        expect(
          AdminContentRepository.committeeSortOrderFor(
            CommitteeDraft(id: 'Cm01', sortOrder: 10),
            now,
          ),
          10,
        );
      },
    );
  });

  group('the announcement editor', () {
    testWidgets('Notify members is on by default and Publish leads (D3)', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        host(AnnouncementEditScreen(draft: AnnouncementDraft())),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.adminAnnouncementNotifyMembers), findsWidgets);
      final toggle = tester.widget<Switch>(find.byType(Switch));
      expect(toggle.value, isTrue);

      final publish = find.text(l10n.adminAnnouncementPublish);
      final draft = find.text(l10n.adminSaveDraft);
      expect(publish, findsOneWidget);
      expect(draft, findsOneWidget);
      expect(
        tester.getTopLeft(publish).dy,
        lessThan(tester.getTopLeft(draft).dy),
      );
      expect(find.text(l10n.adminPublishAction), findsNothing);
      // The daily ceiling is stated BEFORE publishing, not after a refusal.
      expect(find.text(l10n.adminNotifyMuharramCaveat), findsOneWidget);
    });

    testWidgets('publishing sends a published, notifying draft and says so', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      when(() => repo.saveAnnouncement(any())).thenAnswer((_) async {});

      final draft = AnnouncementDraft(
        title: LocalizedDraft(en: 'Juloos route change'),
        body: LocalizedDraft(en: 'Via Bakshi Bazar.'),
      );
      await tester.pumpWidget(host(AnnouncementEditScreen(draft: draft)));
      await tester.pumpAndSettle();

      await tester.tap(find.text(l10n.adminAnnouncementPublish));
      await tester.pump();

      final saved =
          verify(() => repo.saveAnnouncement(captureAny())).captured.single
              as AnnouncementDraft;
      expect(saved.status, AnnouncementStatus.published);
      expect(saved.notifyOnPublish, isTrue);
      expect(
        find.text(l10n.adminAnnouncementPublishedNotifying),
        findsOneWidget,
      );
    });
  });

  group('the member-facing roster (D2)', () {
    const member = CommitteeMember(
      id: 'Cm01',
      name: LocalizedText(en: 'Sayyid Mohammad Qasim', ur: 'سید محمد قاسم'),
      designation: LocalizedText(en: 'Sadr', ur: 'صدر'),
      phoneE164: '+919000000456',
    );

    Widget roster(
      CommitteeRoster value, {
      Locale locale = const Locale('en'),
    }) => host(
      const CommitteeScreen(),
      locale: locale,
      overrides: [
        authTierProvider.overrideWithValue(AppAuthState.approved),
        committeeRosterProvider.overrideWith((ref) => Stream.value(value)),
      ],
    );

    testWidgets('shows a call button and no chat button', (tester) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        roster(const CommitteeRoster(members: [member], fromCache: false)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sayyid Mohammad Qasim'), findsOneWidget);
      expect(find.text('Sadr'), findsOneWidget);
      expect(find.byIcon(Icons.call_outlined), findsOneWidget);
      expect(find.byIcon(Icons.chat_outlined), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(l10n.adminCommitteeCall)),
        findsOneWidget,
      );
    });

    testWidgets('a member with no published number has no call button', (
      tester,
    ) async {
      await phone(tester);
      await tester.pumpWidget(
        roster(
          const CommitteeRoster(
            members: [
              CommitteeMember(
                id: 'Cm02',
                name: LocalizedText(en: 'Sayyid Ali Raza'),
                designation: LocalizedText(en: 'Secretary'),
              ),
            ],
            fromCache: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sayyid Ali Raza'), findsOneWidget);
      expect(find.byIcon(Icons.call_outlined), findsNothing);
    });

    testWidgets('an empty roster shows the designed empty state', (
      tester,
    ) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await tester.pumpWidget(roster(CommitteeRoster.empty));
      await tester.pumpAndSettle();
      expect(find.text(l10n.emptyContentSoon), findsOneWidget);
    });

    testWidgets('a cached copy says it is offline', (tester) async {
      await phone(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await tester.pumpWidget(
        roster(const CommitteeRoster(members: [member], fromCache: true)),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.offlineNotice), findsOneWidget);
    });

    testWidgets('reads the Urdu name for an Urdu reader', (tester) async {
      await phone(tester);
      await tester.pumpWidget(
        roster(
          const CommitteeRoster(members: [member], fromCache: false),
          locale: const Locale('ur'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('سید محمد قاسم'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('CommitteeLinks', () {
    test('dials tel: with the E.164 number and nothing else', () {
      expect(
        CommitteeLinks.dial('+919000000456').toString(),
        'tel:+919000000456',
      );
    });
  });
}
