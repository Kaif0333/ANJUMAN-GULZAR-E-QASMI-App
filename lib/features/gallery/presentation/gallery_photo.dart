import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/bidi.dart';
import '../../../core/perf/perf.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../ui/ui.dart';
import '../../admin/data/localized_draft.dart';
import '../data/gallery_models.dart';

/// The locale the data layer names, derived from the app's own language
/// setting rather than `Localizations.localeOf` — Urdu and Roman Urdu share a
/// language code (`16 §E`), so the raw locale cannot tell them apart.
AdminLocale galleryLocaleOf(AppLanguage? language) => switch (language) {
  AppLanguage.ur => AdminLocale.ur,
  AppLanguage.urLatn => AdminLocale.urLatn,
  _ => AdminLocale.en,
};

/// True when the failure is "there is no backend at all" rather than "this
/// query failed".
///
/// The two are different problems and earn different screens. A query that
/// failed is worth a Retry — the connection may be back by the time the
/// finger lands. An app with no Firebase app at all cannot be retried into
/// existence, so offering a button that provably does nothing would be a
/// small lie; the member sees the empty state instead, which is what the
/// gallery genuinely contains from where they are standing.
bool galleryBackendMissing(Object error) =>
    error is GalleryFailure &&
    error.kind == GalleryFailureKind.backendUnavailable;

/// The count phrase for an album, chosen in Dart rather than by an ICU
/// plural.
///
/// **Deliberate, and worth the three keys.** The repository-wide ARB parity
/// gate compares placeholders across locales with a plain `\{(\w+)` scan,
/// which reads the first word of every ICU plural branch as if it were a
/// placeholder name — so a translated `=0{Koi tasveer nahin}` can never match
/// an English `=0{No photographs}` and the build fails. The gate is right to
/// stay strict; the gallery selects the form itself instead. Urdu and Roman
/// Urdu share English plural cardinality here (one / other), which is true
/// for both.
String galleryPhotoCountLabel(AppLocalizations l10n, int count) =>
    switch (count) {
      <= 0 => l10n.galleryPhotoCountNone,
      1 => l10n.galleryPhotoCountOne,
      _ => l10n.galleryPhotoCountMany(count),
    };

/// `12 Jun 2024` — day, abbreviated month from the ARB files, year. Latin
/// digits in every locale (`06 §9.4` rule 5), isolated so an RTL line cannot
/// reorder it (rule 4).
String galleryAlbumDate(AppLocalizations l10n, DateTime date) =>
    AgqBidi.isolate(
      '${date.day} ${galleryMonthShort(l10n, date.month)} ${date.year}',
    );

String galleryMonthShort(AppLocalizations l10n, int month) => switch (month) {
  1 => l10n.galleryMonthShort1,
  2 => l10n.galleryMonthShort2,
  3 => l10n.galleryMonthShort3,
  4 => l10n.galleryMonthShort4,
  5 => l10n.galleryMonthShort5,
  6 => l10n.galleryMonthShort6,
  7 => l10n.galleryMonthShort7,
  8 => l10n.galleryMonthShort8,
  9 => l10n.galleryMonthShort9,
  10 => l10n.galleryMonthShort10,
  11 => l10n.galleryMonthShort11,
  _ => l10n.galleryMonthShort12,
};

/// `72 photographs`, or `72 photographs · 2 files` when the album also
/// carries documents. Chosen in Dart for the reason [galleryPhotoCountLabel]
/// gives.
String galleryAlbumCountLabel(AppLocalizations l10n, GalleryAlbum album) {
  final photos = galleryPhotoCountLabel(l10n, album.photoCount);
  final others = album.otherCount;
  if (others <= 0) return photos;
  final files = others == 1
      ? l10n.galleryFileCountOne
      : l10n.galleryFileCountMany(others);
  return '$photos · $files';
}

/// One photograph from Storage, with all four states drawn.
///
/// `cached_network_image` is on the approved list but is **not** a dependency
/// of this app, so this is `Image.network` with the loading, error and
/// offline states written out by hand. Flutter's own `ImageCache` still holds
/// decoded frames for the session, which is what keeps scrolling back up a
/// long album smooth; what it does not do is survive a restart, and that is
/// the honest limit of this implementation.
///
/// Three details are load-bearing:
///  * **`cacheWidth`** (FR-181). Without it a 1920 px photograph is decoded at
///    full size into a 170 px tile — about 15 MB of RGBA per tile, and a
///    two-column grid of them is how a 3 GB phone dies. The value is the tile
///    width in physical pixels, resolved per device tier so tier C never
///    decodes above the thumbnail it was given.
///  * **the error state is a `surface2` tile with a broken glyph, never a red
///    X** (`02 §5.6`). Red is the brand here, not the alarm.
///  * **retry on tap.** A failed image on a train is the common case, and a
///    tile that can never recover is a dead end.
class GalleryPhoto extends StatefulWidget {
  const GalleryPhoto({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.decodeWidth,
    this.semanticLabel,
  });

  final String url;
  final BoxFit fit;

  /// Logical width of the box this paints into. Multiplied by the device
  /// pixel ratio to get `cacheWidth`. Null means full resolution — only the
  /// viewer asks for that.
  final double? decodeWidth;

  final String? semanticLabel;

  @override
  State<GalleryPhoto> createState() => _GalleryPhotoState();
}

class _GalleryPhotoState extends State<GalleryPhoto> {
  /// Bumped on retry. `Image.network` keys its provider on the URL alone, so
  /// without a changing key a retry would hand back the same failed entry
  /// from the cache instead of asking the network again.
  int _attempt = 0;

  void _retry() {
    // Evicting is what actually clears the failure; the key change is what
    // makes the element rebuild around the new provider.
    NetworkImage(widget.url).evict();
    setState(() => _attempt++);
  }

  @override
  Widget build(BuildContext context) {
    // Empty is not the same as loading. An album whose cover was never set —
    // or whose cover photograph has just been deleted — must not sit under a
    // tile that looks like it is still fetching something.
    if (widget.url.isEmpty) return const _NoPhoto();

    final ratio = MediaQuery.devicePixelRatioOf(context);
    final tier = PerfScope.of(context);
    final width = widget.decodeWidth;
    // Tier C is given a hard ceiling: it renders the 480 px derivative at its
    // native size and never decodes the full image behind a grid tile.
    final ceiling = tier == DeviceTier.c ? 480 : 1920;
    final cacheWidth = width == null
        ? null
        : (width * ratio).round().clamp(1, ceiling);

    return Image.network(
      widget.url,
      key: ValueKey('${widget.url}#$_attempt'),
      fit: widget.fit,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: cacheWidth,
      semanticLabel: widget.semanticLabel,
      // gaplessPlayback keeps the previous frame while a larger derivative
      // decodes, so the viewer does not flash black over the thumbnail.
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        // A photograph of a real gathering fades in; it never scales, slides
        // or bounces (`docs/07` — sacred content carries no overshoot).
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: AGQDur.standard,
          curve: AGQCurve.standard,
          child: child,
        );
      },
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : const _PhotoPlaceholder(),
      errorBuilder: (context, error, stack) => _PhotoFailed(onRetry: _retry),
    );
  }
}

/// The loading tile. Static, not shimmering: a pulsing placeholder over
/// photographs of a majlis is the wrong register (`docs/07` §4).
class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: AGQColors.surface2, child: SizedBox.expand());
}

/// No photograph to show at all — an album with no cover yet. Distinct from
/// [_PhotoPlaceholder] so "nothing here" never reads as "still loading".
class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: AGQColors.surface2,
    child: Center(
      child: Icon(
        Icons.photo_library_outlined,
        size: 24,
        color: AGQColors.fgQuaternary,
      ),
    ),
  );
}

/// The failed tile — `surface2` and a broken glyph, never a red X
/// (`02 §5.6`). Tapping asks again, which is the whole point of it.
class _PhotoFailed extends StatelessWidget {
  const _PhotoFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.galleryPhotoFailed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onRetry,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // A thumbnail — the 56 dp admin row, the 88 dp list row — has
            // room for the glyph alone; the sentence is read by the screen
            // reader from the Semantics label either way. Drawing it into
            // a box that small overflowed by a full line. In a grid tile the
            // sentence is loose, so at 200 % text scale it clips its last
            // line instead of overflowing the tile.
            final roomy = constraints.maxHeight >= 96;
            return Container(
              color: AGQColors.surface2,
              alignment: Alignment.center,
              padding: roomy ? AGQInsets.cardCompact : EdgeInsets.zero,
              child: roomy
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.broken_image_outlined,
                          size: 24,
                          color: AGQColors.fgQuaternary,
                        ),
                        const SizedBox(height: AGQSpacing.sm),
                        Flexible(
                          child: ScriptBody(
                            text: l10n.galleryPhotoFailed,
                            compact: true,
                            color: AGQColors.fgTertiary,
                            align: TextAlign.center,
                          ),
                        ),
                      ],
                    )
                  : const Icon(
                      Icons.broken_image_outlined,
                      size: 24,
                      color: AGQColors.fgQuaternary,
                    ),
            );
          },
        ),
      ),
    );
  }
}

/// Skeleton tiles at the exact grid geometry (`02 §5.6`). Static, and
/// excluded from semantics so a screen reader is not read a wall of nothing.
class GallerySkeletonGrid extends StatelessWidget {
  const GallerySkeletonGrid({super.key, this.count = 6});

  final int count;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        gridDelegate: galleryGridDelegate,
        itemCount: count,
        itemBuilder: (context, i) => Container(
          decoration: BoxDecoration(
            color: AGQColors.surface2,
            borderRadius: BorderRadius.circular(AGQRadii.card),
            border: Border.all(color: AGQColors.hairlineFaint),
          ),
        ),
      ),
    );
  }
}

/// Two columns, 16 gap, square cells — `02 §5.6` `GAL`. Shared by the album
/// grid, the item grid and the skeleton so the three cannot drift apart.
const galleryGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 2,
  mainAxisSpacing: AGQSpacing.lg,
  crossAxisSpacing: AGQSpacing.lg,
  childAspectRatio: 1,
);
