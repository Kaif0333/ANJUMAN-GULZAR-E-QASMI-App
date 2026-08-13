import '../../../core/env/flavor.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../ui/ui.dart';

/// `NTF` — the Notifications feed.
///
/// Editorial header (eyebrow + h1), a purely-visual filter row, then the
/// announcement rows. Real notifications arrive from FCM + Firestore at the
/// backend gate; until then prod shows the designed empty state and the dev
/// flavour renders clearly-labelled samples so the row anatomy is testable.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = _seedNotifications(l10n);

    return Scaffold(
      // Pushed route: the transparent theme AppBar carries the back chevron
      // while the scene band still bleeds to the very top edge.
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SceneBand(
        kind: BackdropKind.skyline,
        image: 'notifications_band.jpg',
        opacity: 0.35,
        child: SafeArea(
          bottom: false, // content rides beneath the floating nav
          child: items.isEmpty
              ? _EmptyState(message: l10n.emptyContentSoon)
              : ListView(
                  key: const PageStorageKey('notifications-list'),
                  padding: AGQInsets.screen.add(
                    EdgeInsetsDirectional.only(
                      top: AGQSpacing.xl + kToolbarHeight,
                      bottom:
                          MediaQuery.paddingOf(context).bottom +
                          AGQSpacing.bottomClearance,
                    ),
                  ),
                  children: [
                    // Editorial header: overline eyebrow, then the screen title
                    // large — the app_shell home-tab pattern.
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
                        text: l10n.notificationsTitle,
                        latinStyle: AGQTypography.h1,
                        align: TextAlign.start,
                      ),
                    ),
                    const SizedBox(height: AGQSpacing.lg),
                    const StaggerIn(index: 2, child: _FilterChips()),
                    const SizedBox(height: AGQSpacing.xl),
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: AGQSpacing.md),
                      StaggerIn(
                        index: 3 + i,
                        lazy: i > 6,
                        onceId: 'notif-$i',
                        child: _NotificationRow(item: items[i]),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// The filter row — purely visual until the backend lands read-state.
/// Simple containers, never Material chips (the barrel hides `Chip`; its
/// fixed height clips Nastaliq labels — ADR-0010).
class _FilterChips extends StatefulWidget {
  const _FilterChips();

  @override
  State<_FilterChips> createState() => _FilterChipsState();
}

class _FilterChipsState extends State<_FilterChips> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        _chip(0, l10n.filterAll),
        const SizedBox(width: AGQSpacing.sm),
        // "New" stands in for "Unread" until a dedicated ARB key lands —
        // never a hardcoded string (contract: every string through l10n).
        _chip(1, l10n.filterNew),
      ],
    );
  }

  Widget _chip(int index, String label) {
    final selected = _selected == index;
    return PressableScale(
      onTap: () => setState(() => _selected = index),
      child: SizedBox(
        height: 48, // minimum tap target; the pill inside stays compact
        child: Center(
          child: AnimatedContainer(
            duration: AGQDur.quick, // chip select (07 §1)
            curve: AGQCurve.standard,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AGQSpacing.lg,
              vertical: AGQSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: selected ? AGQColors.redA18 : AGQColors.surface2,
              borderRadius: BorderRadius.circular(AGQRadii.chip),
              border: Border.all(
                color: selected ? AGQColors.hairlineStrong : AGQColors.hairline,
              ),
            ),
            child: Text(
              label,
              style: AGQTypography.micro.copyWith(
                // red300: the AA text red on a tinted fill (06 §3 rule).
                color: selected ? AGQColors.red300 : AGQColors.fgTertiary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One announcement: 40dp icon tile, title, two-line preview, relative time,
/// and the unread dot.
class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item});

  final _AppNotification item;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: () {},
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
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AGQColors.surface3,
                borderRadius: BorderRadius.circular(AGQRadii.button),
                border: Border.all(color: AGQColors.hairline),
              ),
              child: Icon(item.icon, size: 20, color: AGQColors.fgTertiary),
            ),
            const SizedBox(width: AGQSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: AGQTypography.body.copyWith(color: AGQColors.fg),
                  ),
                  const SizedBox(height: AGQSpacing.xs),
                  Text(
                    item.body,
                    maxLines: 2,
                    style: AGQTypography.bodySm.copyWith(
                      color: AGQColors.fgSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AGQSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  // Relative time is information — fgTertiary, never
                  // fgQuaternary (3.04:1 may not carry meaning, 06 §4).
                  item.timeAgo,
                  style: AGQTypography.caption.copyWith(
                    color: AGQColors.fgTertiary,
                  ),
                ),
                if (item.unread) ...[
                  const SizedBox(height: AGQSpacing.sm),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AGQColors.red400,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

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
              Icons.notifications_none,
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

/// A notification as the UI consumes it. Named to avoid Flutter's own
/// `Notification` (exported by the barrel).
class _AppNotification {
  const _AppNotification({
    required this.icon,
    required this.title,
    required this.body,
    required this.timeAgo,
    this.unread = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final String timeAgo;
  final bool unread;
}

/// PRODUCTION SEED IS EMPTY — deliberately. Announcements come from the
/// committee via FCM + Firestore; until that gate the prod feed shows its
/// designed empty state. The dev flavour carries five clearly-labelled
/// samples (mixed types, two unread) so rows, tiles and dots are testable.
List<_AppNotification> _seedNotifications(AppLocalizations l10n) {
  if (Env.flavor != Flavor.dev) return const [];
  final tag = l10n.sampleTag;
  return [
    _AppNotification(
      icon: Icons.campaign_outlined,
      title: '[$tag] Majlis timing update',
      body:
          'The Thursday majlis will begin thirty minutes earlier this week. '
          'Please arrive in good time.',
      timeAgo: '2h',
      unread: true,
    ),
    _AppNotification(
      icon: Icons.event_outlined,
      title: '[$tag] New majlis announced',
      body:
          'A majlis has been added to the calendar for Friday evening at the '
          'Imambargah.',
      timeAgo: '5h',
      unread: true,
    ),
    _AppNotification(
      icon: Icons.info_outline,
      title: '[$tag] App update available',
      body:
          'A new version of the app is ready, with improvements to the Noha '
          'Library and Gallery.',
      timeAgo: '1d',
    ),
    _AppNotification(
      icon: Icons.campaign_outlined,
      title: '[$tag] Committee notice',
      body:
          'The committee has published the volunteer schedule for the coming '
          'week.',
      timeAgo: '3d',
    ),
    _AppNotification(
      icon: Icons.event_outlined,
      title: '[$tag] Gallery album published',
      body:
          'Photographs from the recent gathering are now available in the '
          'Gallery.',
      timeAgo: '1w',
    ),
  ];
}
