/// `NPM` — the notification permission moment.
///
/// Asked at a moment of VALUE and never at first launch (FR-041). Android 13+
/// shows the runtime dialog exactly once; after a refusal it never shows it
/// again, for the life of the install. That single chance is spent when the
/// member has just done something that makes the offer obvious — opening
/// Majalis — and never while they are still deciding whether to trust the app
/// at all.
///
/// Our own sheet comes first, in our own words, so the OS dialog is only ever
/// reached by somebody who has already said yes to the idea (FR-070).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../theme/tokens/colors.dart';
import '../../theme/tokens/radii.dart';
import '../../theme/tokens/spacing.dart';
import '../../theme/tokens/type.dart';
import '../../ui/ui.dart';
import '../auth/auth_state.dart';
import '../widgets/agq_button.dart';
import '../widgets/eyebrow.dart';
import 'push_controller.dart';
import 'push_repository.dart';

/// Where the ask is being made from. The copy is the same; the moment is not,
/// and the audit line records which one earned the grant.
enum PushMoment {
  /// The member has just opened Majalis. The programme they are looking at is
  /// exactly the thing a notification is for.
  majalis,

  /// A pending member, waiting on the committee. Reachable from the status
  /// card and from Settings; the decision is the value.
  decision,

  /// Settings — the member came looking. Always allowed to ask again here in
  /// the sense of re-checking the platform, though the OS dialog itself is
  /// still one-shot.
  settings,
}

abstract final class PushPermissionSheet {
  /// Offers the sheet if — and only if — it is genuinely offerable.
  ///
  /// Returns true when the sheet was shown. Silent and side-effect-free in
  /// every other case: a member who has already answered, a platform without
  /// messaging, a signed-out session.
  static Future<bool> maybeShow(
    BuildContext context,
    WidgetRef ref, {
    required PushMoment moment,
  }) async {
    final repo = ref.read(pushRepositoryProvider);
    if (!repo.isAvailable) return false;
    if (ref.read(authTierProvider) == AppAuthState.unauthenticated) {
      return false;
    }

    final controller = ref.read(pushPermissionProvider.notifier);
    // Resolve the platform state before deciding — `canAsk` reads the async
    // value, and on a cold start it may not have arrived yet.
    await ref.read(pushPermissionProvider.future);
    if (!controller.canAsk) return false;
    if (!context.mounted) return false;

    await show(context, ref, moment: moment);
    return true;
  }

  /// Shows the sheet unconditionally. Settings uses this; nothing else should.
  static Future<void> show(
    BuildContext context,
    WidgetRef ref, {
    required PushMoment moment,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AGQColors.surface3,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AGQRadii.sheet),
        ),
      ),
      builder: (sheetContext) => _PushPermissionBody(moment: moment),
    );
  }
}

class _PushPermissionBody extends ConsumerWidget {
  const _PushPermissionBody({required this.moment});

  final PushMoment moment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final permission =
        ref.watch(pushPermissionProvider).value ?? PushPermission.notAsked;
    final blocked = permission == PushPermission.denied;

    // The offer is worded for the moment it is made. Telling a member who is
    // still waiting on the committee that we will announce majalis would be a
    // promise about a screen ADR-0001 does not let them open yet.
    final (title, body) = switch (moment) {
      PushMoment.decision => (
        l10n.pushPermissionDecisionTitle,
        l10n.pushPermissionDecisionBody,
      ),
      PushMoment.majalis || PushMoment.settings => (
        l10n.pushPermissionTitle,
        l10n.pushPermissionBody,
      ),
    };

    return SafeArea(
      top: false,
      child: Padding(
        padding: AGQInsets.cardHero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: Icon(
                Icons.notifications_none,
                size: 32,
                color: AGQColors.fgTertiary,
              ),
            ),
            const SizedBox(height: AGQSpacing.lg),
            Center(
              child: Eyebrow(
                text: l10n.appTitle,
                color: AGQColors.accentOn(AGQColors.surface3),
                align: TextAlign.center,
              ),
            ),
            const SizedBox(height: AGQSpacing.md),
            ScriptTitle(
              text: blocked ? l10n.pushPermissionBlockedTitle : title,
              latinStyle: AGQTypography.h2,
              align: TextAlign.center,
            ),
            const SizedBox(height: AGQSpacing.md),
            ScriptBody(
              text: blocked ? l10n.pushPermissionBlockedBody : body,
              align: TextAlign.center,
            ),
            const SizedBox(height: AGQSpacing.xl),
            if (blocked)
              AgqButton.secondary(
                label: l10n.pushPermissionClose,
                onTap: () => Navigator.of(context).pop(),
              )
            else ...[
              AgqButton.primary(
                label: l10n.pushPermissionAllow,
                onTap: () async {
                  final navigator = Navigator.of(context);
                  await ref.read(pushPermissionProvider.notifier).request();
                  if (navigator.mounted) navigator.pop();
                },
              ),
              const SizedBox(height: AGQSpacing.md),
              AgqButton.secondary(
                label: l10n.pushPermissionNotNow,
                onTap: () async {
                  final navigator = Navigator.of(context);
                  // FR-070 — `Not now` never triggers the OS dialog, and
                  // FR-073 — it is not offered again automatically.
                  await ref
                      .read(pushPermissionProvider.notifier)
                      .declineWithoutAsking();
                  if (navigator.mounted) navigator.pop();
                },
              ),
            ],
            const SizedBox(height: AGQSpacing.sm),
          ],
        ),
      ),
    );
  }
}
