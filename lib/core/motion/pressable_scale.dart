import '../../theme/tokens/curves.dart';
import '../../theme/tokens/durations.dart';
import '../../theme/tokens/spacing.dart';
import '../../ui/ui.dart';
import 'motion_scope.dart';

/// The press response every touchable surface shares: press-in is
/// near-instant (0–90 ms), release settles over 150–180 ms (07 §4 table).
/// Scale only — size may never overshoot (ζ 1.0 doctrine), so the release is
/// a plain curve, not a spring.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.onTap,
    this.haptic = false,
    this.semanticLabel,
    this.semanticToggled,
    this.minTarget = AGQSpacing.tapTarget,
    required this.child,
  });

  final VoidCallback onTap;

  /// Haptics are for selection and confirmation ONLY (restraint rule 7) —
  /// never every card tap. Primary buttons opt in; surfaces stay silent.
  final bool haptic;

  /// Set when the child carries no text of its own (icon-only tiles).
  final String? semanticLabel;

  /// Set on controls that carry an on/off state (the favourite heart), so a
  /// screen reader announces the state and its change — a plain
  /// `button` label would assert the same thing in both states.
  final bool? semanticToggled;

  /// Every touchable is at least this on both axes (06 §12, FR-057). A child
  /// already larger keeps its own size; a bare 20 dp icon gets its hit area
  /// inflated around it. Older members tapping one-handed, outdoors, at
  /// night are the design target — this is not a nicety.
  final double minTarget;

  final Widget child;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MotionScope.of(context).reduced;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () {
        if (widget.haptic) HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: Semantics(
        button: true,
        label: widget.semanticLabel,
        toggled: widget.semanticToggled,
        child: AnimatedScale(
          scale: (_down && !reduced) ? 0.975 : 1.0,
          duration: _down ? AGQDur.pressIn : AGQDur.quick,
          curve: _down ? AGQCurve.micro : AGQCurve.standard,
          // The hit area is the CHILD's bounds (behaviour is opaque), so the
          // floor has to live inside the detector, not around it.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: widget.minTarget,
              minHeight: widget.minTarget,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
