import '../../../core/env/flavor.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';

/// `GAL` — the Gallery grid, the second tier-1 destination (ADR-0001).
///
/// Ships with its designed empty state until admins publish albums; the dev
/// flavour renders placeholder tiles so the grid rhythm is testable. Real
/// albums arrive from the backend at the Day-3 gate.
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final placeholders = Env.flavor == Flavor.dev ? 6 : 0;

    if (placeholders == 0) {
      return SafeArea(
        child: Center(
          child: Padding(
            padding: AGQInsets.cardHero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.photo_library_outlined,
                  size: 40,
                  color: AGQColors.fgQuaternary,
                ),
                const SizedBox(height: AGQSpacing.lg),
                Text(
                  l10n.emptyContentSoon,
                  textAlign: TextAlign.center,
                  style: AGQTypography.body.copyWith(
                    color: AGQColors.fgSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: GridView.builder(
        padding: AGQInsets.screen.add(
          const EdgeInsetsDirectional.only(
            top: AGQSpacing.lg,
            bottom: AGQSpacing.section,
          ),
        ),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: AGQSpacing.lg,
          crossAxisSpacing: AGQSpacing.lg,
          childAspectRatio: 1,
        ),
        itemCount: placeholders,
        itemBuilder: (context, i) => Container(
          decoration: BoxDecoration(
            color: i.isEven ? AGQColors.surface3 : AGQColors.surface2,
            borderRadius: BorderRadius.circular(AGQRadii.card),
            border: Border.all(color: AGQColors.hairline),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.image_outlined,
            size: 32,
            color: AGQColors.fgQuaternary,
          ),
        ),
      ),
    );
  }
}
