import '../../l10n/generated/app_localizations.dart';
import '../../theme/tokens/colors.dart';
import '../../theme/tokens/spacing.dart';
import '../../theme/tokens/type.dart';
import '../../ui/ui.dart';
import 'eyebrow.dart';
import 'glass_sheet.dart';

/// `LFS` — the locked-feature sheet (spec §4.6, ADR-0001).
///
/// A gated destination stays **visible** with a lock glyph and opens this.
/// Never an error, never a dead end, never a silent tap: the member is told
/// what opens when the committee approves them, and where their application
/// currently stands.
///
/// It lives in `core/` rather than inside the shell because more than one
/// feature has to be able to open it — the shell's own nav and More rows, and
/// the notifications feed, which can be handed a notification whose target is
/// gated for the member reading it (FR-240). A feature may not import another
/// feature's `presentation/` (`docs/03 §1`), so the shared door lives here.
Future<void> showLockedFeatureSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showGlassSheet<void>(
    context: context,
    builder: (context) => Padding(
      padding: AGQInsets.cardHero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline, size: 32, color: AGQColors.fgTertiary),
          const SizedBox(height: AGQSpacing.lg),
          Text(
            l10n.lockedFeatureTitle,
            textAlign: TextAlign.center,
            style: AGQTypography.h3.copyWith(color: AGQColors.fg),
          ),
          const SizedBox(height: AGQSpacing.sm),
          Text(
            l10n.lockedFeatureBody,
            textAlign: TextAlign.center,
            style: AGQTypography.bodySm.copyWith(color: AGQColors.fgSecondary),
          ),
          const SizedBox(height: AGQSpacing.lg),
          StatusChip(label: l10n.statusPending),
          const SizedBox(height: AGQSpacing.sm),
        ],
      ),
    ),
  );
}

/// A dot plus a tracked label — the application-state marker used on the Home
/// status card and inside the locked sheet.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AGQColors.red400,
          ),
        ),
        const SizedBox(width: AGQSpacing.sm),
        // red300: 6.29:1 on surface3+ — this chip appears on both the card
        // (surface2) and the locked sheet (surface4), so it must pass on the
        // darker of the two. Eyebrow keeps Urdu labels unsevered.
        Flexible(
          child: Eyebrow(text: label, color: AGQColors.red300),
        ),
      ],
    );
  }
}
