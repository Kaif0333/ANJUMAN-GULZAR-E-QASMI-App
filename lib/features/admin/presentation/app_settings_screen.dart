import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/bidi.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/admin_config_repository.dart';
import '../data/admin_models.dart';
import '../data/localized_draft.dart';
import 'admin_widgets.dart';
import 'editor_kit.dart';

/// `ADB` + `ADD` + the calendar settings — one hub over the three
/// configuration documents (`docs/02-SPECIFICATION.md` §6.10, §6.11;
/// `docs/05-SECURITY.md` §5; `docs/14-ADMIN-GUIDE.md` §5.3 and §7).
///
/// They are one screen because a committee member does not think in Firestore
/// documents; they are three *editors* because the rules validate the three
/// documents independently and because two of the three carry a consequence
/// that must not be reachable by the same button as the About text:
///
///  * **`minSupportedVersion` locks every member on an older build out of the
///    app entirely** (`14 §11` rule 8). It takes a typed confirmation *and* a
///    hold, and it is the only control in the product with both.
///  * **`config/donation.upiId` is threat T6** (`05 §2`): swapping it redirects
///    the donations of the community. It takes a hold, and the warning names
///    that outcome rather than saying "are you sure".
///  * **`hijriOffsetDays` is deliberately quick.** It is set on the night of a
///    sighting announcement, it is reversible, and `14 §5.3` tells the admin to
///    set it *first* and then check the majalis. Guarding it behind a hold
///    would be friction at exactly the wrong moment.
class AppSettingsScreen extends ConsumerWidget {
  const AppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(adminConfigProvider);

    return AdminScaffold(
      title: l10n.adminSettingsTitle,
      headerId: 'admin-settings',
      subtitle: l10n.adminSettingsSubtitle,
      children: config.when(
        loading: () => const [AdminSkeletonRows(count: 3)],
        error: (error, _) => [
          AdminStatePanel(
            icon: Icons.cloud_off_outlined,
            message: error is AdminFailure
                ? adminFailureMessage(l10n, error)
                : l10n.adminSettingsLoadError,
            detail: adminListErrorDetail(error),
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(adminConfigProvider),
          ),
        ],
        data: (bundle) => _cards(context, l10n, bundle),
      ),
    );
  }

  List<Widget> _cards(
    BuildContext context,
    AppLocalizations l10n,
    AdminConfigBundle bundle,
  ) {
    return [
      if (bundle.fromCache) ...[
        AdminNotice(
          icon: Icons.cloud_off_outlined,
          message: l10n.adminOfflineNotice,
          emphasis: true,
        ),
        const SizedBox(height: AGQSpacing.lg),
      ],
      AdminFadeIn(
        onceId: 'admin-settings-app',
        child: _SettingsCard(
          icon: Icons.info_outline,
          label: l10n.adminSettingsAppCard,
          description: l10n.adminSettingsAppCardDesc,
          // The two links the stores require, shown on the card so an empty
          // one is visible without opening anything.
          value: bundle.app.privacyPolicyUrl,
          onTap: () => _push(
            context,
            // A copy, so an abandoned edit cannot mutate the cached bundle
            // the hub is still rendering.
            AppConfigEditorScreen(draft: bundle.app.copy()),
          ),
        ),
      ),
      const SizedBox(height: AGQSpacing.md),
      AdminFadeIn(
        onceId: 'admin-settings-donation',
        child: _SettingsCard(
          icon: Icons.volunteer_activism_outlined,
          label: l10n.adminSettingsDonationCard,
          description: l10n.adminSettingsDonationCardDesc,
          value: bundle.donation.upiId,
          onTap: () => _push(
            context,
            DonationConfigEditorScreen(draft: bundle.donation.copy()),
          ),
        ),
      ),
      const SizedBox(height: AGQSpacing.md),
      AdminFadeIn(
        onceId: 'admin-settings-calendar',
        child: _SettingsCard(
          icon: Icons.calendar_month_outlined,
          label: l10n.adminSettingsCalendarCard,
          description: l10n.adminSettingsCalendarCardDesc,
          value: hijriOffsetLabel(l10n, bundle.calendar.hijriOffsetDays),
          onTap: () => _push(
            context,
            CalendarConfigEditorScreen(draft: bundle.calendar.copy()),
          ),
        ),
      ),
      const SizedBox(height: AGQSpacing.xl),
      AdminNotice(
        icon: Icons.gavel_outlined,
        message: l10n.adminUrlsRequired,
        emphasis: true,
      ),
    ];
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

/// One row on the hub: what it is, what it does, and the value that is stored
/// today — so an admin can see the state of all three documents without
/// opening any of them.
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.icon,
    required this.label,
    required this.description,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String description;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AdminPanel(
      onTap: onTap,
      semanticLabel: label,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: AGQColors.fgTertiary),
          const SizedBox(width: AGQSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScriptBody(
                  text: label,
                  latinStyle: AGQTypography.h3,
                  color: AGQColors.fg,
                  align: TextAlign.start,
                ),
                const SizedBox(height: AGQSpacing.xs),
                ScriptBody(
                  text: description,
                  compact: true,
                  latinStyle: AGQTypography.caption,
                  color: AGQColors.fgTertiary,
                  align: TextAlign.start,
                ),
                if (value.isNotEmpty) ...[
                  const SizedBox(height: AGQSpacing.sm),
                  // A URL, a UPI ID and an offset label are all technical
                  // runs: isolated so an RTL paragraph cannot reorder them
                  // (`06 §9.4` rule 4).
                  Text(
                    AgqBidi.isolate(value),
                    style: AGQTypography.caption.copyWith(
                      color: AGQColors.fgSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AGQSpacing.sm),
          const Icon(
            Icons.chevron_right,
            size: 20,
            color: AGQColors.fgQuaternary,
          ),
        ],
      ),
    );
  }
}

/// `ADB` — `config/app`: the About text, the contact, the two links both app
/// stores require, and the force-update gate.
class AppConfigEditorScreen extends ConsumerStatefulWidget {
  const AppConfigEditorScreen({super.key, required this.draft});

  final AppConfigDraft draft;

  @override
  ConsumerState<AppConfigEditorScreen> createState() =>
      _AppConfigEditorScreenState();
}

class _AppConfigEditorScreenState extends ConsumerState<AppConfigEditorScreen> {
  late final AppConfigDraft _draft = widget.draft;
  late final _privacy = TextEditingController(text: _draft.privacyPolicyUrl);
  late final _deletion = TextEditingController(text: _draft.deletionUrl);
  late final _version = TextEditingController(text: _draft.minSupportedVersion);

  /// FR-340 — the version must be typed a second time before it is saved.
  final _versionConfirm = TextEditingController();

  bool _dirty = false;
  bool _busy = false;
  bool _showErrors = false;

  @override
  void dispose() {
    _privacy.dispose();
    _deletion.dispose();
    _version.dispose();
    _versionConfirm.dispose();
    super.dispose();
  }

  void _touch() {
    _dirty = true;
    // Errors appear on the first save attempt and clear as they are fixed;
    // never mid-keystroke before that (FR-500).
    if (_showErrors) setState(() {});
  }

  String? _textError(LocalizedDraft field, int max) {
    if (!_showErrors) return null;
    final l10n = AppLocalizations.of(context);
    final problems = configTextProblems(field, max);
    if (problems.contains(ConfigProblem.englishMissing)) {
      return l10n.adminErrEnglishMissing;
    }
    if (problems.contains(ConfigProblem.tooLong)) return l10n.adminErrTooLong;
    return null;
  }

  String? _urlError(String value) {
    if (!_showErrors) return null;
    final l10n = AppLocalizations.of(context);
    final problems = configUrlProblems(value);
    if (problems.contains(ConfigProblem.urlRequired)) {
      return l10n.adminErrUrlRequired;
    }
    if (problems.contains(ConfigProblem.urlNotHttps)) {
      return l10n.adminErrUrlHttps;
    }
    return null;
  }

  String? _versionError() {
    if (!_showErrors) return null;
    return _draft.validate().contains(ConfigProblem.versionFormat)
        ? AppLocalizations.of(context).adminErrVersionFormat
        : null;
  }

  void _pullControllers() {
    _draft.privacyPolicyUrl = _privacy.text;
    _draft.deletionUrl = _deletion.text;
    _draft.minSupportedVersion = _version.text;
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _showErrors = true);
    _pullControllers();

    if (_draft.validate().isNotEmpty) {
      editorMessage(context, l10n.adminFixFields, failed: true);
      return;
    }
    final repo = ref.read(adminConfigRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
      return;
    }

    setState(() => _busy = true);
    try {
      await repo.saveApp(_draft);
      ref.invalidate(adminConfigProvider);
      if (!mounted) return;
      _dirty = false;
      editorMessage(context, l10n.adminSaved);
      Navigator.of(context).pop();
    } on AdminFailure catch (failure) {
      if (!mounted) return;
      editorMessage(context, adminFailureMessage(l10n, failure), failed: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final offline = ref.watch(adminConfigProvider).value?.fromCache ?? false;
    final locked = _busy || offline;

    // FR-340: a *changed* gate needs the typed confirmation. An unchanged one
    // does not, or the About text could never be edited without retyping a
    // version number that is not being touched.
    final typed = _version.text.trim();
    final versionChanging = typed != _draft.storedMinSupportedVersion;
    final confirmed = _versionConfirm.text.trim() == typed;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_dirty) return;
        final navigator = Navigator.of(context);
        if (await confirmDiscard(context)) navigator.pop();
      },
      child: AdminScaffold(
        title: l10n.adminSettingsAppCard,
        headerId: 'admin-settings-app-edit',
        children: [
          if (!_draft.exists) ...[
            AdminNotice(
              icon: Icons.note_add_outlined,
              message: l10n.adminSettingsNotSetYet,
            ),
            const SizedBox(height: AGQSpacing.xl),
          ],
          if (offline) ...[
            AdminNotice(
              icon: Icons.cloud_off_outlined,
              message: l10n.adminOfflineNotice,
              emphasis: true,
            ),
            const SizedBox(height: AGQSpacing.xl),
          ],

          TrilingualField(
            label: l10n.adminFieldAboutUs,
            draft: _draft.aboutUs,
            maxChars: 8000,
            multiline: true,
            onChanged: _touch,
            enabled: !_busy,
            error: _textError(_draft.aboutUs, 8000),
          ),
          TrilingualField(
            label: l10n.adminFieldContact,
            draft: _draft.contact,
            maxChars: 2000,
            multiline: true,
            onChanged: _touch,
            enabled: !_busy,
            error: _textError(_draft.contact, 2000),
          ),
          AdminNotice(
            icon: Icons.info_outline,
            message: l10n.adminContactHelper,
          ),
          const SizedBox(height: AGQSpacing.xl),

          // FR-342 / `14 §11` rule 9 — neither link may ever be empty.
          AdminNotice(
            icon: Icons.policy_outlined,
            message: l10n.adminUrlsRequired,
            emphasis: true,
          ),
          const SizedBox(height: AGQSpacing.xl),
          EditorField(
            label: l10n.adminFieldPrivacyUrl,
            error: _urlError(_privacy.text),
            child: EditorTextField(
              controller: _privacy,
              enabled: !_busy,
              maxLength: 500,
              // A web address is a technical run and is always LTR, whatever
              // language the portal is being read in.
              direction: TextDirection.ltr,
              onChanged: (value) {
                _draft.privacyPolicyUrl = value;
                _touch();
              },
            ),
          ),
          EditorField(
            label: l10n.adminFieldDeletionUrl,
            error: _urlError(_deletion.text),
            child: EditorTextField(
              controller: _deletion,
              enabled: !_busy,
              maxLength: 500,
              direction: TextDirection.ltr,
              onChanged: (value) {
                _draft.deletionUrl = value;
                _touch();
              },
            ),
          ),

          const SizedBox(height: AGQSpacing.section),
          // The one control in the product that can shut the whole membership
          // out of the app. It is stated before the field, every time.
          AdminNotice(
            icon: Icons.warning_amber_outlined,
            message: l10n.adminMinVersionExplains,
            emphasis: true,
          ),
          const SizedBox(height: AGQSpacing.xl),
          EditorField(
            label: l10n.adminFieldMinVersion,
            error: _versionError(),
            child: EditorTextField(
              controller: _version,
              enabled: !_busy,
              maxLength: 24,
              direction: TextDirection.ltr,
              onChanged: (value) {
                _draft.minSupportedVersion = value;
                // Changing the version invalidates a confirmation typed
                // against the previous value — otherwise an admin could
                // confirm 1.0.0, edit it to 9.0.0 and save the second one.
                _versionConfirm.clear();
                setState(_touch);
              },
            ),
          ),

          if (versionChanging) ...[
            AdminNotice(
              icon: Icons.lock_clock_outlined,
              message: l10n.adminMinVersionChanged(
                _draft.storedMinSupportedVersion,
                typed.isEmpty ? '?' : typed,
              ),
              emphasis: true,
            ),
            const SizedBox(height: AGQSpacing.xl),
            EditorField(
              label: l10n.adminMinVersionConfirmLabel,
              helper: l10n.adminMinVersionConfirmHelper,
              child: EditorTextField(
                controller: _versionConfirm,
                enabled: !_busy,
                maxLength: 24,
                direction: TextDirection.ltr,
                onChanged: (_) => setState(() {}),
              ),
            ),
            AdminHoldToConfirm(
              label: l10n.adminMinVersionHold,
              enabled: !locked && confirmed,
              onConfirmed: _save,
            ),
          ] else
            EditorGate(
              enabled: !locked,
              child: AgqButton.primary(
                label: l10n.adminSaveChanges,
                onTap: _save,
              ),
            ),
        ],
      ),
    );
  }
}

/// `ADD` — `config/donation`. Threat T6 lives on this screen.
class DonationConfigEditorScreen extends ConsumerStatefulWidget {
  const DonationConfigEditorScreen({super.key, required this.draft});

  final DonationConfigDraft draft;

  @override
  ConsumerState<DonationConfigEditorScreen> createState() =>
      _DonationConfigEditorScreenState();
}

class _DonationConfigEditorScreenState
    extends ConsumerState<DonationConfigEditorScreen> {
  late final DonationConfigDraft _draft = widget.draft;
  late final _upi = TextEditingController(text: _draft.upiId);
  late final _payee = TextEditingController(text: _draft.payeeName);
  late final _registration = TextEditingController(
    text: _draft.registrationNumber,
  );

  bool _dirty = false;
  bool _busy = false;
  bool _showErrors = false;

  @override
  void dispose() {
    _upi.dispose();
    _payee.dispose();
    _registration.dispose();
    super.dispose();
  }

  void _touch() {
    _dirty = true;
    if (_showErrors) setState(() {});
  }

  String? _errorFor(ConfigProblem problem, String message) =>
      _showErrors && _draft.validate().contains(problem) ? message : null;

  void _pullControllers() {
    _draft.upiId = _upi.text;
    _draft.payeeName = _payee.text;
    _draft.registrationNumber = _registration.text;
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _showErrors = true);
    _pullControllers();

    if (_draft.validate().isNotEmpty) {
      editorMessage(context, l10n.adminFixFields, failed: true);
      return;
    }
    final repo = ref.read(adminConfigRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
      return;
    }

    setState(() => _busy = true);
    try {
      await repo.saveDonation(_draft);
      ref.invalidate(adminConfigProvider);
      if (!mounted) return;
      _dirty = false;
      editorMessage(context, l10n.adminSaved);
      Navigator.of(context).pop();
    } on AdminFailure catch (failure) {
      if (!mounted) return;
      editorMessage(context, adminFailureMessage(l10n, failure), failed: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final offline = ref.watch(adminConfigProvider).value?.fromCache ?? false;
    final locked = _busy || offline;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_dirty) return;
        final navigator = Navigator.of(context);
        if (await confirmDiscard(context)) navigator.pop();
      },
      child: AdminScaffold(
        title: l10n.adminSettingsDonationCard,
        headerId: 'admin-settings-donation-edit',
        children: [
          // Threat T6, first and in the emphatic weight: this is the highest
          // integrity value in the product.
          AdminNotice(
            icon: Icons.report_gmailerrorred_outlined,
            message: l10n.adminDonationIntegrityWarning,
            emphasis: true,
          ),
          const SizedBox(height: AGQSpacing.md),
          // And the truth about where members read it from today, so an admin
          // is never left believing an edit here reached anybody.
          AdminNotice(
            icon: Icons.phone_android_outlined,
            message: l10n.adminDonationBundledNotice,
          ),
          const SizedBox(height: AGQSpacing.xl),

          if (!_draft.exists) ...[
            AdminNotice(
              icon: Icons.note_add_outlined,
              message: l10n.adminSettingsNotSetYet,
            ),
            const SizedBox(height: AGQSpacing.xl),
          ],
          if (offline) ...[
            AdminNotice(
              icon: Icons.cloud_off_outlined,
              message: l10n.adminOfflineNotice,
              emphasis: true,
            ),
            const SizedBox(height: AGQSpacing.xl),
          ],

          EditorField(
            label: l10n.adminFieldUpiId,
            error: _errorFor(ConfigProblem.upiIdInvalid, l10n.adminErrUpiId),
            child: EditorTextField(
              controller: _upi,
              enabled: !_busy,
              maxLength: 120,
              // A UPI ID is a technical run: always LTR, always ASCII.
              direction: TextDirection.ltr,
              onChanged: (value) {
                _draft.upiId = value;
                _touch();
              },
            ),
          ),
          EditorField(
            label: l10n.adminFieldPayeeName,
            error: _errorFor(
              ConfigProblem.payeeRequired,
              l10n.adminErrPayeeRequired,
            ),
            child: EditorTextField(
              controller: _payee,
              enabled: !_busy,
              maxLength: 160,
              onChanged: (value) {
                _draft.payeeName = value;
                _touch();
              },
            ),
          ),
          EditorField(
            label: l10n.adminFieldRegistrationNumber,
            error: _errorFor(
              ConfigProblem.registrationRequired,
              l10n.adminErrRegistrationRequired,
            ),
            child: EditorTextField(
              controller: _registration,
              enabled: !_busy,
              maxLength: 80,
              direction: TextDirection.ltr,
              onChanged: (value) {
                _draft.registrationNumber = value;
                _touch();
              },
            ),
          ),
          TrilingualField(
            label: l10n.adminFieldDonationInstructions,
            draft: _draft.instructions,
            maxChars: 4000,
            multiline: true,
            onChanged: _touch,
            enabled: !_busy,
            error:
                _showErrors &&
                    _draft.validate().contains(ConfigProblem.englishMissing)
                ? l10n.adminErrEnglishMissing
                : null,
          ),

          AdminPanel(
            child: AdminFieldRow(
              label: l10n.adminFieldQrAsset,
              value: ConfigSeeds.qrAssetPath,
              technical: true,
            ),
          ),
          const SizedBox(height: AGQSpacing.xl),
          AdminNotice(
            icon: Icons.block_outlined,
            message: l10n.adminDonationNoAmount,
          ),
          const SizedBox(height: AGQSpacing.xl),

          AdminHoldToConfirm(
            label: l10n.adminDonationHold,
            enabled: !locked,
            onConfirmed: _save,
          ),
        ],
      ),
    );
  }
}

/// `config/calendar` — the one integer that moves every *calculated* Hijri
/// date after a local sighting announcement, and no date a committee member
/// typed in (FR-341, `14 §5.3`).
class CalendarConfigEditorScreen extends ConsumerStatefulWidget {
  const CalendarConfigEditorScreen({super.key, required this.draft});

  final CalendarConfigDraft draft;

  @override
  ConsumerState<CalendarConfigEditorScreen> createState() =>
      _CalendarConfigEditorScreenState();
}

class _CalendarConfigEditorScreenState
    extends ConsumerState<CalendarConfigEditorScreen> {
  late final CalendarConfigDraft _draft = widget.draft;
  bool _busy = false;

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(adminConfigRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await repo.saveCalendar(_draft);
      ref.invalidate(adminConfigProvider);
      if (!mounted) return;
      editorMessage(context, l10n.adminSaved);
      Navigator.of(context).pop();
    } on AdminFailure catch (failure) {
      if (!mounted) return;
      editorMessage(context, adminFailureMessage(l10n, failure), failed: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final offline = ref.watch(adminConfigProvider).value?.fromCache ?? false;

    return AdminScaffold(
      title: l10n.adminSettingsCalendarCard,
      headerId: 'admin-settings-calendar-edit',
      children: [
        AdminNotice(
          icon: Icons.nightlight_outlined,
          message: l10n.adminHijriOffsetExplains,
          emphasis: true,
        ),
        const SizedBox(height: AGQSpacing.md),
        AdminNotice(
          icon: Icons.checklist_outlined,
          message: l10n.adminHijriOffsetDrill,
        ),
        const SizedBox(height: AGQSpacing.xl),
        if (offline) ...[
          AdminNotice(
            icon: Icons.cloud_off_outlined,
            message: l10n.adminOfflineNotice,
            emphasis: true,
          ),
          const SizedBox(height: AGQSpacing.xl),
        ],
        EditorField(
          label: l10n.adminFieldHijriOffset,
          // All five allowed values are visible, so an offset outside the
          // range the rules accept cannot be entered at all.
          child: EditorChoiceRow<int>(
            options: CalendarConfigDraft.offsets,
            selected: _draft.hijriOffsetDays,
            labelOf: (offset) => hijriOffsetLabel(l10n, offset),
            enabled: !_busy,
            onSelected: (offset) =>
                setState(() => _draft.hijriOffsetDays = offset),
          ),
        ),
        EditorGate(
          enabled: !_busy && !offline,
          child: AgqButton.primary(label: l10n.adminSaveChanges, onTap: _save),
        ),
      ],
    );
  }
}

/// The five offsets in words. Never a signed number on its own: `-1` beside a
/// date is ambiguous in a way "one day earlier" is not, and a minus sign is a
/// bidi hazard in an RTL paragraph.
String hijriOffsetLabel(AppLocalizations l10n, int offset) => switch (offset) {
  -2 => l10n.adminHijriOffsetMinus2,
  -1 => l10n.adminHijriOffsetMinus1,
  1 => l10n.adminHijriOffsetPlus1,
  2 => l10n.adminHijriOffsetPlus2,
  _ => l10n.adminHijriOffsetZero,
};
