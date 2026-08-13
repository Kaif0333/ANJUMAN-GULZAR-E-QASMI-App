import '../../../core/env/flavor.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../ui/ui.dart';

/// `CMT` — the Committee roster: who serves the Anjuman, each with a direct
/// line. The call and chat actions are placeholders until the committee
/// supplies real contact details; they gain their intents with that data.
class CommitteeScreen extends StatelessWidget {
  /// Creates the committee roster screen.
  const CommitteeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final members = _seedMembers();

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
          child: members.isEmpty
              ? _EmptyState(message: l10n.emptyContentSoon)
              : ListView.separated(
                  key: const PageStorageKey('committee-list'),
                  padding: AGQInsets.screen.add(
                    EdgeInsetsDirectional.only(
                      top: AGQSpacing.xl + kToolbarHeight,
                      bottom:
                          MediaQuery.paddingOf(context).bottom +
                          AGQSpacing.bottomClearance,
                    ),
                  ),
                  itemCount: members.length + 1, // index 0 is the header
                  separatorBuilder: (_, i) => i == 0
                      ? const SizedBox(height: AGQSpacing.lg)
                      : Container(
                          // Hairline divider, inset to the text edge so the
                          // avatar column reads as one unbroken rail.
                          margin: const EdgeInsetsDirectional.only(
                            start: AGQSpacing.huge,
                          ),
                          height: 1,
                          color: AGQColors.hairline,
                        ),
                  itemBuilder: (context, i) => i == 0
                      ? const _Header()
                      : StaggerIn(
                          index: i,
                          lazy: i > 6,
                          onceId: 'committee-$i',
                          child: _MemberRow(member: members[i - 1]),
                        ),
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

/// One member: avatar, name and designation, then the two contact actions.
/// The row itself is not tappable — only the actions are (mockup anatomy).
class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member});

  final _Member member;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: AGQSpacing.rowTwoLine),
      padding: const EdgeInsetsDirectional.symmetric(vertical: AGQSpacing.sm),
      child: Row(
        children: [
          _Avatar(initials: member.initials),
          const SizedBox(width: AGQSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: AGQTypography.body.copyWith(color: AGQColors.fg),
                ),
                const SizedBox(height: AGQSpacing.xxs),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.designation,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: AGQTypography.caption.copyWith(
                          color: AGQColors.fgTertiary,
                        ),
                      ),
                    ),
                    // Dev seed rows carry the visible sample marker; Eyebrow
                    // keeps the tag unsevered in the Urdu locale (نمونہ).
                    if (member.sample) ...[
                      const SizedBox(width: AGQSpacing.sm),
                      Eyebrow(text: l10n.sampleTag),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AGQSpacing.sm),
          _ActionIcon(
            icon: Icons.call_outlined,
            semanticLabel: '${l10n.fieldPhone} · ${member.name}',
          ),
          _ActionIcon(
            icon: Icons.chat_outlined,
            semanticLabel: '${_chatWord(l10n)} · ${member.name}',
          ),
        ],
      ),
    );
  }
}

/// Circular 48dp monogram plate. Silver is the roster's one metallic touch —
/// the mark of office, echoing the Alam.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AGQSpacing.xxxl,
      height: AGQSpacing.xxxl,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AGQColors.surface4,
        shape: BoxShape.circle,
        border: Border.all(color: AGQColors.hairline),
      ),
      // Decorative — the full name sits beside it and is what gets announced.
      child: ExcludeSemantics(
        child: Text(
          initials,
          style: AGQTypography.h3.copyWith(color: AGQColors.silver),
        ),
      ),
    );
  }
}

/// A 48dp icon-only touch target. No-op until real contact details land;
/// icon-only, so the semantic label is mandatory (a11y rule).
class _ActionIcon extends StatelessWidget {
  const _ActionIcon({required this.icon, required this.semanticLabel});

  final IconData icon;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: () {}, // wired when the committee supplies numbers (Phase 1 data)
      semanticLabel: semanticLabel,
      child: SizedBox(
        width: AGQSpacing.xxxl,
        height: AGQSpacing.xxxl,
        child: Center(child: Icon(icon, color: AGQColors.fgTertiary)),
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
              Icons.groups_outlined,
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

/// A committee member as the UI consumes it, so the backend swap is a
/// data-source change, not a screen change (the seed_nohas.dart pattern).
class _Member {
  const _Member({
    required this.name,
    required this.designation,
    this.sample = false,
  });

  final String name;
  final String designation;

  /// True only for dev seed rows — renders the visible
  /// [AppLocalizations.sampleTag] marker beside the designation.
  final bool sample;

  /// First letter of the first two words ("Sample Member 1" → "SM"), grapheme
  /// -aware so a future Urdu name never splits a surrogate pair.
  String get initials => name
      .split(' ')
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => p.characters.first)
      .join()
      .toUpperCase();
}

/// The WhatsApp brand word exactly as the active locale writes it, extracted
/// from [AppLocalizations.fieldPhone] — "Phone (WhatsApp)" / «فون (واٹس ایپ)»
/// — so the chat action needs no new ARB key while the actions are still
/// placeholders. A dedicated label ships with the real contact wiring.
String _chatWord(AppLocalizations l10n) {
  final source = l10n.fieldPhone;
  final open = source.indexOf('(');
  final close = source.indexOf(')');
  return (open >= 0 && close > open)
      ? source.substring(open + 1, close)
      : source;
}

/// PRODUCTION SEED IS EMPTY — deliberately. Committee members are real
/// people; names and designations come from the committee itself and are
/// never invented (contract §7). Until admins enter them the screen shows
/// its designed empty state. The dev flavour carries five clearly-marked
/// sample rows so the roster anatomy is testable.
List<_Member> _seedMembers() {
  if (Env.flavor != Flavor.dev) return const [];
  return const [
    _Member(name: 'Sample Member 1', designation: 'President', sample: true),
    _Member(
      name: 'Sample Member 2',
      designation: 'General Secretary',
      sample: true,
    ),
    _Member(name: 'Sample Member 3', designation: 'Treasurer', sample: true),
    _Member(
      name: 'Sample Member 4',
      designation: 'Event Coordinator',
      sample: true,
    ),
    _Member(
      name: 'Sample Member 5',
      designation: 'Media Incharge',
      sample: true,
    ),
  ];
}
