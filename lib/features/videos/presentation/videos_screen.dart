import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../admin/data/localized_draft.dart';
// The house message toast. Named for the screen that needed it first; it is
// the app's only styled SnackBar, and a second copy of the surface, hairline
// and script-aware body would drift from it within a release.
import '../../consent/presentation/privacy_message.dart';
import '../data/video_models.dart';
import '../data/video_repository.dart';

/// Leading thumbnail width (dp). 16:9 at this width lands the row at ~74 dp,
/// just under [AGQSpacing.rowTwoLine]; the row constraint tops it up. On the
/// 4 pt grid (132 = 33 × 4).
const double _thumbWidth = 132;

/// `VID` — the Videos list (`02-SPECIFICATION.md` §5.7).
///
/// Recorded majalis and recitations from the Anjuman's own YouTube channel,
/// non-gated for the pending tier (FR-003 route set).
///
/// **Nothing plays inside this app.** Tapping a row hands the video to the
/// YouTube app through `url_launcher` (FR-190). ADR-0013 chose that for zero
/// ToS surface and zero WebView memory, and ADR-0018 — which allows an
/// embedded player in principle — defers it to Phase 2 and records the
/// consequence the committee has to hear either way: **YouTube's Developer
/// Policies forbid background and screen-off playback** (§III.I.9), which is
/// exactly how members listen to nohas during majalis season. Handing off to
/// the YouTube app is the only route where a member's own Premium
/// subscription can serve that.
///
/// There is no duration, no view count and no channel line on these rows.
/// Without the Data API — which ADR-0018 §2 keeps out of the client, because a
/// key inside an installed APK is extractable — none of that exists, and this
/// app does not invent content.
class VideosScreen extends ConsumerWidget {
  /// Creates the Videos list screen.
  const VideosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(communityVideosProvider);

    return Scaffold(
      // Pushed route: the transparent theme AppBar carries the back chevron
      // while the scene band still bleeds to the very top edge.
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SceneBand(
        kind: BackdropKind.flames,
        image: 'videos_band.jpg',
        opacity: 0.35,
        child: SafeArea(
          bottom: false, // content rides beneath the floating nav
          child: state.when(
            loading: () => const _Scroll(children: [_SkeletonRows()]),
            error: (error, _) =>
                _Scroll(children: [_ErrorPanel(onRetry: () => _refresh(ref))]),
            data: (data) => _Loaded(state: data),
          ),
        ),
      ),
    );
  }

  static void _refresh(WidgetRef ref) =>
      ref.invalidate(communityVideosProvider);
}

/// The padded, header-first scroll every state shares, so the screen title
/// never disappears while the list is loading or has failed.
class _Scroll extends StatelessWidget {
  const _Scroll({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const PageStorageKey('videos-list'),
      padding: AGQInsets.screen.add(
        EdgeInsetsDirectional.only(
          top: AGQSpacing.xl + kToolbarHeight,
          bottom:
              MediaQuery.paddingOf(context).bottom + AGQSpacing.bottomClearance,
        ),
      ),
      children: [
        const _Header(),
        const SizedBox(height: AGQSpacing.section),
        ...children,
      ],
    );
  }
}

class _Loaded extends ConsumerWidget {
  const _Loaded({required this.state});

  final VideoListState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = contentLocaleOf(ref.watch(localeControllerProvider));

    if (state.isEmpty) {
      return _Scroll(
        children: [
          if (state.fromCache) ...[
            _Notice(message: l10n.videosOfflineNotice),
            const SizedBox(height: AGQSpacing.xl),
          ],
          _EmptyState(message: l10n.videosEmpty),
        ],
      );
    }

    // Everything above the rows, built eagerly because it is two or four
    // widgets. The ROWS are built lazily — a `ListView(children: [...])`
    // instantiates every row whether or not it is on screen, and each row
    // holds a decoded 480 px still.
    final leading = <Widget>[
      const _Header(),
      const SizedBox(height: AGQSpacing.section),
      if (state.fromCache) ...[
        _Notice(message: l10n.videosOfflineNotice),
        const SizedBox(height: AGQSpacing.xl),
      ],
    ];

    return ListView.builder(
      key: const PageStorageKey('videos-list'),
      padding: AGQInsets.screen.add(
        EdgeInsetsDirectional.only(
          top: AGQSpacing.xl + kToolbarHeight,
          bottom:
              MediaQuery.paddingOf(context).bottom + AGQSpacing.bottomClearance,
        ),
      ),
      // …the leading block, one entry per video, then the footnote.
      itemCount: leading.length + state.videos.length + 1,
      itemBuilder: (context, index) {
        if (index < leading.length) return leading[index];
        final i = index - leading.length;
        if (i >= state.videos.length) {
          return Padding(
            padding: const EdgeInsetsDirectional.only(top: AGQSpacing.xl),
            // The hand-off and the third-party image fetch are both itemised
            // in the DPDP notice (ADR-0013). Saying it here as well costs one
            // quiet line and means nobody is surprised by leaving the app.
            child: _Footnote(message: l10n.videosHandoffNotice),
          );
        }
        final video = state.videos[i];
        return Padding(
          padding: EdgeInsetsDirectional.only(top: i == 0 ? 0 : AGQSpacing.md),
          child: StaggerIn(
            index: i + 2, // the header consumed stagger steps 0–1
            // Rows built after the first screenful drop their delay, so
            // content is never invisible while it is on screen.
            lazy: i > 6,
            onceId: 'videos-${video.itemId}',
            child: _VideoRow(
              video: video,
              locale: locale,
              offline: state.fromCache,
            ),
          ),
        );
      },
    );
  }
}

/// Editorial header inside the scroll: overline eyebrow, then the screen
/// title large (the Home header pattern). [ScriptTitle] branches script so
/// the ur locale renders Nastaliq RTL instead of a tracked Latin style.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StaggerIn(
          onceId: 'videos-eyebrow',
          child: Eyebrow(text: l10n.moreVideos),
        ),
        const SizedBox(height: AGQSpacing.md),
        StaggerIn(
          index: 1,
          onceId: 'videos-title',
          child: ScriptTitle(
            text: l10n.moreVideos,
            latinStyle: AGQTypography.h1,
            align: TextAlign.start,
          ),
        ),
      ],
    );
  }
}

class _VideoRow extends StatelessWidget {
  const _VideoRow({
    required this.video,
    required this.locale,
    required this.offline,
  });

  final CommunityVideo video;
  final AdminLocale locale;

  /// The list came from the on-disk cache, so there is no connection to hand
  /// the video to YouTube over.
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = video.title.resolve(locale) ?? l10n.videosUntitled;

    return PressableScale(
      onTap: () => _open(context, l10n),
      semanticLabel: title,
      child: Container(
        constraints: const BoxConstraints(minHeight: AGQSpacing.rowTwoLine),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Thumbnail(url: video.thumbnailUrl),
            const SizedBox(width: AGQSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // A title may arrive in any of the three languages
                  // regardless of the reader's, so it branches script.
                  // Arabic-script text fades rather than ellipsises — an
                  // ellipsis after a joined form severs the word (06 §9.4).
                  ScriptBody(
                    text: title,
                    latinStyle: AGQTypography.body,
                    color: AGQColors.fg,
                    align: TextAlign.start,
                  ),
                  const SizedBox(height: AGQSpacing.sm),
                  _WatchChip(label: l10n.videosWatchAction),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, AppLocalizations l10n) async {
    if (offline) {
      showPrivacyMessage(context, l10n.videosNeedConnection);
      return;
    }
    var launched = false;
    try {
      launched = await launchUrl(
        Uri.parse(video.watchUrl),
        // FR-190. The YouTube app takes it when installed; a browser takes it
        // otherwise, which ADR-0013 accepts rather than probing for — an
        // https probe is never an installed-check, because a browser always
        // claims https.
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // Android raises ACTIVITY_NOT_FOUND as a platform exception rather than
      // returning false, so both shapes of "nothing can open this" land here.
      launched = false;
    }
    if (launched || !context.mounted) return;
    // FR-192 — never fail silently.
    showPrivacyMessage(context, l10n.videosNoApp);
  }
}

/// 16:9 thumbnail with the centred crimson play seal.
///
/// `hqdefault.jpg` is 480×360 and therefore **4:3**: the tile crops with
/// `BoxFit.cover` rather than letterboxing, which is ADR-0013's explicit
/// instruction. Decoded at the size it is drawn — a decoded bitmap budget, not
/// a URL, is what costs memory on the target devices (research §B).
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    // Never above the source's own 480 px — upscaling the decode buys nothing
    // and costs the memory it asks for.
    final cacheWidth = (_thumbWidth * dpr).round().clamp(1, 480);

    return ExcludeSemantics(
      child: SizedBox(
        width: _thumbWidth,
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              color: AGQColors.surface3,
              borderRadius: BorderRadius.circular(AGQRadii.chip),
              border: Border.all(color: AGQColors.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  url,
                  fit: BoxFit.cover,
                  cacheWidth: cacheWidth,
                  // Fade in rather than snap: a grid of stills popping in is
                  // the busiest thing on the screen otherwise.
                  frameBuilder: (context, child, frame, wasSync) =>
                      AnimatedOpacity(
                        opacity: wasSync || frame != null ? 1 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: child,
                      ),
                  // A failed still is a quiet plate with a broken glyph, never
                  // a red cross (`02 §5.7` states, `06 §5`: crimson is the
                  // brand, not the alarm).
                  errorBuilder: (context, _, _) => const ColoredBox(
                    color: AGQColors.surface2,
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      size: 20,
                      color: AGQColors.fgQuaternary,
                    ),
                  ),
                ),
                const Center(child: _PlaySeal()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The crimson play seal. Unchanged from the first pass of this screen: it is
/// the one piece of brand colour the row carries.
class _PlaySeal extends StatelessWidget {
  const _PlaySeal();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AGQSpacing.xxl,
      height: AGQSpacing.xxl,
      decoration: const BoxDecoration(
        color: AGQColors.red500,
        shape: BoxShape.circle,
      ),
      // red500 is a fill here, never text (3.34:1 rule) — the glyph on top of
      // it is fg.
      child: const Icon(Icons.play_arrow, color: AGQColors.fg),
    );
  }
}

/// Where the duration chip used to sit. It says what the tap does instead of
/// stating a fact this app cannot know.
class _WatchChip extends StatelessWidget {
  const _WatchChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.sm,
        vertical: AGQSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AGQColors.surface3,
        borderRadius: BorderRadius.circular(AGQRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.open_in_new, size: 12, color: AGQColors.fgTertiary),
          const SizedBox(width: AGQSpacing.xs),
          Flexible(
            child: ScriptBody(
              text: label,
              compact: true,
              color: AGQColors.fgSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: AGQInsets.cardHero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.ondemand_video_outlined,
              size: 40,
              color: AGQColors.fgQuaternary,
            ),
            const SizedBox(height: AGQSpacing.lg),
            ScriptBody(text: message, align: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// The load failed. It names the next step rather than the exception —
/// "try again" is something a member can act on; a Firestore code is not.
class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: AGQInsets.cardHero,
      decoration: BoxDecoration(
        color: AGQColors.surface3,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 32,
            color: AGQColors.fgQuaternary,
          ),
          const SizedBox(height: AGQSpacing.lg),
          ScriptBody(text: l10n.videosLoadFailed, align: TextAlign.center),
          const SizedBox(height: AGQSpacing.xl),
          AgqButton.secondary(label: l10n.actionRetry, onTap: onRetry),
        ],
      ),
    );
  }
}

/// The offline banner. Cached stills still render; uncached ones show the
/// broken-glyph plate, and a tap says what is missing rather than silently
/// doing nothing.
class _Notice extends StatelessWidget {
  const _Notice({required this.message});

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

class _Footnote extends StatelessWidget {
  const _Footnote({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => ScriptBody(
    text: message,
    compact: true,
    latinStyle: AGQTypography.caption,
    color: AGQColors.fgQuaternary,
    align: TextAlign.start,
  );
}

/// Loading: 16:9 skeleton tiles at the exact row geometry (`02 §5.7`).
///
/// Static, not shimmering. The reveal-once doctrine keeps ambient motion off
/// content that has not arrived, and a pulse on every tile is the most
/// expensive thing on the screen on the low-end Android this must run on.
class _SkeletonRows extends StatelessWidget {
  const _SkeletonRows();

  /// Enough to fill the first screen at the row height above, and no more —
  /// a skeleton longer than the viewport promises content that may not exist.
  static const _count = 5;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Column(
        children: [
          for (var i = 0; i < _count; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: _thumbWidth,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AGQColors.surface2,
                          borderRadius: BorderRadius.circular(AGQRadii.chip),
                          border: Border.all(color: AGQColors.hairlineFaint),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AGQSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Bar(widthFactor: 0.9),
                        const SizedBox(height: AGQSpacing.sm),
                        _Bar(widthFactor: 0.45),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.widthFactor});

  final double widthFactor;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: widthFactor,
    child: Container(
      height: AGQSpacing.md,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.badge),
      ),
    ),
  );
}
