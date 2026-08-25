import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/localized_text.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/committee_repository.dart';

/// `CMT` — the Committee roster: who serves the Anjuman, each with a direct
/// line when they have agreed to publish one.
///
/// ADR-0021 D2: a row is a name, a designation and — optionally — ONE call
/// button. There is no WhatsApp action; the dialler is the app every phone
/// has, and "which app" is not a question the Anjuman needs to ask.
///
/// Reads `committee` through [committeeRosterProvider] (contract §6). Every
/// state is designed: skeleton rows while the first snapshot is in flight, an
/// offline chip over a cached copy, a retryable error panel, and an empty
/// state that says the committee is preparing the section.
class CommitteeScreen extends ConsumerWidget {
  /// Creates the committee roster screen.
  const CommitteeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(committeeRosterProvider);
    final roster = async.value;
    final members = roster?.members ?? const <CommitteeMember>[];
    final loading = async.isLoading && members.isEmpty;

    return Scaffold(
      // Pushed route: the transparent theme AppBar carries the back chevron
      // while the scene band still bleeds to the very top edge.
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SceneBand(
        kind: BackdropKind.skyline,
        image: 'committee_band.jpg',
        opacity: 0.35,
        child: SafeArea(
          bottom: false, // content rides beneath the floating nav
          child: ListView(
            key: const PageStorageKey('committee-list'),
            padding: AGQInsets.screen.add(
              EdgeInsetsDirectional.only(
                top: AGQSpacing.xl + kToolbarHeight,
                bottom:
                    MediaQuery.paddingOf(context).bottom +
                    AGQSpacing.bottomClearance,
              ),
            ),
            children: [
              const _Header(),
              const SizedBox(height: AGQSpacing.lg),
              if (roster?.fromCache ?? false) ...[
                _Notice(message: l10n.offlineNotice),
                const SizedBox(height: AGQSpacing.md),
              ],
              if (async.hasError) ...[
                _Notice(
                  message: switch (async.error) {
                    CommitteeFailure(kind: CommitteeFailureKind.offline) =>
                      l10n.errOffline,
                    CommitteeFailure(
                      kind: CommitteeFailureKind.permissionDenied,
                    ) =>
                      l10n.errAccessRevoked,
                    _ => l10n.adminCommitteeRosterLoadFailed,
                  },
                  onRetry: () => ref.invalidate(committeeRosterProvider),
                  retryLabel: l10n.actionRetry,
                ),
                const SizedBox(height: AGQSpacing.md),
              ],
              if (loading)
                // Rows at the final geometry, so nothing jumps when the real
                // roster lands.
                for (var i = 0; i < 4; i++) ...[
                  const _SkeletonRow(),
                  if (i < 3) const _Rail(),
                ]
              else if (members.isEmpty && !async.hasError)
                _EmptyState(message: l10n.emptyContentSoon)
              else
                for (var i = 0; i < members.length; i++) ...[
                  StaggerIn(
                    index: i + 1,
                    lazy: i > 6,
                    onceId: 'committee-${members[i].id}',
                    child: _MemberRow(member: members[i]),
                  ),
                  if (i < members.length - 1) const _Rail(),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Editorial screen header — the home-tab pattern: accent overline, then the
/// title large. [Eyebrow] and [ScriptTitle] branch script themselves, so the
/// Urdu locale is never tracked, case-mapped or set in the Latin face.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StaggerIn(
          onceId: 'committee-eyebrow',
          child: Eyebrow(
            text: l10n.moreCommittee,
            color: AGQColors.accentOn(AGQColors.bg),
          ),
        ),
        const SizedBox(height: AGQSpacing.md),
        StaggerIn(
          index: 1,
          onceId: 'committee-title',
          child: ScriptTitle(
            text: l10n.moreCommittee,
            latinStyle: AGQTypography.h1,
            align: TextAlign.start,
          ),
        ),
      ],
    );
  }
}

/// Hairline divider, inset to the text edge so the avatar column reads as
/// one unbroken rail.
class _Rail extends StatelessWidget {
  const _Rail();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsetsDirectional.only(start: AGQSpacing.huge),
      height: 1,
      color: AGQColors.hairline,
    );
  }
}

/// One member: avatar, name and designation, then the call action when a
/// number was published. The row itself is not tappable — only the action is.
class _MemberRow extends ConsumerWidget {
  const _MemberRow({required this.member});

  final CommitteeMember member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = contentLanguageOf(context);
    final name = member.name.text(language) ?? '';
    final designation = member.designation.text(language);
    final phone = member.phoneE164;

    return Container(
      constraints: const BoxConstraints(minHeight: AGQSpacing.rowTwoLine),
      padding: const EdgeInsetsDirectional.symmetric(vertical: AGQSpacing.sm),
      child: Row(
        children: [
          _Avatar(name: name, photoUrl: member.photoUrl),
          const SizedBox(width: AGQSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScriptBody(
                  text: name,
                  latinStyle: AGQTypography.body,
                  color: AGQColors.fg,
                  align: TextAlign.start,
                ),
                if (designation != null) ...[
                  const SizedBox(height: AGQSpacing.xxs),
                  ScriptBody(
                    text: designation,
                    compact: true,
                    color: AGQColors.fgTertiary,
                    align: TextAlign.start,
                  ),
                ],
              ],
            ),
          ),
          if (phone != null) ...[
            const SizedBox(width: AGQSpacing.sm),
            _CallAction(
              phoneE164: phone,
              semanticLabel: '${l10n.adminCommitteeCall} · $name',
              failedMessage: l10n.adminCommitteeCallFailed,
            ),
          ],
        ],
      ),
    );
  }
}

/// Circular 48dp plate: the photograph when one was published, otherwise a
/// monogram. Silver is the roster's one metallic touch — the mark of office,
/// echoing the Alam.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.photoUrl});

  final String name;
  final String? photoUrl;

  /// First letter of the first two words, grapheme-aware so an Urdu name
  /// never splits a surrogate pair.
  String get _initials => name
      .split(' ')
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => p.characters.first)
      .join()
      .toUpperCase();

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    final monogram = Text(
      _initials,
      style: AGQTypography.h3.copyWith(color: AGQColors.silver),
    );
    return Container(
      width: AGQSpacing.xxxl,
      height: AGQSpacing.xxxl,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AGQColors.surface4,
        shape: BoxShape.circle,
        border: Border.all(color: AGQColors.hairline),
      ),
      // Decorative — the full name sits beside it and is what gets announced.
      child: ExcludeSemantics(
        child: url == null
            ? monogram
            : Image.network(
                url,
                fit: BoxFit.cover,
                width: AGQSpacing.xxxl,
                height: AGQSpacing.xxxl,
                // FR-181: decode at the rendered size, never the upload size.
                cacheWidth:
                    (AGQSpacing.xxxl * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                errorBuilder: (_, _, _) => monogram,
              ),
      ),
    );
  }
}

/// The 48dp call target. Icon-only, so the semantic label is mandatory.
class _CallAction extends StatelessWidget {
  const _CallAction({
    required this.phoneE164,
    required this.semanticLabel,
    required this.failedMessage,
  });

  final String phoneE164;
  final String semanticLabel;
  final String failedMessage;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      haptic: true,
      semanticLabel: semanticLabel,
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        final ok = await CommitteeLinks.call(phoneE164);
        if (ok) return;
        messenger
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              backgroundColor: AGQColors.surface4,
              elevation: 0,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AGQRadii.card),
                side: const BorderSide(color: AGQColors.hairline),
              ),
              content: ScriptBody(text: failedMessage, color: AGQColors.fg),
            ),
          );
      },
      child: SizedBox(
        width: AGQSpacing.xxxl,
        height: AGQSpacing.xxxl,
        child: Center(
          child: Icon(Icons.call_outlined, color: AGQColors.fgSecondary),
        ),
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    Widget bar(double width) => Container(
      width: width,
      height: AGQSpacing.md,
      decoration: BoxDecoration(
        color: AGQColors.surface3,
        borderRadius: BorderRadius.circular(AGQRadii.badge),
      ),
    );
    return Container(
      constraints: const BoxConstraints(minHeight: AGQSpacing.rowTwoLine),
      padding: const EdgeInsetsDirectional.symmetric(vertical: AGQSpacing.sm),
      child: Row(
        children: [
          Container(
            width: AGQSpacing.xxxl,
            height: AGQSpacing.xxxl,
            decoration: const BoxDecoration(
              color: AGQColors.surface3,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AGQSpacing.lg),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bar(AGQSpacing.huge * 2),
              const SizedBox(height: AGQSpacing.sm),
              bar(AGQSpacing.huge),
            ],
          ),
        ],
      ),
    );
  }
}

/// An inline panel above the list: the offline chip and the error state share
/// one shape, because both say the same kind of thing about the same list.
class _Notice extends StatelessWidget {
  const _Notice({required this.message, this.onRetry, this.retryLabel});

  final String message;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    final retry = onRetry;
    final label = retryLabel;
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
          if (retry != null && label != null) ...[
            const SizedBox(height: AGQSpacing.sm),
            PressableScale(
              onTap: retry,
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
            Icons.groups_outlined,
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
