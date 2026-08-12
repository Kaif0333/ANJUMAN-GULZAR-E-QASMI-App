import 'dart:math' as math;

import '../../ui/ui.dart';
import '../perf/perf.dart';

/// Reduce-motion substitution — docs/07-MOTION-3D-SPEC.md §6, verbatim rule:
/// cross-fades replace movement; opacity and colour survive; nothing is
/// removed from the screen. A reduce-motion user gets the same story at the
/// same beat, without vestibular triggers. Haptics are unchanged — reduce
/// motion is vestibular, not tactile.
///
/// Every animation call site routes its durations through this scope;
/// flutter_animate has no built-in reduce-motion support (docs/16 §B).
class MotionScope extends InheritedWidget {
  const MotionScope({
    super.key,
    required this.reduced,
    required this.tier,
    required super.child,
  });

  /// From MediaQuery.disableAnimationsOf at the app root.
  final bool reduced;
  final DeviceTier tier;

  static MotionScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<MotionScope>();
    assert(scope != null, 'MotionScope is missing above this context');
    return scope!;
  }

  /// Translate/scale/rotate/perspective/parallax: end value applied
  /// immediately under reduce-motion.
  Duration spatial(Duration d) => reduced ? Duration.zero : d;

  /// Opacity, colour, blur-to-0: clamped to 150 ms, never removed.
  Duration fade(Duration d) => reduced ? const Duration(milliseconds: 150) : d;

  /// 40 ms step hard-clamped at 320 ms (items 9…n land together); zero for
  /// all i under reduce-motion.
  Duration stagger(int i) =>
      reduced ? Duration.zero : Duration(milliseconds: math.min(i * 40, 320));

  /// The pending-card ember — the product's only infinite animation. Stopped
  /// under reduce-motion (static crimson hairline at 30 %) and never started
  /// on tier C.
  bool get ambientAllowed => !reduced && tier != DeviceTier.c;

  @override
  bool updateShouldNotify(MotionScope old) =>
      old.reduced != reduced || old.tier != tier;
}
