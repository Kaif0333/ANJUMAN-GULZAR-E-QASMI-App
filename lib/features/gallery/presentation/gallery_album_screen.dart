import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/bidi.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../admin/data/localized_draft.dart';
import '../data/gallery_models.dart';
import '../data/gallery_repository.dart';
import 'gallery_photo.dart';

/// `GAI` — one album's photographs.
///
/// A pushed route, so the back affordance is the app bar's and never
/// disappears. The grid keeps the same two-column geometry as `GAL` rather
/// than the quilted mosaic `02 §5.6` describes — see the note in the report;
/// the mosaic is a `SliverGridDelegate` change and nothing else here moves.
///
/// **Photographs only.** `youtube` and `link` items exist in the data model
/// for the Videos screen (`02 §5.7`), and this app cannot open either from
/// here — a tile that does nothing when tapped is exactly the dead end the
/// access model forbids, so they are not drawn.
class GalleryAlbumScreen extends ConsumerWidget {
  const GalleryAlbumScreen({super.key, required this.album});

  final GalleryAlbum album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = galleryLocaleOf(ref.watch(localeControllerProvider));
    final title = album.title.resolve(locale) ?? l10n.galleryUntitledAlbum;
    final items = ref.watch(albumItemsProvider(album.id!));

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SafeArea(
        bottom: false,
        child: items.when(
          loading: () => _AlbumBody(
            title: title,
            album: album,
            child: const GallerySkeletonGrid(),
          ),
          error: (error, _) => _AlbumBody(
            title: title,
            album: album,
            child: galleryBackendMissing(error)
                ? _AlbumMessage(
                    icon: Icons.photo_outlined,
                    message: l10n.galleryAlbumEmpty,
                  )
                : _AlbumMessage(
                    icon: Icons.cloud_off_outlined,
                    message: l10n.galleryLoadFailed,
                    actionLabel: l10n.actionRetry,
                    onAction: () =>
                        ref.invalidate(albumItemsProvider(album.id!)),
                  ),
          ),
          data: (state) {
            final photos = state.items
                .where((i) => i.kind == GalleryItemKind.photo)
                .toList();
            return _AlbumBody(
              title: title,
              album: album,
              child: photos.isEmpty
                  ? _AlbumMessage(
                      icon: Icons.photo_outlined,
                      message: l10n.galleryAlbumEmpty,
                    )
                  : _PhotoGrid(
                      albumTitle: title,
                      photos: photos,
                      locale: locale,
                    ),
            );
          },
        ),
      ),
    );
  }
}

/// The album header — the cover flying in from the tapped card — over
/// whatever state the item list is in.
class _AlbumBody extends StatelessWidget {
  const _AlbumBody({
    required this.title,
    required this.album,
    required this.child,
  });

  final String title;
  final GalleryAlbum album;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: AGQInsets.screen.add(
        EdgeInsetsDirectional.only(
          top: AGQSpacing.xl + kToolbarHeight,
          bottom:
              MediaQuery.paddingOf(context).bottom + AGQSpacing.bottomClearance,
        ),
      ),
      children: [
        StaggerIn(
          onceId: 'gallery-album-header-${album.id}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(text: l10n.navGallery),
              const SizedBox(height: AGQSpacing.md),
              ScriptTitle(
                text: title,
                latinStyle: AGQTypography.h1,
                align: TextAlign.start,
              ),
              const SizedBox(height: AGQSpacing.sm),
              Text(
                AgqBidi.isolate(galleryPhotoCountLabel(l10n, album.itemCount)),
                style: AGQTypography.numeralOrnament.copyWith(
                  color: AGQColors.fgTertiary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AGQSpacing.section),
        child,
      ],
    );
  }
}

class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({
    required this.albumTitle,
    required this.photos,
    required this.locale,
  });

  final String albumTitle;
  final List<GalleryItem> photos;
  final AdminLocale locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tileWidth = MediaQuery.sizeOf(context).width / 2;
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      gridDelegate: galleryGridDelegate,
      itemCount: photos.length,
      itemBuilder: (context, i) {
        final item = photos[i];
        final caption = item.caption.resolve(locale);
        return StaggerIn(
          index: (i ~/ 2) + (i % 2),
          lazy: i > 5,
          onceId: 'gallery-item-${item.id}',
          child: PressableScale(
            semanticLabel:
                caption ?? l10n.galleryPhotoPosition(i + 1, photos.length),
            onTap: () => Navigator.of(context).push(
              PageRouteBuilder<void>(
                opaque: false,
                barrierColor: AGQColors.scrimViewer,
                transitionDuration: AGQDur.reveal,
                reverseTransitionDuration: AGQDur.sheetOut,
                pageBuilder: (_, animation, _) => FadeTransition(
                  opacity: animation,
                  child: GalleryViewer(
                    albumTitle: albumTitle,
                    photos: photos,
                    initialIndex: i,
                    locale: locale,
                  ),
                ),
              ),
            ),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AGQColors.surface2,
                borderRadius: BorderRadius.circular(AGQRadii.card),
                border: Border.all(color: AGQColors.hairline),
              ),
              child: Hero(
                tag: 'gallery-photo-${item.id}',
                child: GalleryPhoto(
                  url: item.thumbUrl.isEmpty ? item.url : item.thumbUrl,
                  decodeWidth: tileWidth,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// `GAV` — full-screen viewer.
///
/// Black ground, a `Hero` from the tapped tile, a horizontal `PageView`
/// across the album, pinch and pan through `InteractiveViewer`, and chrome
/// that fades out after 2.5 s idle and returns on a tap (AC-GAL-4).
///
/// Four rules from `02 §5.6` are structural rather than cosmetic:
///  * **FR-182** — no grain layer. Grain over a photograph of a real event
///    reads as a dirty lens.
///  * **FR-183** — the photograph is never mirrored in RTL; the `PageView`
///    direction does mirror, and the counter is LTR-isolated.
///  * **FR-184** — no hover-tilt, no parallax, no duotone.
///  * **FR-185** — no download. Downloading would cost a media permission on
///    both platforms for something the system share sheet already does.
class GalleryViewer extends StatefulWidget {
  const GalleryViewer({
    super.key,
    required this.albumTitle,
    required this.photos,
    required this.initialIndex,
    required this.locale,
  });

  final String albumTitle;
  final List<GalleryItem> photos;
  final int initialIndex;
  final AdminLocale locale;

  @override
  State<GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends State<GalleryViewer> {
  /// `02 §5.6` fixes the idle dwell at 2.5 s. `AGQDur` carries nothing this
  /// long — its longest is `ambient` at 6 s and that is a loop, not a dwell —
  /// so it is named here with its source, exactly as the admin portal names
  /// its three-second hold.
  static const _chromeDwell = Duration(milliseconds: 2500);

  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;
  bool _chromeVisible = true;
  Timer? _idle;

  @override
  void initState() {
    super.initState();
    _restartIdle();
  }

  @override
  void dispose() {
    _idle?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _restartIdle() {
    _idle?.cancel();
    _idle = Timer(_chromeDwell, () {
      if (mounted) setState(() => _chromeVisible = false);
    });
  }

  void _toggleChrome() {
    setState(() => _chromeVisible = !_chromeVisible);
    if (_chromeVisible) _restartIdle();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final caption = widget.photos[_index].caption.resolve(widget.locale);

    return Scaffold(
      backgroundColor: AGQColors.scrimViewer,
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: widget.photos.length,
            onPageChanged: (i) {
              setState(() {
                _index = i;
                _chromeVisible = true;
              });
              _restartIdle();
            },
            itemBuilder: (context, i) {
              final item = widget.photos[i];
              return GestureDetector(
                // Opaque, not deferToChild: the black around the photograph
                // must respond too, or the only way to reach the chrome is to
                // land on the image itself.
                behavior: HitTestBehavior.opaque,
                onTap: _toggleChrome,
                child: Center(
                  // The zoom sits OUTSIDE the Hero: a mid-zoom pop would
                  // otherwise fly a 4x-scaled child back into a small tile.
                  child: InteractiveViewer(
                    maxScale: 4,
                    child: Hero(
                      tag: 'gallery-photo-${item.id}',
                      child: GalleryPhoto(
                        url: item.url,
                        // contain, not cover: the viewer is where a
                        // photograph is seen whole. A portrait shot loses a
                        // fifth of its frame to a square crop otherwise.
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          IgnorePointer(
            ignoring: !_chromeVisible,
            child: AnimatedOpacity(
              opacity: _chromeVisible ? 1 : 0,
              duration: AGQDur.reveal,
              curve: AGQCurve.standard,
              child: _ViewerChrome(
                counter: l10n.galleryPhotoPosition(
                  _index + 1,
                  widget.photos.length,
                ),
                caption: caption,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewerChrome extends StatelessWidget {
  const _ViewerChrome({required this.counter, required this.caption});

  final String counter;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final text = caption;
    return Stack(
      children: [
        // Tap-anywhere toggles, but the way out must be visible: an explicit
        // close, mirrored to the reading direction.
        PositionedDirectional(
          top: 0,
          start: 0,
          child: SafeArea(
            child: PressableScale(
              semanticLabel: MaterialLocalizations.of(context).closeButtonLabel,
              onTap: () => Navigator.of(context).pop(),
              child: const SizedBox(
                width: AGQSpacing.tapTarget,
                height: AGQSpacing.tapTarget,
                child: Center(child: Icon(Icons.close, color: AGQColors.fg)),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: 0,
          end: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AGQSpacing.lg,
                vertical: AGQSpacing.lg,
              ),
              // FR-183 — the counter never mirrors.
              child: Text(
                AgqBidi.isolate(counter),
                style: AGQTypography.numeralOrnament.copyWith(
                  color: AGQColors.fgSecondary,
                ),
              ),
            ),
          ),
        ),
        if (text != null)
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 0,
            child: SafeArea(
              child: Container(
                width: double.infinity,
                padding: AGQInsets.cardCompact,
                color: AGQColors.navScrimFlat,
                child: ScriptBody(
                  text: text,
                  latinStyle: AGQTypography.bodySm,
                  color: AGQColors.fgSecondary,
                  align: TextAlign.start,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The designed empty / error state inside an album.
class _AlbumMessage extends StatelessWidget {
  const _AlbumMessage({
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
