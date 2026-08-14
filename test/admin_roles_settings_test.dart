import 'package:anjuman_gulzar_e_qasmi/core/l10n/app_language.dart';
import 'package:anjuman_gulzar_e_qasmi/core/l10n/bidi.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_config_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/admin_roles_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/data/localized_draft.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/admin_roles_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/admin_widgets.dart';
import 'package:anjuman_gulzar_e_qasmi/features/admin/presentation/app_settings_screen.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/nastaliq_metrics.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show Locale, MaterialApp, MediaQuery, Size, TextScaler, ThemeMode, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Admin roles and app settings, with no Firebase anywhere.
///
/// What these tests protect is not layout. It is the five server-side
/// invariants and the two store requirements, each of which must be visible to
/// a committee member **before** they hold a button for three seconds:
///
///  * I1 — never fewer than two admins (`AC-ADL-1`);
///  * I2 / I3 — no self-promotion and no self-demotion;
///  * I5 — only an approved member may be promoted (`AC-ADL-2`);
///  * FR-342 — neither store link may ever be empty (`AC-ADB-1`);
///  * FR-340 — a changed `minSupportedVersion` needs a typed confirmation
///    (`AC-ADB-2`);
///  * FR-335 / FR-338 — the UPI shape and the registration number (`AC-ADD-1`,
///    `AC-ADD-2`).
class _RolesRepo extends Mock implements AdminRolesRepository {}

class _DossierRepo extends Mock implements AdminRepository {}

class _ConfigRepo extends Mock implements AdminConfigRepository {}

AdminRoleMember _member({
  String uid = 'u1',
  String name = 'Sayyid Kaif Abbas',
  String email = 'kaif@example.com',
  MemberStanding standing = MemberStanding.approved,
  bool deceased = false,
  bool isSelf = false,
}) => AdminRoleMember(
  uid: uid,
  displayName: name,
  email: email,
  standing: standing,
  deceased: deceased,
  isSelf: isSelf,
);

ApplicantDossier _dossier(String uid) => ApplicantDossier(
  uid: uid,
  displayName: 'Sayyid Kaif Abbas',
  email: 'kaif@example.com',
  phoneE164: '+919000000123',
  phoneRaw: '90000 00123',
  address: 'Bakshi Bazar, Chowk, Prayagraj',
  yearOfBirth: 1991,
  localePref: 'en',
  submittedAt: DateTime.utc(2026, 7, 1),
  remarks: '',
  isSelf: false,
  fromCache: false,
);

void main() {
  late SharedPreferences prefs;
  late _RolesRepo roles;
  late _DossierRepo dossiers;
  late _ConfigRepo config;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    roles = _RolesRepo();
    dossiers = _DossierRepo();
    config = _ConfigRepo();
  });

  void stubRoster(List<AdminRoleMember> admins, {bool fromCache = false}) {
    when(roles.watchAdmins).thenAnswer(
      (_) => Stream.value(AdminRoster(admins: admins, fromCache: fromCache)),
    );
    when(() => roles.searchMembers(any())).thenAnswer((_) async => const []);
    when(() => dossiers.loadApplicant(any())).thenAnswer(
      (invocation) async =>
          _dossier(invocation.positionalArguments.first as String),
    );
  }

  Widget host(
    Widget screen, {
    Locale locale = const Locale('en'),
  }) => ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      adminRolesRepositoryProvider.overrideWithValue(roles),
      adminRepositoryProvider.overrideWithValue(dossiers),
      adminConfigRepositoryProvider.overrideWithValue(config),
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
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: MotionScope(reduced: true, tier: DeviceTier.b, child: child!),
      ),
      home: screen,
    ),
  );

  /// A 360 dp phone — the real budget Android — made absurdly tall so the
  /// whole screen builds and controls below the fold can be asserted on.
  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<AppLocalizations> english() =>
      AppLocalizations.delegate.load(const Locale('en'));

  // ── ADL ──────────────────────────────────────────────────────────────────

  testWidgets('the two-admin floor is stated before anything can trip it', (
    tester,
  ) async {
    await phone(tester);
    stubRoster([_member(uid: 'a'), _member(uid: 'b', name: 'Ali Raza')]);
    final l10n = await english();

    await tester.pumpWidget(host(const AdminRolesScreen()));
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminRolesFloorNotice), findsOneWidget);
    // Fewer than three: docs/14 section 9 asks the committee to keep three.
    expect(find.text(l10n.adminRolesKeepThree), findsOneWidget);
    // The count is an LTR-isolated technical run, exactly as it renders.
    expect(find.text(AgqBidi.isolate('2')), findsOneWidget);
  });

  testWidgets('AC-ADL-1 with two admins neither can be removed', (
    tester,
  ) async {
    await phone(tester);
    final other = _member(uid: 'b', name: 'Ali Raza');
    stubRoster([_member(uid: 'a'), other]);
    final l10n = await english();

    await tester.pumpWidget(
      host(AdminRoleChangeScreen(member: other, promote: false)),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminRolesLastTwoNotice), findsOneWidget);
    expect(
      tester
          .widget<AdminHoldToConfirm>(find.byType(AdminHoldToConfirm))
          .enabled,
      isFalse,
      reason: 'invariant I1 must disable the hold, not refuse it afterwards',
    );
  });

  testWidgets('a third admin makes removal available again', (tester) async {
    await phone(tester);
    final other = _member(uid: 'b', name: 'Ali Raza');
    stubRoster([_member(uid: 'a'), other, _member(uid: 'c', name: 'Hasan')]);
    final l10n = await english();

    await tester.pumpWidget(
      host(AdminRoleChangeScreen(member: other, promote: false)),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminRolesLastTwoNotice), findsNothing);
    expect(find.text(l10n.adminRolesDemoteExplains), findsOneWidget);
    expect(
      tester
          .widget<AdminHoldToConfirm>(find.byType(AdminHoldToConfirm))
          .enabled,
      isTrue,
    );
  });

  testWidgets('AC-ADL-2 a member who is not approved cannot be promoted', (
    tester,
  ) async {
    await phone(tester);
    final pending = _member(
      uid: 'p',
      name: 'Nayab Zehra',
      standing: MemberStanding.pending,
    );
    stubRoster([_member(uid: 'a'), _member(uid: 'b'), _member(uid: 'c')]);
    final l10n = await english();

    await tester.pumpWidget(
      host(AdminRoleChangeScreen(member: pending, promote: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminRolesNotApprovedNotice), findsOneWidget);
    expect(
      tester
          .widget<AdminHoldToConfirm>(find.byType(AdminHoldToConfirm))
          .enabled,
      isFalse,
    );
  });

  testWidgets('I2 and I3 an admin cannot change their own rights', (
    tester,
  ) async {
    await phone(tester);
    final self = _member(uid: 'a', isSelf: true);
    stubRoster([self, _member(uid: 'b'), _member(uid: 'c')]);
    final l10n = await english();

    await tester.pumpWidget(
      host(AdminRoleChangeScreen(member: self, promote: false)),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminRolesSelfNotice), findsOneWidget);
    expect(
      tester
          .widget<AdminHoldToConfirm>(find.byType(AdminHoldToConfirm))
          .enabled,
      isFalse,
    );
  });

  testWidgets('a promotion names the ten-second portal promise', (
    tester,
  ) async {
    await phone(tester);
    final member = _member(uid: 'm', name: 'Ali Raza');
    stubRoster([_member(uid: 'a'), _member(uid: 'b'), _member(uid: 'c')]);
    final l10n = await english();

    await tester.pumpWidget(
      host(AdminRoleChangeScreen(member: member, promote: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminRolesPromoteExplains), findsOneWidget);
    expect(find.text(l10n.adminRolesReadFirst), findsOneWidget);
    // FR-353 — the full record is on screen before the hold.
    expect(find.text('Bakshi Bazar, Chowk, Prayagraj'), findsOneWidget);
  });

  testWidgets('offline disables the role change and says why (FR-279)', (
    tester,
  ) async {
    await phone(tester);
    final other = _member(uid: 'b', name: 'Ali Raza');
    stubRoster([_member(uid: 'a'), other, _member(uid: 'c')], fromCache: true);
    final l10n = await english();

    await tester.pumpWidget(
      host(AdminRoleChangeScreen(member: other, promote: false)),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminDecisionOffline), findsOneWidget);
    expect(
      tester
          .widget<AdminHoldToConfirm>(find.byType(AdminHoldToConfirm))
          .enabled,
      isFalse,
    );
  });

  // ── ADB / ADD ────────────────────────────────────────────────────────────

  test('AC-ADB-1 neither store link may be empty (FR-342)', () {
    final draft = AppConfigDraft()..deletionUrl = '';
    draft.aboutUs.set(AdminLocale.en, 'The Anjuman.');
    draft.contact.set(AdminLocale.en, 'Ring the committee.');
    expect(draft.validate(), contains(ConfigProblem.urlRequired));

    draft.deletionUrl = 'http://example.com/delete';
    expect(draft.validate(), contains(ConfigProblem.urlNotHttps));

    draft.deletionUrl = 'https://example.com/delete';
    expect(draft.validate(), isEmpty);
  });

  test('the seeded links are the live pages, never blank', () {
    final draft = AppConfigDraft();
    expect(draft.privacyPolicyUrl, startsWith('https://'));
    expect(draft.deletionUrl, endsWith('/delete-account'));
  });

  test('the seeded minimum supported version locks nobody out', () {
    // Any other seed would mean an admin who opens the screen and presses
    // Save has shut the membership out without intending to.
    expect(AppConfigDraft().minSupportedVersion, '0.0.0');
  });

  test('a minimum supported version must be a semver triple', () {
    final draft = AppConfigDraft();
    draft.aboutUs.set(AdminLocale.en, 'The Anjuman.');
    draft.contact.set(AdminLocale.en, 'Ring the committee.');
    draft.minSupportedVersion = '1.0';
    expect(draft.validate(), contains(ConfigProblem.versionFormat));
    draft.minSupportedVersion = '1.0.0';
    expect(draft.validate(), isEmpty);
  });

  test('AC-ADD-2 a malformed UPI ID is refused (FR-335)', () {
    final draft = DonationConfigDraft(registrationNumber: 'REG-1');
    draft.instructions.set(AdminLocale.en, 'Funds are used by the Anjuman.');
    expect(draft.validate(), isEmpty);

    draft.upiId = 'not-a-upi-id';
    expect(draft.validate(), contains(ConfigProblem.upiIdInvalid));
  });

  test('AC-ADD-1 the registration number is required (FR-338)', () {
    final draft = DonationConfigDraft();
    draft.instructions.set(AdminLocale.en, 'Funds are used by the Anjuman.');
    expect(draft.validate(), contains(ConfigProblem.registrationRequired));
  });

  test('a UPI ID is stored lower-cased with bidi controls stripped', () {
    expect(
      DonationConfigDraft(upiId: '  Anjuman@IBL  ').normalisedUpiId,
      'anjuman@ibl',
    );
  });

  test('the Hijri offset stays inside the range the rules accept', () {
    expect(CalendarConfigDraft(hijriOffsetDays: 3).validate(), isNotEmpty);
    for (final offset in CalendarConfigDraft.offsets) {
      expect(CalendarConfigDraft(hijriOffsetDays: offset).validate(), isEmpty);
    }
  });

  testWidgets('AC-ADB-2 a changed version asks for it to be typed again', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await english();
    final draft = AppConfigDraft(minSupportedVersion: '1.0.0');
    draft.aboutUs.set(AdminLocale.en, 'The Anjuman.');
    draft.contact.set(AdminLocale.en, 'Ring the committee.');
    draft.minSupportedVersion = '2.0.0';
    final changed = draft.copy();

    await tester.pumpWidget(host(AppConfigEditorScreen(draft: changed)));
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminMinVersionExplains), findsOneWidget);
    // Every EditorField label goes through Eyebrow, which case-maps Latin.
    expect(
      find.text(l10n.adminMinVersionConfirmLabel.toUpperCase()),
      findsOneWidget,
    );
    expect(
      tester
          .widget<AdminHoldToConfirm>(find.byType(AdminHoldToConfirm))
          .enabled,
      isFalse,
      reason: 'nothing saves until the typed confirmation matches',
    );
  });

  testWidgets('an unchanged version keeps the ordinary save control', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await english();
    final draft = AppConfigDraft(minSupportedVersion: '1.0.0');
    draft.aboutUs.set(AdminLocale.en, 'The Anjuman.');
    draft.contact.set(AdminLocale.en, 'Ring the committee.');

    await tester.pumpWidget(host(AppConfigEditorScreen(draft: draft.copy())));
    await tester.pumpAndSettle();

    expect(
      find.text(l10n.adminMinVersionConfirmLabel.toUpperCase()),
      findsNothing,
    );
    expect(find.byType(AdminHoldToConfirm), findsNothing);
    expect(find.text(l10n.adminSaveChanges), findsOneWidget);
  });

  testWidgets('the donation editor states threat T6 before any field', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await english();

    await tester.pumpWidget(
      host(DonationConfigEditorScreen(draft: DonationConfigDraft())),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminDonationIntegrityWarning), findsOneWidget);
    expect(find.text(l10n.adminDonationBundledNotice), findsOneWidget);
    expect(find.text(l10n.adminDonationNoAmount), findsOneWidget);
    // A donation configuration screen must never grow an amount field.
    expect(find.text(l10n.adminDonationHold), findsOneWidget);
  });

  testWidgets('the calendar editor says the offset spares typed dates', (
    tester,
  ) async {
    await phone(tester);
    final l10n = await english();

    await tester.pumpWidget(
      host(CalendarConfigEditorScreen(draft: CalendarConfigDraft())),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.adminHijriOffsetExplains), findsOneWidget);
    expect(find.text(l10n.adminHijriOffsetDrill), findsOneWidget);
    // All five allowed values are on screen, so one outside the range the
    // rules accept cannot be entered at all.
    for (final label in [
      l10n.adminHijriOffsetMinus2,
      l10n.adminHijriOffsetMinus1,
      l10n.adminHijriOffsetZero,
      l10n.adminHijriOffsetPlus1,
      l10n.adminHijriOffsetPlus2,
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });
}
