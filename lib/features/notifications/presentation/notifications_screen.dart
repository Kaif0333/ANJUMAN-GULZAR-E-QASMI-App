import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/localized_text.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/notifications_repository.dart';
import '../domain/member_notification.dart';

/// `NTC` — the Notifications centre (spec §5.14).
///
/// A complete history from `users/{uid}/notifications`, independent of whether
/// the OS ever displayed a push. Open to **every signed-in account**: this is
/// where an applicant learns their application was received and later decided.
///
/// Tapping a row marks it read locally and in Firestore, then routes by the
/// whitelist in [NotificationRoutes] (FR-240). A gated target for a member who
/// is not approved opens the locked-feature sheet — the row is still marked
/// read, and the member never lands on an error.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key, this.onOpenMajlis});

  /// Supplied by the shell, which is the only place that knows both the tier
  /// and the navigator. A feature may not import another feature's
  /// `presentation/` (`docs/03 §1`), so the door is handed in rather than
  /// reached for.
  final void Function(BuildContext context, String majlisId)? onOpenMajlis;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = contentLanguageOf(context);
    final unreadOnly = ref.watch(notificationUnreadOnlyProvider);
    final async = ref.watch(notificationsProvider);
    final feed = async.value;
    final items = feed?.items ?? const <MemberNotification>[];
    final now = DateTime.now().toUtc();

    Future<void> tap(MemberNotification item) async {
      final repo = ref.read(notificationsRepositoryProvider);
      if (!item.read && repo != null) {
        try {
          await repo.markRead(item.id);
        } catch (_) {
          // Losing a read marker is harmless and the write is queued locally
          // anyway; refusing to navigate because of it would not be.
        }
      }
      final majlisId = NotificationRoutes.majlisId(item.route);
      if (majlisId == null || !context.mounted) return;
      onOpenMajlis?.call(context, majlisId);
    }

    return Scaffold(
      // Pushed route: the transparent theme AppBar carries the back chevron
      // while the scene band still bleeds to the very top edge.
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        actions: [
          if (feed?.hasUnread ?? false)
            _MarkAllAction(
              label: l10n.notificationsMarkAllRead,
              failureMessage: l10n.notificationsMarkAllFailed,
            ),
        ],
      ),
      body: SceneBand(
        kind: BackdropKind.skyline,
        image: 'notifications_band.jpg',
        opacity: 0.35,
        child: SafeArea(
          bottom: false, // content rides beneath the floating nav
          child: ListView(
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
                onceId: 'ntc-eyebrow',
                child: Eyebrow(
                  text: l10n.appTitle,
                  color: AGQColors.accentOn(AGQColors.bg),
                ),
              ),
              const SizedBox(height: AGQSpacing.md),
              StaggerIn(
                index: 1,
                onceId: 'ntc-title',
                child: ScriptTitle(
                  text: l10n.notificationsTitle,
                  latinStyle: AGQTypography.h1,
                  align: TextAlign.start,
                ),
              ),
              const SizedBox(height: AGQSpacing.lg),
              StaggerIn(
                index: 2,
                onceId: 'ntc-filter',
                child: _FilterChips(
                  unreadOnly: unreadOnly,
                  onSelect: (value) => ref
                      .read(notificationUnreadOnlyProvider.notifier)
                      .set(value),
                ),
              ),
              const SizedBox(height: AGQSpacing.xl),
              if (feed?.fromCache ?? false) ...[
                _Notice(message: l10n.offlineNotice),
                const SizedBox(height: AGQSpacing.lg),
              ],
              if (async.hasError) ...[
                _Notice(
                  message: switch (async.error) {
                    NotificationFailure(
                      kind: NotificationFailureKind.offline,
                    ) =>
                      l10n.errOffline,
                    NotificationFailure(
                      kind: NotificationFailureKind.notSignedIn,
                    ) =>
                      l10n.errSignedOut,
                    _ => l10n.notificationsLoadFailed,
                  },
                  actionLabel: l10n.actionRetry,
                  onAction: () => ref.invalidate(notificationsProvider),
                ),
                const SizedBox(height: AGQSpacing.lg),
              ],
              if (async.isLoading && items.isEmpty)
                for (var i = 0; i < 6; i++) ...[
                  if (i > 0) const SizedBox(height: AGQSpacing.md),
                  const _SkeletonRow(),
                ]
              else if (items.isEmpty && !async.hasError)
                _EmptyState(
                  message: unreadOnly
                      ? l10n.notificationsEmptyUnread
                      : l10n.notificationsEmpty,
                )
              else
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: AGQSpacing.md),
                  StaggerIn(
                    index: 3 + i,
                    lazy: i > 6,
                    onceId: 'notif-${items[i].id}',
                    child: _NotificationRow(
                      item: items[i],
                      language: language,
                      now: now,
                      onTap: () => tap(items[i]),
                    ),
                  ),
                ],
              if (feed?.hasMore ?? false) ...[
                const SizedBox(height: AGQSpacing.lg),
                _ShowMore(
                  label: l10n.actionShowMore,
                  onTap: () =>
                      ref.read(notificationsLimitProvider.notifier).showMore(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// FR-241 — batched server-side; the icon carries a semantic label because it
/// has no visible text (contract rule 4).
class _MarkAllAction extends ConsumerWidget {
  const _MarkAllAction({required this.label, required this.failureMessage});

  final String label;
  final String failureMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      tooltip: label,
      onPressed: () async {
        final messenger = ScaffoldMessenger.of(context);
        final repo = ref.read(notificationsRepositoryProvider);
        try {
          if (repo == null) throw StateError('no backend');
          await repo.markAllRead();
        } catch (_) {
          messenger.showSnackBar(
            SnackBar(
              content: ScriptBody(text: failureMessage, color: AGQColors.fg),
              backgroundColor: AGQColors.surface4,
            ),
          );
        }
      },
      // `tooltip` is what TalkBack reads in place of the glyph, so this
      // icon-only control still announces itself (contract rule 4).
      icon: const Icon(Icons.done_all, color: AGQColors.fgSecondary),
    );
  }
}

/// All · Unread. A REAL filter: it narrows the Firestore query, served by the
/// committed `notifications (read ASC, createdAt DESC)` index, rather than
/// hiding rows the app already paid to download.
///
/// Simple containers, never Material chips (the barrel hides `Chip`; its fixed
/// height clips Nastaliq labels — ADR-0010).
class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.unreadOnly, required this.onSelect});

  final bool unreadOnly;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        _chip(
          l10n.filterAll,
          selected: !unreadOnly,
          onTap: () => onSelect(false),
        ),
        const SizedBox(width: AGQSpacing.sm),
        _chip(
          l10n.filterUnread,
          selected: unreadOnly,
          onTap: () => onSelect(true),
        ),
      ],
    );
  }

  Widget _chip(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    return PressableScale(
      onTap: onTap,
      semanticToggled: selected,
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
            child: ScriptBody(
              text: label,
              compact: true,
              // red300: the AA text red on a tinted fill (06 §3 rule).
              color: selected ? AGQColors.red300 : AGQColors.fgTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

/// One notice: category glyph, title, two-line preview, relative time.
/// Unread rows carry the 6 dp crimson dot on the LEADING edge and a
/// `surface3` fill; read rows sit on `surface2` (spec §5.14).
class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    required this.item,
    required this.language,
    required this.now,
    required this.onTap,
  });

  final MemberNotification item;
  final AppLanguage language;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = item.title.resolve(language);
    final body = item.body.resolve(language);
    final createdAt = item.createdAt;

    return PressableScale(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: AGQSpacing.rowTwoLine),
        padding: AGQInsets.cardCompact,
        decoration: BoxDecoration(
          color: item.read ? AGQColors.surface2 : AGQColors.surface3,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(
            color: item.read ? AGQColors.hairline : AGQColors.hairlineStrong,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: AGQSpacing.md,
              child: item.read
                  ? null
                  : Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: AGQSpacing.lg,
                      ),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AGQColors.red400,
                        ),
                      ),
                    ),
            ),
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AGQColors.surface4,
                borderRadius: BorderRadius.circular(AGQRadii.button),
                border: Border.all(color: AGQColors.hairline),
              ),
              child: Icon(
                _glyph(item.kind),
                size: 20,
                color: AGQColors.fgTertiary,
              ),
            ),
            const SizedBox(width: AGQSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Directionality(
                      textDirection: title.direction,
                      child: Text(
                        title.value,
                        maxLines: 2,
                        // Arabic script is never ellipsised (06 §9.3).
                        overflow: TextOverflow.fade,
                        style: AGQTypography.body.copyWith(color: AGQColors.fg),
                      ),
                    ),
                  if (body != null) ...[
                    const SizedBox(height: AGQSpacing.xs),
                    ScriptBody(
                      text: body.value,
                      latinStyle: AGQTypography.bodySm,
                      color: AGQColors.fgSecondary,
                    ),
                  ],
                ],
              ),
            ),
            if (createdAt != null) ...[
              const SizedBox(width: AGQSpacing.md),
              Text(
                // Relative time is information — fgTertiary, never
                // fgQuaternary (3.04:1 may not carry meaning, 06 §4).
                _relative(l10n, createdAt, now),
                style: AGQTypography.caption.copyWith(
                  color: AGQColors.fgTertiary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static IconData _glyph(NotificationKind kind) => switch (kind) {
    NotificationKind.event => Icons.event_note_outlined,
    NotificationKind.announcement => Icons.campaign_outlined,
    NotificationKind.application => Icons.how_to_reg_outlined,
    NotificationKind.system => Icons.info_outline,
  };
}

/// Whole units only — a member does not need seconds, and a ticking row would
/// repaint the whole list once a second for nothing.
String _relative(AppLocalizations l10n, DateTime at, DateTime now) {
  final elapsed = now.difference(at);
  if (elapsed.isNegative || elapsed.inMinutes < 1) return l10n.timeJustNow;
  if (elapsed.inHours < 1) return l10n.timeMinutesAgo(elapsed.inMinutes);
  if (elapsed.inDays < 1) return l10n.timeHoursAgo(elapsed.inHours);
  return l10n.timeDaysAgo(elapsed.inDays);
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    final action = onAction;
    return Container(
      width: double.infinity,
      padding: AGQInsets.cardCompact,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScriptBody(text: message, compact: true, color: AGQColors.fgTertiary),
          if (label != null && action != null) ...[
            const SizedBox(height: AGQSpacing.sm),
            PressableScale(
              onTap: action,
              child: SizedBox(
                height: AGQSpacing.tapTarget,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ScriptBody(
                    text: label,
                    compact: true,
                    color: AGQColors.accentOn(AGQColors.surface2),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShowMore extends StatelessWidget {
  const _ShowMore({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: AGQSpacing.tapTarget),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AGQRadii.button),
          border: Border.all(color: AGQColors.hairlineStrong),
        ),
        child: ScriptBody(
          text: label,
          compact: true,
          color: AGQColors.fgSecondary,
        ),
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AGQSpacing.rowTwoLine,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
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
    );
  }
}
