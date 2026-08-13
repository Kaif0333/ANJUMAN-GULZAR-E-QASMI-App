import '../../../core/env/flavor.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../ui/ui.dart';

/// Leading thumbnail width (dp). 16:9 at this width lands the row at ~74 dp,
/// just under [AGQSpacing.rowTwoLine]; the row constraint tops it up. On the
/// 4 pt grid (132 = 33 × 4).
const double _thumbWidth = 132;

/// `VID` — the Videos list: majlis recordings from the organisation's
/// channel, non-gated for the pending tier (FR-003 route set).
///
/// The dev flavour renders sample rows so the list rhythm is testable; prod
/// shows the standard empty state until the real feed lands. Tap is a no-op
/// until playback wiring arrives with the backend.
class VideosScreen extends StatelessWidget {
  /// Creates the Videos list screen.
  const VideosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final videos = _sampleVideos(l10n);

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
          child: videos.isEmpty
              ? _EmptyState(message: l10n.emptyContentSoon)
              : ListView.separated(
                  key: const PageStorageKey('videos-list'),
                  padding: AGQInsets.screen.add(
                    EdgeInsetsDirectional.only(
                      top: AGQSpacing.xl + kToolbarHeight,
                      bottom:
                          MediaQuery.paddingOf(context).bottom +
                          AGQSpacing.bottomClearance,
                    ),
                  ),
                  // Item 0 is the editorial header; rows follow.
                  itemCount: videos.length + 1,
                  separatorBuilder: (_, i) => SizedBox(
                    // Header-to-content is the section rhythm; row-to-row is md.
                    height: i == 0 ? AGQSpacing.section : AGQSpacing.md,
                  ),
                  itemBuilder: (context, i) {
                    if (i == 0) return const _Header();
                    return StaggerIn(
                      index: i + 1, // header consumed stagger steps 0–1
                      lazy: i > 6,
                      onceId: 'videos-$i',
                      child: _VideoRow(video: videos[i - 1]),
                    );
                  },
                ),
        ),
      ),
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
  const _VideoRow({required this.video});

  final _SampleVideo video;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: () {}, // playback wiring lands with the real backend feed
      child: Container(
        constraints: const BoxConstraints(minHeight: AGQSpacing.rowTwoLine),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Thumbnail(),
            const SizedBox(width: AGQSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AGQTypography.body.copyWith(color: AGQColors.fg),
                  ),
                  const SizedBox(height: AGQSpacing.xs),
                  Text(
                    video.channel,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: AGQTypography.caption.copyWith(
                      color: AGQColors.fgTertiary,
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.sm),
                  _DurationChip(duration: video.duration),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 16:9 thumbnail placeholder with the centred red play glyph. With real
/// content the YouTube still renders underneath and the glyph stays.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _thumbWidth,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Container(
          decoration: BoxDecoration(
            color: AGQColors.surface3,
            borderRadius: BorderRadius.circular(AGQRadii.chip),
            border: Border.all(color: AGQColors.hairline),
          ),
          alignment: Alignment.center,
          child: Container(
            width: AGQSpacing.xxl,
            height: AGQSpacing.xxl,
            decoration: const BoxDecoration(
              color: AGQColors.red500,
              shape: BoxShape.circle,
            ),
            // red500 is a fill here, never text (3.34:1 rule) — the glyph on
            // top of it is fg.
            child: const Icon(Icons.play_arrow, color: AGQColors.fg),
          ),
        ),
      ),
    );
  }
}

class _DurationChip extends StatelessWidget {
  const _DurationChip({required this.duration});

  final String duration;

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
      child: Text(
        duration,
        style: AGQTypography.micro.copyWith(color: AGQColors.fgSecondary),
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

class _SampleVideo {
  const _SampleVideo({
    required this.title,
    required this.channel,
    required this.duration,
  });

  final String title;
  final String channel;
  final String duration;
}

/// Dev-flavour sample rows so the list rhythm is testable before the real
/// feed lands; every entry is visibly marked with `sampleTag`. Prod returns
/// const [] and the screen shows the standard empty state.
List<_SampleVideo> _sampleVideos(AppLocalizations l10n) {
  if (Env.flavor != Flavor.dev) return const [];
  final tag = l10n.sampleTag;
  const durations = ['12:45', '48:02', '1:03:12', '8:19', '27:36', '15:58'];
  return [
    for (var i = 0; i < durations.length; i++)
      _SampleVideo(
        title: '[$tag] Majlis recording ${i + 1}',
        channel: '[$tag] Majlis-e-Aza — Allahabad',
        duration: durations[i],
      ),
  ];
}
