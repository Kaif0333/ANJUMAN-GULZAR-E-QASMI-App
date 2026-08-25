import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/bidi.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../admin/data/localized_draft.dart';
import '../data/gallery_models.dart';
import '../data/gallery_repository.dart';
import 'gallery_album_screen.dart';
import 'gallery_photo.dart';

/// `GAL` — the Gallery, the second tier-1 destination (ADR-0001), laid out
/// to the client's reference (ADR-0021 D11): a display title over a line in
/// the accent, a round search control, a horizontal **By Events** scroller
/// of cover cards, and an **All Albums** list of thumbnail rows with a date
/// and a count. Colour stays the brand palette — the reference's gold is
/// not adopted.
///
/// Reads the committee's real albums from Firestore: `status == 'published'`,
/// newest first, 24 per page (FR-545). It ships no placeholder tiles and it
/// invents nothing — a gallery of "our community" is the one place a
/// generated stand-in could be mistaken for a photograph of a real person, so
/// an empty gallery says it is empty.
///
/// **FR-180** — an album whose `photoCount` is 0 is hidden. An album is
/// created before its photographs are uploaded, so publishing one early would
/// put an empty room behind a door.
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  final TextEditingController _search = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) _search.clear();
    });
  }

  void _clearQuery() {
    setState(() => _search.clear());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final albums = ref.watch(publishedAlbumsProvider);

    final header = _GalleryHeader(
      searching: _searching,
      onSearch: _toggleSearch,
    );

    return SafeArea(
      bottom: false, // content rides beneath the floating nav
      child: albums.when(
        loading: () =>
            _GalleryFrame(header: header, child: const _SkeletonRows()),
        error: (error, _) => _GalleryFrame(
          header: header,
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
        data: (state) => _GalleryContent(
          state: state,
          header: header,
          searching: _searching,
          search: _search,
          onQueryChanged: (_) => setState(() {}),
          onClearQuery: _clearQuery,
        ),
      ),
    );
  }
}

/// Which way "All Albums" is sorted. Kept outside the screen's own State so
/// the choice survives a tab switch — the shell rebuilds the incoming tab.
class GallerySortController extends Notifier<GallerySort> {
  @override
  GallerySort build() => GallerySort.newest;

  void set(GallerySort sort) => state = sort;
}

final gallerySortProvider =
    NotifierProvider<GallerySortController, GallerySort>(
      GallerySortController.new,
    );

/// The sort applied to the page in hand. `newest` is the query's own order,
/// so it is the identity; the other two reorder the same documents and cost
/// no read.
List<GalleryAlbum> sortedAlbums(
  List<GalleryAlbum> albums,
  GallerySort sort,
  AdminLocale locale,
) {
  final out = [...albums];
  switch (sort) {
    case GallerySort.newest:
      break;
    case GallerySort.oldest:
      out.sort((a, b) => _createdAt(a).compareTo(_createdAt(b)));
    case GallerySort.name:
      out.sort(
        (a, b) => (a.title.resolve(locale) ?? '').toLowerCase().compareTo(
          (b.title.resolve(locale) ?? '').toLowerCase(),
        ),
      );
  }
  return out;
}

/// A pending server timestamp reads as "now": the album was written a moment
/// ago and the server has not answered yet, so newest is where it belongs.
DateTime _createdAt(GalleryAlbum a) => a.createdAt ?? DateTime.now();

/// The albums for the **By Events** scroller: those linked to a majlis lead,
/// and the most recent albums fill the remaining places — so the section is
/// never an empty rail above a full list, and never a rail of one.
List<GalleryAlbum> eventAlbums(List<GalleryAlbum> visible, {int max = 10}) {
  final linked = visible.where((a) => a.eventId != null);
  final rest = visible.where((a) => a.eventId == null);
  return [...linked, ...rest].take(max).toList();
}

// ═══════════════════════════════════════════════════════════════════════════
// Content
// ═══════════════════════════════════════════════════════════════════════════

class _GalleryContent extends ConsumerWidget {
  const _GalleryContent({
    required this.state,
    required this.header,
    required this.searching,
    required this.search,
    required this.onQueryChanged,
    required this.onClearQuery,
  });

  final GalleryListState<GalleryAlbum> state;
  final Widget header;
  final bool searching;
  final TextEditingController search;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearQuery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = galleryLocaleOf(ref.watch(localeControllerProvider));
    final sort = ref.watch(gallerySortProvider);
    // FR-180 — hidden client-side rather than in the query: Firestore cannot
    // combine `status ==` with `photoCount >` without a second index, and
    // the admin preview must still see its own empty album.
    // photoCount, NOT itemCount: a video-only album (one is created per
    // YouTube link) has itemCount 1 and no photographs, so filtering on
    // itemCount drew a Gallery card that opened to "no photographs yet".
    final visible = state.items
        .where((a) => a.photoCount > 0 || a.documentCount > 0)
        .toList();

    if (visible.isEmpty) {
      return _GalleryFrame(
        header: header,
        offline: state.fromCache ? l10n.galleryOffline : null,
        child: _GalleryMessage(
          icon: Icons.photo_library_outlined,
          message: l10n.galleryEmpty,
        ),
      );
    }

    final query = search.text.trim();
    final matching = query.isEmpty
        ? visible
        : visible.where((a) => _matches(a, query)).toList();
    final events = eventAlbums(matching);
    final all = sortedAlbums(matching, sort, locale);

    return CustomScrollView(
      key: const PageStorageKey('gallery-grid'),
      slivers: [
        SliverPadding(
          padding: AGQInsets.screen.add(
            const EdgeInsetsDirectional.only(top: AGQSpacing.xl),
          ),
          sliver: SliverList.list(
            children: [
              if (state.fromCache) ...[
                _OfflineNotice(message: l10n.galleryOffline),
                const SizedBox(height: AGQSpacing.lg),
              ],
              header,
              if (searching) ...[
                const SizedBox(height: AGQSpacing.lg),
                _SearchField(
                  controller: search,
                  onChanged: onQueryChanged,
                  onClear: onClearQuery,
                ),
              ],
              const SizedBox(height: AGQSpacing.section),
            ],
          ),
        ),
        if (matching.isEmpty)
          SliverPadding(
            padding: AGQInsets.screen,
            sliver: SliverToBoxAdapter(
              child: _GalleryMessage(
                icon: Icons.search_off,
                message: l10n.galleryNoMatch(query),
                actionLabel: l10n.actionClear,
                onAction: onClearQuery,
              ),
            ),
          )
        else ...[
          // ── By Events ────────────────────────────────────────────────
          SliverPadding(
            padding: AGQInsets.screen,
            sliver: SliverToBoxAdapter(
              child: StaggerIn(
                index: 1,
                onceId: 'gallery-events-heading',
                child: _SectionHeading(
                  title: l10n.galleryByEvents,
                  actionLabel: l10n.galleryViewAll,
                  actionIcon: Icons.chevron_right,
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GalleryEventAlbumsScreen(albums: events),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            // Heading-to-content is 12 (`06 §10`); the gutter is the rail's
            // own list padding so the cards can scroll clear of the edge.
            padding: const EdgeInsetsDirectional.only(top: AGQSpacing.md),
            sliver: SliverToBoxAdapter(
              child: StaggerIn(
                index: 2,
                onceId: 'gallery-events-rail',
                child: _EventRail(albums: events, locale: locale),
              ),
            ),
          ),
          // ── All Albums ───────────────────────────────────────────────
          SliverPadding(
            padding: AGQInsets.screen.add(
              const EdgeInsetsDirectional.only(top: AGQSpacing.section),
            ),
            sliver: SliverToBoxAdapter(
              child: StaggerIn(
                index: 3,
                onceId: 'gallery-all-heading',
                child: _SectionHeading(
                  title: l10n.galleryAllAlbums,
                  actionLabel: l10n.gallerySort,
                  actionIcon: Icons.tune,
                  onAction: () => showGallerySortSheet(context, ref),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: AGQInsets.screen.add(
              EdgeInsetsDirectional.only(
                top: AGQSpacing.md,
                bottom:
                    MediaQuery.paddingOf(context).bottom +
                    AGQSpacing.bottomClearance,
              ),
            ),
            sliver: SliverList.builder(
              itemCount: all.length,
              itemBuilder: (context, i) {
                final album = all[i];
                return Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: AGQSpacing.md,
                  ),
                  child: StaggerIn(
                    index: 4 + i,
                    lazy: i > 5,
                    onceId: 'gallery-row-${album.id}',
                    child: GalleryAlbumRow(
                      key: ValueKey('gallery-album-row-${album.id}'),
                      album: album,
                      locale: locale,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  /// A title match in any of the three locales, so a member typing in Roman
  /// Urdu finds an album the committee titled only in English.
  static bool _matches(GalleryAlbum album, String query) {
    final q = query.toLowerCase();
    for (final locale in AdminLocale.values) {
      if (album.title[locale].toLowerCase().contains(q)) return true;
    }
    return false;
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Header
// ═══════════════════════════════════════════════════════════════════════════

/// The display title, the accent line beneath it, and the round search
/// control at the end — a `Row`, so RTL mirrors it for free.
class _GalleryHeader extends StatelessWidget {
  const _GalleryHeader({required this.searching, required this.onSearch});

  final bool searching;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AGQTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // `display`, not `displayXL`: the 40 sp step is reserved for
              // the splash wordmark (`06 §9.2`), and 32 sp is the hero size
              // every other screen title tops out at.
              ScriptTitle(
                text: l10n.navGallery,
                latinStyle: AGQTypography.display,
                align: TextAlign.start,
              ),
              const SizedBox(height: AGQSpacing.sm),
              // The one accent line on the screen. `accent`, not a raw red:
              // Muharram mode desaturates it with everything else.
              ScriptBody(
                text: l10n.gallerySubtitle,
                latinStyle: AGQTypography.bodySm,
                color: tokens.accent,
                align: TextAlign.start,
              ),
            ],
          ),
        ),
        const SizedBox(width: AGQSpacing.lg),
        _RoundButton(
          key: const ValueKey('gallery-search-button'),
          icon: searching ? Icons.close : Icons.search,
          semanticLabel: searching
              ? l10n.actionClear
              : l10n.gallerySearchAction,
          onTap: onSearch,
        ),
      ],
    );
  }
}

/// A 48 dp disc on `surface2` with the house hairline. The glyph cross-fades
/// between search and close (`06 §12` — icon state changes cross-fade, never
/// hard-swap).
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      semanticLabel: semanticLabel,
      onTap: onTap,
      child: Container(
        width: AGQSpacing.tapTarget,
        height: AGQSpacing.tapTarget,
        decoration: const BoxDecoration(
          color: AGQColors.surface2,
          shape: BoxShape.circle,
          border: Border.fromBorderSide(BorderSide(color: AGQColors.hairline)),
        ),
        child: AnimatedSwitcher(
          duration: AGQDur.quick,
          child: Icon(
            icon,
            key: ValueKey(icon),
            size: 22,
            color: AGQColors.fgSecondary,
          ),
        ),
      ),
    );
  }
}

/// The album filter — the Noha Library's field anatomy, so the two searches
/// in the app read as one control.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A TextField needs a Material ancestor; the tab body has no Scaffold
    // of its own, so the field brings a transparent one rather than relying
    // on whatever hosts the screen.
    return Material(
      type: MaterialType.transparency,
      child: Container(
        constraints: const BoxConstraints(minHeight: AGQSpacing.tapTarget),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AGQSpacing.lg,
        ),
        decoration: BoxDecoration(
          color: AGQColors.surface2,
          borderRadius: BorderRadius.circular(AGQRadii.pill),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, size: 20, color: AGQColors.fgTertiary),
            const SizedBox(width: AGQSpacing.md),
            Expanded(
              child: TextField(
                controller: controller,
                autofocus: true,
                onChanged: onChanged,
                cursorColor: AGQColors.red300,
                // letterSpacing 0: the member may type Urdu in ANY locale, and
                // tracking severs a joined script (06 §9.3).
                style: AGQTypography.body.copyWith(
                  color: AGQColors.fg,
                  letterSpacing: 0,
                ),
                decoration: InputDecoration.collapsed(
                  hintText: l10n.gallerySearchAction,
                  hintStyle: AGQTypography.body.copyWith(
                    color: AGQColors.fgQuaternary,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
            if (controller.text.isNotEmpty)
              PressableScale(
                semanticLabel: l10n.actionClear,
                onTap: onClear,
                child: const Icon(
                  Icons.close,
                  size: 18,
                  color: AGQColors.fgTertiary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A bold section heading with one accent action at the end: "View All ›"
/// or "Sort" with the sliders glyph.
class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final accent = AGQTokens.of(context).accent;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 3,
          child: ScriptTitle(
            text: title,
            latinStyle: AGQTypography.h2,
            align: TextAlign.start,
          ),
        ),
        const SizedBox(width: AGQSpacing.md),
        // Loose, so at 200 % text scale a long Roman Urdu label wraps
        // inside its share of the row instead of pushing past the edge.
        Flexible(
          flex: 2,
          child: PressableScale(
            semanticLabel: actionLabel,
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: AGQSpacing.sm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: ScriptBody(
                      text: actionLabel,
                      compact: true,
                      latinStyle: AGQTypography.bodySm,
                      color: accent,
                      align: TextAlign.end,
                    ),
                  ),
                  const SizedBox(width: AGQSpacing.xxs),
                  Icon(actionIcon, size: 18, color: accent),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// By Events — the horizontal rail
// ═══════════════════════════════════════════════════════════════════════════

/// 160 × 200 cover cards in a horizontal list. The list starts at the
/// leading edge of the reading direction, so it mirrors in Urdu by
/// construction; the screen gutter is applied as list padding so the first
/// card aligns with the heading and the last one can still scroll clear of
/// the edge.
class _EventRail extends StatelessWidget {
  const _EventRail({required this.albums, required this.locale});

  final List<GalleryAlbum> albums;
  final AdminLocale locale;

  static const cardWidth = 160.0;

  /// The cover's share of the 160 × 200 reference card (~65 %). The text
  /// block beneath is content-sized rather than fixed, so the card grows at
  /// 200 % text scale instead of clipping — the rail takes the height of
  /// its tallest card. At most ten cards, so a plain `Row` in a scroll view
  /// costs nothing a lazy list would save.
  static const coverAspect = cardWidth / 130;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const PageStorageKey('gallery-events'),
      scrollDirection: Axis.horizontal,
      padding: AGQInsets.screen,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < albums.length; i++) ...[
              if (i > 0) const SizedBox(width: AGQSpacing.md),
              _EventCard(
                key: ValueKey('gallery-event-card-${albums[i].id}'),
                album: albums[i],
                locale: locale,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({super.key, required this.album, required this.locale});

  final GalleryAlbum album;
  final AdminLocale locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = album.title.resolve(locale) ?? l10n.galleryUntitledAlbum;
    final count = galleryPhotoCountLabel(l10n, album.photoCount);
    final urdu = isArabicScript(title);
    final typography = AGQTokens.of(context).typography;
    return PressableScale(
      semanticLabel: '$title, $count',
      onTap: () => openGalleryAlbum(context, album),
      child: Container(
        width: _EventRail.cardWidth,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AGQColors.surface3,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: const Border(top: BorderSide(color: AGQColors.edgeLight)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The cover fills the top ~65 % at the default text size.
            AspectRatio(
              aspectRatio: _EventRail.coverAspect,
              child: GalleryPhoto(
                url: album.coverUrl,
                decodeWidth: _EventRail.cardWidth,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AGQSpacing.md,
                  vertical: AGQSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          // One line in a fixed card, so the Urdu branch is
                          // Naskh (`urLabel`) — Nastaliq never goes in a
                          // fixed-height box — and both scripts fade rather
                          // than take an ellipsis.
                          child: Directionality(
                            textDirection: urdu
                                ? TextDirection.rtl
                                : TextDirection.ltr,
                            child: Text(
                              title,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.fade,
                              textAlign: TextAlign.start,
                              style:
                                  (urdu ? typography.urLabel : AGQTypography.h3)
                                      .copyWith(color: AGQColors.fg),
                            ),
                          ),
                        ),
                        const SizedBox(width: AGQSpacing.sm),
                        const Icon(
                          Icons.collections_outlined,
                          size: 16,
                          color: AGQColors.fgTertiary,
                        ),
                      ],
                    ),
                    const SizedBox(height: AGQSpacing.xxs),
                    // A count is a technical run: isolated so an Urdu title
                    // above it cannot reorder it, tabular so it does not
                    // jitter (`06 §9.4` rule 4).
                    Text(
                      AgqBidi.isolate(count),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: AGQTypography.numeralOrnament.copyWith(
                        color: AGQColors.fgTertiary,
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

// ═══════════════════════════════════════════════════════════════════════════
// All Albums — the rows
// ═══════════════════════════════════════════════════════════════════════════

/// One album row: the square thumbnail, the title, a dated line and a count,
/// a chevron that mirrors with the reading direction. Public because the
/// "View All" screen draws the same row.
class GalleryAlbumRow extends StatelessWidget {
  const GalleryAlbumRow({super.key, required this.album, required this.locale});

  final GalleryAlbum album;
  final AdminLocale locale;

  static const thumb = 88.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = album.title.resolve(locale) ?? l10n.galleryUntitledAlbum;
    final count = galleryAlbumCountLabel(l10n, album);
    final created = album.createdAt;
    return PressableScale(
      semanticLabel: '$title, $count',
      onTap: () => openGalleryAlbum(context, album),
      child: Container(
        width: double.infinity,
        padding: AGQInsets.cardCompact,
        decoration: BoxDecoration(
          color: AGQColors.surface3,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: const Border(top: BorderSide(color: AGQColors.edgeLight)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AGQRadii.button),
              child: SizedBox(
                width: thumb,
                height: thumb,
                child: GalleryPhoto(url: album.coverUrl, decodeWidth: thumb),
              ),
            ),
            const SizedBox(width: AGQSpacing.lg),
            Expanded(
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
                  if (created != null) ...[
                    const SizedBox(height: AGQSpacing.xs),
                    _MetaLine(
                      icon: Icons.calendar_today_outlined,
                      text: galleryAlbumDate(l10n, created),
                    ),
                  ],
                  const SizedBox(height: AGQSpacing.xs),
                  _MetaLine(
                    icon: Icons.photo_outlined,
                    text: AgqBidi.isolate(count),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AGQSpacing.sm),
            const Icon(
              Icons.chevron_right,
              size: 22,
              color: AGQColors.fgTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// A small glyph and a caption in the metadata grey. The text is a technical
/// run (a date, a count) and arrives already isolated.
class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AGQColors.fgTertiary),
        const SizedBox(width: AGQSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: AGQTypography.caption.copyWith(color: AGQColors.fgTertiary),
          ),
        ),
      ],
    );
  }
}

/// Pushes the album. One place, so the event card and the row cannot drift.
void openGalleryAlbum(BuildContext context, GalleryAlbum album) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => GalleryAlbumScreen(album: album)),
  );
}

/// "View All" — every event album as a row, on a pushed route so the back
/// affordance is the app bar's.
class GalleryEventAlbumsScreen extends ConsumerWidget {
  const GalleryEventAlbumsScreen({super.key, required this.albums});

  final List<GalleryAlbum> albums;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = galleryLocaleOf(ref.watch(localeControllerProvider));
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        bottom: false,
        child: ListView.separated(
          padding: AGQInsets.screen.add(
            EdgeInsetsDirectional.only(
              top: AGQSpacing.lg,
              bottom:
                  MediaQuery.paddingOf(context).bottom +
                  AGQSpacing.bottomClearance,
            ),
          ),
          itemCount: albums.length + 1,
          separatorBuilder: (_, i) =>
              SizedBox(height: i == 0 ? AGQSpacing.section : AGQSpacing.md),
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Eyebrow(text: l10n.navGallery),
                  const SizedBox(height: AGQSpacing.md),
                  ScriptTitle(
                    text: l10n.galleryByEvents,
                    latinStyle: AGQTypography.h1,
                    align: TextAlign.start,
                  ),
                ],
              );
            }
            final album = albums[i - 1];
            return StaggerIn(
              index: i,
              lazy: i > 6,
              onceId: 'gallery-event-row-${album.id}',
              child: GalleryAlbumRow(album: album, locale: locale),
            );
          },
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Sort sheet
// ═══════════════════════════════════════════════════════════════════════════

/// Newest / Oldest / Name. The current choice carries a check glyph as well
/// as the accent, so the state is never conveyed by colour alone.
void showGallerySortSheet(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  final current = ref.read(gallerySortProvider);
  showModalBottomSheet<void>(
    context: context,
    builder: (sheet) {
      final accent = AGQTokens.of(sheet).accentOnCard;
      return SafeArea(
        child: Padding(
          padding: AGQInsets.card,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ScriptBody(
                text: l10n.gallerySortTitle,
                latinStyle: AGQTypography.h3,
                color: AGQColors.fg,
                align: TextAlign.start,
              ),
              const SizedBox(height: AGQSpacing.md),
              for (final (sort, label) in [
                (GallerySort.newest, l10n.gallerySortNewest),
                (GallerySort.oldest, l10n.gallerySortOldest),
                (GallerySort.name, l10n.gallerySortName),
              ])
                PressableScale(
                  semanticLabel: label,
                  semanticToggled: sort == current,
                  onTap: () {
                    ref.read(gallerySortProvider.notifier).set(sort);
                    Navigator.of(sheet).pop();
                  },
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: AGQSpacing.rowMin,
                    ),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AGQSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: ScriptBody(
                            text: label,
                            color: sort == current
                                ? accent
                                : AGQColors.fgSecondary,
                            align: TextAlign.start,
                          ),
                        ),
                        if (sort == current)
                          Icon(Icons.check, size: 20, color: accent),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

// ═══════════════════════════════════════════════════════════════════════════
// Frames and states
// ═══════════════════════════════════════════════════════════════════════════

/// The header over a single child — the skeleton, the empty panel or the
/// error panel — so every non-list state carries the same title and sits
/// exactly where the list would.
class _GalleryFrame extends StatelessWidget {
  const _GalleryFrame({
    required this.header,
    required this.child,
    this.offline,
  });

  final Widget header;
  final Widget child;
  final String? offline;

  @override
  Widget build(BuildContext context) {
    final notice = offline;
    return SingleChildScrollView(
      padding: AGQInsets.screen.add(
        EdgeInsetsDirectional.only(
          top: AGQSpacing.xl,
          bottom:
              MediaQuery.paddingOf(context).bottom + AGQSpacing.bottomClearance,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice != null) ...[
            _OfflineNotice(message: notice),
            const SizedBox(height: AGQSpacing.lg),
          ],
          header,
          const SizedBox(height: AGQSpacing.section),
          child,
        ],
      ),
    );
  }
}

/// Skeleton rows at the list's geometry. Static, not shimmering, and
/// excluded from semantics so a screen reader is not read a wall of nothing.
class _SkeletonRows extends StatelessWidget {
  const _SkeletonRows();

  static const count = 4;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
              child: Container(
                height: GalleryAlbumRow.thumb + AGQSpacing.lg * 2,
                decoration: BoxDecoration(
                  color: AGQColors.surface2,
                  borderRadius: BorderRadius.circular(AGQRadii.card),
                  border: Border.all(color: AGQColors.hairlineFaint),
                ),
              ),
            ),
        ],
      ),
    );
  }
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
