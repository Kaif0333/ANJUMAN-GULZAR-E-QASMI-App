import '../../../core/l10n/bidi.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';

/// The admin portal is a WORKING surface, and it is deliberately quieter than
/// the member-facing app.
///
/// `docs/02-SPECIFICATION.md` FR-270 gives it its own motion register — fade
/// only, no translate, no spring, minimal stagger — and excludes the grain
/// and every ambient layer. So nothing in this file uses [SceneBand],
/// [Backdrop] or a shader: an admin approving a neighbour at 11 pm needs to
/// read a phone number, not to be moved.

/// Entrance for an admin surface: a plain fade, no rise (FR-270).
///
/// [AGQDur.standard] (260 ms) is the token nearest the specified 250 ms;
/// writing a 250 ms literal here would breach prohibition #6 for a difference
/// nobody can perceive.
class AdminFadeIn extends StatelessWidget {
  const AdminFadeIn({super.key, required this.onceId, required this.child});

  final String onceId;
  final Widget child;

  @override
  Widget build(BuildContext context) => StaggerIn(
    rise: 0,
    duration: AGQDur.standard,
    onceId: onceId,
    child: child,
  );
}

/// Every admin route: a pushed screen with a back affordance that never
/// disappears, an editorial header, and list padding that clears both the
/// transparent app bar and the floating nav.
class AdminScaffold extends StatelessWidget {
  const AdminScaffold({
    super.key,
    required this.title,
    required this.headerId,
    required this.children,
    this.subtitle,
  });

  /// Rendered twice, as the overline and as the screen title — the house
  /// header anatomy. [Eyebrow] and [ScriptTitle] branch script themselves,
  /// so the Urdu locale is never tracked or case-mapped.
  final String title;

  /// Distinct per screen so the entrance plays once per session, not on
  /// every return from a pushed detail.
  final String headerId;

  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: AGQInsets.screen.add(
            EdgeInsetsDirectional.only(
              top: AGQSpacing.xl + kToolbarHeight,
              bottom:
                  MediaQuery.paddingOf(context).bottom +
                  AGQSpacing.bottomClearance,
            ),
          ),
          children: [
            AdminFadeIn(
              onceId: '$headerId-header',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Eyebrow(text: title, color: AGQColors.accentOn(AGQColors.bg)),
                  const SizedBox(height: AGQSpacing.md),
                  ScriptTitle(
                    text: title,
                    latinStyle: AGQTypography.h1,
                    align: TextAlign.start,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: AGQSpacing.sm),
                    ScriptBody(
                      text: subtitle!,
                      latinStyle: AGQTypography.bodySm,
                      color: AGQColors.fgTertiary,
                      align: TextAlign.start,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AGQSpacing.section),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// The admin card: `surface3` — the design system's default object — with the
/// house hairline ring and lit top edge. Elevation by light, never shadow.
class AdminPanel extends StatelessWidget {
  const AdminPanel({
    super.key,
    required this.child,
    this.padding = AGQInsets.card,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final surface = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AGQColors.surface3,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: const Border(top: BorderSide(color: AGQColors.hairlineStrong)),
      ),
      child: child,
    );
    final tap = onTap;
    if (tap == null) return surface;
    return PressableScale(
      onTap: tap,
      semanticLabel: semanticLabel,
      child: surface,
    );
  }
}

/// A quiet standing instruction — the "ring them first" rule, the offline
/// notice, the reason the hold exists. Never crimson: red is the brand, not
/// the alarm (`docs/06` §5), and none of these are failures.
class AdminNotice extends StatelessWidget {
  const AdminNotice({
    super.key,
    required this.icon,
    required this.message,
    this.emphasis = false,
  });

  final IconData icon;
  final String message;

  /// Raises the text one step for the one sentence on the screen that must
  /// not be skimmed past.
  final bool emphasis;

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
          Icon(
            icon,
            size: 20,
            color: emphasis ? AGQColors.fgSecondary : AGQColors.fgTertiary,
          ),
          const SizedBox(width: AGQSpacing.md),
          Expanded(
            child: ScriptBody(
              text: message,
              latinStyle: AGQTypography.bodySm.copyWith(height: 1.6),
              color: emphasis ? AGQColors.fgSecondary : AGQColors.fgTertiary,
              align: TextAlign.start,
            ),
          ),
        ],
      ),
    );
  }
}

/// One labelled value from the applicant record.
///
/// Stacked rather than two columns: Nastaliq needs unbounded vertical space,
/// an Indian postal address routinely runs to three lines, and at 200 % text
/// scale a two-column table folds. Technical runs (email, phone, year, date)
/// are wrapped in `FSI…PDI` so an RTL paragraph cannot reorder them
/// (`docs/06` §9.4 rule 4).
class AdminFieldRow extends StatelessWidget {
  const AdminFieldRow({
    super.key,
    required this.label,
    required this.value,
    this.technical = false,
    this.hint,
  });

  final String label;
  final String value;
  final bool technical;

  /// Rendered beside the value — the derived age beside the year of birth.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(text: label),
          const SizedBox(height: AGQSpacing.xs),
          if (technical)
            Text(
              AgqBidi.isolate(value),
              textAlign: TextAlign.start,
              style: AGQTypography.body.copyWith(color: AGQColors.fg),
            )
          else
            ScriptBody(
              text: value,
              color: AGQColors.fg,
              align: TextAlign.start,
            ),
          if (hint != null) ...[
            const SizedBox(height: AGQSpacing.xxs),
            ScriptBody(
              text: hint!,
              compact: true,
              latinStyle: AGQTypography.caption,
              color: AGQColors.fgTertiary,
              align: TextAlign.start,
            ),
          ],
        ],
      ),
    );
  }
}

/// The designed empty / error / unavailable state. A spinner alone is not a
/// state (contract §6); neither is a blank screen.
class AdminStatePanel extends StatelessWidget {
  const AdminStatePanel({
    super.key,
    required this.icon,
    required this.message,
    this.detail,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? detail;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    final action = onAction;
    return AdminPanel(
      padding: AGQInsets.cardHero,
      child: Column(
        children: [
          Icon(icon, size: 32, color: AGQColors.fgQuaternary),
          const SizedBox(height: AGQSpacing.lg),
          ScriptBody(
            text: message,
            color: AGQColors.fgSecondary,
            align: TextAlign.center,
          ),
          if (detail != null) ...[
            const SizedBox(height: AGQSpacing.sm),
            ScriptBody(
              text: detail!,
              compact: true,
              latinStyle: AGQTypography.caption,
              color: AGQColors.fgTertiary,
              align: TextAlign.center,
            ),
          ],
          if (label != null && action != null) ...[
            const SizedBox(height: AGQSpacing.xl),
            AgqButton.secondary(label: label, onTap: action),
          ],
        ],
      ),
    );
  }
}

/// Static skeleton rows for an admin list (`02 §6.1`: eight of them).
///
/// Static, not shimmering: the portal excludes ambient animation (FR-270),
/// and a pulsing placeholder over a queue of people waiting for a decision
/// would be the wrong register entirely.
class AdminSkeletonRows extends StatelessWidget {
  const AdminSkeletonRows({super.key, this.count = 8});

  final int count;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
              child: Container(
                height: AGQSpacing.rowTwoLine,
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

/// Press and HOLD to commit — `docs/02` FR-274 and `docs/14` §4.4.
///
/// A membership decision is the one action in this product that changes a
/// person's standing in their own community, and the committee operates the
/// portal one-handed at the back of a majlis. A dialog with a red button is
/// dismissed by reflex; three seconds of deliberate pressure is not.
///
/// Haptics mark 25 / 50 / 75 % and a heavy impact lands on completion, so the
/// admin can feel the commitment without watching the bar.
class AdminHoldToConfirm extends StatefulWidget {
  const AdminHoldToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.enabled = true,
    this.primary = false,
  });

  final String label;
  final VoidCallback onConfirmed;
  final bool enabled;

  /// The approve seal: crimson, filled (`02 §6.3`). A rejection stays
  /// neutral — `docs/06` §5 reserves crimson for the brand, never for the
  /// unhappy outcome.
  final bool primary;

  @override
  State<AdminHoldToConfirm> createState() => _AdminHoldToConfirmState();
}

class _AdminHoldToConfirmState extends State<AdminHoldToConfirm>
    with SingleTickerProviderStateMixin {
  /// FR-274 fixes the hold at 3000 ms. `AGQDur` carries nothing this long —
  /// its longest is `ceremonial` at 900 ms — and this is a safety
  /// requirement from the specification rather than a motion choice, so it
  /// is named here with its source, exactly as the ember card names its
  /// one-minute lap.
  static const _holdDuration = Duration(milliseconds: 3000);

  /// Quarter marks: haptics at 25 / 50 / 75 %.
  static const _marks = 4;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _holdDuration,
  )..addStatusListener(_onStatus);

  int _mark = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTick);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTick() {
    final reached = (_controller.value * _marks).floor();
    if (reached > _mark && reached < _marks) {
      _mark = reached;
      HapticFeedback.selectionClick();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    HapticFeedback.heavyImpact();
    widget.onConfirmed();
    // Reset after this frame so a second hold starts from zero, and only if
    // the confirmation did not replace this subtree.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.value = 0;
      _mark = 0;
    });
  }

  void _release() {
    _mark = 0;
    if (_controller.isAnimating || _controller.value > 0) {
      _controller.animateBack(
        0,
        duration: AGQDur.quick,
        curve: AGQCurve.standard,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    final filled = enabled && widget.primary;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      // A press-and-hold has NO semantic action of its own, so without this a
      // screen-reader user would find a button that does nothing when
      // activated — the committee's blind or low-vision members could never
      // approve anybody. TalkBack and VoiceOver already require an explicit
      // double tap to activate, which is the deliberateness the three-second
      // hold buys for a sighted thumb, so activation confirms directly. The
      // reason for the hold is on screen as readable text directly above.
      onTap: enabled ? widget.onConfirmed : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _controller.forward() : null,
        onTapUp: enabled ? (_) => _release() : null,
        onTapCancel: enabled ? _release : null,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => ClipRRect(
            borderRadius: BorderRadius.circular(AGQRadii.button),
            child: Container(
              width: double.infinity,
              // Comfortably past the 48 dp floor; not fixed, so 200 % text
              // scale grows the control instead of clipping the label.
              constraints: const BoxConstraints(minHeight: 56),
              decoration: filled
                  ? const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AGQColors.red500, AGQColors.red600],
                      ),
                      border: Border(
                        top: BorderSide(color: AGQColors.hairlineEmphasis),
                      ),
                    )
                  : BoxDecoration(
                      border: Border.all(
                        color: enabled
                            ? AGQColors.hairlineStrong
                            : AGQColors.hairline,
                      ),
                    ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // The progress wipe: a light sweep across the seal, never a
                  // second colour. Zero-width at rest.
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: _controller.value,
                      child: ColoredBox(
                        color: filled
                            ? AGQColors.hairlineEmphasis
                            : AGQColors.hairlineStrong,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AGQSpacing.lg,
                      vertical: AGQSpacing.md,
                    ),
                    child: ScriptBody(
                      text: widget.label,
                      compact: true,
                      latinStyle: AGQTypography.h3,
                      color: !enabled
                          ? AGQColors.fgQuaternary
                          : (filled ? AGQColors.fg : AGQColors.fgSecondary),
                      align: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
