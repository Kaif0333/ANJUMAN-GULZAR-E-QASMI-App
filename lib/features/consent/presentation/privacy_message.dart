import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../ui/ui.dart';
import '../data/privacy_failure.dart';

/// Honest copy for a failed privacy action.
///
/// Every branch names what happened AND what state the member is now in —
/// "nothing was changed" is the sentence that stops someone tapping again in
/// the belief that they half-withdrew a consent.
String privacyFailureMessage(
  AppLocalizations l10n,
  PrivacyFailure failure, {
  required String fallback,
}) => switch (failure) {
  PrivacyFailure.offline => l10n.errOffline,
  PrivacyFailure.signedOut => l10n.errSignedOut,
  PrivacyFailure.useDeleteAccount => l10n.consentWithdrawBody,
  PrivacyFailure.unknown => fallback,
};

/// The house message toast. The app carries no SnackBar theme, so the surface,
/// the hairline and the script-aware body are applied here rather than being
/// left to Material's inverse-surface default, which is a light plate.
void showPrivacyMessage(BuildContext context, String message) =>
    showPrivacyMessageOn(ScaffoldMessenger.of(context), message);

/// The same toast, addressed to a messenger captured **before** the route that
/// asked for it went away. Account deletion needs this: it pops back to the
/// root and then reports, and looking the messenger up from a deactivated
/// element throws.
void showPrivacyMessageOn(ScaffoldMessengerState messenger, String message) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        backgroundColor: AGQColors.surface4,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(AGQSpacing.lg),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AGQRadii.card),
          side: const BorderSide(color: AGQColors.hairline),
        ),
        content: ScriptBody(text: message, color: AGQColors.fg),
      ),
    );
}
