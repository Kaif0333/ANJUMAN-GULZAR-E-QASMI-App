import '../../theme/tokens/colors.dart';
import '../../theme/tokens/radii.dart';
import '../../theme/tokens/type.dart';
import '../../ui/ui.dart';
import '../motion/pressable_scale.dart';

/// The house button. Primary: a crimson seal — vertical depth gradient with
/// a lit top edge, so it reads as a pressed-metal stamp rather than a flat
/// rectangle. Secondary: a hairline ghost. Both carry the press response.
class AgqButton extends StatelessWidget {
  const AgqButton.primary({super.key, required this.label, required this.onTap})
    : _primary = true;

  const AgqButton.secondary({
    super.key,
    required this.label,
    required this.onTap,
  }) : _primary = false;

  final String label;
  final VoidCallback onTap;
  final bool _primary;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PressableScale(
        onTap: onTap,
        haptic: true, // confirmation — the sanctioned haptic moment
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 54),
          alignment: Alignment.center,
          decoration: _primary
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(AGQRadii.button),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AGQColors.red500, AGQColors.red600],
                  ),
                  border: const Border(
                    top: BorderSide(color: AGQColors.hairlineEmphasis),
                  ),
                )
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(AGQRadii.button),
                  border: Border.all(color: AGQColors.hairlineStrong),
                ),
          child: Text(
            label,
            style: AGQTypography.h3.copyWith(
              color: _primary ? AGQColors.fg : AGQColors.fgSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
