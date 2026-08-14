import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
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
    // AI PLACEHOLDER TILES REMOVED (client direction, 2026-08-14). The
    // committee's own photographs arrive through the admin CMS; until then
    // this ships its designed empty state in every flavour. Generated
    // stand-ins in a gallery of "our community" are the one place a
    // placeholder could be mistaken for a real photograph of a real person.
    const placeholders = 0;

    // ignore: dead_code — the grid below is the shape real albums render in.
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
                ScriptBody(
                  text: l10n.emptyContentSoon,
                  align: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SafeArea(
      bottom: false, // content rides beneath the floating nav
      child: GridView.builder(
        key: const PageStorageKey('gallery-grid'),
        padding: AGQInsets.screen.add(
          EdgeInsetsDirectional.only(
            top: AGQSpacing.lg,
            bottom:
                MediaQuery.paddingOf(context).bottom +
                AGQSpacing.bottomClearance,
          ),
        ),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: AGQSpacing.lg,
          crossAxisSpacing: AGQSpacing.lg,
          childAspectRatio: 1,
        ),
        itemCount: placeholders,
        // Grid stagger radiates from the origin cell (07 §4: Euclidean
        // distance × 40 ms; a 2-wide grid reduces to row+column).
        itemBuilder: (context, i) => StaggerIn(
          index: (i ~/ 2) + (i % 2),
          lazy: i > 5,
          onceId: 'gallery-$i',
          child: PressableScale(
            semanticLabel: '${l10n.navGallery} ${i + 1}',
            onTap: () => Navigator.of(context).push(
              PageRouteBuilder<void>(
                opaque: false,
                transitionDuration: AGQDur.reveal,
                reverseTransitionDuration: AGQDur.sheetOut,
                pageBuilder: (_, animation, _) => FadeTransition(
                  opacity: animation,
                  child: _GalleryViewer(index: i),
                ),
              ),
            ),
            child: Hero(
              tag: 'gallery-$i',
              child: _GalleryTile(index: i),
            ),
          ),
        ),
      ),
    );
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({required this.index, this.fit = BoxFit.cover});

  final int index;

  /// `cover` fills the grid cell; the viewer passes `contain` so the whole
  /// photograph is visible.
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final n = (index % 6) + 1;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: index.isEven ? AGQColors.surface3 : AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      alignment: Alignment.center,
      // Photo slot gallery_0N.jpg (docs/IMAGE-PROMPTS.md); placeholder tile
      // until the file exists. Real album photos replace these via backend.
      child: Image.asset(
        'assets/images/gallery_0$n.jpg',
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => const Icon(
          Icons.image_outlined,
          size: 32,
          color: AGQColors.fgQuaternary,
        ),
      ),
    );
  }
}

/// Full-screen viewer: shared-element flight in, pinch/scroll zoom, tap to
/// dismiss. With real albums the tile's photo rides this same Hero.
class _GalleryViewer extends StatelessWidget {
  const _GalleryViewer({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AGQColors.scrimViewer,
      body: GestureDetector(
        // Opaque, not deferToChild: the black around the photo must dismiss
        // too, or the only way out is to land on the image itself.
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              // The zoom sits OUTSIDE the Hero: a mid-zoom pop would
              // otherwise flight a 4x-scaled child back into a small tile.
              child: InteractiveViewer(
                maxScale: 4,
                child: Hero(
                  tag: 'gallery-$index',
                  // contain, not cover: the viewer is where a photo is seen
                  // whole. Portrait album shots lose a fifth of their frame
                  // to a square crop otherwise.
                  child: _GalleryTile(index: index, fit: BoxFit.contain),
                ),
              ),
            ),
            // Tap-anywhere dismisses, but the affordance must be visible:
            // an explicit close, mirrored to the reading direction.
            PositionedDirectional(
              top: 0,
              start: 0,
              child: SafeArea(
                child: PressableScale(
                  semanticLabel: MaterialLocalizations.of(
                    context,
                  ).closeButtonLabel,
                  onTap: () => Navigator.of(context).pop(),
                  child: const SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Icon(Icons.close, color: AGQColors.fg),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
