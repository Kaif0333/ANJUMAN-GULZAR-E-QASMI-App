import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/env/flavor.dart';
import '../../../core/l10n/bidi.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/notifications/push_controller.dart';
import '../../../core/notifications/push_repository.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../consent/presentation/consent_screen.dart';
import '../../consent/presentation/privacy_message.dart';
import '../../profile/presentation/profile_screen.dart';
import 'delete_account_screen.dart';
import 'language_sheet.dart';
import 'my_data_screen.dart';

/// `SET` — Settings (docs/02-SPECIFICATION.md §5.12), privacy sections only.
///
/// This screen owns the three rights a member must be able to exercise
/// without asking anyone: change what they consented to, get a copy of what
/// is held about them, and leave. Notification categories and the profile
/// rows land with the features that own them.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  void _openConsent(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ConsentScreen(onDeleteAccount: () => _openDeletion(context)),
      ),
    );
  }

  void _openDeletion(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const DeleteAccountScreen()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Session presence, NOT tier — the same distinction Profile draws. These
    // rows carry a member's privacy rights and the way out; `authTierProvider`
    // reports `unauthenticated` whenever the backend cannot classify someone,
    // which during the 2026-08-15 outage would have hidden every one of them
    // from members who were perfectly well signed in.
    ref.watch(authStateProvider);
    final signedIn = ref.watch(authSessionProvider).isSignedIn;
    // Derived from one define, never a second one that can drift (core/env).
    final base = Env.webBaseUrl;
    final policyUrl = base.isEmpty ? null : '$base/privacy';
    final deletionUrl = base.isEmpty ? null : Env.deletionUrl;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SceneBand(
        kind: BackdropKind.skyline,
        opacity: 0.35,
        child: SafeArea(
          bottom: false,
          child: ListView(
            key: const PageStorageKey('settings-list'),
            padding: AGQInsets.screen.add(
              EdgeInsetsDirectional.only(
                top: AGQSpacing.xl + kToolbarHeight,
                bottom:
                    MediaQuery.paddingOf(context).bottom +
                    AGQSpacing.bottomClearance,
              ),
            ),
            children: [
              StaggerIn(
                child: Eyebrow(
                  text: l10n.appTitle,
                  color: AGQColors.accentOn(AGQColors.bg),
                ),
              ),
              const SizedBox(height: AGQSpacing.md),
              StaggerIn(
                index: 1,
                child: ScriptTitle(
                  text: l10n.settingsTitle,
                  latinStyle: AGQTypography.h1,
                  align: TextAlign.start,
                ),
              ),
              const SizedBox(height: AGQSpacing.section),

              StaggerIn(
                index: 4,
                child: _Section(title: l10n.settingsLanguage),
              ),
              const SizedBox(height: AGQSpacing.md),
              StaggerIn(
                index: 5,
                child: _SettingsRow(
                  icon: Icons.language,
                  label: l10n.settingsLanguage,
                  subtitle: l10n.chooseLanguageSubtitle,
                  onTap: () => showLanguageSheet(context, ref),
                ),
              ),
              const SizedBox(height: AGQSpacing.section),

              if (signedIn) ...[
                // ADR-0021 D5 / FR-072 — one row. The app asked once, with the
                // system dialog; from here on this row shows the answer and
                // opens the system page where it can be changed. It never
                // re-asks, except while the platform has genuinely never been
                // asked (a fresh iOS install, say), where the tap IS the ask.
                const StaggerIn(index: 6, child: _NotificationsRow()),
                const SizedBox(height: AGQSpacing.md),
                const StaggerIn(index: 6, child: _TestNotificationRow()),
                StaggerIn(
                  index: 6,
                  child: _Section(title: l10n.settingsSectionPrivacy),
                ),
                const SizedBox(height: AGQSpacing.md),
                StaggerIn(
                  index: 7,
                  child: _SettingsRow(
                    icon: Icons.fact_check_outlined,
                    label: l10n.settingsConsentRow,
                    subtitle: l10n.settingsConsentSubtitle,
                    onTap: () => _openConsent(context),
                  ),
                ),
                const SizedBox(height: AGQSpacing.section),

                StaggerIn(
                  index: 8,
                  child: _Section(title: l10n.settingsSectionAccount),
                ),
                const SizedBox(height: AGQSpacing.md),
                // Profile and sign-out are reachable from More as well. They
                // are repeated here because "Settings" is where a member goes
                // looking for the way out, and being right twice costs one
                // row where being wrong once costs somebody their session on
                // a borrowed phone.
                StaggerIn(
                  index: 9,
                  child: _SettingsRow(
                    icon: Icons.person_outline,
                    label: l10n.moreProfile,
                    subtitle: l10n.profileTitle,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ProfileScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AGQSpacing.md),
                StaggerIn(
                  index: 9,
                  child: _SettingsRow(
                    icon: Icons.download_outlined,
                    label: l10n.settingsDownloadData,
                    subtitle: l10n.settingsDownloadDataSubtitle,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const MyDataScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AGQSpacing.md),
                StaggerIn(
                  index: 10,
                  child: _SettingsRow(
                    // Not crimson, not a warning triangle: red is the brand
                    // here, not the alarm (docs/06 §5), and a member
                    // exercising a legal right is not doing anything wrong.
                    icon: Icons.person_remove_outlined,
                    label: l10n.settingsDeleteAccount,
                    subtitle: l10n.settingsDeleteAccountSubtitle,
                    onTap: () => _openDeletion(context),
                  ),
                ),
                const SizedBox(height: AGQSpacing.md),
                StaggerIn(
                  index: 10,
                  child: _SettingsRow(
                    icon: Icons.logout,
                    label: l10n.profileSignOut,
                    subtitle: l10n.profileSignOutBody,
                    onTap: () => confirmSignOut(context, ref),
                  ),
                ),
                const SizedBox(height: AGQSpacing.section),
              ] else ...[
                StaggerIn(
                  index: 6,
                  child: Container(
                    padding: AGQInsets.card,
                    decoration: BoxDecoration(
                      color: AGQColors.surface2,
                      borderRadius: BorderRadius.circular(AGQRadii.card),
                      border: Border.all(color: AGQColors.hairline),
                    ),
                    child: ScriptBody(
                      text: l10n.settingsSignInRequired,
                      latinStyle: AGQTypography.bodySm,
                    ),
                  ),
                ),
                const SizedBox(height: AGQSpacing.section),
              ],

              StaggerIn(
                index: 11,
                child: _Section(title: l10n.settingsSectionLegal),
              ),
              const SizedBox(height: AGQSpacing.md),
              StaggerIn(
                index: 12,
                child: _LinkRow(
                  icon: Icons.shield_outlined,
                  label: l10n.settingsPrivacyPolicy,
                  url: policyUrl,
                  unavailable: l10n.settingsLinkUnavailable,
                  copiedMessage: l10n.actionCopied,
                ),
              ),
              const SizedBox(height: AGQSpacing.md),
              StaggerIn(
                index: 13,
                child: _LinkRow(
                  icon: Icons.link_outlined,
                  label: l10n.settingsDeletionPage,
                  url: deletionUrl,
                  unavailable: l10n.settingsLinkUnavailable,
                  copiedMessage: l10n.actionCopied,
                ),
              ),
              const SizedBox(height: AGQSpacing.md),
              StaggerIn(
                index: 14,
                child: ScriptBody(
                  text: l10n.settingsLinkCopyHint,
                  latinStyle: AGQTypography.caption,
                  color: AGQColors.fgTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The notifications section: a heading and ONE row, rendered only where
/// there is a messaging platform to report on (never on a desktop dev
/// build). Lays out to nothing while the platform answer is still loading
/// so the list never jumps.
class _NotificationsRow extends ConsumerWidget {
  const _NotificationsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final permission = ref.watch(pushPermissionProvider).value;
    if (permission == null || permission == PushPermission.unavailable) {
      return const SizedBox.shrink();
    }

    final subtitle = switch (permission) {
      PushPermission.granted ||
      PushPermission.provisional => l10n.pushSettingsOn,
      PushPermission.denied => l10n.pushSettingsOff,
      PushPermission.notAsked => l10n.pushSettingsAsk,
      PushPermission.unavailable => '',
    };

    Future<void> tap() async {
      final controller = ref.read(pushPermissionProvider.notifier);
      if (permission == PushPermission.notAsked && controller.canAsk) {
        await controller.request();
        return;
      }
      final opened = await controller.openSystemSettings();
      if (opened || !context.mounted) return;
      showPrivacyMessage(context, l10n.pushSettingsOpenFailed);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Section(title: l10n.pushSettingsSection),
        const SizedBox(height: AGQSpacing.md),
        _SettingsRow(
          icon: permission.canReceive
              ? Icons.notifications_active_outlined
              : Icons.notifications_off_outlined,
          label: l10n.pushSettingsRow,
          subtitle: subtitle,
          onTap: tap,
        ),
        const SizedBox(height: AGQSpacing.section),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Eyebrow(text: title, color: AGQColors.fgTertiary);
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: AGQSpacing.rowTwoLine),
        padding: AGQInsets.cardCompact,
        decoration: BoxDecoration(
          color: AGQColors.surface2,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: AGQColors.hairline),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: AGQColors.fgTertiary),
            const SizedBox(width: AGQSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ScriptBody(
                    text: label,
                    latinStyle: AGQTypography.body,
                    color: AGQColors.fg,
                  ),
                  const SizedBox(height: AGQSpacing.xs),
                  ScriptBody(
                    text: subtitle,
                    latinStyle: AGQTypography.caption,
                    color: AGQColors.fgTertiary,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AGQSpacing.md),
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

/// A published web address.
///
/// The app ships no browser launcher (`url_launcher` is approved but not in
/// `pubspec.yaml`, and adding a dependency is an architectural decision — see
/// the handover note), so the address is shown in full and a tap copies it.
/// That is honest and always works; a row that silently does nothing is not.
class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.label,
    required this.url,
    required this.unavailable,
    required this.copiedMessage,
  });

  final IconData icon;
  final String label;

  /// Null when the build carries no web base URL — a dev build, or a
  /// misconfigured release. The row then states that rather than offering a
  /// dead address.
  final String? url;
  final String unavailable;
  final String copiedMessage;

  @override
  Widget build(BuildContext context) {
    final address = url;
    final content = Container(
      constraints: const BoxConstraints(minHeight: AGQSpacing.rowTwoLine),
      padding: AGQInsets.cardCompact,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 22,
            color: address == null
                ? AGQColors.fgQuaternary
                : AGQColors.fgTertiary,
          ),
          const SizedBox(width: AGQSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScriptBody(
                  text: label,
                  latinStyle: AGQTypography.body,
                  color: address == null ? AGQColors.fgTertiary : AGQColors.fg,
                ),
                const SizedBox(height: AGQSpacing.xs),
                if (address == null)
                  ScriptBody(
                    text: unavailable,
                    latinStyle: AGQTypography.caption,
                    color: AGQColors.fgTertiary,
                  )
                else
                  Text(
                    // A URL is a technical run: bidi-isolated so it cannot be
                    // reordered inside an RTL paragraph (docs/06 §9.4).
                    AgqBidi.isolate(address),
                    style: AGQTypography.caption.copyWith(
                      color: AGQColors.fgTertiary,
                    ),
                  ),
              ],
            ),
          ),
          if (address != null) ...[
            const SizedBox(width: AGQSpacing.md),
            const Icon(
              Icons.copy_outlined,
              size: 18,
              color: AGQColors.fgQuaternary,
            ),
          ],
        ],
      ),
    );

    if (address == null) return content;
    return PressableScale(
      semanticLabel: label,
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: address));
        if (!context.mounted) return;
        showPrivacyMessage(context, copiedMessage);
      },
      child: content,
    );
  }
}

/// One tap proves the whole push chain on THIS phone — server, FCM, channel,
/// banner — without publishing anything to the community.
class _TestNotificationRow extends ConsumerStatefulWidget {
  const _TestNotificationRow();

  @override
  ConsumerState<_TestNotificationRow> createState() =>
      _TestNotificationRowState();
}

class _TestNotificationRowState extends ConsumerState<_TestNotificationRow> {
  bool _busy = false;

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    var message = l10n.pushTestSent;
    try {
      await ref.read(pushRepositoryProvider).sendTestNotification();
    } catch (_) {
      message = l10n.pushTestFailed;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SettingsRow(
      icon: Icons.notifications_active_outlined,
      label: l10n.pushTestRow,
      subtitle: l10n.pushTestRowSubtitle,
      onTap: _busy ? () {} : _send,
    );
  }
}
