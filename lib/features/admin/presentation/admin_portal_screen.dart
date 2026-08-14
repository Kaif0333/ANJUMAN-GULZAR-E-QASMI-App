import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/admin_repository.dart';
import 'admin_widgets.dart';
import 'admin_content_screen.dart';
import 'admin_roles_screen.dart';
import 'app_settings_screen.dart';
import 'applications_queue_screen.dart';

/// The row that opens the admin portal from the More tab.
///
/// Renders **nothing at all** unless [authTierProvider] reports
/// [AppAuthState.admin]. That is presentation, not security: `docs/05` §2
/// rule 3 is explicit that a client-side `if (isAdmin)` is a UI convenience
/// and never a boundary. The real gates are `firestore.rules` (`t3()`) and
/// `requireAdmin()` inside every callable — a patched APK that forces this
/// row visible reaches a portal that reads nothing and writes nothing.
///
/// Committee members are told (`docs/14` §2) that the row appears within ten
/// seconds of being made an admin; that is delivered by the `refreshTime`
/// heartbeat driving `getIdToken(true)`, which [authTierProvider] already
/// watches — this widget only has to rebuild.
class AdminPortalEntry extends ConsumerWidget {
  const AdminPortalEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(authTierProvider).isAdmin) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final waiting = ref.watch(pendingApplicationsCountProvider).value;

    return PressableScale(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AdminPortalScreen()),
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: AGQSpacing.rowMin),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AGQSpacing.gutter,
        ),
        child: Row(
          children: [
            const Icon(
              Icons.shield_outlined,
              size: 24,
              color: AGQColors.fgTertiary,
            ),
            const SizedBox(width: AGQSpacing.lg),
            Expanded(
              child: ScriptBody(
                text: l10n.adminPortalTitle,
                color: AGQColors.fg,
                align: TextAlign.start,
              ),
            ),
            // "Applications waiting is the number that matters" (`14 §3`).
            // Absent rather than zero: a nought would be noise on a row the
            // committee reads at a glance.
            if (waiting != null && waiting > 0) ...[
              _WaitingBadge(count: waiting),
              const SizedBox(width: AGQSpacing.md),
            ],
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AGQColors.fgQuaternary,
            ),
          ],
        ),
      ),
    );
  }
}

/// `ADH` in the shape this build supports: the one counter that decides
/// whether anybody else can use the app.
///
/// The dashboard's other five tiles and the activity feed (`02 §6.2`) belong to
/// the content CMS and land with it; no dead tile is drawn for them, because an
/// admin who taps a tile that does not open trusts the portal less than one who
/// never saw it. `docs/14` §3 names applications-waiting as the number that
/// matters — so it is the number this screen leads with.
class AdminPortalScreen extends ConsumerWidget {
  const AdminPortalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final waiting = ref.watch(pendingApplicationsCountProvider);

    return AdminScaffold(
      title: l10n.adminPortalTitle,
      headerId: 'admin-portal',
      subtitle: l10n.adminPortalIntro,
      children: [
        AdminFadeIn(
          onceId: 'admin-portal-applications',
          child: AdminPanel(
            padding: AGQInsets.cardHero,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ApplicationsQueueScreen(),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow(text: l10n.adminApplicationsWaiting),
                      const SizedBox(height: AGQSpacing.sm),
                      ScriptTitle(
                        text: l10n.adminApplicationsTitle,
                        latinStyle: AGQTypography.h2,
                        align: TextAlign.start,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AGQSpacing.lg),
                // The count is decorative on this card — the queue itself is
                // the truth — so a failed aggregate query leaves the space
                // empty instead of raising a second error surface.
                Text(
                  '${waiting.value ?? ''}',
                  style: AGQTypography.numeralHero.copyWith(
                    color: AGQColors.fg,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AGQSpacing.lg),
        AdminFadeIn(
          onceId: 'admin-portal-aim',
          child: AdminNotice(
            icon: Icons.schedule_outlined,
            message: l10n.adminApplicationsAim,
          ),
        ),
        const SizedBox(height: AGQSpacing.section),
        // The content hub. It was built and then left unreachable — the
        // editors existed as files that nothing linked to, so an admin saw
        // only the applications queue and the app would have stayed empty
        // forever with no way to fill it.
        AdminFadeIn(
          onceId: 'admin-portal-content',
          child: AdminPanel(
            padding: AGQInsets.cardHero,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AdminContentScreen(),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.library_books_outlined,
                  size: 24,
                  color: AGQColors.fgTertiary,
                ),
                const SizedBox(width: AGQSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow(text: l10n.adminSectionContent),
                      const SizedBox(height: AGQSpacing.sm),
                      ScriptTitle(
                        text: l10n.adminContentTitle,
                        latinStyle: AGQTypography.h2,
                        align: TextAlign.start,
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: AGQColors.fgQuaternary,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AGQSpacing.lg),
        // The two remaining admin powers. Both were built as files nothing
        // linked to before this — the same defect the content hub above had,
        // and the reason it is worth restating: an admin screen that no route
        // reaches is a screen that does not exist.
        AdminFadeIn(
          onceId: 'admin-portal-roles',
          child: _PortalRow(
            icon: Icons.admin_panel_settings_outlined,
            overline: l10n.adminSectionCommittee,
            title: l10n.adminRolesTitle,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AdminRolesScreen()),
            ),
          ),
        ),
        const SizedBox(height: AGQSpacing.lg),
        AdminFadeIn(
          onceId: 'admin-portal-settings',
          child: _PortalRow(
            icon: Icons.tune,
            overline: l10n.adminSectionSettings,
            title: l10n.adminSettingsTitle,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AppSettingsScreen(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One destination on the portal home, in the anatomy the content card
/// already uses: glyph, overline, title, chevron.
class _PortalRow extends StatelessWidget {
  const _PortalRow({
    required this.icon,
    required this.overline,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String overline;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AdminPanel(
      padding: AGQInsets.cardHero,
      onTap: onTap,
      semanticLabel: title,
      child: Row(
        children: [
          Icon(icon, size: 24, color: AGQColors.fgTertiary),
          const SizedBox(width: AGQSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow(text: overline),
                const SizedBox(height: AGQSpacing.sm),
                ScriptTitle(
                  text: title,
                  latinStyle: AGQTypography.h2,
                  align: TextAlign.start,
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right,
            size: 20,
            color: AGQColors.fgQuaternary,
          ),
        ],
      ),
    );
  }
}

/// The waiting count on the More row: a quiet crimson pill, never a red dot
/// that reads as an alarm. Tabular figures so the width does not jump between
/// 9 and 10.
class _WaitingBadge extends StatelessWidget {
  const _WaitingBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: AGQSpacing.xl),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.sm,
        vertical: AGQSpacing.xxs,
      ),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AGQColors.redA18,
        borderRadius: BorderRadius.circular(AGQRadii.pill),
        border: Border.all(color: AGQColors.redA19),
      ),
      child: Text(
        '$count',
        // red300 is the AA-compliant text red on a raised surface (`06 §3`).
        style: AGQTypography.numeralOrnament.copyWith(color: AGQColors.red300),
      ),
    );
  }
}
