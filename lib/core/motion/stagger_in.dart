import '../../theme/tokens/curves.dart';
import '../../theme/tokens/durations.dart';
import '../../ui/ui.dart';
import 'motion_scope.dart';

/// Entrance choreography: fade + rise, played ONCE — the reveal-once rule
/// (07 §4). `index` applies the 40 ms stagger step, clamped at 320 ms.
///
/// Correctness notes (from the adversarial review):
/// - FadeTransition with alwaysIncludeSemantics: the text is announced to
///   screen readers from frame one — the entrance is visual only (rule 9).
/// - The curve is built once, not per frame.
/// - [onceId]: entrances replay only for ids never seen this session, so a
///   revisited tab arrives settled instead of re-performing.
/// - Rows built lazily by a scrolled list pass [lazy]: their delay is
///   dropped so content is never invisible while on screen.
class StaggerIn extends StatefulWidget {
  const StaggerIn({
    super.key,
    this.index = 0,
    this.rise = 16,
    this.duration = AGQDur.reveal,
    this.onceId,
    this.lazy = false,
    required this.child,
  });

  final int index;
  final double rise;
  final Duration duration;
  final String? onceId;
  final bool lazy;
  final Widget child;

  static final _seen = <String>{};

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final CurvedAnimation _fade;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration);
    _fade = CurvedAnimation(parent: _c, curve: AGQCurve.entrance);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final id = widget.onceId;
    if (id != null && StaggerIn._seen.contains(id)) {
      _c.value = 1; // already performed this session — arrive settled
      return;
    }
    if (id != null) StaggerIn._seen.add(id);
    final motion = MotionScope.of(context);
    _c.duration = motion.fade(widget.duration);
    final delay = widget.lazy ? Duration.zero : motion.stagger(widget.index);
    if (delay == Duration.zero) {
      _c.forward();
    } else {
      Future<void>.delayed(delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MotionScope.of(context).reduced;
    Widget child = widget.child;
    if (!reduced) {
      child = AnimatedBuilder(
        animation: _fade,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, widget.rise * (1 - _fade.value)),
          child: child,
        ),
        child: child,
      );
    }
    return FadeTransition(
      opacity: _fade,
      alwaysIncludeSemantics: true,
      child: child,
    );
  }
}
