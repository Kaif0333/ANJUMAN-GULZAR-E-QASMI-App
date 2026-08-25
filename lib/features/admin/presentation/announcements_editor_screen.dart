import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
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

/// `ADN` — the announcements editor (`02-SPECIFICATION.md` §6.6, as amended
/// by ADR-0021 D3).
///
/// An announcement is the one piece of content that reaches every member at
/// once, so the two consequential controls — publish and notify — are the
/// most explicit things on the screen. **Publish** is the primary action and
/// **Notify members** is on by default: a new entry published in one tap is
/// created already published, and `onAnnouncementPublished` (a write
/// trigger, not an update trigger) fans it out to every approved member's
/// phone.
class AnnouncementsEditorScreen extends ConsumerWidget {
  const AnnouncementsEditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = adminLocaleOf(ref.watch(localeControllerProvider));
    final list = ref.watch(adminAnnouncementsProvider);

    return AdminScaffold(
      title: l10n.adminSectionAnnouncements,
      headerId: 'admin-announcements',
      subtitle: l10n.adminDraftExplains,
      children: list.when(
        loading: () => const [AdminSkeletonRows()],
        error: (error, _) => [
          AdminStatePanel(
            icon: Icons.cloud_off_outlined,
            message: adminListErrorMessage(l10n, error),
            detail: adminListErrorDetail(error),
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(adminAnnouncementsProvider),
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
    AdminListState<AnnouncementDraft> state,
  ) {
    final offline = state.fromCache;
    return [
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
          label: l10n.adminNewAnnouncement,
          onTap: () => _open(context, AnnouncementDraft()),
        ),
        const SizedBox(height: AGQSpacing.xl),
      ],
      if (state.isEmpty)
        AdminStatePanel(
          icon: Icons.campaign_outlined,
          message: l10n.adminEmptyAnnouncements,
        )
      else ...[
        for (final item in state.items)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
            child: AdminFadeIn(
              onceId: 'admin-announcement-${item.id}',
              child: _AnnouncementRow(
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
                ref.read(announcementsPageLimitProvider.notifier).showMore(),
          ),
        ],
      ],
    ];
  }

  void _open(BuildContext context, AnnouncementDraft draft) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AnnouncementEditScreen(draft: draft),
      ),
    );
  }
}

class _AnnouncementRow extends StatelessWidget {
  const _AnnouncementRow({
    required this.draft,
    required this.locale,
    required this.onTap,
  });

  final AnnouncementDraft draft;
  final AdminLocale locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = draft.title.resolve(locale) ?? l10n.adminUntitled;
    return AdminPanel(
      onTap: onTap,
      semanticLabel: title,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // `priority >= 1` is presentation only (FR-311): a 3 dp leading bar
          // and nothing else. It never changes a channel or plays a sound.
          if (draft.priority >= 1)
            Container(
              width: 3,
              height: AGQSpacing.xxl,
              margin: const EdgeInsetsDirectional.only(end: AGQSpacing.md),
              color: draft.priority == 2
                  ? AGQColors.red500
                  : AGQColors.hairlineEmphasis,
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScriptBody(
                  text: title,
                  latinStyle: AGQTypography.h3,
                  color: AGQColors.fg,
                  align: TextAlign.start,
                ),
                const SizedBox(height: AGQSpacing.xs),
                Eyebrow(text: priorityLabel(l10n, draft.priority)),
              ],
            ),
          ),
          const SizedBox(width: AGQSpacing.md),
          EditorStatusPill(
            label: announcementStatusLabel(l10n, draft.status),
            live: draft.status == AnnouncementStatus.published,
          ),
        ],
      ),
    );
  }
}

class AnnouncementEditScreen extends ConsumerStatefulWidget {
  const AnnouncementEditScreen({super.key, required this.draft});

  final AnnouncementDraft draft;

  @override
  ConsumerState<AnnouncementEditScreen> createState() =>
      _AnnouncementEditScreenState();
}

class _AnnouncementEditScreenState
    extends ConsumerState<AnnouncementEditScreen> {
  late final AnnouncementDraft _draft = widget.draft;

  bool _dirty = false;
  bool _busy = false;
  bool _showErrors = false;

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

  Future<void> _save({AnnouncementStatus? becomes}) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _showErrors = true);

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
    // What the admin is told afterwards depends on what just happened: a
    // first publish with the switch on has put a notification in flight, and
    // the message should say so rather than a bare "Saved".
    final wentLive =
        becomes == AnnouncementStatus.published &&
        previous != AnnouncementStatus.published;
    final notifying = wentLive && _draft.notifyOnPublish;

    setState(() => _busy = true);
    try {
      await repo.saveAnnouncement(_draft);
      if (!mounted) return;
      _dirty = false;
      editorMessage(
        context,
        notifying
            ? l10n.adminAnnouncementPublishedNotifying
            : wentLive
            ? l10n.adminAnnouncementPublishedQuietly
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
      await repo.deleteAnnouncement(id);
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
    final published = _draft.status == AnnouncementStatus.published;
    final offline =
        ref.watch(adminAnnouncementsProvider).value?.fromCache ?? false;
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
            ? l10n.adminNewAnnouncement
            : l10n.adminEditAnnouncement,
        headerId: 'admin-announcement-edit',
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
            label: l10n.adminFieldTitle,
            draft: _draft.title,
            maxChars: 120,
            onChanged: _touch,
            enabled: !_busy,
            error: _requiredTextError(_draft.title, 120),
          ),
          TrilingualField(
            label: l10n.adminFieldBody,
            draft: _draft.body,
            maxChars: 4000,
            multiline: true,
            onChanged: _touch,
            enabled: !_busy,
            error: _requiredTextError(_draft.body, 4000),
          ),

          EditorField(
            label: l10n.adminFieldPriority,
            helper: l10n.adminPriorityHelper,
            child: EditorChoiceRow<int>(
              options: const [0, 1, 2],
              selected: _draft.priority,
              enabled: !_busy,
              labelOf: (value) => priorityLabel(l10n, value),
              onSelected: (value) => setState(() {
                _draft.priority = value;
                _touch();
              }),
            ),
          ),

          // ON by default (`04 §7.3`): the point of an announcement is that
          // phones ring. The switch is the visible way to publish quietly.
          EditorField(
            label: l10n.adminAnnouncementNotifyMembers,
            helper: _draft.notifyOnPublish
                ? l10n.adminNotifyOnExplains
                : l10n.adminNotifyOffExplains,
            child: EditorSwitchRow(
              label: l10n.adminAnnouncementNotifyMembers,
              value: _draft.notifyOnPublish,
              enabled: !_busy && !published,
              onChanged: (value) => setState(() {
                _draft.notifyOnPublish = value;
                _touch();
              }),
            ),
          ),

          // docs/14 §6.2 — the daily ceiling is enforced on the SERVER, in a
          // transaction, so a second admin publishing from another phone at
          // the same moment is caught too. The rule is stated here rather than
          // only after a refusal: an admin should know the limit before they
          // publish, not learn it from a notification that never arrived.
          if (_draft.notifyOnPublish && !published) ...[
            const SizedBox(height: AGQSpacing.md),
            AdminNotice(
              icon: Icons.schedule_outlined,
              message: l10n.adminNotifyMuharramCaveat,
            ),
            const SizedBox(height: AGQSpacing.md),
          ],

          // ADR-0021 D3 — Publish is the primary action, one tap. "Save as
          // draft" is the quiet alternative. A published entry's primary
          // action is simply to save the edit; editing never re-notifies
          // (FR-301).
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
                label: l10n.adminAnnouncementPublish,
                onTap: () => _save(becomes: AnnouncementStatus.published),
              ),
            ),
            const SizedBox(height: AGQSpacing.md),
            EditorGate(
              enabled: !locked,
              child: AgqButton.secondary(
                label: l10n.adminSaveDraft,
                onTap: () => _save(becomes: AnnouncementStatus.draft),
              ),
            ),
          ],
          const SizedBox(height: AGQSpacing.xl),

          if (published) ...[
            AdminNotice(
              icon: Icons.inventory_2_outlined,
              message: l10n.adminArchiveExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminHoldToConfirm(
              label: l10n.adminArchiveAction,
              enabled: !locked,
              onConfirmed: () => _save(becomes: AnnouncementStatus.archived),
            ),
            const SizedBox(height: AGQSpacing.xl),
          ],

          if (_draft.status == AnnouncementStatus.archived) ...[
            AdminNotice(
              icon: Icons.unarchive_outlined,
              message: l10n.adminUnpublishExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminHoldToConfirm(
              label: l10n.adminUnpublishAction,
              enabled: !locked,
              onConfirmed: () => _save(becomes: AnnouncementStatus.draft),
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
