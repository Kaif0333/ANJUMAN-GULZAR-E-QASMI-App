import 'dart:async' show Timer;

import '../../../core/l10n/localized_text.dart';
import '../../../core/motion/motion_scope.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../domain/majlis.dart';

/// Majlis widgets that live outside the Events screen itself: Home carries
/// the countdown board and the cover-flow, and the Events list shares the
/// state chip with both. Kept in one file so the screen can be rebuilt to a
/// new reference (ADR-0021 D11) without touching what Home already paints.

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

/// "Live now" carries the brand fill; "Cancelled" stays a quiet hairline
/// plate — crimson is the BRAND, not the alarm (06 §5).
class MajlisStateChip extends StatelessWidget {
  const MajlisStateChip({super.key, required this.label, required this.live});

  final String label;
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
                  MajlisStateChip(label: l10n.majlisCancelledChip, live: false),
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
