import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/bidi.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/admin_content_repository.dart';
import '../data/admin_models.dart';
import '../data/localized_draft.dart';
import 'admin_widgets.dart';
import 'editor_kit.dart';

/// `ADC` — the committee editor (`02-SPECIFICATION.md` §6.9, as amended by
/// ADR-0021 D1, D2 and D3).
///
/// An entry is a **name**, a **designation** and optionally **one phone
/// number**. There is no WhatsApp field (D2 — "already number is asked, why
/// again WhatsApp number?") and no order field (D1 — order is the order of
/// entry, assigned by the repository). **Publish** is the primary action;
/// "Save as draft" is the quiet alternative (D3).
///
/// Two rules from `docs/14` §7 are built into the screen rather than left to
/// the admin to remember:
///  * **never publish a number without the agreement of the person it belongs
///    to** — stated above the phone field, every time;
///  * **a committee entry is content, not an account** (FR-330) — it creates
///    no login and grants no admin right, and the screen says so.
class CommitteeEditorScreen extends ConsumerWidget {
  const CommitteeEditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = adminLocaleOf(ref.watch(localeControllerProvider));
    final list = ref.watch(adminCommitteeProvider);

    return AdminScaffold(
      title: l10n.moreCommittee,
      headerId: 'admin-committee',
      subtitle: l10n.adminCommitteeNotAccount,
      children: list.when(
        loading: () => const [AdminSkeletonRows()],
        error: (error, _) => [
          AdminStatePanel(
            icon: Icons.cloud_off_outlined,
            message: adminListErrorMessage(l10n, error),
            detail: adminListErrorDetail(error),
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(adminCommitteeProvider),
          ),
        ],
        data: (state) => _rows(context, ref, l10n, locale, state),
      ),
    );
  }

  List<Widget> _rows(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AdminLocale locale,
    AdminListState<CommitteeDraft> state,
  ) {
    final offline = state.fromCache;
    return [
      AdminNotice(
        icon: Icons.privacy_tip_outlined,
        message: l10n.adminPhoneConsentWarning,
        emphasis: true,
      ),
      const SizedBox(height: AGQSpacing.lg),
      if (offline) ...[
        AdminNotice(
          icon: Icons.cloud_off_outlined,
          message: l10n.adminOfflineNotice,
          emphasis: true,
        ),
        const SizedBox(height: AGQSpacing.lg),
      ],
      if (!offline) ...[
        AgqButton.primary(
          label: l10n.adminNewCommitteeMember,
          // No order is chosen here: the repository appends (ADR-0021 D1).
          onTap: () => _open(context, CommitteeDraft()),
        ),
        const SizedBox(height: AGQSpacing.xl),
      ],
      if (state.isEmpty)
        AdminStatePanel(
          icon: Icons.groups_outlined,
          message: l10n.adminEmptyCommittee,
        )
      else ...[
        for (final item in state.items)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
            child: AdminFadeIn(
              onceId: 'admin-committee-${item.id}',
              child: _CommitteeRow(
                draft: item,
                locale: locale,
                onTap: () => _open(context, item),
              ),
            ),
          ),
        if (state.hasMore) ...[
          const SizedBox(height: AGQSpacing.sm),
          AgqButton.secondary(
            label: l10n.adminShowMore,
            onTap: () =>
                ref.read(committeePageLimitProvider.notifier).showMore(),
          ),
        ],
      ],
    ];
  }

  void _open(BuildContext context, CommitteeDraft draft) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommitteeEditScreen(draft: draft),
      ),
    );
  }
}

class _CommitteeRow extends StatelessWidget {
  const _CommitteeRow({
    required this.draft,
    required this.locale,
    required this.onTap,
  });

  final CommitteeDraft draft;
  final AdminLocale locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = draft.name.resolve(locale) ?? l10n.adminUntitled;
    final designation = draft.designation.resolve(locale);
    final phone = draft.phoneE164;
    return AdminPanel(
      onTap: onTap,
      semanticLabel: name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ScriptBody(
                  text: name,
                  latinStyle: AGQTypography.h3,
                  color: AGQColors.fg,
                  align: TextAlign.start,
                ),
              ),
              const SizedBox(width: AGQSpacing.md),
              EditorStatusPill(
                label: committeeStatusLabel(l10n, draft.status),
                live: draft.status == CommitteeStatus.published,
              ),
            ],
          ),
          if (designation != null) ...[
            const SizedBox(height: AGQSpacing.xxs),
            ScriptBody(
              text: designation,
              compact: true,
              color: AGQColors.fgTertiary,
              align: TextAlign.start,
            ),
          ],
          if (phone != null) ...[
            const SizedBox(height: AGQSpacing.xxs),
            // A phone number is a technical run and must never be reordered
            // by an RTL paragraph (06 §9.4 rule 4).
            Text(
              AgqBidi.isolate(phone),
              style: AGQTypography.caption.copyWith(
                color: AGQColors.fgTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class CommitteeEditScreen extends ConsumerStatefulWidget {
  const CommitteeEditScreen({super.key, required this.draft});

  final CommitteeDraft draft;

  @override
  ConsumerState<CommitteeEditScreen> createState() =>
      _CommitteeEditScreenState();
}

class _CommitteeEditScreenState extends ConsumerState<CommitteeEditScreen> {
  late final CommitteeDraft _draft = widget.draft;
  late final TextEditingController _phone = TextEditingController(
    text: _draft.phoneInput,
  );

  bool _dirty = false;
  bool _busy = false;
  bool _showErrors = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _touch() {
    _dirty = true;
    // Errors appear on the first save attempt and clear as they are fixed;
    // never mid-keystroke before that (FR-500).
    if (_showErrors) setState(() {});
  }

  String? _requiredTextError(LocalizedDraft draft, int max) {
    if (!_showErrors) return null;
    final l10n = AppLocalizations.of(context);
    if (!draft.has(AdminLocale.en)) return l10n.adminErrEnglishMissing;
    if (draft.longest > max) return l10n.adminErrTooLong;
    return null;
  }

  String? _phoneError(String input) {
    if (!_showErrors || input.trim().isEmpty) return null;
    // Same normalisation and the same message as the enrollment form
    // (FR-331) — but no uniqueness check: a shared office number is
    // legitimate for a committee.
    final draft = CommitteeDraft(phoneInput: input);
    return draft.phoneE164 == null
        ? AppLocalizations.of(context).errPhone
        : null;
  }

  Future<void> _save({CommitteeStatus? becomes}) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _showErrors = true);
    _draft.phoneInput = _phone.text;

    final previous = _draft.status;
    if (becomes != null) _draft.status = becomes;
    if (_draft.validate().isNotEmpty) {
      _draft.status = previous;
      editorMessage(context, l10n.adminFixFields, failed: true);
      return;
    }

    final repo = ref.read(adminContentRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await repo.saveCommitteeMember(_draft);
      if (!mounted) return;
      _dirty = false;
      editorMessage(
        context,
        _draft.status == CommitteeStatus.published
            ? l10n.adminCommitteePublished
            : l10n.adminSaved,
      );
      Navigator.of(context).pop();
    } on AdminFailure catch (failure) {
      if (!mounted) return;
      _draft.status = previous;
      editorMessage(context, adminFailureMessage(l10n, failure), failed: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final id = _draft.id;
    if (id == null) return;
    final repo = ref.read(adminContentRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await repo.deleteCommitteeMember(id);
      if (!mounted) return;
      _dirty = false;
      editorMessage(context, l10n.adminDeleted);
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
    final published = _draft.status == CommitteeStatus.published;
    final offline = ref.watch(adminCommitteeProvider).value?.fromCache ?? false;
    final locked = _busy || offline;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_dirty) return;
        final navigator = Navigator.of(context);
        if (await confirmDiscard(context)) navigator.pop();
      },
      child: AdminScaffold(
        title: _draft.isNew
            ? l10n.adminNewCommitteeMember
            : l10n.adminEditCommitteeMember,
        headerId: 'admin-committee-edit',
        children: [
          AdminNotice(
            icon: published ? Icons.visibility_outlined : Icons.edit_note,
            message: published
                ? l10n.adminMemberVisible
                : l10n.adminDraftExplains,
            emphasis: published,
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

          TrilingualField(
            label: l10n.adminFieldName,
            draft: _draft.name,
            maxChars: 80,
            onChanged: _touch,
            enabled: !_busy,
            error: _requiredTextError(_draft.name, 80),
          ),
          TrilingualField(
            label: l10n.adminFieldDesignation,
            draft: _draft.designation,
            maxChars: 80,
            onChanged: _touch,
            enabled: !_busy,
            error: _requiredTextError(_draft.designation, 80),
          ),

          AdminNotice(
            icon: Icons.privacy_tip_outlined,
            message: l10n.adminPhoneConsentWarning,
            emphasis: true,
          ),
          const SizedBox(height: AGQSpacing.xl),

          // ONE number per person (ADR-0021 D2). Optional: a member with no
          // published number simply has no call button on the roster.
          EditorField(
            label: l10n.adminFieldPhoneNumber,
            helper: l10n.adminCommitteePhoneHelper,
            error: _phoneError(_phone.text),
            child: EditorTextField(
              controller: _phone,
              enabled: !_busy,
              maxLength: 20,
              direction: TextDirection.ltr,
              onChanged: (value) {
                _draft.phoneInput = value;
                _touch();
              },
            ),
          ),

          // ADR-0021 D3 — Publish is the primary action, one tap. A draft is
          // the quiet alternative, not the default. A published entry's
          // primary action is simply to save the edit; it stays live.
          if (published)
            EditorGate(
              enabled: !locked,
              child: AgqButton.primary(
                label: l10n.adminSaveChanges,
                onTap: _save,
              ),
            )
          else ...[
            EditorGate(
              enabled: !locked,
              child: AgqButton.primary(
                label: l10n.adminCommitteePublish,
                onTap: () => _save(becomes: CommitteeStatus.published),
              ),
            ),
            const SizedBox(height: AGQSpacing.md),
            EditorGate(
              enabled: !locked,
              child: AgqButton.secondary(
                label: l10n.adminSaveDraft,
                onTap: () => _save(becomes: CommitteeStatus.draft),
              ),
            ),
          ],
          const SizedBox(height: AGQSpacing.xl),

          if (published) ...[
            AdminNotice(
              icon: Icons.visibility_off_outlined,
              message: l10n.adminUnpublishExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminHoldToConfirm(
              label: l10n.adminUnpublishAction,
              enabled: !locked,
              onConfirmed: () => _save(becomes: CommitteeStatus.draft),
            ),
            const SizedBox(height: AGQSpacing.xl),
          ],

          if (!_draft.isNew) ...[
            AdminNotice(
              icon: Icons.delete_outline,
              message: l10n.adminDeleteEntryExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminHoldToConfirm(
              label: l10n.adminDeleteAction,
              enabled: !locked,
              onConfirmed: _delete,
            ),
          ],
        ],
      ),
    );
  }
}
