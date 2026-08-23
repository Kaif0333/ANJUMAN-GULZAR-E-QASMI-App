import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/bidi.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../admin/data/admin_models.dart';
import '../../admin/data/localized_draft.dart';
import '../../admin/presentation/admin_widgets.dart';
import '../../admin/presentation/editor_kit.dart';
import '../data/video_models.dart';
import '../data/video_repository.dart';
import '../data/youtube_link.dart';

/// `ADV` — the Videos editor. The admin half of `02-SPECIFICATION.md` §5.7.
///
/// One job: a committee member pastes a link from the Anjuman's YouTube
/// channel, types the title in three languages, and publishes. Everything
/// else about YouTube stays outside this app — no API key, no quota, no
/// player (ADR-0018 §2, ADR-0013).
///
/// Two things on this screen exist because of decisions recorded elsewhere,
/// and both are visible to the admin rather than hidden in a comment:
///
///  * **The preview picture.** ADR-0013 records that a deleted or private
///    video is undetectable — YouTube serves a generic grey still instead of a
///    404, so a broken link looks fine in the list and only fails at the tap.
///    Showing the real still while the admin is still holding the phone is the
///    only check available.
///  * **The shared-album notice.** Draft/publish for a video is its album's
///    `status` (see [VideoRepository]). A video this editor created owns its
///    album; a video filed into a gallery album alongside photographs does
///    not, and publishing it would publish those photographs. The editor
///    refuses and says where that switch actually lives.
class VideosEditorScreen extends ConsumerWidget {
  /// Creates the admin Videos list.
  const VideosEditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = contentLocaleOf(ref.watch(localeControllerProvider));
    final list = ref.watch(adminVideosProvider);

    return AdminScaffold(
      title: l10n.moreVideos,
      headerId: 'admin-videos',
      subtitle: l10n.adminVideosExplains,
      children: list.when(
        loading: () => const [AdminSkeletonRows()],
        error: (error, _) => [
          AdminStatePanel(
            icon: Icons.cloud_off_outlined,
            message: adminListErrorMessage(l10n, error),
            detail: adminListErrorDetail(error),
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(adminVideosProvider),
          ),
        ],
        data: (state) => _rows(context, l10n, locale, state),
      ),
    );
  }

  List<Widget> _rows(
    BuildContext context,
    AppLocalizations l10n,
    AdminLocale locale,
    VideoListState state,
  ) {
    final offline = state.fromCache;
    // ADR-0021 D1 — no visible order. A new video appends at the wall-clock
    // millisecond, clamped above the last entry so a slow device clock can
    // never slip it in ahead of an older one.
    final now = DateTime.now().millisecondsSinceEpoch;
    final nextOrder = state.videos.isEmpty
        ? now
        : math.max(now, state.videos.last.sortOrder + 1);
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
          label: l10n.adminNewVideo,
          onTap: () => _open(context, VideoDraft(sortOrder: nextOrder)),
        ),
        const SizedBox(height: AGQSpacing.xl),
      ],
      if (state.isEmpty)
        AdminStatePanel(
          icon: Icons.ondemand_video_outlined,
          message: l10n.adminEmptyVideos,
        )
      else ...[
        for (final video in state.videos)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
            child: AdminFadeIn(
              onceId: 'admin-video-${video.itemId}',
              child: _VideoRow(
                video: video,
                locale: locale,
                onTap: () => _open(context, VideoDraft.from(video)),
              ),
            ),
          ),
        if (state.moreAlbumsExist) ...[
          const SizedBox(height: AGQSpacing.sm),
          AdminNotice(
            icon: Icons.info_outline,
            message: l10n.adminVideosScanLimit,
          ),
        ],
      ],
    ];
  }

  void _open(BuildContext context, VideoDraft draft) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => VideoEditScreen(draft: draft)),
    );
  }
}

class _VideoRow extends StatelessWidget {
  const _VideoRow({
    required this.video,
    required this.locale,
    required this.onTap,
  });

  final CommunityVideo video;
  final AdminLocale locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = video.title.resolve(locale) ?? l10n.adminUntitled;
    return AdminPanel(
      onTap: onTap,
      semanticLabel: title,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Corner(),
          const SizedBox(width: AGQSpacing.lg),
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
                // A video ID is a technical run and must never be reordered by
                // an RTL paragraph (06 §9.4 rule 4).
                Text(
                  AgqBidi.isolate(video.videoId),
                  style: AGQTypography.caption.copyWith(
                    color: AGQColors.fgTertiary,
                  ),
                ),
                const SizedBox(height: AGQSpacing.sm),
                Wrap(
                  spacing: AGQSpacing.sm,
                  runSpacing: AGQSpacing.sm,
                  children: [
                    EditorStatusPill(
                      label: video.published
                          ? l10n.adminStatusPublished
                          : l10n.adminStatusDraft,
                      live: video.published,
                    ),
                    if (video.albumItemCount > 1)
                      EditorStatusPill(label: l10n.adminVideoInAlbum),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A play glyph on the plate colour. The list deliberately does NOT fetch the
/// stills: a committee member opening the editor on mobile data should not pay
/// for thirty thumbnails, and the one that matters is shown full width on the
/// edit screen.
class _Corner extends StatelessWidget {
  const _Corner();

  @override
  Widget build(BuildContext context) => Container(
    width: AGQSpacing.xxl,
    height: AGQSpacing.xxl,
    decoration: BoxDecoration(
      color: AGQColors.surface4,
      borderRadius: BorderRadius.circular(AGQRadii.chip),
      border: Border.all(color: AGQColors.hairline),
    ),
    child: const Icon(Icons.play_arrow, size: 18, color: AGQColors.fgTertiary),
  );
}

/// Add or edit one video.
class VideoEditScreen extends ConsumerStatefulWidget {
  /// Creates the editor for [draft].
  const VideoEditScreen({super.key, required this.draft});

  /// The entry being edited, or a blank draft for a new one.
  final VideoDraft draft;

  @override
  ConsumerState<VideoEditScreen> createState() => _VideoEditScreenState();
}

class _VideoEditScreenState extends ConsumerState<VideoEditScreen> {
  late final VideoDraft _draft = widget.draft;
  late final TextEditingController _link = TextEditingController(
    text: _draft.linkInput,
  );

  bool _dirty = false;
  bool _busy = false;
  bool _showErrors = false;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _touch() {
    _dirty = true;
    // Errors appear on the first save attempt and clear as they are fixed;
    // never mid-keystroke before that (FR-500).
    if (_showErrors) setState(() {});
  }

  String? _titleError() {
    if (!_showErrors) return null;
    final l10n = AppLocalizations.of(context);
    if (!_draft.title.has(AdminLocale.en)) return l10n.adminErrEnglishMissing;
    if (_draft.title.longest > VideoDraft.titleMaxChars) {
      return l10n.adminErrTooLong;
    }
    return null;
  }

  String? _linkError() {
    if (!_showErrors || _draft.videoId != null) return null;
    return AppLocalizations.of(context).adminErrVideoLink;
  }

  void _pullControllers() {
    _draft.linkInput = _link.text;
  }

  Future<void> _save({VideoStatus? becomes}) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _showErrors = true);
    _pullControllers();

    final previous = _draft.status;
    if (becomes != null) _draft.status = becomes;
    if (_draft.validate().isNotEmpty || _draft.videoId == null) {
      _draft.status = previous;
      editorMessage(context, l10n.adminFixFields, failed: true);
      return;
    }

    final repo = ref.read(videoRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await repo.saveVideo(_draft);
      if (!mounted) return;
      _dirty = false;
      // The list is a one-shot read, not a listener — it has to be told.
      ref.invalidate(adminVideosProvider);
      ref.invalidate(communityVideosProvider);
      editorMessage(context, l10n.adminSaved);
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
    if (_draft.isNew) return;
    final repo = ref.read(videoRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await repo.deleteVideo(_draft);
      if (!mounted) return;
      _dirty = false;
      ref.invalidate(adminVideosProvider);
      ref.invalidate(communityVideosProvider);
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
    final published = _draft.status == VideoStatus.published;
    final offline = ref.watch(adminVideosProvider).value?.fromCache ?? false;
    final locked = _busy || offline;
    final videoId = _draft.videoId;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_dirty) return;
        final navigator = Navigator.of(context);
        if (await confirmDiscard(context)) navigator.pop();
      },
      child: AdminScaffold(
        title: _draft.isNew ? l10n.adminNewVideo : l10n.adminEditVideo,
        headerId: 'admin-video-edit',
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

          EditorField(
            label: l10n.adminFieldVideoLink,
            helper: l10n.adminVideoLinkHelper,
            error: _linkError(),
            child: EditorTextField(
              controller: _link,
              enabled: !_busy,
              maxLength: 400,
              // A URL is a technical run: LTR inside an Urdu UI, always.
              direction: TextDirection.ltr,
              onChanged: (value) {
                _draft.linkInput = value;
                _touch();
                // The preview has to follow every keystroke, not only the
                // ones that happen after an error.
                setState(() {});
              },
            ),
          ),

          if (videoId != null) ...[
            _Preview(videoId: videoId),
            const SizedBox(height: AGQSpacing.xl),
          ],

          TrilingualField(
            label: l10n.adminFieldTitle,
            draft: _draft.title,
            maxChars: VideoDraft.titleMaxChars,
            onChanged: _touch,
            enabled: !_busy,
            error: _titleError(),
          ),

          // ADR-0021 D1/D3 — no Order field, and Publish is the primary
          // action: a committee member pastes a link, types a title and
          // publishes. Saving a draft is the secondary path.
          if (!_draft.ownsAlbum) ...[
            EditorGate(
              enabled: !locked,
              child: AgqButton.primary(
                label: l10n.adminSaveChanges,
                onTap: _save,
              ),
            ),
            const SizedBox(height: AGQSpacing.xl),
            // Publish and delete-the-album both belong to the Gallery for this
            // entry. Saying so is better than a control that would quietly
            // take a set of photographs live with it.
            AdminNotice(
              icon: Icons.photo_library_outlined,
              message: l10n.adminVideoSharedAlbum,
              emphasis: true,
            ),
            const SizedBox(height: AGQSpacing.xl),
          ] else if (!published) ...[
            AdminNotice(
              icon: Icons.visibility_outlined,
              message: l10n.adminPublishExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            EditorGate(
              enabled: !locked,
              child: AgqButton.primary(
                label: l10n.adminPublishAction,
                onTap: () => _save(becomes: VideoStatus.published),
              ),
            ),
            const SizedBox(height: AGQSpacing.md),
            EditorGate(
              enabled: !locked,
              child: AgqButton.secondary(
                label: l10n.adminSaveDraft,
                onTap: _save,
              ),
            ),
            const SizedBox(height: AGQSpacing.xl),
          ] else ...[
            EditorGate(
              enabled: !locked,
              child: AgqButton.primary(
                label: l10n.adminSaveChanges,
                onTap: _save,
              ),
            ),
            const SizedBox(height: AGQSpacing.xl),
            AdminNotice(
              icon: Icons.visibility_off_outlined,
              message: l10n.adminUnpublishExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminHoldToConfirm(
              label: l10n.adminUnpublishAction,
              enabled: !locked,
              onConfirmed: () => _save(becomes: VideoStatus.draft),
            ),
            const SizedBox(height: AGQSpacing.xl),
          ],

          if (!_draft.isNew) ...[
            AdminNotice(
              icon: Icons.delete_outline,
              message: l10n.adminDeleteVideoExplains,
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

/// The parsed ID and the real still, so the admin can see which video this is
/// before anybody else does.
class _Preview extends StatelessWidget {
  const _Preview({required this.videoId});

  final String videoId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(text: l10n.adminVideoIdLabel),
        const SizedBox(height: AGQSpacing.sm),
        Text(
          AgqBidi.isolate(videoId),
          style: AGQTypography.numeralOrnament.copyWith(color: AGQColors.fg),
        ),
        const SizedBox(height: AGQSpacing.md),
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              color: AGQColors.surface2,
              borderRadius: BorderRadius.circular(AGQRadii.chip),
              border: Border.all(color: AGQColors.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: Image.network(
              // Derived, never typed: the same call the member list makes.
              YouTubeLink.thumbnailUrl(videoId),
              fit: BoxFit.cover,
              // hqdefault is 480 px wide at source; asking for more decodes
              // nothing extra and costs the memory it asks for.
              cacheWidth: 480,
              errorBuilder: (context, _, _) => const Icon(
                Icons.image_not_supported_outlined,
                size: 24,
                color: AGQColors.fgQuaternary,
              ),
            ),
          ),
        ),
        const SizedBox(height: AGQSpacing.sm),
        ScriptBody(
          text: l10n.adminVideoCheckPicture,
          compact: true,
          latinStyle: AGQTypography.caption,
          color: AGQColors.fgTertiary,
          align: TextAlign.start,
        ),
      ],
    );
  }
}
