import 'dart:async' show Timer;

import '../../../core/motion/motion_scope.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/backdrops.dart';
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
import '../data/seed_majalis.dart';

/// `MJL` — the Majalis screen, carrying two of the app's signature moments:
///
/// * The SCROLL-SCRUBBED hero (07 §9): the finger is the only clock. Scroll
///   drives depth — the hero plate tilts back in perspective, the Urdu
///   watermark drifts at half rate, the title compresses toward the bar.
///   `AnimationController.value = f(scrollOffset)`; never `forward()`.
/// * The departure-board COUNTDOWN: per-digit odometer rolling toward the
///   next majlis, always downward, tabular figures (spec §5 HOM block 2).
class MajalisScreen extends StatefulWidget {
  const MajalisScreen({super.key});

  @override
  State<MajalisScreen> createState() => _MajalisScreenState();
}

class _MajalisScreenState extends State<MajalisScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final majalis = seedMajalis();

    if (majalis.isEmpty) {
      return SafeArea(
        child: Center(
          child: Padding(
            padding: AGQInsets.cardHero,
            child: Text(
              l10n.emptyContentSoon,
              textAlign: TextAlign.center,
              style: AGQTypography.body.copyWith(color: AGQColors.fgSecondary),
            ),
          ),
        ),
      );
    }

    final next = majalis.first;
    return CustomScrollView(
      controller: _scroll,
      key: const PageStorageKey('majalis'),
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _ScrubHeroDelegate(
            topPadding: MediaQuery.paddingOf(context).top,
            next: next,
            l10n: l10n,
          ),
        ),
        SliverPadding(
          padding: AGQInsets.screen.add(
            EdgeInsetsDirectional.only(
              top: AGQSpacing.xl,
              bottom:
                  MediaQuery.paddingOf(context).bottom +
                  AGQSpacing.bottomClearance,
            ),
          ),
          sliver: SliverList.separated(
            itemCount: majalis.length,
            separatorBuilder: (_, _) => const SizedBox(height: AGQSpacing.md),
            itemBuilder: (context, i) => StaggerIn(
              index: i,
              lazy: i > 6,
              onceId: 'majlis-$i',
              child: _MajlisCard(majlis: majalis[i]),
            ),
          ),
        ),
      ],
    );
  }
}

/// The scrubbed hero. shrinkOffset IS the animation clock (07 §9): every
/// visual is a pure function of it, so the motion is glued to the finger,
/// reversible, and can never play at the wrong speed.
class _ScrubHeroDelegate extends SliverPersistentHeaderDelegate {
  const _ScrubHeroDelegate({
    required this.topPadding,
    required this.next,
    required this.l10n,
  });

  final double topPadding;
  final Majlis next;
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
                Opacity(
                  opacity: 1 - s,
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Text(
                      next.titleUr,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: tokens.typography.urTitle.copyWith(
                        color: AGQColors.fg,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: (1 - s) * AGQSpacing.md),
                Text(
                  next.titleEn,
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
                CountdownBoard(target: next.startAt, compact: s > 0.6),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_ScrubHeroDelegate old) =>
      old.next.id != next.id || old.topPadding != topPadding;
}

/// The departure board: HH:MM:SS to the target, each digit rolling in its
/// own column, always downward, shortest modular path — tabularFigures so
/// nothing shifts laterally (spec HOM block 2; 06 §9.2 numeral rule).
class CountdownBoard extends StatefulWidget {
  const CountdownBoard({super.key, required this.target, this.compact = false});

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
    _left = widget.target.difference(DateTime.now());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left = widget.target.difference(DateTime.now()));
    });
  }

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

/// One majlis in the list: Sanad-cornered card, Urdu lead, venue and time.
class _MajlisCard extends StatelessWidget {
  const _MajlisCard({required this.majlis});

  final Majlis majlis;

  @override
  Widget build(BuildContext context) {
    final tokens = AGQTokens.of(context);
    final t = majlis.startAt;
    final when =
        '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')} '
        '· ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return PressableScale(
      onTap: () {},
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AGQColors.surface2,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: SanadFrame(
          inset: 8,
          arm: 10,
          child: Padding(
            padding: AGQInsets.card,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          majlis.titleUr,
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: tokens.typography.urTitle.copyWith(
                            color: AGQColors.fg,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(height: AGQSpacing.xs),
                      Text(
                        '${majlis.venueEn} · $when',
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: AGQTypography.bodySm.copyWith(
                          color: AGQColors.fgTertiary,
                        ),
                      ),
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

/// The perspective cover-flow (07 §5 row 35 — the sanctioned rotateY):
/// upcoming majalis as a depth carousel. Side cards recede and turn toward
/// the centre; the focused card stands square.
class MajlisCoverFlow extends StatefulWidget {
  const MajlisCoverFlow({super.key, required this.majalis});

  final List<Majlis> majalis;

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
    final reduced = MotionScope.of(context).reduced;
    final tokens = AGQTokens.of(context);
    return SizedBox(
      height: 148,
      child: PageView.builder(
        controller: _page,
        padEnds: false,
        itemCount: widget.majalis.length,
        itemBuilder: (context, i) {
          final m = widget.majalis[i];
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
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    m.titleUr,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: tokens.typography.urTitle.copyWith(
                      color: AGQColors.fg,
                      fontSize: 17,
                    ),
                  ),
                ),
                const SizedBox(height: AGQSpacing.xs),
                Text(
                  m.venueEn,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: AGQTypography.caption.copyWith(
                    color: AGQColors.fgTertiary,
                  ),
                ),
              ],
            ),
          );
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
