import '../../theme/tokens/colors.dart';
import 'backdrops.dart';
import '../../theme/tokens/gradients.dart';
import '../../ui/ui.dart';

/// The CHIRAGH ground: one silver light falling from above, one ember warmth
/// rising from below, over the Azadari gradient. Elevation by light, never
/// by shadow — this stack is what makes every screen read as a film frame
/// instead of a flat page (00-MASTER-DESIGN-BRIEF).
///
/// Pure gradients — zero shader cost, safe on every tier at any size.
class Atmosphere extends StatelessWidget {
  const Atmosphere({super.key, this.dim = false, required this.child});

  /// Content screens sit on a quieter version; ceremonial screens (splash,
  /// onboarding) get the full depth.
  final bool dim;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Content screens (dim): plain app ground, ONE faint silver light, no
    // crimson wash - the azadari gradient and the ember belong to the
    // ceremonial surfaces alone (review: the marketing ground is reserved).
    if (dim) {
      return ColoredBox(
        color: AGQColors.bg,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -1.2),
                  radius: 1.1,
                  colors: [AGQColors.hairlineFaint, AGQColors.transparent],
                ),
              ),
            ),
            // The city on the horizon: every content screen carries the
            // faint dusk skyline at its base — atmosphere without noise.
            const PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              height: 220,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.35,
                  child: ScenePaint(kind: BackdropKind.skyline),
                ),
              ),
            ),
            child,
          ],
        ),
      );
    }
    const strength = 1.0;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AGQGradients.azadari),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The chiragh: silver light from above.
          Opacity(
            opacity: strength,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -1.1),
                  radius: 1.15,
                  colors: [AGQColors.edgeLight, AGQColors.transparent],
                ),
              ),
            ),
          ),
          // The ember: crimson warmth from below the frame.
          Opacity(
            opacity: strength,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, 1.35),
                  radius: 1.0,
                  colors: [AGQColors.redA08, AGQColors.transparent],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
