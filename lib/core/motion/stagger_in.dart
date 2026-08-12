import '../../theme/tokens/curves.dart';
import '../../theme/tokens/durations.dart';
import '../../ui/ui.dart';
import 'motion_scope.dart';

/// Entrance choreography: fade + rise, played ONCE on first build — the
/// reveal-once rule (07 §4). `index` applies the 40 ms stagger step, clamped
/// at 320 ms so items 9…n land together.
///
/// Reduce-motion: the rise is dropped, the fade clamps to 150 ms — same
/// story, no movement (07 §6).
class StaggerIn extends StatefulWidget {
  const StaggerIn({
    super.key,
    this.index = 0,
    this.rise = 16,
    this.duration = AGQDur.reveal,
    required this.child,
  });

  final int index;
  final double rise;
  final Duration duration;
  final Widget child;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final motion = MotionScope.of(context);
    _c.duration = motion.fade(widget.duration);
    Future<void>.delayed(motion.stagger(widget.index), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MotionScope.of(context).reduced;
    final fade = CurvedAnimation(parent: _c, curve: AGQCurve.entrance);
    return AnimatedBuilder(
      animation: fade,
      builder: (context, child) => Opacity(
        opacity: fade.value,
        child: reduced
            ? child
            : Transform.translate(
                offset: Offset(0, widget.rise * (1 - fade.value)),
                child: child,
              ),
      ),
      child: widget.child,
    );
  }
}
