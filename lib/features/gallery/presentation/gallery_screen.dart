import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/bidi.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../admin/data/localized_draft.dart';
import '../data/gallery_models.dart';
import '../data/gallery_repository.dart';
import 'gallery_album_screen.dart';
import 'gallery_photo.dart';

/// `GAL` — the Gallery grid, the second tier-1 destination (ADR-0001).
///
/// Reads the committee's real albums from Firestore: `status == 'published'`,
/// newest first, 24 per page (FR-545). It ships no placeholder tiles and it
/// invents nothing — a gallery of "our community" is the one place a
/// generated stand-in could be mistaken for a photograph of a real person, so
/// an empty gallery says it is empty.
///
/// **FR-180** — an album whose `itemCount` is 0 is hidden. An album is created
/// before its photographs are uploaded, so publishing one early would put an
/// empty room behind a door.
class GalleryScreen extends ConsumerWidget {
  const GalleryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final albums = ref.watch(publishedAlbumsProvider);

    return SafeArea(
      bottom: false, // content rides beneath the floating nav
      child: albums.when(
        loading: () => const _GalleryPadding(child: GallerySkeletonGrid()),
        error: (error, _) => _GalleryPadding(
          child: galleryBackendMissing(error)
              ? _GalleryMessage(
                  icon: Icons.photo_library_outlined,
                  message: l10n.galleryEmpty,
                )
              : _GalleryMessage(
                  icon: Icons.cloud_off_outlined,
                  message: l10n.galleryLoadFailed,
                  actionLabel: l10n.actionRetry,
                  onAction: () => ref.invalidate(publishedAlbumsProvider),
                ),
        ),
        data: (state) => _AlbumGrid(state: state),
      ),
    );
  }
}

class _AlbumGrid extends ConsumerWidget {
  const _AlbumGrid({required this.state});

  final GalleryListState<GalleryAlbum> state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = galleryLocaleOf(ref.watch(localeControllerProvider));
    // FR-180 — hidden client-side rather than in the query: Firestore cannot
    // combine `status ==` with `itemCount >` without a second index, and the
    // admin preview must still see its own empty album.
    // photoCount, NOT itemCount: a video-only album (one is created per
    // YouTube link) has itemCount 1 and no photographs, so filtering on
    // itemCount drew a Gallery card that opened to "no photographs yet".
    final visible = state.items.where((a) => a.photoCount > 0).toList();

    if (visible.isEmpty) {
      return _GalleryPadding(
        child: Column(
          children: [
            if (state.fromCache) ...[
              _OfflineNotice(message: l10n.galleryOffline),
              const SizedBox(height: AGQSpacing.lg),
            ],
            _GalleryMessage(
              icon: Icons.photo_library_outlined,
              message: l10n.galleryEmpty,
            ),
          ],
        ),
      );
    }

    return CustomScrollView(
      key: const PageStorageKey('gallery-grid'),
      slivers: [
        if (state.fromCache)
          SliverPadding(
            padding: AGQInsets.screen.add(
              const EdgeInsetsDirectional.only(top: AGQSpacing.lg),
            ),
            sliver: SliverToBoxAdapter(
              child: _OfflineNotice(message: l10n.galleryOffline),
            ),
          ),
        SliverPadding(
          padding: AGQInsets.screen.add(
            EdgeInsetsDirectional.only(
              top: AGQSpacing.lg,
              bottom:
                  MediaQuery.paddingOf(context).bottom +
                  AGQSpacing.bottomClearance,
            ),
          ),
          sliver: SliverGrid.builder(
            gridDelegate: galleryGridDelegate,
            itemCount: visible.length,
            itemBuilder: (context, i) {
              final album = visible[i];
              return StaggerIn(
                // Grid stagger radiates from the origin cell (`07 §4`:
                // Euclidean distance x 40 ms; a 2-wide grid reduces to
                // row + column).
                index: (i ~/ 2) + (i % 2),
                lazy: i > 5,
                onceId: 'gallery-album-${album.id}',
                child: _AlbumCard(album: album, locale: locale),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// One album card: the cover, a scrim solid for the first fifth from the
/// bottom, the localised title, and the count in `numeralOrnament`.
class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album, required this.locale});

  final GalleryAlbum album;
  final AdminLocale locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = album.title.resolve(locale) ?? l10n.galleryUntitledAlbum;
    return PressableScale(
      semanticLabel: '$title, ${galleryPhotoCountLabel(l10n, album.itemCount)}',
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GalleryAlbumScreen(album: album),
        ),
      ),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AGQColors.surface2,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The cover is a Hero into the album screen's own header, so the
            // photograph the finger touched is the photograph that arrives.
            Hero(
              tag: 'gallery-album-${album.id}',
              child: GalleryPhoto(
                url: album.coverUrl,
                decodeWidth: MediaQuery.sizeOf(context).width / 2,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [AGQColors.scrimViewer, AGQColors.transparent],
                    stops: [0, 0.55],
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              child: Padding(
                padding: AGQInsets.cardCompact,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ScriptBody(
                      text: title,
                      latinStyle: AGQTypography.h3,
                      color: AGQColors.fg,
                      align: TextAlign.start,
                    ),
                    const SizedBox(height: AGQSpacing.xxs),
                    // A count is a technical run: isolated so an Urdu title
                    // above it cannot reorder it, tabular so it does not
                    // jitter (`06 §9.4` rule 4).
                    Text(
                      AgqBidi.isolate(
                        galleryPhotoCountLabel(l10n, album.itemCount),
                      ),
                      style: AGQTypography.numeralOrnament.copyWith(
                        color: AGQColors.fgSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Screen gutters plus the floating-nav clearance, shared by every non-grid
/// state so the empty and error panels sit exactly where the grid would.
class _GalleryPadding extends StatelessWidget {
  const _GalleryPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: AGQInsets.screen.add(
      EdgeInsetsDirectional.only(
        top: AGQSpacing.lg,
        bottom:
            MediaQuery.paddingOf(context).bottom + AGQSpacing.bottomClearance,
      ),
    ),
    child: child,
  );
}

/// The designed empty / error state. A spinner alone is not a state, and
/// neither is a blank screen (contract §6).
class _GalleryMessage extends StatelessWidget {
  const _GalleryMessage({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    final action = onAction;
    return Container(
      width: double.infinity,
      padding: AGQInsets.cardHero,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: AGQColors.fgQuaternary),
          const SizedBox(height: AGQSpacing.lg),
          ScriptBody(
            text: message,
            color: AGQColors.fgSecondary,
            align: TextAlign.center,
          ),
          if (label != null && action != null) ...[
            const SizedBox(height: AGQSpacing.xl),
            AgqButton.secondary(label: label, onTap: action),
          ],
        ],
      ),
    );
  }
}

/// Firestore answered from its own cache, so the photographs on screen are
/// the ones already on this device. Said plainly rather than left to be
/// discovered one broken tile at a time.
class _OfflineNotice extends StatelessWidget {
  const _OfflineNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: AGQInsets.cardCompact,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.chip),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 20,
            color: AGQColors.fgTertiary,
          ),
          const SizedBox(width: AGQSpacing.md),
          Expanded(
            child: ScriptBody(
              text: message,
              latinStyle: AGQTypography.bodySm,
              color: AGQColors.fgTertiary,
              align: TextAlign.start,
            ),
          ),
        ],
      ),
    );
  }
}
