import '../../../core/motion/motion_scope.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../ui/ui.dart';

/// The approval moment — the app's ONE genuinely cinematic beat (spec §2b):
/// a single silver wipe sweeps the screen once, one haptic, and the shell
/// beneath it re-renders unlocked so the locks appear to dissolve in its
/// wake. Reverent, not celebratory: no confetti, no bounce, and it plays
/// ONCE per approval, ever.
///
/// Reduce-motion: a 150 ms full-screen cross-fade — the same beat, no sweep.
class ApprovalCeremony extends StatefulWidget {
  const ApprovalCeremony({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<ApprovalCeremony> createState() => _ApprovalCeremonyState();
}

class _ApprovalCeremonyState extends State<ApprovalCeremony>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: AGQDur.ceremonial)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onDone();
      });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      HapticFeedback.mediumImpact(); // the sanctioned confirmation haptic
      if (MotionScope.of(context).reduced) {
        _c.duration = const Duration(milliseconds: 150);
      }
      _c.forward();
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
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = AGQCurve.ceremony.transform(_c.value);
          if (reduced) {
            // Cross-fade only: a veil that lifts.
            return Opacity(
              opacity: 1 - t,
              child: const ColoredBox(color: AGQColors.scrimModal),
            );
          }
          return CustomPaint(
            size: Size.infinite,
            painter: _SilverWipePainter(t: t),
          );
        },
      ),
    );
  }
}

class _SilverWipePainter extends CustomPainter {
  const _SilverWipePainter({required this.t});

  /// 0 → 1: the band sweeps from below the frame to above it.
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    // A soft silver band, one screen-height tall at its core, travelling
    // bottom → top; the wake behind it is clear (the unlocked shell).
    final travel = size.height * (1.4 - 2.2 * t);
    final rect = Rect.fromLTWH(0, travel, size.width, size.height * 0.8);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AGQColors.transparent,
          AGQColors.silver,
          AGQColors.transparent,
        ],
        stops: [0.0, 0.5, 1.0],
      ).createShader(rect)
      ..blendMode = BlendMode.plus; // additive: light, not paint
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(_SilverWipePainter old) => old.t != t;
}
