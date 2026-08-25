import '../../theme/tokens/colors.dart';
import '../../theme/tokens/curves.dart';
import '../../theme/tokens/durations.dart';
import '../../theme/tokens/radii.dart';
import '../../ui/ui.dart';
import 'glass.dart';

/// The one door for a modal bottom sheet: the language switch, the sign-out
/// confirmation, the locked-feature sheet, the Gallery sort. Every sheet is
/// the same liquid-glass plate — top corners at [AGQRadii.sheet], the modal
/// scrim behind it — so the chrome reads as one material wherever it rises.
///
/// The blur rides the sheet's own route animation rather than a second
/// controller: sigma 0 → 18 as the sheet slides in (`glassIn`, 260 ms on
/// ease-out-cubic) and back to 0 as it leaves (`glassOut`, 200 ms on
/// ease-in-cubic), so an interrupted dismiss reverses cleanly and a sheet
/// that is dragged shut follows the finger. Under reduce-motion, and on tiers
/// B and C, the material itself renders flat or tint — nothing animates.
///
/// While a sheet is up, the nav bar's blur sits behind the barrier, so the
/// screen still carries one live blur in view (docs/15 §6).
///
/// Same named parameters as `showModalBottomSheet`, so a call site swaps one
/// identifier. The sheet's own safe-area inset is applied INSIDE the glass,
/// so the plate runs to the screen's bottom edge and the content clears the
/// home indicator; a caller's own `SafeArea` is harmless but redundant.
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: AGQColors.transparent,
    barrierColor: AGQColors.scrimModal,
    elevation: 0,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    sheetAnimationStyle: const AnimationStyle(
      duration: AGQDur.glassIn,
      reverseDuration: AGQDur.glassOut,
    ),
    builder: (sheet) => GlassSheet(child: builder(sheet)),
  );
}

/// The glass plate a sheet's content rises on. Public so a test can find it;
/// build it through [showGlassSheet], not directly.
class GlassSheet extends StatefulWidget {
  const GlassSheet({super.key, required this.child});

  final Widget child;

  static const double sigma = 18;
  static const double tint = 0.10;

  @override
  State<GlassSheet> createState() => _GlassSheetState();
}

class _GlassSheetState extends State<GlassSheet> {
  Animation<double>? _route;
  CurvedAnimation? _blur;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context)?.animation;
    if (identical(route, _route)) return;
    _blur?.dispose();
    _route = route;
    _blur = route == null
        ? null
        : CurvedAnimation(
            parent: route,
            curve: AGQCurve.glassIn,
            reverseCurve: AGQCurve.glassOut,
          );
  }

  @override
  void dispose() {
    _blur?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(top: false, child: widget.child);
    final blur = _blur;
    if (blur == null || GlassSurface.levelFor(context) != GlassLevel.blur) {
      return GlassSurface(
        shape: GlassShape.sheet,
        radius: AGQRadii.sheet,
        sigma: GlassSheet.sigma,
        tint: GlassSheet.tint,
        child: content,
      );
    }
    // The content is built once and handed through `child`; only the glass
    // plate is rebuilt per frame while the sheet is in flight.
    return AnimatedBuilder(
      animation: blur,
      builder: (context, child) => GlassSurface(
        shape: GlassShape.sheet,
        radius: AGQRadii.sheet,
        sigma: GlassSheet.sigma * blur.value,
        tint: GlassSheet.tint,
        child: child!,
      ),
      child: content,
    );
  }
}
