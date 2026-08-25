import 'dart:io' show File;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/bidi.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../gallery/data/gallery_photo_pipeline.dart';
import '../data/admin_content_repository.dart';
import '../data/admin_models.dart';
import '../data/admin_time.dart';
import '../data/localized_draft.dart';
import 'admin_widgets.dart';
import 'editor_kit.dart';

/// `ADE` — the majalis editor (`02-SPECIFICATION.md` §6.5).
///
/// This is the screen the whole app is waiting on: with no demo data left,
/// **the majalis list is empty until a committee member types into this
/// form.** Everything else follows from what is entered here — Home, the
/// season schedule, the reminders, the search index.
class MajalisEditorScreen extends ConsumerWidget {
  const MajalisEditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = adminLocaleOf(ref.watch(localeControllerProvider));
    final list = ref.watch(adminMajalisProvider);

    return AdminScaffold(
      title: l10n.navMajalis,
      headerId: 'admin-majalis',
      subtitle: l10n.adminDraftExplains,
      children: list.when(
        loading: () => const [AdminSkeletonRows()],
        error: (error, _) => [
          AdminStatePanel(
            icon: Icons.cloud_off_outlined,
            message: adminListErrorMessage(l10n, error),
            detail: adminListErrorDetail(error),
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(adminMajalisProvider),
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
    AdminListState<MajlisDraft> state,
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
      // Creating is a write, so it is disabled offline exactly like every
      // other write control (FR-279): a form that cannot be saved is worse
      // than a button that says not now.
      if (!offline) ...[
        AgqButton.primary(
          label: l10n.adminNewMajlis,
          onTap: () => _open(context, MajlisDraft()),
        ),
        const SizedBox(height: AGQSpacing.xl),
      ],
      if (state.isEmpty)
        AdminStatePanel(
          icon: Icons.event_note_outlined,
          message: l10n.adminEmptyMajalis,
        )
      else ...[
        for (var i = 0; i < state.items.length; i++)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
            child: AdminFadeIn(
              onceId: 'admin-majlis-${state.items[i].id}',
              child: _MajlisRow(
                draft: state.items[i],
                locale: locale,
                onTap: () => _open(context, state.items[i]),
              ),
            ),
          ),
        if (state.hasMore) ...[
          const SizedBox(height: AGQSpacing.sm),
          AgqButton.secondary(
            label: l10n.adminShowMore,
            onTap: () => ref.read(majalisPageLimitProvider.notifier).showMore(),
          ),
        ],
      ],
    ];
  }

  void _open(BuildContext context, MajlisDraft draft) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MajlisEditScreen(draft: draft)),
    );
  }
}

class _MajlisRow extends StatelessWidget {
  const _MajlisRow({
    required this.draft,
    required this.locale,
    required this.onTap,
  });

  final MajlisDraft draft;
  final AdminLocale locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = draft.title.resolve(locale) ?? l10n.adminUntitled;
    final venue = draft.venueName.resolve(locale);
    return AdminPanel(
      onTap: onTap,
      semanticLabel: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ScriptBody(
                  text: title,
                  latinStyle: AGQTypography.h3,
                  color: AGQColors.fg,
                  align: TextAlign.start,
                ),
              ),
              const SizedBox(width: AGQSpacing.md),
              EditorStatusPill(
                label: majlisStatusLabel(l10n, draft.status),
                live: draft.status == MajlisStatus.published,
              ),
            ],
          ),
          const SizedBox(height: AGQSpacing.xs),
          // A date and time is a technical run: isolated so an Urdu row
          // cannot reorder it (06 §9.4 rule 4).
          Text(
            AgqBidi.isolate(AdminTime.formatDateTime(draft.startWall)),
            style: AGQTypography.caption.copyWith(color: AGQColors.fgTertiary),
          ),
          if (venue != null) ...[
            const SizedBox(height: AGQSpacing.xxs),
            ScriptBody(
              text: venue,
              compact: true,
              color: AGQColors.fgTertiary,
              align: TextAlign.start,
            ),
          ],
        ],
      ),
    );
  }
}

/// The editor itself. **Publish is the primary action** (ADR-0021 D3: one
/// deliberate hold, not a draft first and a publish second); "Save as draft"
/// stays beneath it for a programme that is not ready to be seen. It also
/// carries the venue / cover photograph (ADR-0021 D11, `events.imageUrl`).
class MajlisEditScreen extends ConsumerStatefulWidget {
  const MajlisEditScreen({super.key, required this.draft});

  /// The working copy. Each snapshot builds fresh model objects, so the
  /// instance handed to this route is already private to it — editing mutates
  /// nothing the list is still showing.
  final MajlisDraft draft;

  @override
  ConsumerState<MajlisEditScreen> createState() => _MajlisEditScreenState();
}

class _MajlisEditScreenState extends ConsumerState<MajlisEditScreen> {
  late final MajlisDraft _draft = widget.draft;
  late final TextEditingController _mapUrl = TextEditingController(
    text: _draft.mapUrl,
  );
  late final TextEditingController _hijriDay = TextEditingController(
    text: '${_draft.hijriDay}',
  );
  late final TextEditingController _hijriYear = TextEditingController(
    text: '${_draft.hijriYear}',
  );

  bool _dirty = false;
  bool _busy = false;

  /// An event image upload in flight. Locks the form like [_busy] does, and
  /// draws the uploading state over the preview.
  bool _imageBusy = false;

  /// Validation appears on the first save attempt, never while the admin is
  /// still typing (FR-500: an error that arrives mid-keystroke is hostile).
  bool _showErrors = false;

  @override
  void dispose() {
    _mapUrl.dispose();
    _hijriDay.dispose();
    _hijriYear.dispose();
    super.dispose();
  }

  void _touch() {
    _dirty = true;
    // Once the admin has attempted a save, corrections clear their error as
    // they are typed. Before that first attempt nothing is shown at all —
    // an error that appears mid-keystroke is hostile (FR-500).
    if (_showErrors) setState(() {});
  }

  // ── field-level errors ────────────────────────────────────────────────────

  String? _requiredTextError(LocalizedDraft draft, int max) {
    if (!_showErrors) return null;
    final l10n = AppLocalizations.of(context);
    if (!draft.has(AdminLocale.en)) return l10n.adminErrEnglishMissing;
    if (draft.longest > max) return l10n.adminErrTooLong;
    return null;
  }

  String? _optionalTextError(LocalizedDraft draft, int max) {
    if (!_showErrors || draft.longest <= max) return null;
    return AppLocalizations.of(context).adminErrTooLong;
  }

  String? _timeError() {
    if (!_showErrors) return null;
    final l10n = AppLocalizations.of(context);
    if (!_draft.endInstant.isAfter(_draft.startInstant)) {
      return l10n.adminErrEndBeforeStart;
    }
    if (_draft.span > AdminTime.maxSpan) return l10n.adminErrSpanTooLong;
    return null;
  }

  // ── date and time ─────────────────────────────────────────────────────────

  Future<void> _pickDate({required bool start}) async {
    final current = start ? _draft.startWall : _draft.endWall;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      final next = DateTime(
        picked.year,
        picked.month,
        picked.day,
        current.hour,
        current.minute,
      );
      if (start) {
        // Keep the programme the same length when the date moves — the admin
        // is rescheduling, not re-timing.
        final span = _draft.endWall.difference(_draft.startWall);
        _draft.startWall = next;
        _draft.endWall = next.add(span);
      } else {
        _draft.endWall = next;
      }
      _touch();
    });
  }

  Future<void> _pickTime({required bool start}) async {
    final current = start ? _draft.startWall : _draft.endWall;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (picked == null) return;
    setState(() {
      final next = DateTime(
        current.year,
        current.month,
        current.day,
        picked.hour,
        picked.minute,
      );
      if (start) {
        final span = _draft.endWall.difference(_draft.startWall);
        _draft.startWall = next;
        _draft.endWall = next.add(span);
      } else {
        _draft.endWall = next;
      }
      _touch();
    });
  }

  // ── save ──────────────────────────────────────────────────────────────────

  Future<void> _save({MajlisStatus? becomes}) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _showErrors = true);
    _draft.mapUrl = _mapUrl.text;
    _draft.hijriDay = int.tryParse(_hijriDay.text) ?? 0;
    _draft.hijriYear = int.tryParse(_hijriYear.text) ?? 0;

    final previousStatus = _draft.status;
    if (becomes != null) _draft.status = becomes;
    if (_draft.validate().isNotEmpty) {
      _draft.status = previousStatus;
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
      final id = await repo.saveMajlis(_draft);
      if (!mounted) return;
      _dirty = false;
      // A photograph chosen before the event existed is uploaded now that
      // there is an id to file it under. The event itself is already saved:
      // if the picture fails, the admin is told exactly that, and re-opening
      // the event offers the picture again.
      final pending = _draft.pendingImagePath;
      if (pending != null) {
        try {
          _draft.imageUrl = await repo.setMajlisImage(id, pending);
          _draft.pendingImagePath = null;
        } catch (_) {
          if (!mounted) return;
          editorMessage(
            context,
            l10n.adminEventImageSavedWithoutImage,
            failed: true,
          );
          Navigator.of(context).pop();
          return;
        }
        if (!mounted) return;
      }
      editorMessage(context, l10n.adminSaved);
      Navigator.of(context).pop();
    } on AdminFailure catch (failure) {
      if (!mounted) return;
      _draft.status = previousStatus;
      editorMessage(context, adminFailureMessage(l10n, failure), failed: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── event image ───────────────────────────────────────────────────────────

  /// The SYSTEM picker, same path the gallery uses — which is what keeps the
  /// merged manifest free of any media permission (FR-325 / AC-ADG-2).
  ///
  /// On a saved event the photograph is stored the moment it is chosen
  /// (upload, then `imageUrl`, then the old object — FR-233's order), so it
  /// can never be lost to a discarded form. On a new event there is no id to
  /// file it under yet, so it waits for the first save.
  Future<void> _pickImage() async {
    final l10n = AppLocalizations.of(context);
    final picked = await GalleryPhotoPipeline.pick();
    if (picked.isEmpty || !mounted) return;
    final path = picked.first.path;

    final id = _draft.id;
    if (id == null) {
      setState(() {
        _draft.pendingImagePath = path;
        _touch();
      });
      return;
    }

    final repo = ref.read(adminContentRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
      return;
    }
    setState(() => _imageBusy = true);
    try {
      final url = await repo.setMajlisImage(id, path);
      if (!mounted) return;
      _draft.imageUrl = url;
      editorMessage(context, l10n.adminEventImageSaved);
    } catch (error) {
      if (!mounted) return;
      editorMessage(context, _imageFailureMessage(l10n, error), failed: true);
    } finally {
      if (mounted) setState(() => _imageBusy = false);
    }
  }

  Future<void> _removeImage() async {
    final l10n = AppLocalizations.of(context);
    if (_draft.pendingImagePath != null) {
      setState(() => _draft.pendingImagePath = null);
      return;
    }
    final id = _draft.id;
    if (id == null || _draft.imageUrl == null) return;

    final repo = ref.read(adminContentRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
      return;
    }
    setState(() => _imageBusy = true);
    try {
      await repo.removeMajlisImage(id);
      if (!mounted) return;
      _draft.imageUrl = null;
      editorMessage(context, l10n.adminEventImageRemoved);
    } catch (error) {
      if (!mounted) return;
      editorMessage(context, _imageFailureMessage(l10n, error), failed: true);
    } finally {
      if (mounted) setState(() => _imageBusy = false);
    }
  }

  /// A picture failure in words that name the fix — and the write failures
  /// in the same words the rest of the portal uses for them.
  static String _imageFailureMessage(
    AppLocalizations l10n,
    Object error,
  ) => switch (error) {
    AdminImageFailure(error: AdminImageError.unreadable) =>
      l10n.adminEventImageUnreadable,
    AdminImageFailure(error: AdminImageError.tooLarge) =>
      l10n.adminEventImageTooLarge,
    AdminImageFailure(error: AdminImageError.refused) => l10n.adminSaveRefused,
    AdminImageFailure(error: AdminImageError.offline) => l10n.adminSaveOffline,
    final AdminFailure failure => adminFailureMessage(l10n, failure),
    _ => l10n.adminEventImageFailed,
  };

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
      await repo.deleteMajlis(id);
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
    final published = _draft.status == MajlisStatus.published;
    final deletable = !_draft.isNew && _draft.status != MajlisStatus.published;
    // Live offline signal from the list query this editor was opened from.
    final offline = ref.watch(adminMajalisProvider).value?.fromCache ?? false;
    final locked = _busy || _imageBusy || offline;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_dirty) return;
        final navigator = Navigator.of(context);
        if (await confirmDiscard(context)) navigator.pop();
      },
      child: AdminScaffold(
        title: _draft.isNew ? l10n.adminNewMajlis : l10n.adminEditMajlis,
        headerId: 'admin-majlis-edit',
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
            label: l10n.adminFieldVenue,
            draft: _draft.venueName,
            maxChars: 160,
            onChanged: _touch,
            enabled: !_busy,
            error: _requiredTextError(_draft.venueName, 160),
          ),
          TrilingualField(
            label: l10n.adminFieldSpeaker,
            draft: _draft.speaker,
            maxChars: 120,
            optional: true,
            onChanged: _touch,
            enabled: !_busy,
            error: _optionalTextError(_draft.speaker, 120),
          ),
          TrilingualField(
            label: l10n.adminFieldDescription,
            draft: _draft.description,
            maxChars: 4000,
            multiline: true,
            optional: true,
            onChanged: _touch,
            enabled: !_busy,
            error: _optionalTextError(_draft.description, 4000),
          ),

          EditorField(
            label: l10n.adminEventImageLabel,
            helper: _draft.pendingImagePath != null
                ? l10n.adminEventImagePendingHelper
                : l10n.adminEventImageHelper,
            child: _EventImageField(
              imageUrl: _draft.imageUrl,
              pendingPath: _draft.pendingImagePath,
              uploading: _imageBusy,
              // Choosing on a saved event is a write, so it follows the
              // offline rule like every other write control (FR-279); on a
              // new event it only holds the file until the save.
              enabled: !_busy && !_imageBusy && (_draft.isNew || !offline),
              onChoose: _pickImage,
              onRemove: _removeImage,
            ),
          ),

          EditorField(
            label: l10n.adminFieldStarts,
            child: _DateTimeRow(
              wall: _draft.startWall,
              enabled: !_busy,
              onDate: () => _pickDate(start: true),
              onTime: () => _pickTime(start: true),
            ),
          ),
          EditorField(
            label: l10n.adminFieldEnds,
            error: _timeError(),
            child: _DateTimeRow(
              wall: _draft.endWall,
              enabled: !_busy,
              onDate: () => _pickDate(start: false),
              onTime: () => _pickTime(start: false),
            ),
          ),
          EditorField(
            label: l10n.adminFieldTimeZone,
            helper: l10n.adminTimeZoneFixed,
            child: _ReadOnlyValue(value: AdminTime.venueZoneId),
          ),
          EditorField(
            label: l10n.adminCommunityDay,
            helper: l10n.adminCommunityDayHelper,
            child: _ReadOnlyValue(value: _draft.localDayKey),
          ),
          if (_draft.crossesMidnight) ...[
            AdminNotice(
              icon: Icons.nightlight_outlined,
              message: l10n.adminCrossesMidnight,
            ),
            const SizedBox(height: AGQSpacing.xl),
          ],

          EditorField(
            label: l10n.adminFieldHijri,
            helper: l10n.adminHijriExplains,
            error: _showErrors && _hijriInvalid
                ? l10n.adminErrHijriRange
                : null,
            child: _HijriRow(
              day: _hijriDay,
              year: _hijriYear,
              month: _draft.hijriMonth,
              enabled: !_busy,
              onMonth: (m) => setState(() {
                _draft.hijriMonth = m;
                _touch();
              }),
              onChanged: _touch,
            ),
          ),
          TrilingualField(
            label: l10n.adminFieldOccasion,
            draft: _draft.hijriLabel,
            maxChars: 120,
            optional: true,
            onChanged: _touch,
            enabled: !_busy,
            error: _optionalTextError(_draft.hijriLabel, 120),
          ),

          EditorField(
            label: l10n.adminFieldMapLink,
            helper: l10n.adminMapLinkHelper,
            error: _showErrors && !_mapUrlValid ? l10n.adminErrMapLink : null,
            child: EditorTextField(
              controller: _mapUrl,
              enabled: !_busy,
              maxLength: 800,
              direction: TextDirection.ltr,
              onChanged: (value) {
                _draft.mapUrl = value;
                _touch();
              },
            ),
          ),

          EditorField(
            label: l10n.adminNotifyLabel,
            helper: _draft.notifyOnPublish
                ? l10n.adminNotifyOnExplains
                : l10n.adminNotifyOffExplains,
            child: EditorSwitchRow(
              label: l10n.adminNotifyLabel,
              value: _draft.notifyOnPublish,
              enabled: !_busy,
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
          if (_draft.notifyOnPublish) ...[
            const SizedBox(height: AGQSpacing.md),
            AdminNotice(
              icon: Icons.schedule_outlined,
              message: l10n.adminNotifyMuharramCaveat,
            ),
          ],

          // ── actions ─────────────────────────────────────────────────────
          // ADR-0021 D3: publishing is the primary action and one deliberate
          // hold; the draft is the quieter way out beneath it. A published
          // event has nothing to publish, so there the primary is the save.
          if (published) ...[
            EditorGate(
              enabled: !locked,
              child: AgqButton.primary(
                label: l10n.adminSaveChanges,
                onTap: _save,
              ),
            ),
            const SizedBox(height: AGQSpacing.xl),
          ] else ...[
            AdminNotice(
              icon: Icons.campaign_outlined,
              message: l10n.adminPublishExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminHoldToConfirm(
              label: l10n.adminPublishAction,
              primary: true,
              enabled: !locked,
              onConfirmed: () => _save(becomes: MajlisStatus.published),
            ),
            const SizedBox(height: AGQSpacing.lg),
            EditorGate(
              enabled: !locked,
              child: AgqButton.secondary(
                label: l10n.adminSaveDraft,
                onTap: _save,
              ),
            ),
            const SizedBox(height: AGQSpacing.xl),
          ],

          if (published) ...[
            AdminNotice(
              icon: Icons.event_busy_outlined,
              message: l10n.adminCancelMajlisExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminHoldToConfirm(
              label: l10n.adminCancelMajlisAction,
              enabled: !locked,
              onConfirmed: () => _save(becomes: MajlisStatus.cancelled),
            ),
            const SizedBox(height: AGQSpacing.xl),
          ],

          if (!_draft.isNew) ...[
            AdminNotice(
              icon: Icons.delete_outline,
              message: l10n.adminDeleteMajlisExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminHoldToConfirm(
              label: l10n.adminDeleteAction,
              enabled: !locked && deletable,
              onConfirmed: _delete,
            ),
          ],
        ],
      ),
    );
  }

  bool get _hijriInvalid {
    final day = int.tryParse(_hijriDay.text) ?? 0;
    final year = int.tryParse(_hijriYear.text) ?? 0;
    return day < 1 || day > 30 || year < 1300 || year > 1600;
  }

  bool get _mapUrlValid {
    final value = _mapUrl.text.trim();
    if (value.isEmpty) return true;
    final uri = Uri.tryParse(value);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }
}

/// A date button and a time button, side by side. Both show the value they
/// hold, so the control needs no separate readout.
class _DateTimeRow extends StatelessWidget {
  const _DateTimeRow({
    required this.wall,
    required this.enabled,
    required this.onDate,
    required this.onTime,
  });

  final DateTime wall;
  final bool enabled;
  final VoidCallback onDate;
  final VoidCallback onTime;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: _StampButton(
                value: AdminTime.formatDate(wall),
                semanticLabel: l10n.adminPickDate,
                icon: Icons.calendar_today_outlined,
                onTap: onDate,
              ),
            ),
            const SizedBox(width: AGQSpacing.sm),
            Expanded(
              flex: 2,
              child: _StampButton(
                value: AdminTime.formatTime(wall),
                semanticLabel: l10n.adminPickTime,
                icon: Icons.schedule_outlined,
                onTap: onTime,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StampButton extends StatelessWidget {
  const _StampButton({
    required this.value,
    required this.semanticLabel,
    required this.icon,
    required this.onTap,
  });

  final String value;
  final String semanticLabel;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      semanticLabel: '$semanticLabel · $value',
      child: Container(
        constraints: const BoxConstraints(minHeight: AGQSpacing.xxxl),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AGQSpacing.lg,
        ),
        decoration: BoxDecoration(
          color: AGQColors.surface2,
          borderRadius: BorderRadius.circular(AGQRadii.chip),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AGQColors.fgTertiary),
            const SizedBox(width: AGQSpacing.md),
            Expanded(
              // Dates and times are numerals: tabular, LTR-isolated, never
              // reordered by an Urdu paragraph.
              child: Text(
                AgqBidi.isolate(value),
                style: AGQTypography.numeralOrnament.copyWith(
                  fontSize: 15,
                  color: AGQColors.fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A derived value the admin cannot edit but must be able to see — the
/// community day key, the venue zone. Shown rather than hidden, because both
/// change what members experience.
class _ReadOnlyValue extends StatelessWidget {
  const _ReadOnlyValue({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: AGQSpacing.xxxl),
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.lg,
        vertical: AGQSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AGQColors.surface1,
        borderRadius: BorderRadius.circular(AGQRadii.chip),
        border: Border.all(color: AGQColors.hairlineFaint),
      ),
      child: Text(
        AgqBidi.isolate(value),
        style: AGQTypography.numeralOrnament.copyWith(
          fontSize: 15,
          color: AGQColors.fgSecondary,
        ),
      ),
    );
  }
}

/// Day, month and year of the Hijri date. The month is a named choice, not a
/// number: a committee member entering `1` for Muharram at midnight is a
/// mistake waiting to happen, and this is the one field members act on.
class _HijriRow extends StatelessWidget {
  const _HijriRow({
    required this.day,
    required this.year,
    required this.month,
    required this.enabled,
    required this.onMonth,
    required this.onChanged,
  });

  final TextEditingController day;
  final TextEditingController year;
  final int month;
  final bool enabled;
  final ValueChanged<int> onMonth;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Eyebrow(text: l10n.adminHijriDay),
                  const SizedBox(height: AGQSpacing.xs),
                  EditorTextField(
                    controller: day,
                    enabled: enabled,
                    digitsOnly: true,
                    maxLength: 2,
                    direction: TextDirection.ltr,
                    onChanged: (_) => onChanged(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AGQSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Eyebrow(text: l10n.adminHijriYear),
                  const SizedBox(height: AGQSpacing.xs),
                  EditorTextField(
                    controller: year,
                    enabled: enabled,
                    digitsOnly: true,
                    maxLength: 4,
                    direction: TextDirection.ltr,
                    onChanged: (_) => onChanged(),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AGQSpacing.lg),
        Eyebrow(text: l10n.adminHijriMonth),
        const SizedBox(height: AGQSpacing.sm),
        EditorChoiceRow<int>(
          options: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
          selected: month,
          enabled: enabled,
          labelOf: (m) => hijriMonthName(l10n, m),
          onSelected: onMonth,
        ),
      ],
    );
  }
}

/// The venue / cover photograph: a 16:9 preview plate with the committee's
/// own mark as its empty state, and Choose / Replace / Remove beneath it.
/// Never a grey broken-image box — a photograph that will not load shows the
/// same quiet mark.
class _EventImageField extends StatelessWidget {
  const _EventImageField({
    required this.imageUrl,
    required this.pendingPath,
    required this.uploading,
    required this.enabled,
    required this.onChoose,
    required this.onRemove,
  });

  final String? imageUrl;
  final String? pendingPath;
  final bool uploading;
  final bool enabled;
  final VoidCallback onChoose;
  final VoidCallback onRemove;

  bool get _hasImage => pendingPath != null || imageUrl != null;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final pending = pendingPath;
    final url = imageUrl;

    final Widget picture;
    if (pending != null) {
      picture = Image.file(
        File(pending),
        fit: BoxFit.cover,
        cacheWidth: (width * ratio).round(),
        errorBuilder: (_, _, _) => const _EventImagePlaceholder(),
      );
    } else if (url != null) {
      picture = Image.network(
        url,
        fit: BoxFit.cover,
        cacheWidth: (width * ratio).round(),
        gaplessPlayback: true,
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : const ColoredBox(color: AGQColors.surface1),
        errorBuilder: (_, _, _) => const _EventImagePlaceholder(),
      );
    } else {
      picture = const _EventImagePlaceholder();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AGQRadii.card),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: AGQColors.surface1),
                Semantics(
                  image: _hasImage,
                  label: _hasImage ? l10n.adminEventImageLabel : null,
                  child: picture,
                ),
                if (uploading)
                  ColoredBox(
                    color: AGQColors.scrimModal,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: AGQSpacing.xl,
                            height: AGQSpacing.xl,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AGQColors.fgSecondary,
                            ),
                          ),
                          const SizedBox(height: AGQSpacing.md),
                          ScriptBody(
                            text: l10n.adminEventImageUploading,
                            compact: true,
                            color: AGQColors.fgSecondary,
                            align: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                // The hairline rides above the picture so the plate reads
                // as one object with the fields around it.
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AGQRadii.card),
                      border: Border.all(color: AGQColors.hairline),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AGQSpacing.sm),
        EditorGate(
          enabled: enabled,
          child: _hasImage
              ? Row(
                  children: [
                    Expanded(
                      child: AgqButton.secondary(
                        label: l10n.adminEventImageReplace,
                        onTap: onChoose,
                      ),
                    ),
                    const SizedBox(width: AGQSpacing.sm),
                    Expanded(
                      child: AgqButton.secondary(
                        label: l10n.adminEventImageRemove,
                        onTap: onRemove,
                      ),
                    ),
                  ],
                )
              : AgqButton.secondary(
                  label: l10n.adminEventImageChoose,
                  onTap: onChoose,
                ),
        ),
      ],
    );
  }
}

/// No photograph yet: the organisation's own mark, quiet, on the sunken
/// plate (ADR-0021 D9 — the supplied artwork, not the procedural drawing).
class _EventImagePlaceholder extends StatelessWidget {
  const _EventImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return ExcludeSemantics(
      child: ColoredBox(
        color: AGQColors.surface1,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AGQSpacing.section),
          child: Opacity(
            opacity: 0.32,
            child: Image.asset(
              'assets/brand/logo_mark.png',
              fit: BoxFit.contain,
              cacheWidth: (160 * ratio).round(),
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
