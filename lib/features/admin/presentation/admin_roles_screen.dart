import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/bidi.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/admin_repository.dart';
import '../data/admin_roles_repository.dart';
import 'admin_widgets.dart';
import 'editor_kit.dart';

/// `ADL` — admin roles (`docs/02-SPECIFICATION.md` §6.13, `docs/05-SECURITY.md`
/// §10, `docs/14-ADMIN-GUIDE.md` §9).
///
/// **The highest-privilege action in the product.** Three things follow from
/// that, and they are the whole design of this screen:
///
///  1. **The count comes first.** Invariant I1 refuses any change leaving
///     fewer than two admins, so the live count and the floor are stated at
///     the top — *before* an admin holds a button for three seconds only to be
///     refused. `docs/14 §9` asks the committee to keep three, and the screen
///     says so while there are fewer.
///  2. **Every invariant is a sentence, never a raw error.** I1, I2/I3 and I5
///     are each surfaced as an explanation on the row and again on the record,
///     with the fix named. `02 §6.13` is explicit that the min-two refusal is
///     an explanatory panel and not a red error.
///  3. **No single tap can change anybody.** A row opens the person's full
///     record (FR-353); the change itself is a three-second hold on that
///     screen (FR-274).
///
/// The `admin` gate on the route is presentation only. The boundary is
/// `firestore.rules` plus `requireAdmin()` inside `setAdminRole`, which
/// re-checks the caller and re-counts the admins inside a transaction.
class AdminRolesScreen extends ConsumerStatefulWidget {
  const AdminRolesScreen({super.key});

  @override
  ConsumerState<AdminRolesScreen> createState() => _AdminRolesScreenState();
}

class _AdminRolesScreenState extends ConsumerState<AdminRolesScreen> {
  /// How long the field rests before a search is issued. Not a motion value —
  /// `AGQDur` deliberately carries nothing of this kind — but a network one:
  /// short enough to feel immediate on a name being typed, long enough that a
  /// six-letter name costs one query rather than six.
  static const _debounceDelay = Duration(milliseconds: 400);

  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(_debounceDelay, () {
      if (!mounted) return;
      setState(() => _query = value.trim());
    });
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final roster = ref.watch(adminRosterProvider);

    return AdminScaffold(
      title: l10n.adminRolesTitle,
      headerId: 'admin-roles',
      subtitle: l10n.adminRolesIntro,
      children: roster.when(
        loading: () => const [AdminSkeletonRows(count: 4)],
        error: (error, _) => [
          AdminStatePanel(
            icon: Icons.cloud_off_outlined,
            message: error is AdminRolesUnavailable
                ? l10n.adminBackendUnavailable
                : l10n.adminRolesLoadError,
            detail: error is AdminRolesUnavailable ? null : '$error',
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(adminRosterProvider),
          ),
        ],
        data: (data) => _body(context, l10n, data),
      ),
    );
  }

  List<Widget> _body(
    BuildContext context,
    AppLocalizations l10n,
    AdminRoster roster,
  ) {
    return [
      AdminFadeIn(
        onceId: 'admin-roles-count',
        child: _AdminCount(count: roster.count),
      ),
      const SizedBox(height: AGQSpacing.lg),
      // Invariant I1, stated before anything can trip it.
      AdminNotice(
        icon: Icons.shield_outlined,
        message: l10n.adminRolesFloorNotice,
        emphasis: true,
      ),
      if (roster.belowRecommended) ...[
        const SizedBox(height: AGQSpacing.md),
        AdminNotice(
          icon: Icons.groups_outlined,
          message: l10n.adminRolesKeepThree,
        ),
      ],
      if (roster.fromCache) ...[
        const SizedBox(height: AGQSpacing.md),
        AdminNotice(
          icon: Icons.cloud_off_outlined,
          message: l10n.adminOfflineNotice,
          emphasis: true,
        ),
      ],

      const SizedBox(height: AGQSpacing.section),
      Eyebrow(text: l10n.adminRolesCurrentTitle),
      const SizedBox(height: AGQSpacing.lg),
      for (final admin in roster.admins)
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
          child: AdminFadeIn(
            onceId: 'admin-roles-${admin.uid}',
            child: _MemberRow(
              member: admin,
              isAdmin: true,
              onTap: () => _open(context, admin, promote: false),
            ),
          ),
        ),

      const SizedBox(height: AGQSpacing.section),
      Eyebrow(text: l10n.adminRolesSearchTitle),
      const SizedBox(height: AGQSpacing.lg),
      EditorField(
        label: l10n.adminRolesSearchHint,
        helper: l10n.adminRolesSearchHelp,
        // No forced direction: a member record holds one name in the script it
        // was typed in, and an email is a technical run either way. Forcing
        // LTR here would fight an Urdu name; forcing RTL would fight an
        // address.
        child: EditorTextField(
          controller: _controller,
          onChanged: _onQueryChanged,
          maxLength: 120,
        ),
      ),
      if (_query.isNotEmpty) ...[
        _ClearAction(label: l10n.actionClear, onTap: _clear),
        const SizedBox(height: AGQSpacing.lg),
      ],
      ..._results(context, l10n, roster),
    ];
  }

  List<Widget> _results(
    BuildContext context,
    AppLocalizations l10n,
    AdminRoster roster,
  ) {
    if (_query.length < AdminRolesRepository.minQueryLength) {
      return [
        AdminStatePanel(
          icon: Icons.search,
          message: l10n.adminRolesSearchPrompt,
        ),
      ];
    }

    return ref
        .watch(memberSearchProvider(_query))
        .when(
          loading: () => const [AdminSkeletonRows(count: 3)],
          error: (error, _) => [
            AdminStatePanel(
              icon: Icons.cloud_off_outlined,
              message: error is AdminRolesUnavailable
                  ? l10n.adminBackendUnavailable
                  : l10n.adminRolesSearchError,
              detail: error is AdminRolesUnavailable ? null : '$error',
              actionLabel: l10n.actionRetry,
              onAction: () => ref.invalidate(memberSearchProvider(_query)),
            ),
          ],
          data: (results) => results.isEmpty
              ? [
                  AdminStatePanel(
                    icon: Icons.person_search_outlined,
                    message: l10n.adminRolesSearchEmpty,
                  ),
                ]
              : [
                  for (final member in results)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        bottom: AGQSpacing.md,
                      ),
                      child: _MemberRow(
                        member: member,
                        isAdmin: roster.uids.contains(member.uid),
                        onTap: () => _open(
                          context,
                          member,
                          promote: !roster.uids.contains(member.uid),
                        ),
                      ),
                    ),
                ],
        );
  }

  /// Always opens the record, whatever the row says. A row that refuses to
  /// open is a dead end; a record that explains why the change is unavailable
  /// is an answer.
  void _open(
    BuildContext context,
    AdminRoleMember member, {
    required bool promote,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminRoleChangeScreen(member: member, promote: promote),
      ),
    );
  }
}

/// The live count, given the weight of a headline because invariant I1 is the
/// one fact that decides whether the controls below will work at all.
class _AdminCount extends StatelessWidget {
  const _AdminCount({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AdminPanel(
      padding: AGQInsets.cardHero,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow(text: l10n.adminRolesCountLabel),
                const SizedBox(height: AGQSpacing.sm),
                ScriptTitle(
                  text: l10n.adminRolesTitle,
                  latinStyle: AGQTypography.h2,
                  align: TextAlign.start,
                ),
              ],
            ),
          ),
          const SizedBox(width: AGQSpacing.lg),
          // Tabular figures, LTR-isolated: a count is a technical run and an
          // Urdu paragraph must not reorder it (`06 §9.4` rule 4).
          Text(
            AgqBidi.isolate('$count'),
            style: AGQTypography.numeralHero.copyWith(
              color: count < 2 ? AGQColors.red300 : AGQColors.fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// One person, in the roster or in the search results. The pill is the whole
/// point of the row: it says, before anything is tapped, whether this person
/// can be made an admin at all.
class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.member,
    required this.isAdmin,
    required this.onTap,
  });

  final AdminRoleMember member;
  final bool isAdmin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final showEmail = member.email.isNotEmpty && member.email != member.label;

    return AdminPanel(
      padding: AGQInsets.cardCompact,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(
                      // Never truncated: a name may arrive in Nastaliq, which
                      // must not be ellipsised (`06 §9.4`). It wraps instead.
                      child: ScriptBody(
                        text: member.label,
                        color: AGQColors.fg,
                        align: TextAlign.start,
                      ),
                    ),
                    if (member.isSelf) ...[
                      const SizedBox(width: AGQSpacing.sm),
                      ScriptBody(
                        text: l10n.adminRolesYou,
                        compact: true,
                        color: AGQColors.fgTertiary,
                      ),
                    ],
                  ],
                ),
                if (showEmail) ...[
                  const SizedBox(height: AGQSpacing.xxs),
                  // An address is a technical run; isolated so an RTL
                  // paragraph cannot reorder it.
                  Text(
                    AgqBidi.isolate(member.email),
                    style: AGQTypography.caption.copyWith(
                      color: AGQColors.fgTertiary,
                    ),
                  ),
                ],
                const SizedBox(height: AGQSpacing.sm),
                _StandingPill(member: member, isAdmin: isAdmin),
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

class _StandingPill extends StatelessWidget {
  const _StandingPill({required this.member, required this.isAdmin});

  final AdminRoleMember member;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (member.deceased) {
      return EditorStatusPill(label: l10n.adminRolesDeceased);
    }
    if (isAdmin) {
      return EditorStatusPill(label: l10n.adminRolesAlreadyAdmin, live: true);
    }
    return EditorStatusPill(
      label: switch (member.standing) {
        MemberStanding.approved => l10n.adminMemberApproved,
        MemberStanding.rejected => l10n.adminMemberRejected,
        // `pending` and an unreadable status are the same thing to this
        // screen: not approved, so not promotable (invariant I5).
        _ => l10n.adminApplicationsWaiting,
      },
    );
  }
}

/// Empties the search field. A footnote to the field above it, so not the
/// full-width [AgqButton.secondary] — but routed through [PressableScale],
/// which enforces the 48 dp target a bare `TextButton` would undercut.
class _ClearAction extends StatelessWidget {
  const _ClearAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: PressableScale(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AGQSpacing.sm,
            vertical: AGQSpacing.md,
          ),
          child: ScriptBody(
            text: label,
            compact: true,
            color: AGQColors.fgSecondary,
          ),
        ),
      ),
    );
  }
}

/// FR-353 — the full record, then a three-second hold. Never a single tap, and
/// never a dialog with a red button (FR-274).
///
/// Both directions live on one screen because the *reading* is identical: the
/// committee is deciding about a person either way, and the only difference is
/// which invariants apply and what the hold says.
class AdminRoleChangeScreen extends ConsumerStatefulWidget {
  const AdminRoleChangeScreen({
    super.key,
    required this.member,
    required this.promote,
  });

  /// Carries the two facts the dossier does not: the membership standing that
  /// invariant I5 turns on, and whether this is the signed-in admin.
  final AdminRoleMember member;

  final bool promote;

  @override
  ConsumerState<AdminRoleChangeScreen> createState() =>
      _AdminRoleChangeScreenState();
}

class _AdminRoleChangeScreenState extends ConsumerState<AdminRoleChangeScreen> {
  bool _done = false;
  bool _sending = false;
  AdminRoleException? _failure;

  Future<void> _apply() async {
    final repo = ref.read(adminRolesRepositoryProvider);
    if (repo == null) {
      setState(
        () => _failure = const AdminRoleException(AdminRoleError.unreachable),
      );
      return;
    }
    setState(() {
      _sending = true;
      _failure = null;
    });
    try {
      await repo.setAdmin(uid: widget.member.uid, admin: widget.promote);
      // The roster stream drops or gains the row on its own — the `roles`
      // document leaves or enters the `admin == true` query. The dossier is a
      // one-shot read and has to be told.
      ref.invalidate(applicantDossierProvider(widget.member.uid));
      if (!mounted) return;
      setState(() {
        _sending = false;
        _done = true;
      });
    } on AdminRoleException catch (error) {
      // Nothing was applied — `setAdminRole` refuses inside a transaction,
      // before any claim or mirror is written. The controls come back enabled
      // and the refusal is named.
      if (!mounted) return;
      setState(() {
        _sending = false;
        _failure = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dossier = ref.watch(applicantDossierProvider(widget.member.uid));
    final roster = ref.watch(adminRosterProvider).value;

    return AdminScaffold(
      title: widget.promote
          ? l10n.adminRolesPromoteTitle
          : l10n.adminRolesDemoteTitle,
      headerId: 'admin-role-change',
      children: _done
          ? [
              AdminStatePanel(
                icon: widget.promote
                    ? Icons.verified_user_outlined
                    : Icons.lock_outline,
                message: widget.promote
                    ? l10n.adminRolesPromoted
                    : l10n.adminRolesDemoted,
                actionLabel: l10n.adminRolesBack,
                onAction: () => Navigator.of(context).pop(),
              ),
            ]
          : dossier.when(
              loading: () => const [AdminSkeletonRows(count: 4)],
              error: (error, _) => [
                AdminStatePanel(
                  icon: Icons.cloud_off_outlined,
                  message: error is AdminBackendUnavailable
                      ? l10n.adminBackendUnavailable
                      : l10n.adminRecordLoadError,
                  actionLabel: l10n.actionRetry,
                  onAction: () => ref.invalidate(
                    applicantDossierProvider(widget.member.uid),
                  ),
                ),
              ],
              data: (record) => record == null
                  // The member record is gone — deleted from another device
                  // while this screen was open. Said plainly, with a way out,
                  // rather than left as a screen of empty fields.
                  ? [
                      AdminStatePanel(
                        icon: Icons.help_outline,
                        message: l10n.adminRecordLoadError,
                        actionLabel: l10n.adminRolesBack,
                        onAction: () => Navigator.of(context).pop(),
                      ),
                    ]
                  : _record(l10n, record, roster),
            ),
    );
  }

  List<Widget> _record(
    AppLocalizations l10n,
    ApplicantDossier record,
    AdminRoster? roster,
  ) {
    final name = record.displayName.isNotEmpty
        ? record.displayName
        : widget.member.label;
    final age = record.approximateAge;

    return [
      AdminNotice(
        icon: Icons.menu_book_outlined,
        message: l10n.adminRolesReadFirst,
        emphasis: true,
      ),
      const SizedBox(height: AGQSpacing.lg),
      AdminPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminFieldRow(label: l10n.fieldFullName, value: name),
            if (widget.member.email.isNotEmpty)
              AdminFieldRow(
                label: l10n.fieldEmail,
                value: widget.member.email,
                technical: true,
              ),
            if (record.phoneE164.isNotEmpty)
              AdminFieldRow(
                label: l10n.fieldPhone,
                value: record.phoneE164,
                technical: true,
                hint: record.phoneRaw.isEmpty ? null : record.phoneRaw,
              ),
            if (record.address.isNotEmpty)
              AdminFieldRow(label: l10n.fieldAddress, value: record.address),
            if (record.yearOfBirth != null)
              AdminFieldRow(
                label: l10n.fieldYearOfBirth,
                value: '${record.yearOfBirth}',
                technical: true,
                hint: age == null ? null : l10n.adminAgeApprox(age),
              ),
          ],
        ),
      ),
      const SizedBox(height: AGQSpacing.lg),
      // What this change actually does, in the words `docs/14 §2` and §9 use
      // with the committee — including the ten seconds the portal takes to
      // appear, which is the `refreshTime` heartbeat, not a guess.
      AdminNotice(
        icon: widget.promote
            ? Icons.admin_panel_settings_outlined
            : Icons.no_accounts_outlined,
        message: widget.promote
            ? l10n.adminRolesPromoteExplains
            : l10n.adminRolesDemoteExplains,
        emphasis: true,
      ),
      const SizedBox(height: AGQSpacing.section),
      ..._controls(l10n, record, roster),
    ];
  }

  List<Widget> _controls(
    AppLocalizations l10n,
    ApplicantDossier record,
    AdminRoster? roster,
  ) {
    final member = widget.member;
    // Either read having come from the cache means this screen never reached
    // the server, and `02 §6.1` disables every admin write control in that
    // state. A roster that has not arrived is the same answer for a different
    // reason: the admin count cannot be trusted yet, so the I1 message below
    // would be a guess.
    final offline = roster == null || roster.fromCache || record.fromCache;

    // Every one of these is a server-side invariant. Stating the applicable
    // one here — and disabling the hold — turns a refusal after three seconds
    // of pressure into an explanation before it. The order is the order the
    // committee needs: the reasons that will never change first, the ones that
    // clear by themselves last.
    final String? blocker;
    if (member.isSelf) {
      blocker = l10n.adminRolesSelfNotice; // I2 / I3
    } else if (widget.promote && member.deceased) {
      blocker = l10n.adminRolesDeceasedNotice; // FR-255
    } else if (widget.promote && member.standing != MemberStanding.approved) {
      blocker = l10n.adminRolesNotApprovedNotice; // I5
    } else if (offline) {
      blocker = l10n.adminDecisionOffline; // 02 §6.1
    } else if (!widget.promote && !roster.canRemoveAnAdmin) {
      blocker = l10n.adminRolesLastTwoNotice; // I1
    } else {
      blocker = null;
    }

    final failure = _failure;
    return [
      if (blocker != null)
        AdminNotice(icon: Icons.info_outline, message: blocker, emphasis: true)
      else
        AdminNotice(
          icon: Icons.touch_app_outlined,
          message: l10n.adminHoldExplain,
        ),
      if (failure != null) ...[
        const SizedBox(height: AGQSpacing.md),
        AdminNotice(
          icon: Icons.error_outline,
          message: _failureMessage(l10n, failure),
          emphasis: true,
        ),
      ],
      const SizedBox(height: AGQSpacing.lg),
      AdminHoldToConfirm(
        label: widget.promote
            ? l10n.adminRolesHoldToPromote
            : l10n.adminRolesHoldToDemote,
        // Crimson seals the grant, exactly as it seals an approval. A removal
        // stays neutral: `06 §5` reserves red for the brand, never for the
        // unhappy outcome.
        primary: widget.promote,
        enabled: blocker == null && !_sending,
        onConfirmed: _apply,
      ),
      if (_sending) ...[
        const SizedBox(height: AGQSpacing.md),
        const LinearProgressIndicator(
          minHeight: 2,
          color: AGQColors.red500,
          backgroundColor: AGQColors.hairline,
        ),
      ],
    ];
  }

  /// The callable is the authority; this only turns its answer into a sentence
  /// the committee can act on. The raw status code travels with the fallback,
  /// because that is what gets quoted to the developer.
  String _failureMessage(AppLocalizations l10n, AdminRoleException e) =>
      switch (e.error) {
        AdminRoleError.minTwoAdmins => l10n.adminRolesErrMinTwo,
        AdminRoleError.selfChange => l10n.adminRolesSelfNotice,
        AdminRoleError.targetNotApproved => l10n.adminRolesErrNotApproved,
        AdminRoleError.notAdmin => l10n.adminErrorNotAdmin,
        AdminRoleError.signInRequired => l10n.adminErrorSignInRequired,
        AdminRoleError.unreachable => l10n.adminErrorUnreachable,
        AdminRoleError.unknown => l10n.adminRolesErrGeneric(
          e.code ?? 'internal',
        ),
      };
}
