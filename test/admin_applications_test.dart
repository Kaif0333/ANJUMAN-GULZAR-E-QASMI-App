import 'package:anjuman_gulzar_e_qasmi/core/auth/auth_state.dart';
import 'package:anjuman_gulzar_e_qasmi/core/env/flavor.dart';
import 'package:anjuman_gulzar_e_qasmi/core/l10n/app_language.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/admin_portal_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/admin_widgets.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/applications_queue_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/nastaliq_metrics.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show Directionality, Locale, MaterialApp, MediaQuery, TextDirection, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` is exported from `misc.dart`, not the main barrel, in
// flutter_riverpod 3.x.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

/// The applications queue is the screen the whole access model hangs off:
/// until a committee member acts here, every new member is stuck on tier 1.
/// These tests cover the four states it must never get wrong — nothing
/// waiting, people waiting, serving stale cache, and a failed read — plus the
/// rule that the portal door is invisible to anyone who is not an admin.
void main() {
  setUp(() {
    Env.debugReset();
    Env.init(Flavor.dev);
  });

  tearDown(Env.debugReset);

  Widget host(
    Widget child, {
    List<Override> overrides = const [],
    Locale locale = const Locale('en'),
    double scale = 1,
  }) {
    return ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          // Exactly as `AgqApp` wires it: the first supporting delegate wins,
          // and this one forces LTR for `ur_Latn` only (docs/16 §E). Without
          // it the harness would test a layout the app never ships.
          UrLatnWidgetsLocalizationsDelegate(),
          ...AppLocalizations.localizationsDelegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AgqTheme.dark(metrics: AGQNastaliqMetrics.fallback),
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: scale,
          maxScaleFactor: scale,
          child: child!,
        ),
        home: MotionScope(reduced: true, tier: DeviceTier.b, child: child),
      ),
    );
  }

  ApplicantDossier dossier({bool isSelf = false, bool fromCache = false}) =>
      ApplicantDossier(
        uid: 'u1',
        // A real member record arrives in Nastaliq as often as in Latin.
        displayName: 'سید کیف عباس',
        email: 'kaif.abbas@example.com',
        phoneE164: '+919000000123',
        phoneRaw: '90000 00123',
        address: 'Bakshi Bazar, Chowk, Prayagraj, Uttar Pradesh 211003',
        yearOfBirth: 1991,
        localePref: 'ur',
        submittedAt: DateTime(2026, 8, 9),
        remarks: '',
        isSelf: isSelf,
        fromCache: fromCache,
      );

  PendingApplication applicant(String uid, {int daysAgo = 0}) =>
      PendingApplication(
        uid: uid,
        displayName: 'Applicant $uid',
        submittedAt: DateTime.now().subtract(Duration(days: daysAgo)),
      );

  group('waiting time', () {
    late AppLocalizations l10n;

    setUp(() async {
      l10n = await AppLocalizations.delegate.load(const Locale('en'));
    });

    test('is expressed in whole days, never hours', () {
      final now = DateTime.now();
      expect(appliedLabel(l10n, now), l10n.adminAppliedToday);
      expect(
        appliedLabel(l10n, now.subtract(const Duration(days: 1))),
        l10n.adminAppliedYesterday,
      );
      expect(
        appliedLabel(l10n, now.subtract(const Duration(days: 4))),
        l10n.adminAppliedDaysAgo(4),
      );
    });

    test('says so plainly when the server timestamp has not landed', () {
      expect(appliedLabel(l10n, null), l10n.adminAppliedDateUnknown);
    });
  });

  testWidgets('an empty queue reads as done, not as a failure', (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      host(
        const ApplicationsQueueScreen(),
        overrides: [
          pendingApplicationsProvider.overrideWith(
            (ref) =>
                Stream.value(const PendingQueue(items: [], fromCache: false)),
          ),
        ],
      ),
    );
    await tester.pump();

    expect(find.text(l10n.adminApplicationsEmpty), findsOneWidget);
    expect(find.text(l10n.adminQueueLoadError), findsNothing);
  });

  testWidgets('the queue names who is waiting and for how long', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      host(
        const ApplicationsQueueScreen(),
        overrides: [
          pendingApplicationsProvider.overrideWith(
            (ref) => Stream.value(
              PendingQueue(
                items: [applicant('a1', daysAgo: 3), applicant('a2')],
                fromCache: false,
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pump();

    expect(find.text('Applicant a1'), findsOneWidget);
    expect(find.text('Applicant a2'), findsOneWidget);
    expect(find.text(l10n.adminAppliedDaysAgo(3)), findsOneWidget);
    expect(find.text(l10n.adminAppliedToday), findsOneWidget);
    // Oldest first is a specified ordering (02 §6.3) so nobody waits longest
    // by accident: the queue renders the repository order untouched.
    expect(
      tester.getTopLeft(find.text('Applicant a1')).dy,
      lessThan(tester.getTopLeft(find.text('Applicant a2')).dy),
    );
  });

  testWidgets('a cached queue states why nothing can be decided', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      host(
        const ApplicationsQueueScreen(),
        overrides: [
          pendingApplicationsProvider.overrideWith(
            (ref) => Stream.value(
              PendingQueue(items: [applicant('a1')], fromCache: true),
            ),
          ),
        ],
      ),
    );
    await tester.pump();

    expect(find.text(l10n.adminDecisionOffline), findsOneWidget);
  });

  testWidgets('a failed read is honest and offers a way to retry', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      host(
        const ApplicationsQueueScreen(),
        overrides: [
          pendingApplicationsProvider.overrideWith(
            (ref) => Stream<PendingQueue>.error(Exception('no network')),
          ),
        ],
      ),
    );
    // Two frames: one for the stream to deliver, one for the provider to
    // rebuild. There is no third, because these providers do not auto-retry
    // (see `_noAutoRetry`) — the committee sees the failure immediately.
    await tester.pump();
    await tester.pump();

    expect(find.text(l10n.adminQueueLoadError), findsOneWidget);
    expect(find.text(l10n.actionRetry), findsOneWidget);
  });

  testWidgets('the portal door exists only for an admin', (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    for (final tier in [
      AppAuthState.applicationPending,
      AppAuthState.rejected,
      AppAuthState.approved,
    ]) {
      // Riverpod forbids changing the NUMBER of overrides on a live scope, so
      // every pump in this test carries the same two.
      await tester.pumpWidget(
        host(
          const AdminPortalEntry(),
          overrides: [
            authTierProvider.overrideWithValue(tier),
            pendingApplicationsCountProvider.overrideWith((ref) async => 2),
          ],
        ),
      );
      await tester.pump();
      expect(
        find.text(l10n.adminPortalTitle),
        findsNothing,
        reason: '$tier must not see the admin portal row',
      );
    }

    await tester.pumpWidget(
      host(
        const AdminPortalEntry(),
        overrides: [
          authTierProvider.overrideWithValue(AppAuthState.admin),
          pendingApplicationsCountProvider.overrideWith((ref) async => 2),
        ],
      ),
    );
    await tester.pump();

    expect(find.text(l10n.adminPortalTitle), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  // The portal is trilingual chrome over member data that arrives in any of
  // the three scripts (FR-271). Urdu must lay out RTL and Roman Urdu LTR
  // despite sharing the `ur` language code (docs/16 §E), and neither may
  // overflow at the text scale older committee members actually run.
  group('all three locales', () {
    for (final (name, locale, direction) in [
      ('en', const Locale('en'), TextDirection.ltr),
      ('ur', const Locale('ur'), TextDirection.rtl),
      (
        'ur_Latn',
        const Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
        TextDirection.ltr,
      ),
    ]) {
      testWidgets('$name lays the queue out $direction at 200% text scale', (
        tester,
      ) async {
        await tester.pumpWidget(
          host(
            const ApplicationsQueueScreen(),
            locale: locale,
            scale: 2,
            overrides: [
              pendingApplicationsProvider.overrideWith(
                (ref) => Stream.value(
                  PendingQueue(
                    items: [applicant('a1', daysAgo: 2)],
                    fromCache: true,
                  ),
                ),
              ),
            ],
          ),
        );
        await tester.pump();
        await tester.pump();

        final resolved = find
            .byType(ApplicationsQueueScreen)
            .evaluate()
            .first
            .findAncestorWidgetOfExactType<Directionality>();
        expect(resolved, isNotNull);
        expect(resolved!.textDirection, direction);
        expect(
          tester.takeException(),
          isNull,
          reason:
              'the queue must not clip or overflow in $name at 200% — an '
              'unreadable approval screen stalls every new member',
        );
      });
    }
  });

  testWidgets('the record leads with the instruction to telephone them', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      host(
        const ApplicationDetailScreen(uid: 'u1', fallbackName: 'Applicant'),
        overrides: [
          applicantDossierProvider('u1').overrideWith((ref) => dossier()),
        ],
      ),
    );
    await tester.pump();

    // docs/14 §4.3 — the committee verifies people, the app does not.
    expect(find.text(l10n.adminCheckBeforeDeciding), findsOneWidget);
    // Everything an admin is told to check before deciding.
    expect(find.textContaining('kaif.abbas@example.com'), findsOneWidget);
    expect(find.textContaining('919000000123'), findsOneWidget);
    expect(find.textContaining('Bakshi Bazar'), findsOneWidget);
    expect(
      find.text(l10n.adminAgeApprox(DateTime.now().year - 1991)),
      findsOneWidget,
    );
  });

  testWidgets('an admin cannot decide their own application', (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      host(
        const ApplicationDetailScreen(uid: 'u1', fallbackName: 'Applicant'),
        overrides: [
          applicantDossierProvider(
            'u1',
          ).overrideWith((ref) => dossier(isSelf: true)),
        ],
      ),
    );
    await tester.pump();
    // The decision block sits below the record, deliberately — the admin
    // reads before deciding — so the test has to scroll as they would.
    await tester.scrollUntilVisible(find.byType(AdminHoldToConfirm), 300);

    // Invariant I4 (docs/05 §10) is enforced by the callable; the screen says
    // so before the admin holds a button for three seconds for nothing.
    expect(find.text(l10n.adminErrorSelfDecision), findsOneWidget);
    final approve = tester.widget<AdminHoldToConfirm>(
      find.byType(AdminHoldToConfirm),
    );
    expect(approve.enabled, isFalse);
  });

  testWidgets('an offline record disables every decision control', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      host(
        const ApplicationDetailScreen(uid: 'u1', fallbackName: 'Applicant'),
        overrides: [
          applicantDossierProvider(
            'u1',
          ).overrideWith((ref) => dossier(fromCache: true)),
        ],
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(find.byType(AdminHoldToConfirm), 300);

    expect(find.text(l10n.adminDecisionOffline), findsWidgets);
    expect(
      tester
          .widget<AdminHoldToConfirm>(find.byType(AdminHoldToConfirm))
          .enabled,
      isFalse,
      reason:
          'a queued approval that silently applies hours later is worse than '
          'a blocked button (02 §6.1)',
    );
  });

  testWidgets('the record survives Urdu at 200% text scale', (tester) async {
    await tester.pumpWidget(
      host(
        const ApplicationDetailScreen(uid: 'u1', fallbackName: 'Applicant'),
        locale: const Locale('ur'),
        scale: 2,
        overrides: [
          applicantDossierProvider('u1').overrideWith((ref) => dossier()),
        ],
      ),
    );
    await tester.pump();

    expect(
      tester.takeException(),
      isNull,
      reason:
          'the Nastaliq name, the address and the hold controls must all fit '
          'at the scale older committee members run',
    );
  });
}
