import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/localized_text.dart';
import '../../../core/motion/motion_scope.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../core/widgets/glass.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/majalis_repository.dart';
import '../domain/majlis.dart';
import 'majlis_detail_screen.dart';
import 'majlis_format.dart';
import 'majlis_widgets.dart';

// Home paints the countdown and the cover-flow and imports them from here;
// they moved to `majlis_widgets.dart` when this screen was rebuilt, and the
// shell must not have to know that.
export 'majlis_widgets.dart' show CountdownBoard, MajlisCoverFlow;

/// `MJL` — the Events screen, rebuilt to the client's reference layout
/// (ADR-0021 D11, 2026-08-19): the title leads on the start side over a
/// photograph that reads on the end side, an Upcoming / Past segmented pill,
/// a section row, and date-block rows with a venue thumbnail. Layout and
/// hierarchy follow the reference exactly; every colour is the brand palette
/// of `docs/06` — the reference's gold is not adopted.
///
/// The list is flat, newest-first for Past and soonest-first for Upcoming,
/// exactly as the repository orders it. The Hijri calendar stays on the
/// detail screen, which is where a member reads the full date.
class MajalisScreen extends ConsumerStatefulWidget {
  const MajalisScreen({super.key});

  @override
  ConsumerState<MajalisScreen> createState() => _MajalisScreenState();
}

class _MajalisScreenState extends ConsumerState<MajalisScreen> {
  final _scroll = ScrollController();
  bool _past = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(Majlis majlis) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MajlisDetailScreen(majlisId: majlis.id, initial: majlis),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = contentLanguageOf(context);

    final selected = _past
        ? ref.watch(pastMajalisProvider)
        : ref.watch(upcomingMajalisProvider);
    final limit = _past
        ? pastMajalisLimitProvider
        : upcomingMajalisLimitProvider;
    final provider = _past ? pastMajalisProvider : upcomingMajalisProvider;

    // "No backend on this host" is a different sentence from "the committee
    // has not scheduled anything". The first cannot promise a notification;
    // the second can, and that promise is the whole point of the empty state.
    final backendAbsent = ref.watch(majalisRepositoryProvider) == null;

    final feed = selected.value;
    final items = feed?.items ?? const <Majlis>[];
    final now = DateTime.now().toUtc();

    return CustomScrollView(
      controller: _scroll,
      key: const PageStorageKey('majalis'),
      slivers: [
        // The segmented control straddles the band's lower edge — half
        // over the photograph, half over the page — so its glass has
        // something to refract, and the parallax carries the picture
        // under it as the member scrolls. Bottom-anchored: at 200 % text
        // scale a taller control grows up into the band, never down into
        // the list.
        SliverToBoxAdapter(
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EventsHeader(
                    scroll: _scroll,
                    title: l10n.eventsTitle,
                    subtitle: l10n.eventsSubtitle,
                  ),
                  const SizedBox(height: EventsSegmentedControl.height / 2),
                ],
              ),
              PositionedDirectional(
                start: AGQSpacing.gutter,
                end: AGQSpacing.gutter,
                bottom: 0,
                child: EventsSegmentedControl(
                  past: _past,
                  onSelect: (past) => setState(() => _past = past),
                ),
              ),
            ],
          ),
        ),
        SliverPadding(
          padding: AGQInsets.screen,
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (feed?.fromCache ?? false) ...[
                  const SizedBox(height: AGQSpacing.lg),
                  _Notice(message: l10n.offlineNotice),
                ],
                if (selected.hasError) ...[
                  const SizedBox(height: AGQSpacing.lg),
                  _Notice(
                    message: switch (selected.error) {
                      MajalisFailure(kind: MajalisFailureKind.offline) =>
                        l10n.errOffline,
                      MajalisFailure(
                        kind: MajalisFailureKind.permissionDenied,
                      ) =>
                        l10n.errAccessRevoked,
                      _ => l10n.majalisLoadFailed,
                    },
                    onRetry: () => ref.invalidate(provider),
                    retryLabel: l10n.actionRetry,
                  ),
                ],
                const SizedBox(height: AGQSpacing.xl),
                _SectionRow(
                  heading: _past
                      ? l10n.eventsSectionPast
                      : l10n.eventsSectionUpcoming,
                  viewAll: (feed?.hasMore ?? false)
                      ? () => ref.read(limit.notifier).showAll()
                      : null,
                ),
                const SizedBox(height: AGQSpacing.md),
              ],
            ),
          ),
        ),
        // Loading: rows at the final card geometry, so nothing jumps when the
        // real programme lands.
        if (selected.isLoading && items.isEmpty)
          SliverPadding(
            padding: AGQInsets.screen,
            sliver: SliverList.separated(
              itemCount: 5,
              separatorBuilder: (_, _) => const SizedBox(height: AGQSpacing.md),
              itemBuilder: (_, _) => const _SkeletonRow(),
            ),
          )
        else if (items.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyState(
              message: backendAbsent || selected.hasError
                  ? l10n.emptyContentSoon
                  : (_past ? l10n.majalisEmptyPast : l10n.majalisEmptyUpcoming),
            ),
          )
        else
          SliverPadding(
            padding: AGQInsets.screen,
            sliver: SliverList.separated(
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AGQSpacing.md),
              itemBuilder: (context, i) {
                final majlis = items[i];
                return StaggerIn(
                  index: i,
                  lazy: i > 6,
                  onceId: 'majlis-${majlis.id}',
                  child: EventCard(
                    majlis: majlis,
                    language: language,
                    now: now,
                    onTap: () => _open(majlis),
                  ),
                );
              },
            ),
          ),
        if (feed?.hasMore ?? false)
          SliverPadding(
            padding: AGQInsets.screen.add(
              const EdgeInsetsDirectional.only(top: AGQSpacing.lg),
            ),
            sliver: SliverToBoxAdapter(
              child: _ShowMore(
                label: l10n.actionShowMore,
                onTap: () => ref.read(limit.notifier).showMore(),
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: SizedBox(
            height:
                MediaQuery.paddingOf(context).bottom +
                AGQSpacing.bottomClearance,
          ),
        ),
      ],
    );
  }
}

/// The member's text scale as a plain factor (1.0 at the default size).
/// The reference layout is exact at 1.0; above it the columns give the text
/// the room it asks for rather than wrapping words by the letter.
double _textScaleOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) / 16;

// ── header ──────────────────────────────────────────────────────────────────

/// The header band: a full-bleed photograph anchored to the END edge, fading
/// to the page ground toward the START edge, with the display title and
/// subtitle set over the dark half. In Urdu the whole band mirrors — title on
/// the right, photograph on the left — and the photograph is flipped so its
/// subject stays on the image side rather than under the title.
///
/// Sized to its own content with a floor of ~35 % of the screen, so a 200 %
/// text scale grows the band instead of clipping the subtitle.
class EventsHeader extends StatelessWidget {
  const EventsHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.scroll,
  });

  final String title;
  final String subtitle;

  /// When given, the photograph drifts at 40 % of the scroll so the band
  /// reads as depth rather than a pasted picture. Off under reduced motion.
  final ScrollController? scroll;

  /// The share of the screen the band occupies on the reference (≈ 35 %).
  static const heightFactor = 0.35;
  static const minHeight = 240.0;
  static const maxHeight = 360.0;

  /// The text column stays clear of the photograph's subject.
  static const _textWidthFactor = 0.64;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final topPadding = MediaQuery.paddingOf(context).top;
    final floor = (size.height * heightFactor).clamp(minHeight, maxHeight);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final reduced = MotionScope.of(context).reduced;
    // 64 % at the default size; the column widens with the text scale so
    // a 200 % "Events" stays one word instead of wrapping by the letter.
    final textWidth = (_textWidthFactor * _textScaleOf(context)).clamp(
      _textWidthFactor,
      1.0,
    );

    // The boundary sits INSIDE the parallax transform, so the decoded
    // photograph is one cached layer and a scroll frame moves it rather
    // than repainting it.
    Widget picture = RepaintBoundary(child: _HeroPicture(flip: rtl));
    final controller = scroll;
    if (controller != null && !reduced) {
      picture = AnimatedBuilder(
        animation: controller,
        builder: (_, child) {
          final offset = controller.hasClients
              ? controller.offset.clamp(0.0, maxHeight)
              : 0.0;
          return Transform.translate(
            offset: Offset(0, offset * 0.4),
            child: child,
          );
        },
        child: picture,
      );
    }

    return ClipRect(
      child: Stack(
        children: [
          Positioned.fill(child: ExcludeSemantics(child: picture)),
          // The reading scrim: solid ground on the start half, clear on the
          // end half, so the title sits on near-black and the photograph is
          // actually seen. `AlignmentDirectional` mirrors it for Urdu.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                  stops: const [0.0, 0.32, 0.60, 1.0],
                  colors: [
                    AGQColors.bg,
                    AGQColors.bg,
                    AGQColors.bg.withValues(alpha: 0.4),
                    AGQColors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // The foot of the band dissolves into the page so it lands
          // without a seam — solid only at the very edge, so the strip the
          // segmented control straddles keeps ~40 % of the photograph for
          // its glass to refract.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: const Alignment(0, 0.3),
                  stops: const [0.0, 0.12, 1.0],
                  colors: [
                    AGQColors.bg,
                    AGQColors.bg.withValues(alpha: 0.6),
                    AGQColors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Full width, so the loose Stack sizes to the band and not to the
          // text column; the floor keeps the reference's proportion.
          SizedBox(
            width: double.infinity,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: floor),
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: AGQSpacing.gutter,
                  end: AGQSpacing.gutter,
                  top: topPadding + AGQSpacing.section,
                  bottom: AGQSpacing.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FractionallySizedBox(
                      widthFactor: textWidth,
                      alignment: AlignmentDirectional.centerStart,
                      child: _HeroTitle(text: title),
                    ),
                    const SizedBox(height: AGQSpacing.sm),
                    FractionallySizedBox(
                      widthFactor: textWidth,
                      alignment: AlignmentDirectional.centerStart,
                      child: ScriptBody(
                        text: subtitle,
                        latinStyle: AGQTypography.body,
                        color: AGQColors.fgTertiary,
                        align: TextAlign.start,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The red-lit minbar photograph. Its subject sits at 60–85 % of the frame's
/// width, and the 16:9 frame is far wider than the band, so a cover crop
/// anchored to the image's right edge would land the minbar mid-band under
/// the scrim. [_subject] anchors the crop a little right of centre, which
/// puts the minbar in the band's end third on a 360 dp and a 412 dp phone
/// alike. The whole picture is flipped for RTL, so the subject stays on the
/// image side of the band in every locale.
class _HeroPicture extends StatelessWidget {
  const _HeroPicture({required this.flip});

  final bool flip;

  static const _subject = Alignment(0.2, 0);

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : EventsHeader.maxHeight;
        return Transform.flip(
          flipX: flip,
          child: Image.asset(
            'assets/images/majalis_hero.jpg',
            fit: BoxFit.cover,
            alignment: _subject,
            // Decoded at the band's own height (FR-153): the 1660 px source
            // would otherwise hold six megabytes behind a 280 dp strip.
            cacheHeight: (height * ratio).round().clamp(1, 1600),
            errorBuilder: (_, _, _) =>
                const ColoredBox(color: AGQColors.bgMarketing),
          ),
        );
      },
    );
  }
}

/// The display title, in the script the string arrives in.
///
/// Latin is set in **Gulzar's own Latin** — the one serif the app bundles,
/// chosen in `docs/06` §0 R1 precisely because it matches the Nastaliq — so
/// "Events" and «تقریبات» are one family at one size. Gulzar's vertical
/// metrics are Nastaliq-tall (1500 / 1200 per em), so the Latin line uses
/// `leadingDistribution.even` to keep the capitals inside the line box
/// instead of the proportional split that would push them above it.
class _HeroTitle extends StatelessWidget {
  const _HeroTitle({required this.text});

  final String text;

  static const _latinSize = 40.0;
  static const _urduSize = 36.0;

  @override
  Widget build(BuildContext context) {
    if (isArabicScript(text)) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Text(
          text,
          textAlign: TextAlign.start,
          style: AGQTokens.of(context).typography.urTitle.copyWith(
            fontSize: _urduSize,
            color: AGQColors.fg,
          ),
        ),
      );
    }
    return Text(
      text,
      textAlign: TextAlign.start,
      style: const TextStyle(
        fontFamily: AGQFonts.gulzar,
        fontFamilyFallback: AGQFonts.fallback,
        fontSize: _latinSize,
        height: 1.1,
        letterSpacing: 0,
        leadingDistribution: TextLeadingDistribution.even,
        color: AGQColors.fg,
      ),
    );
  }
}

// ── segmented control ───────────────────────────────────────────────────────

/// Upcoming · Past as one full-width pill: a glass track (sigma 10, tint
/// 0.08) over the band's lower edge, and a crimson pill that SLIDES between
/// the two halves — `AGQDur.standard` on the signature curve, no overshoot
/// (the restraint rule). The state is carried by the fill, never by the
/// glass. Not a Material `SegmentedButton`: its fixed height clips Naskh
/// (ADR-0010).
class EventsSegmentedControl extends StatelessWidget {
  const EventsSegmentedControl({
    super.key,
    required this.past,
    required this.onSelect,
  });

  final bool past;
  final ValueChanged<bool> onSelect;

  static const height = 52.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final motion = MotionScope.of(context);
    // Each half carries the [height] floor itself (see `_Segment`), so the
    // track needs no minimum of its own.
    return GlassSurface(
      shape: GlassShape.pill,
      sigma: 10,
      tint: 0.08,
      padding: const EdgeInsetsDirectional.all(AGQSpacing.xs),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: AlignmentDirectional(past ? 1 : -1, 0),
              duration: motion.spatial(AGQDur.standard),
              curve: AGQCurve.signature,
              child: const FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.all(
                      Radius.circular(AGQRadii.pill),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AGQColors.red500, AGQColors.red600],
                    ),
                    border: Border(
                      top: BorderSide(color: AGQColors.hairlineEmphasis),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _Segment(
                  icon: Icons.calendar_today_outlined,
                  label: l10n.majalisSegmentUpcoming,
                  selected: !past,
                  onTap: () => onSelect(false),
                ),
              ),
              Expanded(
                child: _Segment(
                  icon: Icons.schedule_outlined,
                  label: l10n.majalisSegmentPast,
                  selected: past,
                  onTap: () => onSelect(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Label on the crimson fill is `fg` (5.5:1); off it, the plain light grey
    // of the reference. The colour flip crossfades at `quick` (06 §10).
    final colour = selected ? AGQColors.fg : AGQColors.fgSecondary;
    return Semantics(
      selected: selected,
      child: PressableScale(
        onTap: onTap,
        haptic: true,
        child: ConstrainedBox(
          // A floor, not a height: the Urdu label is Naskh, and Naskh at
          // 200 % text scale needs whatever the line asks for.
          constraints: const BoxConstraints(
            minHeight: EventsSegmentedControl.height - 2 * AGQSpacing.xs,
          ),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: colour),
            duration: AGQDur.quick,
            curve: AGQCurve.standard,
            builder: (context, animated, _) {
              final c = animated ?? colour;
              return Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 18, color: c),
                  const SizedBox(width: AGQSpacing.sm),
                  Flexible(
                    child: ScriptBody(
                      text: label,
                      compact: true,
                      latinStyle: AGQTypography.h3.copyWith(fontSize: 15),
                      color: c,
                      align: TextAlign.center,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ── section row ─────────────────────────────────────────────────────────────

/// "Upcoming Events" on the start side; "View all ›" in the accent red on
/// the end side, present only while the server holds more than the page on
/// screen — a link that could do nothing would be a small lie.
class _SectionRow extends StatelessWidget {
  const _SectionRow({required this.heading, this.viewAll});

  final String heading;
  final VoidCallback? viewAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onViewAll = viewAll;
    // A Wrap with space-between: heading at the start edge, link at the end
    // edge — and when a 200 % Roman-Urdu link no longer fits beside the
    // heading it drops under it instead of overflowing the row.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AGQSpacing.md,
      runSpacing: AGQSpacing.xs,
      children: [
        ScriptTitle(
          text: heading,
          latinStyle: AGQTypography.h2,
          color: AGQColors.fg,
          align: TextAlign.start,
        ),
        if (onViewAll != null)
          PressableScale(
            onTap: onViewAll,
            semanticLabel: l10n.eventsViewAllSemantics,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: ScriptBody(
                    text: l10n.viewAll,
                    compact: true,
                    latinStyle: AGQTypography.bodySm.copyWith(
                      fontVariations: const [FontVariation('wght', 560)],
                    ),
                    color: AGQColors.accentOn(AGQColors.bg),
                  ),
                ),
                // `chevron_right` is a mirrored glyph: the Icon flips it for
                // Urdu on its own.
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: AGQColors.accentOn(AGQColors.bg),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ── event card ──────────────────────────────────────────────────────────────

/// One event: the date block, the time · title · venue column, and the
/// venue thumbnail — three columns in the reference's exact order, which the
/// `Row` mirrors for Urdu on its own.
class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.majlis,
    required this.language,
    required this.now,
    required this.onTap,
  });

  final Majlis majlis;
  final AppLanguage language;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AGQTokens.of(context);
    final title = majlis.title.resolve(language);
    final venue = majlis.venueName.resolve(language);
    final live = majlis.isLiveAt(now);
    // At accessibility text sizes the middle column is what the member came
    // for; the thumbnail yields its 80 dp to it (the detail screen still
    // carries the photograph as its hero).
    final showThumbnail = _textScaleOf(context) < 1.5;

    // A cancelled majlis recedes through its title colour, never through
    // illegible text: fgQuaternary fails AA and a title is information.
    final titleColour = majlis.cancelled ? AGQColors.fgSecondary : AGQColors.fg;

    return PressableScale(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AGQColors.surface3,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        // The edge-light that replaces a shadow (06 §2): lit from above.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AGQRadii.card),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [AGQColors.edgeLight, AGQColors.transparent],
          ),
        ),
        child: MergeSemantics(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AGQSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                EventDateBlock(majlis: majlis),
                const SizedBox(width: AGQSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // A Wrap, not a Row: "CANCELLED" beside the clock
                      // needs a second line in a 136 dp column on a 360 dp
                      // phone, and must never overflow it.
                      Wrap(
                        spacing: AGQSpacing.sm,
                        runSpacing: AGQSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (live || majlis.cancelled)
                            MajlisStateChip(
                              label: majlis.cancelled
                                  ? l10n.majlisCancelledChip
                                  : l10n.majlisLiveChip,
                              live: live && !majlis.cancelled,
                            )
                          else
                            const _Dot(),
                          // The clock is a technical run: LTR whatever
                          // surrounds it, never inside an Urdu sentence.
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              MajlisFormat.clock12(l10n, majlis.startWall),
                              style: AGQTypography.caption.copyWith(
                                color: AGQColors.fgTertiary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AGQSpacing.xs),
                      if (title != null)
                        Directionality(
                          textDirection: title.direction,
                          child: Text(
                            title.value,
                            maxLines: 2,
                            // Arabic script is never ellipsised (06 §9.3).
                            overflow: TextOverflow.fade,
                            style:
                                (title.direction == TextDirection.rtl
                                        ? tokens.typography.urTitle.copyWith(
                                            fontSize: 20,
                                          )
                                        : AGQTypography.h3)
                                    .copyWith(color: titleColour),
                          ),
                        ),
                      if (venue != null) ...[
                        const SizedBox(height: AGQSpacing.xs),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsetsDirectional.only(
                                top: AGQSpacing.xxs,
                              ),
                              child: Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: AGQColors.fgTertiary,
                              ),
                            ),
                            const SizedBox(width: AGQSpacing.xs),
                            Expanded(
                              child: ScriptBody(
                                text: venue.value,
                                compact: true,
                                latinStyle: AGQTypography.caption,
                                color: AGQColors.fgTertiary,
                                align: TextAlign.start,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (showThumbnail) ...[
                  const SizedBox(width: AGQSpacing.md),
                  EventThumbnail(
                    url: majlis.cardImage,
                    semanticLabel: l10n.eventsCoverSemantics,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The small crimson seal before the time — a graphic, so `red500` is right
/// (06 §3: fills and graphics, never text below 24 sp).
class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 6,
    height: 6,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AGQColors.red500,
        shape: BoxShape.circle,
      ),
    ),
  );
}

/// The date block: month in the accent red, the day large and white,
/// the weekday in grey — the venue date, never the device's. A sunken well
/// (surface1) inside the card with a 72 × 80 dp floor: never a fixed box,
/// because the Urdu weekday is Naskh and Naskh is never boxed — the well
/// grows with the word, in both directions.
class EventDateBlock extends StatelessWidget {
  const EventDateBlock({super.key, required this.majlis});

  final Majlis majlis;

  static const width = 72.0;
  static const minHeight = 80.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wall = majlis.startWall;
    return Container(
      constraints: const BoxConstraints(minWidth: width, minHeight: minHeight),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.xs,
        vertical: AGQSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AGQColors.surface1,
        borderRadius: BorderRadius.circular(AGQRadii.button),
        border: Border.all(color: AGQColors.hairlineFaint),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Eyebrow(
            text: MajlisFormat.monthShort(l10n, wall.month),
            color: AGQColors.accentOn(AGQColors.surface1),
            align: TextAlign.center,
          ),
          const SizedBox(height: AGQSpacing.xxs),
          // Digits are Latin and LTR in every locale (06 §9.4 rule 5).
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              MajlisFormat.dayOfMonth(majlis),
              style: AGQTypography.numeralHero.copyWith(
                fontSize: 30,
                height: 1.0,
                color: AGQColors.fg,
              ),
            ),
          ),
          const SizedBox(height: AGQSpacing.xxs),
          Eyebrow(
            text: MajlisFormat.weekdayShort(l10n, wall.weekday),
            color: AGQColors.fgTertiary,
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// The venue thumbnail: 80 dp square, 12 dp radius. A photograph fades in
/// (never scales or slides — sacred content carries no overshoot); a missing
/// or failed one shows the brand placeholder, never a broken-image box.
class EventThumbnail extends StatelessWidget {
  const EventThumbnail({super.key, required this.url, this.semanticLabel});

  final String? url;
  final String? semanticLabel;

  static const size = 80.0;

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final source = url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AGQRadii.button),
      child: SizedBox(
        width: size,
        height: size,
        child: source == null
            ? const _ThumbnailPlaceholder()
            : Image.network(
                source,
                fit: BoxFit.cover,
                // Decoded at tile size (FR-181): a 1920 px cover behind an
                // 80 dp square is how a 3 GB phone dies.
                cacheWidth: (size * ratio).round(),
                semanticLabel: semanticLabel,
                gaplessPlayback: true,
                frameBuilder: (context, child, frame, synchronous) {
                  if (synchronous) return child;
                  return AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: AGQDur.standard,
                    curve: AGQCurve.standard,
                    child: child,
                  );
                },
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const ColoredBox(color: AGQColors.surface1),
                errorBuilder: (_, _, _) => const _ThumbnailPlaceholder(),
              ),
      ),
    );
  }
}

/// The organisation's own mark, quiet, on a sunken well — the committee's
/// artwork rather than the procedural drawing (ADR-0021 D9). Decorative, so
/// it says nothing to a screen reader.
class _ThumbnailPlaceholder extends StatelessWidget {
  const _ThumbnailPlaceholder();

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return ExcludeSemantics(
      child: ColoredBox(
        color: AGQColors.surface1,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AGQSpacing.lg),
          child: Opacity(
            opacity: 0.32,
            child: Image.asset(
              'assets/brand/logo_mark.png',
              fit: BoxFit.contain,
              cacheWidth: (EventThumbnail.size * ratio).round(),
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}

// ── states ──────────────────────────────────────────────────────────────────

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        height: EventDateBlock.minHeight + 2 * AGQSpacing.md,
        decoration: BoxDecoration(
          color: AGQColors.surface3,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
      ),
    );
  }
}

/// An inline panel above the list: the offline chip and the error state share
/// one shape, because both say the same kind of thing about the same list.
class _Notice extends StatelessWidget {
  const _Notice({required this.message, this.onRetry, this.retryLabel});

  final String message;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: AGQInsets.cardCompact,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScriptBody(text: message, compact: true, color: AGQColors.fgTertiary),
          if (onRetry != null && retryLabel != null) ...[
            const SizedBox(height: AGQSpacing.sm),
            PressableScale(
              onTap: onRetry!,
              child: SizedBox(
                height: AGQSpacing.tapTarget,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ScriptBody(
                    text: retryLabel!,
                    compact: true,
                    color: AGQColors.accentOn(AGQColors.surface2),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShowMore extends StatelessWidget {
  const _ShowMore({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: AGQSpacing.tapTarget),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AGQRadii.button),
          border: Border.all(color: AGQColors.hairlineStrong),
        ),
        child: ScriptBody(
          text: label,
          compact: true,
          color: AGQColors.fgSecondary,
        ),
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
              Icons.event_note_outlined,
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
