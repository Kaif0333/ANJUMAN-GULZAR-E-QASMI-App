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

/// Phase 1 donations are QR + UPI details + instructions ONLY — no gateway,
/// no in-app payment processing (Phase 1 spec; Play's tax-exempt-donation
/// carve-out and Apple 3.2.2(iv) both depend on it staying that way).
///
/// The Anjuman's real UPI ID, supplied by the client 2026-08-14 and matching
/// the bundled `donation_qr.png` exactly — the QR encodes
/// `upi://pay?pa=9335152327@ibl&pn=Gulzar%20e%20Qasimi&cu=INR`.
///
/// Bundled, not fetched from `config/donation`, for one blunt reason: this is
/// the highest-integrity value in the product (threat T6 — swapping it
/// redirects the community's donations to an attacker). A constant that ships
/// inside a signed APK cannot be changed by anyone who compromises an admin
/// account. It moves to `config/donation` only once admin writes there carry
/// the audit alert docs/05 §11 specifies.
const String _upiId = '9335152327@ibl';

/// `DON` — the Donation screen: an appeal, the scannable QR plate, and the
/// UPI details with a one-tap copy.
class DonationScreen extends StatelessWidget {
  const DonationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const upiId = _upiId;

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
                  child: const _UpiRow(upiId: upiId),
                ),
                const SizedBox(height: AGQSpacing.lg),
                // Who the money actually reaches. It matches the payee
                // encoded in the QR exactly, so a member who reads the name
                // in their UPI app sees the same words they saw here.
                StaggerIn(
                  index: 5,
                  onceId: 'donation-5',
                  child: _PayeeRow(
                    label: l10n.donationPayeeLabel,
                    name: l10n.donationPayeeName,
                  ),
                ),
                const SizedBox(height: AGQSpacing.section),
                // Required on this screen: what the funds are for, and that
                // giving is voluntary and buys nothing. The second half is
                // also what keeps the screen inside Play's tax-exempt
                // donation carve-out and Apple 3.2.2(iv) — a donation that
                // unlocked anything would be an in-app purchase.
                StaggerIn(
                  index: 6,
                  onceId: 'donation-6',
                  child: _NoteBlock(
                    title: l10n.donationUseTitle,
                    body: l10n.donationUseBody,
                    disclaimer: l10n.donationDisclaimer,
                  ),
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
          // The committee's real UPI QR, bundled rather than fetched: a
          // donation code that fails to load is worse than no code, and this
          // must work with no signal in a hall. `contain`, never `cover` —
          // a cropped QR does not scan.
          child: Image.asset(
            'assets/images/donation_qr.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.none, // keep the modules crisp
            errorBuilder: (_, _, _) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.qr_code_2, size: 96, color: AGQColors.bg),
                const SizedBox(height: AGQSpacing.lg),
                // The LTR pin above protects the QR itself, but this caption
                // is prose: in Urdu it is a mixed run («… QR کوڈ …») that
                // reorders wrongly under a forced LTR base.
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
      ),
    );
  }
}

/// Who the donation reaches. Deliberately its own row rather than a line of
/// small print: a member about to send money should not have to hunt for the
/// name it is going to.
class _PayeeRow extends StatelessWidget {
  const _PayeeRow({required this.label, required this.name});

  final String label;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: AGQSpacing.rowMin),
      padding: AGQInsets.card,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScriptBody(text: label, compact: true, color: AGQColors.fgTertiary),
          const SizedBox(height: AGQSpacing.xs),
          // Branches script: the name is written in Nastaliq in the ur
          // locale and in Latin elsewhere, never tracked either way.
          ScriptTitle(
            text: name,
            latinStyle: AGQTypography.h3,
            color: AGQColors.fg,
            align: TextAlign.start,
          ),
        ],
      ),
    );
  }
}

/// The two statements this screen is required to carry: what the funds are
/// used for, and that giving is voluntary. Quiet by design — this is
/// information a giver is entitled to, not a legal shield shouted at them.
class _NoteBlock extends StatelessWidget {
  const _NoteBlock({
    required this.title,
    required this.body,
    required this.disclaimer,
  });

  final String title;
  final String body;
  final String disclaimer;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(text: title),
        const SizedBox(height: AGQSpacing.md),
        ScriptBody(text: body, color: AGQColors.fgSecondary),
        const SizedBox(height: AGQSpacing.lg),
        Container(
          padding: AGQInsets.card,
          decoration: BoxDecoration(
            color: AGQColors.surface2,
            borderRadius: BorderRadius.circular(AGQRadii.card),
            border: Border.all(color: AGQColors.hairline),
          ),
          child: ScriptBody(
            text: disclaimer,
            compact: true,
            color: AGQColors.fgTertiary,
          ),
        ),
      ],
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
