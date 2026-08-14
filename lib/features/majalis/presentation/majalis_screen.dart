import 'dart:async' show Timer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/localized_text.dart';
import '../../../core/motion/motion_scope.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../core/widgets/sanad_frame.dart';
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

/// `MJL` — the Majalis screen, reading the committee's real programme from
/// `events` and carrying two of the app's signature moments:
///
/// * The SCROLL-SCRUBBED hero (07 §9): the finger is the only clock. Scroll
///   drives depth — the hero plate tilts back in perspective, the Urdu
///   watermark drifts at half rate, the title compresses toward the bar.
///   `AnimationController.value = f(scrollOffset)`; never `forward()`.
/// * The departure-board COUNTDOWN: per-digit odometer rolling toward the
///   next majlis, always downward, tabular figures (spec §5 HOM block 2).
///
/// Grouping is by **Hijri month**, never by `startAt.toLocal().month`
/// (FR-140): two Gregorian-adjacent events can belong to different Hijri days,
/// and one Gregorian date can hold two Hijri days.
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

    // The hero always leads with the NEXT majlis, whichever segment is
    // selected — the countdown is the reason this screen exists.
    final upcoming = ref.watch(upcomingMajalisProvider);
    final selected = _past ? ref.watch(pastMajalisProvider) : upcoming;

    // "No backend on this host" is a different sentence from "the committee
    // has not scheduled anything". The first cannot promise a notification;
    // the second can, and that promise is the whole point of the empty state.
    final backendAbsent = ref.watch(majalisRepositoryProvider) == null;

    final feed = selected.value;
    final items = feed?.items ?? const <Majlis>[];
    final next = upcoming.value?.items.firstOrNull;

    return CustomScrollView(
      controller: _scroll,
      key: const PageStorageKey('majalis'),
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _ScrubHeroDelegate(
            topPadding: MediaQuery.paddingOf(context).top,
            next: next,
            nextTitle: next?.title.resolve(language),
            l10n: l10n,
          ),
        ),
        SliverPadding(
          padding: AGQInsets.screen.add(
            const EdgeInsetsDirectional.only(top: AGQSpacing.xl),
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Segments(
                  past: _past,
                  onSelect: (past) => setState(() => _past = past),
                ),
                if (feed?.fromCache ?? false) ...[
                  const SizedBox(height: AGQSpacing.md),
                  _Notice(message: l10n.offlineNotice),
                ],
                if (selected.hasError) ...[
                  const SizedBox(height: AGQSpacing.md),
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
                    onRetry: () => ref.invalidate(
                      _past ? pastMajalisProvider : upcomingMajalisProvider,
                    ),
                    retryLabel: l10n.actionRetry,
                  ),
                ],
                const SizedBox(height: AGQSpacing.lg),
              ],
            ),
          ),
        ),
        // Loading: six rows at the final 76 dp geometry, so nothing jumps when
        // the real programme lands.
        if (selected.isLoading && items.isEmpty)
          SliverPadding(
            padding: AGQInsets.screen,
            sliver: SliverList.separated(
              itemCount: 6,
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
          ..._groupedSlivers(items, language, l10n),
        if (feed?.hasMore ?? false)
          SliverPadding(
            padding: AGQInsets.screen.add(
              const EdgeInsetsDirectional.only(top: AGQSpacing.lg),
            ),
            sliver: SliverToBoxAdapter(
              child: _ShowMore(
                label: l10n.actionShowMore,
                onTap: () => ref
                    .read(
                      (_past
                              ? pastMajalisLimitProvider
                              : upcomingMajalisLimitProvider)
                          .notifier,
                    )
                    .showMore(),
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

  /// One `SliverMainAxisGroup` per Hijri month: its header pins while that
  /// month is on screen and scrolls away with it, which is what a plain
  /// `SliverPersistentHeader(pinned: true)` cannot do on its own.
  List<Widget> _groupedSlivers(
    List<Majlis> items,
    AppLanguage language,
    AppLocalizations l10n,
  ) {
    final groups = <({int year, int month}), List<Majlis>>{};
    for (final majlis in items) {
      final key = (year: majlis.hijri.year, month: majlis.hijri.month);
      (groups[key] ??= <Majlis>[]).add(majlis);
    }

    final now = DateTime.now().toUtc();
    var index = 0;
    final slivers = <Widget>[];
    groups.forEach((key, group) {
      slivers.add(
        SliverMainAxisGroup(
          slivers: [
            SliverPersistentHeader(
              pinned: true,
              delegate: _HijriMonthHeader(
                // A month outside 1–12 means the committee has not entered a
                // Hijri date; the group still renders, it simply carries the
                // screen name instead of a month it does not have.
                label: key.month >= 1 && key.month <= 12
                    ? '${MajlisFormat.hijriMonth(l10n, key.month)} ${key.year}'
                    : l10n.navMajalis,
              ),
            ),
            SliverPadding(
              padding: AGQInsets.screen.add(
                const EdgeInsetsDirectional.only(bottom: AGQSpacing.lg),
              ),
              sliver: SliverList.separated(
                itemCount: group.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AGQSpacing.md),
                itemBuilder: (context, i) {
                  final majlis = group[i];
                  final position = index++;
                  return StaggerIn(
                    index: position,
                    lazy: position > 6,
                    onceId: 'majlis-${majlis.id}',
                    child: _MajlisCard(
                      majlis: majlis,
                      language: language,
                      now: now,
                      onTap: () => _open(majlis),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    });
    return slivers;
  }
}

/// Upcoming · Past. Not a Material `SegmentedButton`: its fixed height clips
/// Nastaliq, which is the same reason the barrel hides `Chip` (ADR-0010).
class _Segments extends StatelessWidget {
  const _Segments({required this.past, required this.onSelect});

  final bool past;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget segment(String label, bool isPast) {
      final selected = past == isPast;
      return Expanded(
        child: PressableScale(
          onTap: () => onSelect(isPast),
          child: SizedBox(
            height: AGQSpacing.tapTarget,
            child: Center(
              child: AnimatedContainer(
                duration: AGQDur.quick,
                curve: AGQCurve.standard,
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 40),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AGQColors.redA18 : AGQColors.transparent,
                  borderRadius: BorderRadius.circular(AGQRadii.chip),
                  border: Border.all(
                    color: selected
                        ? AGQColors.hairlineStrong
                        : AGQColors.transparent,
                  ),
                ),
                child: ScriptBody(
                  text: label,
                  compact: true,
                  color: selected ? AGQColors.red300 : AGQColors.fgTertiary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsetsDirectional.all(AGQSpacing.xs),
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Row(
        children: [
          segment(l10n.majalisSegmentUpcoming, false),
          segment(l10n.majalisSegmentPast, true),
        ],
      ),
    );
  }
}

/// The pinned Hijri-month header (spec §5.2, height 64).
class _HijriMonthHeader extends SliverPersistentHeaderDelegate {
  const _HijriMonthHeader({required this.label});

  final String label;

  @override
  double get maxExtent => 64;

  @override
  double get minExtent => 64;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    return Container(
      // surface1 is the token for sticky headers (06 §1). Opaque rather than a
      // blurred scrim: a BackdropFilter behind a list that scrolls is the most
      // expensive thing on a tier-C device, and this must not cost frames.
      color: AGQColors.surface1,
      padding: AGQInsets.screen,
      alignment: AlignmentDirectional.centerStart,
      foregroundDecoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AGQColors.hairline)),
      ),
      child: Eyebrow(text: label, color: AGQColors.fgTertiary),
    );
  }

  @override
  bool shouldRebuild(_HijriMonthHeader old) => old.label != label;
}

/// The scrubbed hero. shrinkOffset IS the animation clock (07 §9): every
/// visual is a pure function of it, so the motion is glued to the finger,
/// reversible, and can never play at the wrong speed.
class _ScrubHeroDelegate extends SliverPersistentHeaderDelegate {
  const _ScrubHeroDelegate({
    required this.topPadding,
    required this.next,
    required this.nextTitle,
    required this.l10n,
  });

  final double topPadding;

  /// Null until the committee has entered a programme — the hero then carries
  /// the screen title alone rather than a countdown to nothing.
  final Majlis? next;
  final ResolvedText? nextTitle;
  final AppLocalizations l10n;

  @override
  double get maxExtent => 316 + topPadding;

  @override
  double get minExtent => 84 + topPadding;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final reduced = MotionScope.of(context).reduced;
    // Reduce-motion: scrub snaps at the midpoint, cross-faded — the header
    // still collapses, nothing glides (07 §6).
    final s = reduced ? (t < 0.5 ? 0.0 : 1.0) : t;

    final tokens = AGQTokens.of(context);
    final target = next;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Depth plate: recedes and tilts away as the finger scrubs.
          Positioned.fill(
            child: Transform(
              alignment: Alignment.topCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0010) // 07 §10 perspective range
                ..rotateX(0.22 * s)
                ..translateByDouble(0, -24.0 * s, 120.0 * s, 1),
              child: Opacity(
                opacity: 1 - 0.35 * s,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AGQColors.surface3, AGQColors.bg],
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const Opacity(
                        opacity: 0.55,
                        child: ScenePaint(
                          kind: BackdropKind.flags,
                          image: 'majalis_hero.jpg',
                        ),
                      ),
                      Align(
                        // The watermark drifts at HALF the scrub rate — the
                        // parallax layer that sells the depth.
                        alignment: Alignment(0.9, -0.2 + 0.8 * s),
                        child: IgnorePointer(
                          child: Directionality(
                            textDirection: TextDirection.rtl,
                            child: SizedBox(
                              height: 120,
                              child: FittedBox(
                                fit: BoxFit.contain,
                                child: Text(
                                  l10n.navMajalis,
                                  style: TextStyle(
                                    fontFamily: AGQFonts.gulzar,
                                    fontFamilyFallback: const [
                                      AGQFonts.nastaliqFallback,
                                    ],
                                    fontSize: 64,
                                    color: AGQColors.hairlineStrong,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Foreground: title compresses toward the bar; countdown holds.
          PositionedDirectional(
            start: AGQSpacing.gutter,
            end: AGQSpacing.gutter,
            bottom: AGQSpacing.lg + (1 - s) * AGQSpacing.section,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (nextTitle != null)
                  Opacity(
                    opacity: 1 - s,
                    child: Directionality(
                      textDirection: nextTitle!.direction,
                      child: Text(
                        nextTitle!.value,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style:
                            (nextTitle!.direction == TextDirection.rtl
                                    ? tokens.typography.urTitle
                                    : AGQTypography.h3)
                                .copyWith(color: AGQColors.fg),
                      ),
                    ),
                  ),
                SizedBox(height: (1 - s) * AGQSpacing.md),
                Text(
                  l10n.navMajalis,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: TextStyle.lerp(
                    AGQTypography.display.copyWith(color: AGQColors.fg),
                    AGQTypography.h3.copyWith(color: AGQColors.fg),
                    s,
                  ),
                ),
                const SizedBox(height: AGQSpacing.sm),
                if (target != null)
                  CountdownBoard(target: target.startAt, compact: s > 0.6),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_ScrubHeroDelegate old) =>
      old.next?.id != next?.id ||
      old.next?.startAt != next?.startAt ||
      old.nextTitle?.value != nextTitle?.value ||
      old.topPadding != topPadding;
}

/// The departure board: HH:MM:SS to the target, each digit rolling in its
/// own column, always downward, shortest modular path — tabularFigures so
/// nothing shifts laterally (spec HOM block 2; 06 §9.2 numeral rule).
class CountdownBoard extends StatefulWidget {
  const CountdownBoard({super.key, required this.target, this.compact = false});

  /// The real `events.startAt`, as a UTC instant.
  final DateTime target;
  final bool compact;

  @override
  State<CountdownBoard> createState() => _CountdownBoardState();
}

class _CountdownBoardState extends State<CountdownBoard> {
  Timer? _timer;
  late Duration _left;

  @override
  void initState() {
    super.initState();
    _left = _remaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left = _remaining());
    });
  }

  @override
  void didUpdateWidget(CountdownBoard old) {
    super.didUpdateWidget(old);
    // The committee moving a majlis must retarget the board immediately, not
    // at the next tick of a stale target.
    if (old.target != widget.target) _left = _remaining();
  }

  /// Both sides in UTC. Comparing a UTC instant against a local `DateTime`
  /// silently subtracts the device offset twice.
  Duration _remaining() =>
      widget.target.toUtc().difference(DateTime.now().toUtc());

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = _left.isNegative ? Duration.zero : _left;
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    final text = '$h:$m:$s';
    final style =
        (widget.compact
                ? AGQTypography.h3
                : AGQTypography.numeralHero.copyWith(fontSize: 40))
            .copyWith(color: AGQColors.accentOn(AGQColors.bg));

    // Digits are LTR always (06 §9.4 rule 5); announced as one label.
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final ch in text.split(''))
                ch == ':'
                    ? Text(':', style: style)
                    : _RollingDigit(digit: ch, style: style),
            ],
          ),
        ),
      ),
    );
  }
}

class _RollingDigit extends StatelessWidget {
  const _RollingDigit({required this.digit, required this.style});

  final String digit;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final reduced = MotionScope.of(context).reduced;
    if (reduced) return Text(digit, style: style);
    return ClipRect(
      child: AnimatedSwitcher(
        duration: AGQDur.standard,
        switchInCurve: AGQCurve.signature,
        switchOutCurve: AGQCurve.depart,
        transitionBuilder: (child, anim) {
          // Always rolling DOWNWARD (the board only ever counts down).
          final incoming = child.key == ValueKey(digit);
          return SlideTransition(
            position: Tween<Offset>(
              begin: Offset(0, incoming ? -1 : 0),
              end: Offset(0, incoming ? 0 : 1),
            ).animate(anim),
            child: child,
          );
        },
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.center,
          children: [...previous, ?current],
        ),
        child: Text(digit, key: ValueKey(digit), style: style),
      ),
    );
  }
}

/// One majlis in the list: Sanad-cornered card, leading date block, title in
/// its own script, venue and venue time.
class _MajlisCard extends StatelessWidget {
  const _MajlisCard({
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
    final speaker = majlis.speaker.resolve(language);
    final live = majlis.isLiveAt(now);
    final ended = majlis.hasEndedAt(now);

    // A past majlis recedes through its SURFACE, not through illegible text:
    // fgQuaternary is 3.04:1 and may never carry information (06 §4), and a
    // majlis title is information.
    final titleColour = ended ? AGQColors.fgSecondary : AGQColors.fg;

    return PressableScale(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: ended ? AGQColors.surface1 : AGQColors.surface2,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: SanadFrame(
          inset: 8,
          arm: 10,
          child: Padding(
            padding: AGQInsets.card,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DateBlock(majlis: majlis),
                const SizedBox(width: AGQSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (live || majlis.cancelled) ...[
                        _StateChip(
                          label: majlis.cancelled
                              ? l10n.majlisCancelledChip
                              : l10n.majlisLiveChip,
                          live: live && !majlis.cancelled,
                        ),
                        const SizedBox(height: AGQSpacing.sm),
                      ],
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
                                        ? tokens.typography.urTitle
                                        : AGQTypography.h3)
                                    .copyWith(color: titleColour, fontSize: 18),
                          ),
                        ),
                      const SizedBox(height: AGQSpacing.xs),
                      if (venue != null)
                        ScriptBody(
                          text: venue.value,
                          compact: true,
                          color: AGQColors.fgTertiary,
                        ),
                      const SizedBox(height: AGQSpacing.xxs),
                      // The clock is a technical run: LTR whatever surrounds
                      // it, and never concatenated into an Urdu sentence.
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          MajlisFormat.timeRange(majlis),
                          style: AGQTypography.caption.copyWith(
                            color: AGQColors.fgTertiary,
                          ),
                        ),
                      ),
                      if (speaker != null) ...[
                        const SizedBox(height: AGQSpacing.xxs),
                        ScriptBody(
                          text: speaker.value,
                          compact: true,
                          color: AGQColors.fgTertiary,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AGQSpacing.md),
                const Icon(Icons.chevron_right, color: AGQColors.fgTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Gregorian day number over the Hijri day — the two calendars a member
/// actually navigates by, side by side (spec §5.2).
class _DateBlock extends StatelessWidget {
  const _DateBlock({required this.majlis});

  final Majlis majlis;

  @override
  Widget build(BuildContext context) {
    final wall = majlis.startWall;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            wall.day.toString().padLeft(2, '0'),
            style: AGQTypography.numeralHero.copyWith(
              fontSize: 26,
              color: AGQColors.fg,
            ),
          ),
          const SizedBox(height: AGQSpacing.xxs),
          if (majlis.hijri.isUsable)
            Text(
              majlis.hijri.day.toString(),
              style: AGQTypography.numeralOrnament.copyWith(
                color: AGQColors.accentOn(AGQColors.surface2),
              ),
            ),
        ],
      ),
    );
  }
}

class _StateChip extends StatelessWidget {
  const _StateChip({required this.label, required this.live});

  final String label;

  /// Live carries the brand fill; cancelled stays a quiet hairline plate —
  /// crimson is the BRAND, not the alarm (06 §5).
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.sm,
        vertical: AGQSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: live ? AGQColors.red500 : AGQColors.surface3,
        borderRadius: BorderRadius.circular(AGQRadii.badge),
        border: Border.all(
          color: live ? AGQColors.transparent : AGQColors.hairlineStrong,
        ),
      ),
      child: Eyebrow(
        text: label,
        color: live ? AGQColors.fg : AGQColors.fgTertiary,
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AGQSpacing.rowTwoLine,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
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

/// The perspective cover-flow (07 §5 row 35 — the sanctioned rotateY):
/// upcoming majalis as a depth carousel. Side cards recede and turn toward
/// the centre; the focused card stands square.
class MajlisCoverFlow extends StatefulWidget {
  const MajlisCoverFlow({super.key, required this.majalis, this.onTap});

  final List<Majlis> majalis;
  final void Function(Majlis majlis)? onTap;

  @override
  State<MajlisCoverFlow> createState() => _MajlisCoverFlowState();
}

class _MajlisCoverFlowState extends State<MajlisCoverFlow> {
  final _page = PageController(viewportFraction: 0.78);

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reduced = MotionScope.of(context).reduced;
    final tokens = AGQTokens.of(context);
    final language = contentLanguageOf(context);
    return SizedBox(
      height: 148,
      child: PageView.builder(
        controller: _page,
        padEnds: false,
        itemCount: widget.majalis.length,
        itemBuilder: (context, i) {
          final m = widget.majalis[i];
          final title = m.title.resolve(language);
          final venue = m.venueName.resolve(language);
          Widget card = Container(
            margin: const EdgeInsetsDirectional.only(
              start: AGQSpacing.sm,
              end: AGQSpacing.sm,
              bottom: AGQSpacing.sm,
            ),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AGQColors.surface4, AGQColors.surface2],
              ),
              borderRadius: BorderRadius.circular(AGQRadii.cardLg),
              border: Border.all(color: AGQColors.hairlineStrong),
            ),
            padding: AGQInsets.card,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (m.cancelled) ...[
                  _StateChip(label: l10n.majlisCancelledChip, live: false),
                  const SizedBox(height: AGQSpacing.sm),
                ],
                if (title != null)
                  Directionality(
                    textDirection: title.direction,
                    child: Text(
                      title.value,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style:
                          (title.direction == TextDirection.rtl
                                  ? tokens.typography.urTitle
                                  : AGQTypography.h3)
                              .copyWith(color: AGQColors.fg, fontSize: 17),
                    ),
                  ),
                const SizedBox(height: AGQSpacing.xs),
                if (venue != null)
                  ScriptBody(
                    text: venue.value,
                    compact: true,
                    color: AGQColors.fgTertiary,
                  ),
              ],
            ),
          );
          final onTap = widget.onTap;
          if (onTap != null) {
            card = PressableScale(onTap: () => onTap(m), child: card);
          }
          if (reduced) return card;
          return AnimatedBuilder(
            animation: _page,
            builder: (context, child) {
              double delta = 0;
              if (_page.hasClients && _page.position.haveDimensions) {
                delta = ((_page.page ?? 0) - i).clamp(-1.0, 1.0);
              }
              // The sanctioned cover-flow rotation: cards carry NO sacred
              // content (titles/venues only), turn toward the centre, and
              // never exceed the 07 §11 angle.
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(-0.42 * delta)
                  ..translateByDouble(0, 0, 60.0 * delta.abs(), 1),
                child: Opacity(opacity: 1 - 0.25 * delta.abs(), child: child),
              );
            },
            child: card,
          );
        },
      ),
    );
  }
}
