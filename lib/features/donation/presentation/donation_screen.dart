import '../../../core/env/flavor.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../ui/ui.dart';

/// Dev-only sample UPI ID, visibly marked with `sampleTag` in the UI.
///
/// Phase 1 donations are QR + UPI details + instructions ONLY — no gateway,
/// no in-app payment processing. Prod has no committee details yet, so it
/// returns null and the screen shows the standard empty state in the row's
/// place.
String? _sampleUpiId() => Env.flavor == Flavor.dev ? 'anjuman@upi' : null;

/// `DON` — the Donation screen: an appeal, the scannable QR plate, and the
/// UPI details with a one-tap copy.
class DonationScreen extends StatelessWidget {
  const DonationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final upiId = _sampleUpiId();

    return Scaffold(
      // Pushed route: the transparent theme AppBar carries the back chevron
      // while the scene band still bleeds to the very top edge.
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SceneBand(
        kind: BackdropKind.flags,
        image: 'donation_band.jpg',
        opacity: 0.35,
        child: SafeArea(
          bottom: false, // content rides beneath the floating nav
          child: SingleChildScrollView(
            key: const PageStorageKey('donation'),
            padding: AGQInsets.screen.add(
              EdgeInsetsDirectional.only(
                top: AGQSpacing.xl + kToolbarHeight,
                bottom:
                    MediaQuery.paddingOf(context).bottom +
                    AGQSpacing.bottomClearance,
              ),
            ),
            child: Column(
              children: [
                StaggerIn(
                  onceId: 'donation-0',
                  child: Eyebrow(
                    text: l10n.moreDonation,
                    align: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AGQSpacing.md),
                StaggerIn(
                  index: 1,
                  onceId: 'donation-1',
                  child: ScriptTitle(
                    text: l10n.donationSupportTitle,
                    latinStyle: AGQTypography.h1,
                    align: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AGQSpacing.md),
                StaggerIn(
                  index: 2,
                  onceId: 'donation-2',
                  child: Text(
                    l10n.donationSupportBody,
                    textAlign: TextAlign.center,
                    style: AGQTypography.bodyLg.copyWith(
                      color: AGQColors.fgSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: AGQSpacing.section),
                StaggerIn(
                  index: 3,
                  onceId: 'donation-3',
                  child: _QrPlate(pendingMessage: l10n.donationQrPending),
                ),
                const SizedBox(height: AGQSpacing.section),
                StaggerIn(
                  index: 4,
                  onceId: 'donation-4',
                  child: upiId == null
                      ? _EmptyState(message: l10n.emptyContentSoon)
                      : _UpiRow(upiId: upiId),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The scannable plate. Forced LTR — a QR must never mirror in RTL — and it
/// stays light ([AGQColors.qrPlate]): scanners fail on an inverted dark QR.
class _QrPlate extends StatelessWidget {
  const _QrPlate({required this.pendingMessage});

  final String pendingMessage;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          padding: const EdgeInsetsDirectional.all(AGQSpacing.xl),
          decoration: BoxDecoration(
            color: AGQColors.qrPlate,
            borderRadius: BorderRadius.circular(AGQRadii.cardLg),
          ),
          // Placeholder state — the real QR image replaces this child when
          // the committee's details arrive.
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.qr_code_2, size: 96, color: AGQColors.bg),
              const SizedBox(height: AGQSpacing.lg),
              // The LTR pin above protects the QR itself, but this caption is
              // prose: in Urdu it is a mixed run («… QR کوڈ …») that reorders
              // wrongly under a forced LTR base. It gets its own direction.
              ScriptBody(
                text: pendingMessage,
                latinStyle: AGQTypography.caption,
                color: AGQColors.bg,
                align: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The UPI details row: label, the ID itself, and a one-tap copy action.
class _UpiRow extends StatelessWidget {
  const _UpiRow({required this.upiId});

  final String upiId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AGQTokens.of(context);

    return Container(
      constraints: const BoxConstraints(minHeight: AGQSpacing.rowMin),
      padding: AGQInsets.card,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.donationUpiLabel,
                  style: AGQTypography.caption.copyWith(
                    color: AGQColors.fgTertiary,
                  ),
                ),
                const SizedBox(height: AGQSpacing.xs),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        upiId,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: AGQTypography.body.copyWith(color: AGQColors.fg),
                      ),
                    ),
                    const SizedBox(width: AGQSpacing.sm),
                    // Dev sample value — visibly marked (15 §2 rule).
                    Text(
                      l10n.sampleTag,
                      style: AGQTypography.micro.copyWith(
                        color: AGQColors.fgTertiary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AGQSpacing.md),
          PressableScale(
            // Copy is a confirmation moment — haptics are permitted here
            // (restraint rule 7); surfaces stay silent.
            haptic: true,
            // Haptics alone are silent on desktop and unfelt by many phones:
            // a copy the member cannot verify is a copy they will re-tap.
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: upiId));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: ScriptBody(
                    text: l10n.actionCopied,
                    color: AGQColors.fg,
                  ),
                  backgroundColor: AGQColors.surface3,
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AGQSpacing.md,
              ),
              alignment: AlignmentDirectional.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // tokens.accent (red400 / Muharram ash-rose): AA on
                  // surface2 — on surface3+ this would need accentOnCard.
                  Icon(Icons.copy, size: 20, color: tokens.accent),
                  const SizedBox(width: AGQSpacing.sm),
                  Text(
                    l10n.actionCopy,
                    style: AGQTypography.bodySm.copyWith(color: tokens.accent),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Prod ships without committee UPI details: the row's place holds the
/// standard quiet empty state until real content arrives.
class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: AGQInsets.cardHero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.account_balance_wallet_outlined,
              size: 40,
              color: AGQColors.fgQuaternary,
            ),
            const SizedBox(height: AGQSpacing.lg),
            ScriptBody(text: message, align: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
