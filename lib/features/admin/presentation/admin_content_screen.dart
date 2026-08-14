import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../videos/presentation/videos_editor_screen.dart';
import 'admin_widgets.dart';
import 'announcements_editor_screen.dart';
import 'committee_editor_screen.dart';
import 'gallery_editor_screen.dart';
import 'majalis_editor_screen.dart';

/// The content half of the admin portal: majalis, announcements, committee.
///
/// **This is the screen the launch depends on.** Every demo row was removed
/// on the client's direction, so each member-facing list renders its designed
/// empty state until a committee member types the real thing here.
///
/// It is a separate entry point from the applications queue so that whoever
/// wires the portal can link either the three editors directly or this one
/// screen. The `admin` tier check below is a courtesy, not a boundary: the
/// boundary is `firestore.rules`, which reads `roles/{uid}` on every write
/// (`05 §2` rule 3).
class AdminContentScreen extends ConsumerWidget {
  const AdminContentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isAdmin = ref.watch(authTierProvider).isAdmin;

    return AdminScaffold(
      title: l10n.adminContentTitle,
      headerId: 'admin-content',
      subtitle: l10n.adminContentSubtitle,
      children: isAdmin
          ? [
              _SectionCard(
                icon: Icons.event_note_outlined,
                label: l10n.navMajalis,
                description: l10n.adminEmptyMajalis,
                onTap: () => _push(context, const MajalisEditorScreen()),
              ),
              const SizedBox(height: AGQSpacing.md),
              _SectionCard(
                icon: Icons.campaign_outlined,
                label: l10n.adminSectionAnnouncements,
                description: l10n.adminPublishExplains,
                onTap: () => _push(context, const AnnouncementsEditorScreen()),
              ),
              const SizedBox(height: AGQSpacing.md),
              _SectionCard(
                icon: Icons.groups_outlined,
                label: l10n.moreCommittee,
                description: l10n.adminCommitteeNotAccount,
                onTap: () => _push(context, const CommitteeEditorScreen()),
              ),
              const SizedBox(height: AGQSpacing.md),
              _SectionCard(
                icon: Icons.photo_library_outlined,
                label: l10n.adminSectionGallery,
                description: l10n.adminGallerySubtitle,
                onTap: () => _push(context, const GalleryEditorScreen()),
              ),
              const SizedBox(height: AGQSpacing.md),
              _SectionCard(
                icon: Icons.ondemand_video_outlined,
                label: l10n.moreVideos,
                description: l10n.adminVideosExplains,
                onTap: () => _push(context, const VideosEditorScreen()),
              ),
              const SizedBox(height: AGQSpacing.xl),
              AdminNotice(
                icon: Icons.info_outline,
                message: l10n.adminDraftExplains,
              ),
            ]
          : [
              AdminStatePanel(
                icon: Icons.lock_outline,
                message: l10n.adminErrorNotAdmin,
              ),
            ],
    );
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.label,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AdminPanel(
      onTap: onTap,
      semanticLabel: label,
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
                  latinStyle: AGQTypography.h3,
                  color: AGQColors.fg,
                  align: TextAlign.start,
                ),
                const SizedBox(height: AGQSpacing.xs),
                ScriptBody(
                  text: description,
                  compact: true,
                  latinStyle: AGQTypography.caption,
                  color: AGQColors.fgTertiary,
                  align: TextAlign.start,
                ),
              ],
            ),
          ),
          const SizedBox(width: AGQSpacing.sm),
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
