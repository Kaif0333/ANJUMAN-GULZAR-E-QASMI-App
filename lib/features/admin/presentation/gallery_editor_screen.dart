import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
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
import '../../gallery/data/gallery_models.dart';
import '../../gallery/data/gallery_photo_pipeline.dart';
import '../../gallery/data/gallery_repository.dart';
import '../../gallery/presentation/gallery_photo.dart';
import '../data/localized_draft.dart';
import 'admin_widgets.dart';
import 'editor_kit.dart';

/// `ADG` — the gallery CMS (`02-SPECIFICATION.md` §6.8), after ADR-0021.
///
/// **D3 — publishing is one action.** A new album opens on an optional title
/// and a primary **Add photographs**. The picker opens at once; when it
/// returns, the album is created *published* and the uploads begin in the
/// same motion. "Keep private for now" is the secondary path for a committee
/// member assembling a large album over days. Nobody saves a draft first.
///
/// **D4 — the Gallery carries documents.** "Add document (PDF)" stands
/// beside the photograph action. PDF only, 20 MB, through the Storage Access
/// Framework, so the merged manifest still declares no media permission.
///
/// **D1 — no visible order.** New items append at the wall-clock
/// millisecond; the committee drags to reorder.
///
/// Three rules from `docs/13` §8 and `docs/14` §7 are built into the screen
/// rather than left to the admin to remember, because a photograph is the one
/// piece of content in this app that can expose a person who never agreed to
/// be in it:
///  * ask before publishing a recognisable photograph, and take particular
///    care with photographs of women;
///  * get permission from a parent for any photograph of a child, and
///    **never publish a child name beside their picture**;
///  * if anyone asks for a photograph to come down, it comes down the same
///    day, without argument.
///
/// The first is stated on the album list and directly above the action that
/// now publishes. The second and third stand with the publish controls of an
/// existing album — a warning somebody scrolled past twenty photographs ago
/// is decoration.
class GalleryEditorScreen extends ConsumerWidget {
  const GalleryEditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = adminLocaleOf(ref.watch(localeControllerProvider));
    final list = ref.watch(adminAlbumsProvider);

    return AdminScaffold(
      title: l10n.adminSectionGallery,
      headerId: 'admin-gallery',
      subtitle: l10n.adminGallerySubtitle,
      children: list.when(
        loading: () => const [AdminSkeletonRows()],
        error: (error, _) => [
          AdminStatePanel(
            icon: Icons.cloud_off_outlined,
            message: galleryListErrorMessage(l10n, error),
            detail: galleryErrorDetail(error),
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(adminAlbumsProvider),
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
    GalleryListState<GalleryAlbum> state,
  ) {
    final offline = state.fromCache;
    return [
      AdminNotice(
        icon: Icons.privacy_tip_outlined,
        message: l10n.adminPhotoConsentWarning,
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
          label: l10n.adminNewAlbum,
          onTap: () => _open(context, GalleryAlbum()),
        ),
        const SizedBox(height: AGQSpacing.xl),
      ],
      if (state.isEmpty)
        AdminStatePanel(
          icon: Icons.photo_library_outlined,
          message: l10n.adminEmptyAlbums,
        )
      else ...[
        for (final album in state.items)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
            child: AdminFadeIn(
              onceId: 'admin-album-${album.id}',
              child: _AlbumRow(
                album: album,
                locale: locale,
                onTap: () => _open(context, album),
              ),
            ),
          ),
        if (state.hasMore) ...[
          const SizedBox(height: AGQSpacing.sm),
          AgqButton.secondary(
            label: l10n.adminShowMore,
            onTap: () => ref.read(adminAlbumLimitProvider.notifier).showMore(),
          ),
        ],
      ],
    ];
  }

  void _open(BuildContext context, GalleryAlbum album) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AlbumEditScreen(album: album)),
    );
  }
}

class _AlbumRow extends StatelessWidget {
  const _AlbumRow({
    required this.album,
    required this.locale,
    required this.onTap,
  });

  final GalleryAlbum album;
  final AdminLocale locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = album.title.resolve(locale) ?? l10n.adminUntitled;
    final published = album.status == GalleryStatus.published;
    return AdminPanel(
      onTap: onTap,
      semanticLabel: title,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AGQRadii.chip),
            child: SizedBox(
              width: AGQSpacing.rowAvatar,
              height: AGQSpacing.rowAvatar,
              child: ColoredBox(
                color: AGQColors.surface2,
                child: GalleryPhoto(
                  url: album.coverUrl,
                  decodeWidth: AGQSpacing.rowAvatar,
                ),
              ),
            ),
          ),
          const SizedBox(width: AGQSpacing.lg),
          Expanded(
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
                      label: published
                          ? l10n.adminStatusPublished
                          : l10n.adminStatusDraft,
                      live: published,
                    ),
                  ],
                ),
                const SizedBox(height: AGQSpacing.xxs),
                Text(
                  AgqBidi.isolate(galleryAlbumCountLabel(l10n, album)),
                  style: AGQTypography.numeralOrnament.copyWith(
                    color: AGQColors.fgTertiary,
                  ),
                ),
                // FR-180 said out loud. A published album with no
                // PHOTOGRAPH is invisible to members — documents alone do
                // not show it — and an admin who does not know that reports
                // it as a bug.
                if (published &&
                    album.photoCount == 0 &&
                    album.documentCount == 0) ...[
                  const SizedBox(height: AGQSpacing.xs),
                  ScriptBody(
                    text: album.itemCount == 0
                        ? l10n.adminAlbumHiddenEmpty
                        : l10n.adminGalleryHiddenNoPhotos,
                    compact: true,
                    latinStyle: AGQTypography.caption,
                    color: AGQColors.fgTertiary,
                    align: TextAlign.start,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// One album
// ═══════════════════════════════════════════════════════════════════════════

class AlbumEditScreen extends ConsumerStatefulWidget {
  const AlbumEditScreen({super.key, required this.album});

  final GalleryAlbum album;

  @override
  ConsumerState<AlbumEditScreen> createState() => _AlbumEditScreenState();
}

class _AlbumEditScreenState extends ConsumerState<AlbumEditScreen> {
  late GalleryAlbum _album = widget.album;

  /// Set once the album exists in Firestore. Everything to do with items is
  /// gated on it: a Storage path is `gallery/{albumId}/…`, so there is
  /// nowhere to put a file until the album has an id. For a new album it is
  /// filled by [_ensureAlbum] on the way back from the picker.
  String? _albumId;

  /// ADR-0021 D3 — the secondary path. Off by default: the first upload
  /// publishes.
  bool _keepPrivate = false;

  /// Whether the album has a cover, as this screen last knew it. The first
  /// photograph into a coverless album becomes the cover in its own batch,
  /// so the card members see is never the empty glyph.
  late bool _hasCover = widget.album.coverUrl.isNotEmpty;

  bool _dirty = false;
  bool _busy = false;
  bool _showErrors = false;

  /// The upload queue lives in this State rather than in a provider on
  /// purpose: it is bound to this screen being open. Leaving stops it, which
  /// is the behaviour an admin expects and the only one that makes
  /// "cancelled leaves nothing behind" true.
  final List<GalleryUploadTask> _uploads = [];
  bool _draining = false;
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    _albumId = widget.album.id;
  }

  @override
  void dispose() {
    _stopped = true;
    super.dispose();
  }

  bool get _uploadsPending => _uploads.any(
    (t) => t.phase != GalleryUploadPhase.done && t.error == null,
  );

  void _touch() {
    _dirty = true;
    // Errors appear on the first save attempt and clear as they are fixed;
    // never mid-keystroke before that (FR-500).
    if (_showErrors) setState(() {});
  }

  GalleryRepository? _repo(AppLocalizations l10n) {
    final repo = ref.read(galleryRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
    }
    return repo;
  }

  String? _titleError() {
    if (!_showErrors) return null;
    final l10n = AppLocalizations.of(context);
    // A new album may be untitled — it is named by its date. What it may
    // not be is titled in Urdu alone (FR-272).
    if (_album.isNew && _album.title.isEmpty) return null;
    if (!_album.title.has(AdminLocale.en)) return l10n.adminErrEnglishMissing;
    if (_album.title.longest > GalleryAlbum.titleMaxChars) {
      return l10n.adminErrTooLong;
    }
    return null;
  }

  // ── album save / publish / delete ────────────────────────────────────────

  /// ADR-0021 D3 — `Album · 19 Aug 2026`, in all three languages at once so
  /// the record carries no `missingLocales` and every reader sees their own.
  static LocalizedDraft _dateTitle(DateTime now) {
    String titled(Locale locale) {
      final l10n = lookupAppLocalizations(locale);
      return l10n.adminGalleryAlbumDateTitle(galleryAlbumDate(l10n, now));
    }

    return LocalizedDraft(
      en: titled(const Locale('en')),
      ur: titled(const Locale('ur')),
      urLatn: titled(
        const Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
      ),
    );
  }

  /// Creates the album if it does not exist yet, and returns its id.
  ///
  /// Called on the way back from the picker — never before it, so backing
  /// out of the picker leaves nothing behind. Status is `published` unless
  /// the admin asked to keep it private.
  Future<String?> _ensureAlbum(
    AppLocalizations l10n,
    GalleryRepository repo,
  ) async {
    final existing = _albumId;
    if (existing != null) return existing;

    setState(() => _showErrors = true);
    if (_album.title.isEmpty) {
      // Date-title lives in the draft too, so the field shows what was saved.
      final generated = _dateTitle(DateTime.now());
      for (final locale in AdminLocale.values) {
        _album.title.set(locale, generated[locale]);
      }
    }
    _album.status = _keepPrivate
        ? GalleryStatus.draft
        : GalleryStatus.published;
    if (_album.validate().isNotEmpty) {
      editorMessage(context, l10n.adminFixFields, failed: true);
      return null;
    }

    setState(() => _busy = true);
    try {
      final id = await repo.saveAlbum(_album);
      if (!mounted) return null;
      _dirty = false;
      setState(() {
        _albumId = id;
        _album = GalleryAlbum(
          id: id,
          title: _album.title,
          coverUrl: _album.coverUrl,
          eventId: _album.eventId,
          status: _album.status,
          createdAt: _album.createdAt,
        );
      });
      editorMessage(
        context,
        _keepPrivate
            ? l10n.adminGalleryCreatedDraft
            : l10n.adminGalleryCreatedPublished,
      );
      return id;
    } on GalleryFailure catch (failure) {
      if (!mounted) return null;
      editorMessage(
        context,
        galleryFailureMessage(l10n, failure),
        failed: true,
      );
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save({GalleryStatus? becomes, bool close = true}) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _showErrors = true);

    final previous = _album.status;
    if (becomes != null) _album.status = becomes;
    if (_album.validate().isNotEmpty) {
      _album.status = previous;
      editorMessage(context, l10n.adminFixFields, failed: true);
      return;
    }

    final repo = _repo(l10n);
    if (repo == null) return;
    setState(() => _busy = true);
    try {
      final id = await repo.saveAlbum(_album);
      if (!mounted) return;
      _dirty = false;
      setState(() {
        _albumId = id;
        _album = GalleryAlbum(
          id: id,
          title: _album.title,
          coverUrl: _album.coverUrl,
          itemCount: _album.itemCount,
          photoCount: _album.photoCount,
          documentCount: _album.documentCount,
          eventId: _album.eventId,
          status: _album.status,
          createdAt: _album.createdAt,
        );
      });
      editorMessage(context, l10n.adminSaved);
      if (close && becomes != null) Navigator.of(context).pop();
    } on GalleryFailure catch (failure) {
      if (!mounted) return;
      _album.status = previous;
      editorMessage(
        context,
        galleryFailureMessage(l10n, failure),
        failed: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final id = _albumId;
    if (id == null) return;
    final repo = _repo(l10n);
    if (repo == null) return;
    setState(() => _busy = true);
    try {
      await repo.deleteAlbum(id);
      if (!mounted) return;
      _dirty = false;
      editorMessage(context, l10n.adminDeleted);
      Navigator.of(context).pop();
    } on GalleryFailure catch (failure) {
      if (!mounted) return;
      editorMessage(
        context,
        galleryFailureMessage(l10n, failure),
        failed: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recount() async {
    final l10n = AppLocalizations.of(context);
    final id = _albumId;
    if (id == null) return;
    final repo = _repo(l10n);
    if (repo == null) return;
    setState(() => _busy = true);
    try {
      final count = await repo.recount(id);
      if (!mounted) return;
      editorMessage(
        context,
        l10n.adminRecounted(galleryPhotoCountLabel(l10n, count)),
      );
    } on GalleryFailure catch (failure) {
      if (!mounted) return;
      editorMessage(
        context,
        galleryFailureMessage(l10n, failure),
        failed: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── photographs and documents ────────────────────────────────────────────

  /// The one action (ADR-0021 D3): picker first, album second, uploads
  /// third — all from a single tap.
  Future<void> _addPhotos(List<GalleryItem> existing) async {
    final l10n = AppLocalizations.of(context);
    final repo = _repo(l10n);
    if (repo == null) return;

    final List<PickedPhoto> picked;
    try {
      picked = await GalleryPhotoPipeline.pick();
    } catch (_) {
      if (!mounted) return;
      editorMessage(context, l10n.adminPickerFailed, failed: true);
      return;
    }
    // An empty selection means they backed out. That is not an error and must
    // not be reported as one — and no album is created for it.
    if (picked.isEmpty || !mounted) return;

    final id = await _ensureAlbum(l10n, repo);
    if (id == null || !mounted) return;

    var next = _nextSortOrder(existing);
    setState(() {
      _stopped = false;
      for (final photo in picked) {
        _uploads.add(
          GalleryUploadTask(
            id: repo.newItemId(id),
            sourcePath: photo.path,
            label: photo.label,
            sortOrder: next++,
          ),
        );
      }
    });
    await _drain(id, repo);
  }

  /// ADR-0021 D4. `FileType.custom` + `pdf` routes the Android implementation
  /// to `ACTION_OPEN_DOCUMENT` — the Storage Access Framework — which needs
  /// no storage permission. The 20 MB cap is checked here, before anything is
  /// queued, because Storage refuses an oversize object with a bare
  /// `unauthorized` that names nothing.
  Future<void> _addDocument(List<GalleryItem> existing) async {
    final l10n = AppLocalizations.of(context);
    final repo = _repo(l10n);
    if (repo == null) return;

    final PlatformFile? file;
    try {
      file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
    } catch (_) {
      if (!mounted) return;
      editorMessage(context, l10n.adminPickerFailed, failed: true);
      return;
    }
    if (file == null || !mounted) return;

    final path = file.path;
    if (path == null) {
      editorMessage(context, l10n.adminPickerFailed, failed: true);
      return;
    }
    final int size;
    try {
      size = await file.length();
    } catch (_) {
      if (!mounted) return;
      editorMessage(context, l10n.adminUploadUnreadable, failed: true);
      return;
    }
    if (!mounted) return;
    if (size >= GalleryRepository.documentMaxBytes) {
      editorMessage(context, l10n.adminGalleryDocumentTooLarge, failed: true);
      return;
    }

    final label = file.name;
    final id = await _ensureAlbum(l10n, repo);
    if (id == null || !mounted) return;

    setState(() {
      _stopped = false;
      _uploads.add(
        GalleryUploadTask(
          id: repo.newItemId(id),
          sourcePath: path,
          label: label,
          sortOrder: _nextSortOrder(existing),
          kind: GalleryItemKind.document,
        ),
      );
    });
    await _drain(id, repo);
  }

  /// ADR-0021 D1 — new items append at the wall-clock millisecond. Clamped
  /// above everything already in the album (and already queued) so a device
  /// clock that runs slow can never insert a new photograph ahead of an old
  /// one; each file in one batch gets the next millisecond.
  int _nextSortOrder(List<GalleryItem> existing) {
    var highest = 0;
    for (final item in existing) {
      if (item.sortOrder > highest) highest = item.sortOrder;
    }
    for (final task in _uploads) {
      if (task.sortOrder > highest) highest = task.sortOrder;
    }
    return math.max(DateTime.now().millisecondsSinceEpoch, highest + 1);
  }

  /// One file at a time. Forty parallel uploads on an Indian mobile
  /// connection is how every one of them times out; sequential also means the
  /// per-file progress row is telling the truth about what is happening.
  Future<void> _drain(String albumId, GalleryRepository repo) async {
    if (_draining) return;
    _draining = true;
    try {
      while (mounted && !_stopped) {
        GalleryUploadTask? next;
        for (final task in _uploads) {
          if (task.phase == GalleryUploadPhase.waiting) {
            next = task;
            break;
          }
        }
        if (next == null) break;
        await _upload(albumId, repo, next);
      }
    } finally {
      _draining = false;
    }
  }

  Future<void> _upload(
    String albumId,
    GalleryRepository repo,
    GalleryUploadTask task,
  ) async {
    setState(() {
      task.phase = GalleryUploadPhase.preparing;
      task.progress = 0;
      task.error = null;
    });
    void progress(double fraction) {
      if (!mounted) return;
      final phase = fraction > 0
          ? GalleryUploadPhase.uploading
          : GalleryUploadPhase.preparing;
      // Throttled to two-percent steps: Storage emits a snapshot per
      // chunk, and rebuilding a forty-row list on each one is jank for a
      // bar nobody can read at that resolution.
      if (phase == task.phase && (fraction - task.progress).abs() < 0.02) {
        task.progress = fraction;
        return;
      }
      setState(() {
        task.phase = phase;
        task.progress = fraction;
      });
    }

    try {
      if (task.kind == GalleryItemKind.document) {
        await repo.addDocument(
          albumId: albumId,
          itemId: task.id,
          sourcePath: task.sourcePath,
          name: _documentName(task.label),
          sortOrder: task.sortOrder,
          onProgress: progress,
        );
      } else {
        final asCover = !_hasCover;
        await repo.addPhoto(
          albumId: albumId,
          itemId: task.id,
          sourcePath: task.sourcePath,
          sortOrder: task.sortOrder,
          asCover: asCover,
          onProgress: progress,
        );
        if (asCover) _hasCover = true;
      }
      if (!mounted) return;
      setState(() {
        task.phase = GalleryUploadPhase.done;
        task.progress = 1;
      });
    } on PhotoPreparationException catch (e) {
      if (!mounted) return;
      setState(() {
        task.phase = GalleryUploadPhase.failed;
        task.error = e.reason;
      });
    } on GalleryFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        task.phase = GalleryUploadPhase.failed;
        task.error = switch (failure.kind) {
          GalleryFailureKind.permissionDenied => GalleryUploadError.refused,
          GalleryFailureKind.offline => GalleryUploadError.offline,
          GalleryFailureKind.notSignedIn => GalleryUploadError.refused,
          _ => GalleryUploadError.unknown,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        task.phase = GalleryUploadPhase.failed;
        task.error = GalleryUploadError.unknown;
      });
    }
  }

  /// `majlis_programme_1447.pdf` → `majlis programme 1447`: the picker's
  /// file name with its extension dropped and its separators opened, which
  /// is the best first guess at what a member should see. The admin can
  /// rename it afterwards.
  static String _documentName(String fileName) {
    var name = fileName;
    final dot = name.lastIndexOf('.');
    if (dot > 0) name = name.substring(0, dot);
    name = name.replaceAll(RegExp(r'[_\-]+'), ' ').trim();
    if (name.length > GalleryItem.nameMaxChars) {
      name = name.substring(0, GalleryItem.nameMaxChars).trim();
    }
    return name.isEmpty ? fileName : name;
  }

  /// **FR-326** — a failed file is retried on its own, never by restarting the
  /// batch. The thirty-nine that worked are already saved.
  Future<void> _retry(GalleryUploadTask task) async {
    final l10n = AppLocalizations.of(context);
    final id = _albumId;
    final repo = _repo(l10n);
    if (id == null || repo == null) return;
    setState(() {
      _stopped = false;
      task.phase = GalleryUploadPhase.waiting;
      task.error = null;
    });
    await _drain(id, repo);
  }

  void _stop() {
    setState(() {
      _stopped = true;
      for (final task in _uploads) {
        if (task.phase == GalleryUploadPhase.waiting) {
          task.phase = GalleryUploadPhase.failed;
          task.error = GalleryUploadError.cancelled;
        }
      }
    });
  }

  void _clearFinished() {
    setState(() => _uploads.removeWhere((t) => t.isFinished));
  }

  Future<void> _reorder(
    List<GalleryItem> items,
    int oldIndex,
    int newIndex,
  ) async {
    final l10n = AppLocalizations.of(context);
    final id = _albumId;
    final repo = _repo(l10n);
    if (id == null || repo == null) return;
    final moved = [...items];
    // `onReorderItem` — not the deprecated `onReorder` — hands over an index
    // that is ALREADY adjusted for the removal, so a downward move needs no
    // correction here. Subtracting one as well would put the photograph a
    // place short of where the finger left it.
    moved.insert(newIndex, moved.removeAt(oldIndex));
    try {
      await repo.saveOrder(albumId: id, ordered: moved);
    } on GalleryFailure catch (failure) {
      if (!mounted) return;
      editorMessage(
        context,
        galleryFailureMessage(l10n, failure),
        failed: true,
      );
    }
  }

  // ── build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final id = _albumId;
    final published = _album.status == GalleryStatus.published;
    final albums = ref.watch(adminAlbumsProvider);
    final offline = albums.value?.fromCache ?? false;
    final locked = _busy || offline;
    final items = id == null
        ? const AsyncValue<GalleryListState<GalleryItem>>.data(
            GalleryListState(items: [], fromCache: false, hasMore: false),
          )
        : ref.watch(albumItemsProvider(id));
    final existing = items.value?.items ?? const <GalleryItem>[];

    // The stored album document, live from the same stream the list uses.
    //
    // `_album` is the DRAFT — the title being typed — and its counts are
    // whatever they were when this screen opened, which stops being true the
    // moment the first photograph uploads. Anything the server owns is read
    // from here instead: the count that decides the publish warning, and the
    // count that decides whether `itemCount` may safely be decremented (the
    // rules refuse `itemCount < 0` outright).
    GalleryAlbum? stored;
    if (id != null) {
      for (final album in albums.value?.items ?? const <GalleryAlbum>[]) {
        if (album.id == id) {
          stored = album;
          break;
        }
      }
    }
    final itemCount = stored?.itemCount ?? existing.length;
    final photoCount =
        stored?.photoCount ??
        existing.where((i) => i.kind == GalleryItemKind.photo).length;
    final documentCount =
        stored?.documentCount ??
        existing.where((i) => i.kind == GalleryItemKind.document).length;
    final coverUrl = stored?.coverUrl ?? _album.coverUrl;

    return PopScope(
      canPop: !_dirty && !_uploadsPending,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_uploadsPending) {
          editorMessage(context, l10n.adminUploadsRunning, failed: true);
          return;
        }
        if (!_dirty) return;
        final navigator = Navigator.of(context);
        if (await confirmDiscard(context)) navigator.pop();
      },
      child: AdminScaffold(
        title: id == null ? l10n.adminNewAlbum : l10n.adminEditAlbum,
        headerId: 'admin-album-edit',
        children: [
          if (id == null)
            AdminNotice(
              icon: Icons.bolt_outlined,
              message: l10n.adminGalleryQuickPublishExplains,
              emphasis: true,
            )
          else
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
            label: l10n.adminFieldAlbumTitle,
            draft: _album.title,
            maxChars: GalleryAlbum.titleMaxChars,
            optional: id == null,
            onChanged: _touch,
            enabled: !_busy,
            error: _titleError(),
          ),

          if (id == null) ...[
            // ── a NEW album: the one action ────────────────────────────
            EditorSwitchRow(
              label: l10n.adminGalleryKeepPrivate,
              value: _keepPrivate,
              enabled: !locked,
              onChanged: (v) => setState(() => _keepPrivate = v),
            ),
            const SizedBox(height: AGQSpacing.sm),
            AdminNotice(
              icon: Icons.lock_outline,
              message: l10n.adminGalleryKeepPrivateExplains,
            ),
            const SizedBox(height: AGQSpacing.section),
          ] else ...[
            EditorGate(
              enabled: !locked,
              child: AgqButton.secondary(
                label: l10n.adminSaveChanges,
                onTap: () => _save(close: false),
              ),
            ),
            const SizedBox(height: AGQSpacing.section),
          ],

          // ── photographs and documents ──────────────────────────────────
          Eyebrow(text: l10n.adminSectionPhotographs),
          const SizedBox(height: AGQSpacing.md),
          AdminNotice(
            icon: Icons.privacy_tip_outlined,
            message: l10n.adminPhotoConsentWarning,
            emphasis: true,
          ),
          const SizedBox(height: AGQSpacing.md),
          EditorGate(
            enabled: !locked,
            child: AgqButton.primary(
              label: l10n.adminAddPhotographs,
              onTap: () => _addPhotos(existing),
            ),
          ),
          const SizedBox(height: AGQSpacing.lg),
          AdminNotice(
            icon: Icons.picture_as_pdf_outlined,
            message: l10n.adminGalleryDocumentExplains,
          ),
          const SizedBox(height: AGQSpacing.md),
          EditorGate(
            enabled: !locked,
            child: AgqButton.secondary(
              label: l10n.adminGalleryAddDocument,
              onTap: () => _addDocument(existing),
            ),
          ),
          const SizedBox(height: AGQSpacing.lg),

          if (_uploads.isNotEmpty) ...[
            _UploadList(
              tasks: _uploads,
              onRetry: _retry,
              onStop: _uploadsPending ? _stop : null,
              onClear: _uploads.any((t) => t.isFinished)
                  ? _clearFinished
                  : null,
            ),
            const SizedBox(height: AGQSpacing.lg),
          ],

          if (id != null) ...[
            items.when(
              loading: () => const AdminSkeletonRows(count: 3),
              error: (error, _) => AdminStatePanel(
                icon: Icons.cloud_off_outlined,
                message: galleryListErrorMessage(l10n, error),
                detail: galleryErrorDetail(error),
                actionLabel: l10n.actionRetry,
                onAction: () => ref.invalidate(albumItemsProvider(id)),
              ),
              // PHOTOGRAPHS AND DOCUMENTS. A `youtube` item is a video the
              // Videos editor owns, and it used to be drawn here as an
              // ordinary photograph — its thumbUrl is a valid i.ytimg URL,
              // so it even looked right. Opening it gave a permanently
              // broken preview (a youtube item's `url` is the bare 11-char
              // id, not an image), "set as cover" wrote that id onto the
              // album, and "delete this photograph" destroyed the Videos
              // feature's only record of the video. Filtering here is the
              // fix; the notice below tells the admin where those items
              // actually live.
              data: (state) {
                final shown = state.items
                    .where(
                      (i) => i.kind == GalleryItemKind.photo || i.isDocument,
                    )
                    .toList();
                final others = state.items.length - shown.length;
                if (shown.isEmpty) {
                  return AdminStatePanel(
                    icon: Icons.photo_outlined,
                    message: others > 0
                        ? l10n.adminAlbumVideosOnly
                        : l10n.adminEmptyPhotographs,
                  );
                }
                return Column(
                  children: [
                    _ItemList(
                      albumId: id,
                      items: shown,
                      coverUrl: coverUrl,
                      itemCount: itemCount,
                      onReorder: (from, to) => _reorder(shown, from, to),
                      onCoverChanged: (url) => setState(() {
                        _album.coverUrl = url;
                        _hasCover = url.isNotEmpty;
                      }),
                    ),
                    if (others > 0) ...[
                      const SizedBox(height: AGQSpacing.md),
                      AdminNotice(
                        icon: Icons.play_circle_outline,
                        message: l10n.adminAlbumHasVideos,
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminNotice(icon: Icons.swap_vert, message: l10n.adminReorderHint),
            const SizedBox(height: AGQSpacing.section),

            // ── publish ──────────────────────────────────────────────────
            // Everything the committee owes the people in these photographs,
            // stated at the moment of the decision rather than in a document.
            AdminNotice(
              icon: Icons.child_care_outlined,
              message: l10n.adminChildPhotoWarning,
              emphasis: true,
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminNotice(
              icon: Icons.delete_sweep_outlined,
              message: l10n.adminPhotoRemovalPromise,
            ),
            const SizedBox(height: AGQSpacing.lg),

            if (!published) ...[
              if (photoCount == 0 && documentCount == 0) ...[
                AdminNotice(
                  icon: Icons.visibility_off_outlined,
                  message: l10n.adminPublishEmptyAlbum,
                  emphasis: true,
                ),
                const SizedBox(height: AGQSpacing.md),
              ],
              // A plain primary, not a hold: publishing is the quick path
              // now (ADR-0021 D3). Unpublishing and deleting keep the hold.
              EditorGate(
                enabled: !locked,
                child: AgqButton.primary(
                  label: l10n.adminPublishAction,
                  onTap: () => _save(becomes: GalleryStatus.published),
                ),
              ),
              const SizedBox(height: AGQSpacing.xl),
            ] else ...[
              AdminNotice(
                icon: Icons.visibility_off_outlined,
                message: l10n.adminUnpublishExplains,
              ),
              const SizedBox(height: AGQSpacing.md),
              AdminHoldToConfirm(
                label: l10n.adminUnpublishAction,
                enabled: !locked,
                onConfirmed: () => _save(becomes: GalleryStatus.draft),
              ),
              const SizedBox(height: AGQSpacing.xl),
            ],

            AdminNotice(
              icon: Icons.calculate_outlined,
              message: l10n.adminRecountExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            EditorGate(
              enabled: !locked,
              child: AgqButton.secondary(
                label: l10n.adminRecountAction,
                onTap: _recount,
              ),
            ),
            const SizedBox(height: AGQSpacing.xl),

            AdminNotice(
              icon: Icons.delete_outline,
              message: l10n.adminDeleteAlbumExplains,
            ),
            const SizedBox(height: AGQSpacing.md),
            AdminHoldToConfirm(
              label: l10n.adminDeleteAlbumAction,
              enabled: !locked,
              onConfirmed: _delete,
            ),
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Upload progress
// ═══════════════════════════════════════════════════════════════════════════

/// **FR-326** — one visible progress row per file, and a failure that stops
/// exactly one of them. `docs/14` §7 promises the committee this in as many
/// words: "if one fails, retry that one — the others are already saved".
class _UploadList extends StatelessWidget {
  const _UploadList({
    required this.tasks,
    required this.onRetry,
    required this.onStop,
    required this.onClear,
  });

  final List<GalleryUploadTask> tasks;
  final Future<void> Function(GalleryUploadTask) onRetry;
  final VoidCallback? onStop;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final done = tasks.where((t) => t.phase == GalleryUploadPhase.done).length;
    final stop = onStop;
    final clear = onClear;
    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AgqBidi.isolate(l10n.adminUploadProgress(done, tasks.length)),
                  style: AGQTypography.numeralOrnament.copyWith(
                    color: AGQColors.fgSecondary,
                  ),
                ),
              ),
              if (stop != null)
                _TextAction(label: l10n.adminUploadStop, onTap: stop)
              else if (clear != null)
                _TextAction(label: l10n.adminUploadClear, onTap: clear),
            ],
          ),
          const SizedBox(height: AGQSpacing.md),
          for (final task in tasks)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
              child: _UploadRow(task: task, onRetry: () => onRetry(task)),
            ),
        ],
      ),
    );
  }
}

class _UploadRow extends StatelessWidget {
  const _UploadRow({required this.task, required this.onRetry});

  final GalleryUploadTask task;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final failed = task.phase == GalleryUploadPhase.failed;
    final done = task.phase == GalleryUploadPhase.done;
    final document = task.kind == GalleryItemKind.document;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              done
                  ? Icons.check_circle_outline
                  : (failed
                        ? Icons.error_outline
                        : (document
                              ? Icons.picture_as_pdf_outlined
                              : Icons.cloud_upload_outlined)),
              size: 18,
              color: failed ? AGQColors.errorFg : AGQColors.fgTertiary,
            ),
            const SizedBox(width: AGQSpacing.sm),
            Expanded(
              // A file name is unknown-script user content and must never be
              // reordered by the surrounding paragraph (`06 §9.4` rule 4).
              child: Text(
                AgqBidi.isolate(task.label),
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: AGQTypography.caption.copyWith(
                  color: AGQColors.fgSecondary,
                ),
              ),
            ),
            if (failed) ...[
              const SizedBox(width: AGQSpacing.sm),
              _TextAction(label: l10n.actionRetry, onTap: onRetry),
            ],
          ],
        ),
        const SizedBox(height: AGQSpacing.xs),
        if (failed)
          ScriptBody(
            text: uploadErrorMessage(l10n, task.error, document: document),
            compact: true,
            latinStyle: AGQTypography.caption,
            color: AGQColors.errorFg,
            align: TextAlign.start,
          )
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(AGQRadii.badge),
            child: LinearProgressIndicator(
              value: task.progress,
              minHeight: 3,
              backgroundColor: AGQColors.surface4,
              valueColor: const AlwaysStoppedAnimation<Color>(AGQColors.red500),
            ),
          ),
      ],
    );
  }
}

/// A plain text button, sized to the 48 dp floor. `TextButton` would bring
/// Material's own colour scheme with it.
class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AGQSpacing.tapTarget,
            minWidth: AGQSpacing.tapTarget,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AGQSpacing.sm,
          ),
          child: ScriptBody(
            text: label,
            compact: true,
            color: AGQColors.red300,
            align: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// The items already in the album
// ═══════════════════════════════════════════════════════════════════════════

class _ItemList extends StatelessWidget {
  const _ItemList({
    required this.albumId,
    required this.items,
    required this.coverUrl,
    required this.itemCount,
    required this.onReorder,
    required this.onCoverChanged,
  });

  final String albumId;
  final List<GalleryItem> items;
  final String coverUrl;
  final int itemCount;
  final void Function(int oldIndex, int newIndex) onReorder;
  final ValueChanged<String> onCoverChanged;

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: true,
      padding: EdgeInsets.zero,
      itemCount: items.length,
      onReorderItem: onReorder,
      itemBuilder: (context, i) {
        final item = items[i];
        return Padding(
          key: ValueKey(item.id),
          padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
          child: _ItemRow(
            albumId: albumId,
            item: item,
            isCover: coverUrl.isNotEmpty && coverUrl == item.url,
            itemCount: itemCount,
            onCoverChanged: onCoverChanged,
          ),
        );
      },
    );
  }
}

class _ItemRow extends ConsumerWidget {
  const _ItemRow({
    required this.albumId,
    required this.item,
    required this.isCover,
    required this.itemCount,
    required this.onCoverChanged,
  });

  final String albumId;
  final GalleryItem item;
  final bool isCover;
  final int itemCount;
  final ValueChanged<String> onCoverChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = adminLocaleOf(ref.watch(localeControllerProvider));
    if (item.isDocument) {
      final name = item.name.isEmpty ? l10n.galleryFileTypePdf : item.name;
      return AdminPanel(
        padding: AGQInsets.cardCompact,
        semanticLabel: name,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DocumentEditScreen(
              albumId: albumId,
              item: item,
              itemCount: itemCount,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: AGQSpacing.rowAvatar,
              height: AGQSpacing.rowAvatar,
              decoration: BoxDecoration(
                color: AGQColors.surface4,
                borderRadius: BorderRadius.circular(AGQRadii.chip),
                border: Border.all(color: AGQColors.hairline),
              ),
              child: const Icon(
                Icons.picture_as_pdf_outlined,
                size: 24,
                color: AGQColors.fgSecondary,
              ),
            ),
            const SizedBox(width: AGQSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ScriptBody(
                    text: name,
                    compact: true,
                    latinStyle: AGQTypography.bodySm,
                    color: AGQColors.fgSecondary,
                    align: TextAlign.start,
                  ),
                  const SizedBox(height: AGQSpacing.xs),
                  EditorStatusPill(label: l10n.galleryFileTypePdf),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final caption = item.caption.resolve(locale);
    return AdminPanel(
      padding: AGQInsets.cardCompact,
      semanticLabel: caption ?? l10n.adminSectionPhotographs,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PhotoEditScreen(
            albumId: albumId,
            item: item,
            isCover: isCover,
            itemCount: itemCount,
            onCoverChanged: onCoverChanged,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AGQRadii.chip),
            child: SizedBox(
              width: AGQSpacing.rowAvatar,
              height: AGQSpacing.rowAvatar,
              child: GalleryPhoto(
                url: item.thumbUrl.isEmpty ? item.url : item.thumbUrl,
                decodeWidth: AGQSpacing.rowAvatar,
              ),
            ),
          ),
          const SizedBox(width: AGQSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isCover) ...[
                  EditorStatusPill(label: l10n.adminCoverLabel, live: true),
                  const SizedBox(height: AGQSpacing.xs),
                ],
                ScriptBody(
                  text: caption ?? l10n.adminNoCaption,
                  compact: true,
                  latinStyle: AGQTypography.bodySm,
                  color: caption == null
                      ? AGQColors.fgQuaternary
                      : AGQColors.fgSecondary,
                  align: TextAlign.start,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// One photograph
// ═══════════════════════════════════════════════════════════════════════════

class PhotoEditScreen extends ConsumerStatefulWidget {
  const PhotoEditScreen({
    super.key,
    required this.albumId,
    required this.item,
    required this.isCover,
    required this.itemCount,
    required this.onCoverChanged,
  });

  final String albumId;
  final GalleryItem item;
  final bool isCover;
  final int itemCount;
  final ValueChanged<String> onCoverChanged;

  @override
  ConsumerState<PhotoEditScreen> createState() => _PhotoEditScreenState();
}

class _PhotoEditScreenState extends ConsumerState<PhotoEditScreen> {
  late final LocalizedDraft _caption = widget.item.caption.copy();
  bool _dirty = false;
  bool _busy = false;

  GalleryRepository? _repo(AppLocalizations l10n) {
    final repo = ref.read(galleryRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
    }
    return repo;
  }

  Future<void> _saveCaption() async {
    final l10n = AppLocalizations.of(context);
    final repo = _repo(l10n);
    if (repo == null) return;
    setState(() => _busy = true);
    try {
      await repo.saveCaption(
        albumId: widget.albumId,
        item: widget.item,
        caption: _caption,
      );
      if (!mounted) return;
      _dirty = false;
      editorMessage(context, l10n.adminSaved);
      Navigator.of(context).pop();
    } on GalleryFailure catch (failure) {
      if (!mounted) return;
      editorMessage(
        context,
        galleryFailureMessage(l10n, failure),
        failed: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setCover({required bool clear}) async {
    final l10n = AppLocalizations.of(context);
    final repo = _repo(l10n);
    if (repo == null) return;
    setState(() => _busy = true);
    try {
      // The 480 px derivative when there is one (docs/04 §7.4 caps covers at
      // 800 px); a YouTube still has none and is already small.
      final url = clear
          ? ''
          : (widget.item.thumbUrl.isNotEmpty
                ? widget.item.thumbUrl
                : widget.item.url);
      await repo.setCover(albumId: widget.albumId, url: url);
      if (!mounted) return;
      widget.onCoverChanged(url);
      editorMessage(context, l10n.adminSaved);
      Navigator.of(context).pop();
    } on GalleryFailure catch (failure) {
      if (!mounted) return;
      editorMessage(
        context,
        galleryFailureMessage(l10n, failure),
        failed: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final repo = _repo(l10n);
    if (repo == null) return;
    setState(() => _busy = true);
    try {
      await repo.deleteItem(
        albumId: widget.albumId,
        item: widget.item,
        knownItemCount: widget.itemCount,
        wasCover: widget.isCover,
      );
      if (!mounted) return;
      _dirty = false;
      if (widget.isCover) widget.onCoverChanged('');
      editorMessage(context, l10n.adminDeleted);
      Navigator.of(context).pop();
    } on GalleryFailure catch (failure) {
      if (!mounted) return;
      editorMessage(
        context,
        galleryFailureMessage(l10n, failure),
        failed: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final offline = ref.watch(adminAlbumsProvider).value?.fromCache ?? false;
    final locked = _busy || offline;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_dirty) return;
        final navigator = Navigator.of(context);
        if (await confirmDiscard(context)) navigator.pop();
      },
      child: AdminScaffold(
        title: l10n.adminEditPhotograph,
        headerId: 'admin-photo-edit',
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AGQRadii.card),
            child: AspectRatio(
              aspectRatio: 1,
              child: ColoredBox(
                color: AGQColors.surface2,
                child: GalleryPhoto(
                  url: widget.item.url,
                  fit: BoxFit.contain,
                  decodeWidth: MediaQuery.sizeOf(context).width,
                ),
              ),
            ),
          ),
          const SizedBox(height: AGQSpacing.xl),

          // The single most important sentence on this screen, directly above
          // the box the name would be typed into.
          AdminNotice(
            icon: Icons.child_care_outlined,
            message: l10n.adminChildNameWarning,
            emphasis: true,
          ),
          const SizedBox(height: AGQSpacing.xl),

          TrilingualField(
            label: l10n.adminFieldCaption,
            draft: _caption,
            maxChars: GalleryItem.captionMaxChars,
            optional: true,
            onChanged: () => _dirty = true,
            enabled: !_busy,
          ),

          EditorGate(
            enabled: !locked,
            child: AgqButton.primary(
              label: l10n.adminSaveChanges,
              onTap: _saveCaption,
            ),
          ),
          const SizedBox(height: AGQSpacing.section),

          AdminNotice(
            icon: Icons.image_outlined,
            message: l10n.adminCoverExplains,
          ),
          const SizedBox(height: AGQSpacing.md),
          EditorGate(
            enabled: !locked,
            child: AgqButton.secondary(
              label: widget.isCover
                  ? l10n.adminClearCoverAction
                  : l10n.adminSetCoverAction,
              onTap: () => _setCover(clear: widget.isCover),
            ),
          ),
          const SizedBox(height: AGQSpacing.section),

          AdminNotice(
            icon: Icons.delete_outline,
            message: l10n.adminDeletePhotographExplains,
          ),
          const SizedBox(height: AGQSpacing.md),
          AdminHoldToConfirm(
            label: l10n.adminDeletePhotographAction,
            enabled: !locked,
            onConfirmed: _delete,
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// One document
// ═══════════════════════════════════════════════════════════════════════════

/// Rename or delete one PDF (ADR-0021 D4). There is no cover action — a
/// document has no picture — and no caption: the name is what members see.
class DocumentEditScreen extends ConsumerStatefulWidget {
  const DocumentEditScreen({
    super.key,
    required this.albumId,
    required this.item,
    required this.itemCount,
  });

  final String albumId;
  final GalleryItem item;
  final int itemCount;

  @override
  ConsumerState<DocumentEditScreen> createState() => _DocumentEditScreenState();
}

class _DocumentEditScreenState extends ConsumerState<DocumentEditScreen> {
  late final TextEditingController _name = TextEditingController(
    text: widget.item.name,
  );
  bool _dirty = false;
  bool _busy = false;
  bool _showErrors = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  GalleryRepository? _repo(AppLocalizations l10n) {
    final repo = ref.read(galleryRepositoryProvider);
    if (repo == null) {
      editorMessage(context, l10n.adminBackendUnavailable, failed: true);
    }
    return repo;
  }

  String? _nameError() {
    if (!_showErrors) return null;
    final value = _name.text.trim();
    if (value.isEmpty || value.length > GalleryItem.nameMaxChars) {
      return AppLocalizations.of(context).adminGalleryErrName;
    }
    return null;
  }

  Future<void> _rename() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _showErrors = true);
    if (_nameError() != null) {
      editorMessage(context, l10n.adminFixFields, failed: true);
      return;
    }
    final repo = _repo(l10n);
    if (repo == null) return;
    setState(() => _busy = true);
    try {
      await repo.renameDocument(
        albumId: widget.albumId,
        item: widget.item,
        name: _name.text,
      );
      if (!mounted) return;
      _dirty = false;
      editorMessage(context, l10n.adminSaved);
      Navigator.of(context).pop();
    } on GalleryFailure catch (failure) {
      if (!mounted) return;
      editorMessage(
        context,
        galleryFailureMessage(l10n, failure),
        failed: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final repo = _repo(l10n);
    if (repo == null) return;
    setState(() => _busy = true);
    try {
      await repo.deleteItem(
        albumId: widget.albumId,
        item: widget.item,
        knownItemCount: widget.itemCount,
        wasCover: false,
      );
      if (!mounted) return;
      _dirty = false;
      editorMessage(context, l10n.adminDeleted);
      Navigator.of(context).pop();
    } on GalleryFailure catch (failure) {
      if (!mounted) return;
      editorMessage(
        context,
        galleryFailureMessage(l10n, failure),
        failed: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final offline = ref.watch(adminAlbumsProvider).value?.fromCache ?? false;
    final locked = _busy || offline;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_dirty) return;
        final navigator = Navigator.of(context);
        if (await confirmDiscard(context)) navigator.pop();
      },
      child: AdminScaffold(
        title: l10n.adminGalleryEditDocument,
        headerId: 'admin-document-edit',
        children: [
          AdminNotice(
            icon: Icons.picture_as_pdf_outlined,
            message: l10n.adminGalleryDocumentExplains,
          ),
          const SizedBox(height: AGQSpacing.xl),

          EditorField(
            label: l10n.adminGalleryFieldDocumentName,
            helper: l10n.adminGalleryDocumentNameHelper,
            error: _nameError(),
            child: EditorTextField(
              controller: _name,
              enabled: !_busy,
              maxLength: GalleryItem.nameMaxChars,
              onChanged: (_) {
                _dirty = true;
                if (_showErrors) setState(() {});
              },
            ),
          ),

          EditorGate(
            enabled: !locked,
            child: AgqButton.primary(
              label: l10n.adminSaveChanges,
              onTap: _rename,
            ),
          ),
          const SizedBox(height: AGQSpacing.section),

          AdminNotice(
            icon: Icons.delete_outline,
            message: l10n.adminGalleryDeleteDocumentExplains,
          ),
          const SizedBox(height: AGQSpacing.md),
          AdminHoldToConfirm(
            label: l10n.adminGalleryDeleteDocumentAction,
            enabled: !locked,
            onConfirmed: _delete,
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Shared copy
// ═══════════════════════════════════════════════════════════════════════════

/// A write failure in words an admin can act on. Never silent, never a bare
/// code alone — but the code is always carried, because that is what gets
/// quoted to the developer.
String galleryFailureMessage(AppLocalizations l10n, GalleryFailure failure) =>
    switch (failure.kind) {
      GalleryFailureKind.permissionDenied => l10n.adminSaveRefused,
      GalleryFailureKind.offline => l10n.adminSaveOffline,
      GalleryFailureKind.notSignedIn => l10n.adminNotSignedIn,
      GalleryFailureKind.invalidDraft => l10n.adminFixFields,
      GalleryFailureKind.backendUnavailable => l10n.adminBackendUnavailable,
      GalleryFailureKind.albumNotEmpty => l10n.adminAlbumNotEmpty,
      GalleryFailureKind.unknown => l10n.adminSaveFailed(failure.code ?? '?'),
    };

String galleryListErrorMessage(AppLocalizations l10n, Object error) =>
    error is GalleryFailure &&
        error.kind == GalleryFailureKind.backendUnavailable
    ? l10n.adminBackendUnavailable
    : l10n.adminLoadFailed;

String? galleryErrorDetail(Object error) =>
    error is GalleryFailure ? error.code : '$error';

/// Why one file stopped, and what to do about it. "Too large" means two
/// different things for a photograph (over 2 MB after compression) and a
/// document (over the 20 MB Storage cap), so the row says which.
String uploadErrorMessage(
  AppLocalizations l10n,
  GalleryUploadError? error, {
  bool document = false,
}) => switch (error) {
  GalleryUploadError.tooLarge =>
    document ? l10n.adminGalleryDocumentTooLarge : l10n.adminUploadTooLarge,
  GalleryUploadError.unreadable => l10n.adminUploadUnreadable,
  GalleryUploadError.refused => l10n.adminSaveRefused,
  GalleryUploadError.offline => l10n.adminSaveOffline,
  GalleryUploadError.cancelled => l10n.adminUploadCancelled,
  _ => l10n.adminUploadFailed,
};
