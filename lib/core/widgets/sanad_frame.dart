import '../../theme/tokens/colors.dart';
import '../../ui/ui.dart';

/// The Sanad frame — four hairline corner marks with a diamond accent, the
/// app's ONE permitted ornament (design brief: "the four-corner hairline
/// 'Sanad' frame as the app's only ornament"). It frames what matters the
/// way a certificate frames a seal.
class SanadFrame extends StatelessWidget {
  const SanadFrame({
    super.key,
    this.inset = 10,
    this.arm = 14,
    this.emphasised = false,
    required this.child,
  });

  final double inset;
  final double arm;

  /// Crimson diamonds instead of silver — for the single hero surface.
  final bool emphasised;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _SanadPainter(
        inset: inset,
        arm: arm,
        emphasised: emphasised,
      ),
      child: child,
    );
  }
}

class _SanadPainter extends CustomPainter {
  const _SanadPainter({
    required this.inset,
    required this.arm,
    required this.emphasised,
  });

  final double inset;
  final double arm;
  final bool emphasised;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AGQColors.hairlineStrong;
    final diamond = Paint()
      ..color = emphasised ? AGQColors.red500 : AGQColors.fgQuaternary;

    void corner(double x, double y, double dx, double dy) {
      canvas
        ..drawLine(Offset(x, y), Offset(x + arm * dx, y), line)
        ..drawLine(Offset(x, y), Offset(x, y + arm * dy), line);
      final c = Offset(x + 3.5 * dx, y + 3.5 * dy);
      final d = Path()
        ..moveTo(c.dx, c.dy - 2.2)
        ..lineTo(c.dx + 2.2, c.dy)
        ..lineTo(c.dx, c.dy + 2.2)
        ..lineTo(c.dx - 2.2, c.dy)
        ..close();
      canvas.drawPath(d, diamond);
    }

    corner(inset, inset, 1, 1);
    corner(size.width - inset, inset, -1, 1);
    corner(inset, size.height - inset, 1, -1);
    corner(size.width - inset, size.height - inset, -1, -1);
  }

  @override
  bool shouldRepaint(_SanadPainter old) =>
      old.inset != inset || old.arm != arm || old.emphasised != emphasised;
}
