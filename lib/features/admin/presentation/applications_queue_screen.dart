import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/motion/pressable_scale.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/admin_repository.dart';
import 'admin_widgets.dart';

/// `ADA` — the membership applications queue (`docs/02-SPECIFICATION.md` §6.3,
/// `docs/14-ADMIN-GUIDE.md` §4).
///
/// This is the single most consequential screen in the product: until a human
/// on the committee acts here, a new member sees only the Noha library and the
/// Gallery. Everything about it is therefore built for a tired office-holder
/// on a small phone — oldest first, real names, one tap to the full record,
/// and no decision that a thumb can make by accident.
class ApplicationsQueueScreen extends ConsumerWidget {
  const ApplicationsQueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final queue = ref.watch(pendingApplicationsProvider);

    return AdminScaffold(
      title: l10n.adminApplicationsTitle,
      headerId: 'admin-applications',
      subtitle: l10n.adminQueueOldestFirst,
      children: queue.when(
        loading: () => const [AdminSkeletonRows()],
        error: (error, _) => [
          AdminStatePanel(
            icon: Icons.cloud_off_outlined,
            message: error is AdminBackendUnavailable
                ? l10n.adminBackendUnavailable
                : l10n.adminQueueLoadError,
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(pendingApplicationsProvider),
          ),
        ],
        data: (page) => _rows(context, ref, l10n, page),
      ),
    );
  }

  List<Widget> _rows(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    PendingQueue page,
  ) {
    if (page.items.isEmpty) {
      return [
        // An empty queue is the GOOD state — the committee is up to date. It
        // reads as a settled screen, not as a failure.
        AdminStatePanel(
          icon: Icons.done_all,
          message: l10n.adminApplicationsEmpty,
        ),
      ];
    }

    final limit = ref.watch(pendingQueueLimitProvider);
    return [
      if (page.fromCache) ...[
        AdminNotice(
          icon: Icons.cloud_off_outlined,
          message: l10n.adminDecisionOffline,
        ),
        const SizedBox(height: AGQSpacing.lg),
      ],
      for (var i = 0; i < page.items.length; i++)
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
          child: AdminFadeIn(
            onceId: 'admin-application-${page.items[i].uid}',
            child: _ApplicationRow(application: page.items[i]),
          ),
        ),
      if (page.items.length >= limit) ...[
        const SizedBox(height: AGQSpacing.md),
        AgqButton.secondary(
          label: l10n.adminShowMore,
          onTap: () => ref.read(pendingQueueLimitProvider.notifier).showMore(),
        ),
      ],
    ];
  }
}

/// One waiting applicant: who, and how long they have been waiting. Nothing
/// else — the decision belongs on the record, never on a list row.
class _ApplicationRow extends StatelessWidget {
  const _ApplicationRow({required this.application});

  final PendingApplication application;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A record with no name is still a person waiting; the uid keeps the row
    // tappable rather than leaving a blank line nobody dares open.
    final name = application.displayName.isEmpty
        ? application.uid
        : application.displayName;
    final waited = appliedLabel(l10n, application.submittedAt);

    return AdminPanel(
      padding: AGQInsets.cardCompact,
      // No semanticLabel: `PressableScale` sets it only when the child carries
      // no text of its own, and this row is the name and the waiting time.
      // Adding one here would make a screen reader say both twice.
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              ApplicationDetailScreen(uid: application.uid, fallbackName: name),
        ),
      ),
      child: Row(
        children: [
          const _ApplicantPlate(),
          const SizedBox(width: AGQSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Never truncated: a name may arrive in Nastaliq, which must
                // not be ellipsised (`06 §9.4`). It wraps instead, and the
                // row grows.
                ScriptBody(
                  text: name,
                  color: AGQColors.fg,
                  align: TextAlign.start,
                ),
                const SizedBox(height: AGQSpacing.xxs),
                ScriptBody(
                  text: waited,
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

/// A neutral glyph plate, not initials: an applicant is not an office-holder,
/// and silver is reserved for the Alam and the wordmark (`06 §4`).
class _ApplicantPlate extends StatelessWidget {
  const _ApplicantPlate();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: AGQSpacing.xxxl,
        height: AGQSpacing.xxxl,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AGQColors.surface4,
          shape: BoxShape.circle,
          border: Border.all(color: AGQColors.hairline),
        ),
        child: const Icon(
          Icons.person_outline,
          size: 20,
          color: AGQColors.fgTertiary,
        ),
      ),
    );
  }
}

/// How long this person has been waiting, in whole days.
///
/// Derived from the device clock, which on a budget Android is frequently
/// wrong (`04 §1`) — which is exactly why it is expressed in days rather than
/// hours, and why the exact submitted date is shown on the record.
String appliedLabel(AppLocalizations l10n, DateTime? submittedAt) {
  if (submittedAt == null) return l10n.adminAppliedDateUnknown;
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day)
      .difference(
        DateTime(submittedAt.year, submittedAt.month, submittedAt.day),
      )
      .inDays;
  if (days <= 0) return l10n.adminAppliedToday;
  if (days == 1) return l10n.adminAppliedYesterday;
  return l10n.adminAppliedDaysAgo(days);
}

/// `ADA` detail — the full record the committee reads before deciding.
///
/// `docs/14 §4.3` is explicit that the admin checks the name, the phone, the
/// address and the age, and telephones the applicant when in doubt. So this
/// screen leads with that instruction and shows the record plainly; the
/// decision controls sit at the bottom, after the reading.
class ApplicationDetailScreen extends ConsumerStatefulWidget {
  const ApplicationDetailScreen({
    super.key,
    required this.uid,
    required this.fallbackName,
  });

  final String uid;

  /// Shown while the record loads, so the screen is never anonymous.
  final String fallbackName;

  @override
  ConsumerState<ApplicationDetailScreen> createState() =>
      _ApplicationDetailScreenState();
}

class _ApplicationDetailScreenState
    extends ConsumerState<ApplicationDetailScreen> {
  /// Null until a decision lands: true approved, false rejected.
  bool? _outcome;
  bool _sending = false;
  AdminDecisionException? _failure;

  Future<void> _decide({required bool approve, String? remarks}) async {
    final repo = ref.read(adminRepositoryProvider);
    if (repo == null) {
      setState(
        () => _failure = const AdminDecisionException(
          AdminDecisionError.unreachable,
        ),
      );
      return;
    }
    setState(() {
      _sending = true;
      _failure = null;
    });
    try {
      await repo.decide(uid: widget.uid, approve: approve, remarks: remarks);
      // The queue stream drops the row on its own — the document leaves the
      // `status == pending` query. The aggregate count is a one-shot read and
      // has to be told.
      ref.invalidate(pendingApplicationsCountProvider);
      ref.invalidate(applicantDossierProvider(widget.uid));
      if (!mounted) return;
      setState(() {
        _sending = false;
        _outcome = approve;
      });
    } on AdminDecisionException catch (error) {
      // Nothing was applied — `decideApplication` writes atomically or not at
      // all. The controls come back enabled and the failure is named.
      if (!mounted) return;
      setState(() {
        _sending = false;
        _failure = error;
      });
    }
  }

  Future<void> _openRejectSheet() async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      // The keyboard must not cover the field the admin is writing in.
      isScrollControlled: true,
      builder: (_) => const _RejectReasonSheet(),
    );
    if (reason == null || !mounted) return;
    await _decide(approve: false, remarks: reason);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dossier = ref.watch(applicantDossierProvider(widget.uid));

    return AdminScaffold(
      title: l10n.adminApplicantTitle,
      headerId: 'admin-applicant',
      children: _outcome != null
          ? _decided(l10n, _outcome!)
          : dossier.when(
              loading: () => const [AdminSkeletonRows(count: 4)],
              error: (error, _) => [
                AdminStatePanel(
                  icon: Icons.cloud_off_outlined,
                  message: error is AdminBackendUnavailable
                      ? l10n.adminBackendUnavailable
                      : l10n.adminRecordLoadError,
                  actionLabel: l10n.actionRetry,
                  onAction: () =>
                      ref.invalidate(applicantDossierProvider(widget.uid)),
                ),
              ],
              data: (record) => record == null
                  ? [
                      AdminStatePanel(
                        icon: Icons.help_outline,
                        message: l10n.adminErrorNoApplication,
                        actionLabel: l10n.adminBackToApplications,
                        onAction: () => Navigator.of(context).pop(),
                      ),
                    ]
                  : _record(l10n, record),
            ),
    );
  }

  List<Widget> _decided(AppLocalizations l10n, bool approved) => [
    AdminStatePanel(
      icon: approved ? Icons.verified_outlined : Icons.mark_email_read_outlined,
      message: approved ? l10n.adminApproved : l10n.adminRejectedRecorded,
      actionLabel: l10n.adminBackToApplications,
      onAction: () => Navigator.of(context).pop(),
    ),
  ];

  List<Widget> _record(AppLocalizations l10n, ApplicantDossier record) {
    final age = record.approximateAge;
    final name = record.displayName.isEmpty
        ? widget.fallbackName
        : record.displayName;

    return [
      // The single most important sentence on the screen (`14 §4.3`): the app
      // verifies nobody, the committee does.
      AdminNotice(
        icon: Icons.call_outlined,
        message: l10n.adminCheckBeforeDeciding,
        emphasis: true,
      ),
      const SizedBox(height: AGQSpacing.lg),
      AdminPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminFieldRow(label: l10n.fieldFullName, value: name),
            if (record.email.isNotEmpty)
              AdminFieldRow(
                label: l10n.fieldEmail,
                value: record.email,
                technical: true,
              ),
            if (record.phoneE164.isNotEmpty)
              AdminFieldRow(
                label: l10n.fieldPhone,
                value: record.phoneE164,
                technical: true,
                // What they typed, kept beside the dialable form — a typo is
                // visible in the raw entry and invisible in the canonical one.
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
            AdminFieldRow(
              label: l10n.settingsLanguage,
              value: _languageLabel(l10n, record.localePref),
            ),
            AdminFieldRow(
              label: l10n.adminFieldAppliedOn,
              value: _exactDate(record.submittedAt, l10n),
              technical: record.submittedAt != null,
            ),
          ],
        ),
      ),
      // A repeat application: `14 §4.3` says read the earlier reason first.
      if (record.remarks.isNotEmpty) ...[
        const SizedBox(height: AGQSpacing.lg),
        AdminPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(text: l10n.adminPreviousRemarks),
              const SizedBox(height: AGQSpacing.sm),
              ScriptBody(
                text: record.remarks,
                color: AGQColors.fgSecondary,
                align: TextAlign.start,
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: AGQSpacing.section),
      ..._decisionBlock(l10n, record),
    ];
  }

  List<Widget> _decisionBlock(AppLocalizations l10n, ApplicantDossier record) {
    // Invariant I4 (`05 §10`) and the offline rule (`02 §6.1`) are the two
    // reasons a decision may not be taken from this screen. Both are stated
    // before the controls, not after a refused call.
    final blocked = record.isSelf || record.fromCache;
    final canDecide = !blocked && !_sending;
    final failure = _failure;

    return [
      if (record.isSelf)
        AdminNotice(
          icon: Icons.person_off_outlined,
          message: l10n.adminErrorSelfDecision,
        )
      else if (record.fromCache)
        AdminNotice(
          icon: Icons.cloud_off_outlined,
          message: l10n.adminDecisionOffline,
        )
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
        label: l10n.adminHoldToApprove,
        primary: true,
        enabled: canDecide,
        onConfirmed: () => _decide(approve: true),
      ),
      const SizedBox(height: AGQSpacing.md),
      _RejectAction(
        label: l10n.adminActionReject,
        onTap: canDecide ? _openRejectSheet : null,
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
  /// the committee can act on. The raw status code travels with the fallback
  /// so a support conversation has something to trace (`02 §6.3`).
  String _failureMessage(AppLocalizations l10n, AdminDecisionException e) =>
      switch (e.error) {
        AdminDecisionError.selfDecision => l10n.adminErrorSelfDecision,
        AdminDecisionError.notAdmin => l10n.adminErrorNotAdmin,
        AdminDecisionError.noApplication => l10n.adminErrorNoApplication,
        AdminDecisionError.reasonRequired => l10n.adminRejectReasonTooShort,
        AdminDecisionError.signInRequired => l10n.adminErrorSignInRequired,
        AdminDecisionError.unreachable => l10n.adminErrorUnreachable,
        // `internal` is the callable protocol's own name for an unclassified
        // server fault — a diagnostic identifier, not prose, so it is not
        // translated any more than `permission-denied` would be.
        AdminDecisionError.unknown => l10n.adminErrorGeneric(
          e.code ?? 'internal',
        ),
      };

  /// The applicant chose the language their decision email arrives in
  /// (`04 §5.locale`), so the admin sees it in that language, in its own
  /// script.
  String _languageLabel(AppLocalizations l10n, String localePref) =>
      switch (localePref) {
        'ur' => l10n.languageUrdu,
        'urLatn' => l10n.languageRomanUrdu,
        _ => l10n.languageEnglish,
      };

  /// ISO-style, ASCII digits, LTR-isolated by the caller. An admin table is a
  /// working surface: an unambiguous date beats a prettily localised one, and
  /// it sidesteps the missing CLDR data for `ur_Latn` (`16 §E`).
  String _exactDate(DateTime? at, AppLocalizations l10n) {
    if (at == null) return l10n.adminAppliedDateUnknown;
    String two(int v) => v < 10 ? '0$v' : '$v';
    return '${at.year}-${two(at.month)}-${two(at.day)}';
  }
}

/// The reject affordance: a ghost button that can be genuinely disabled.
///
/// [AgqButton.secondary] takes a non-null callback and has no disabled state,
/// and `02 §6.1` requires every admin write control to be *disabled* — visibly
/// present, inert — while offline. Adding that to the shared button would
/// change a component the whole app uses, so the one screen that needs it
/// carries the variant, matching the shared anatomy exactly.
class _RejectAction extends StatelessWidget {
  const _RejectAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final surface = Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 54),
      alignment: Alignment.center,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.lg,
        vertical: AGQSpacing.md,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AGQRadii.button),
        border: Border.all(
          color: enabled ? AGQColors.hairlineStrong : AGQColors.hairline,
        ),
      ),
      child: ScriptBody(
        text: label,
        compact: true,
        latinStyle: AGQTypography.h3,
        color: enabled ? AGQColors.fgSecondary : AGQColors.fgQuaternary,
        align: TextAlign.center,
      ),
    );
    if (!enabled) {
      return Semantics(
        button: true,
        enabled: false,
        label: label,
        child: surface,
      );
    }
    return Semantics(
      button: true,
      label: label,
      child: PressableScale(onTap: onTap!, child: surface),
    );
  }
}

/// Where a rejection is written — `docs/14 §4.5`.
///
/// The applicant reads these words verbatim, on their status screen and in
/// their email, beside a Re-apply button. That fact sits above the field while
/// the admin types, not in a dialog they dismissed a minute ago, because it is
/// the only thing that turns a refusal into something a person can act on.
class _RejectReasonSheet extends StatefulWidget {
  const _RejectReasonSheet();

  @override
  State<_RejectReasonSheet> createState() => _RejectReasonSheetState();
}

class _RejectReasonSheetState extends State<_RejectReasonSheet> {
  /// `14 §4.5`: at least ten characters, at most five hundred. The callable
  /// refuses an empty reason outright (`rejection_needs_reason`); the floor
  /// here is the committee rule, not the server one.
  static const _minLength = 10;
  static const _maxLength = 500;

  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final length = _controller.text.trim().length;
    final ready = length >= _minLength;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: AGQInsets.card,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ScriptTitle(
                  text: l10n.adminRejectReasonTitle,
                  latinStyle: AGQTypography.h2,
                  align: TextAlign.start,
                ),
                const SizedBox(height: AGQSpacing.lg),
                AdminNotice(
                  icon: Icons.record_voice_over_outlined,
                  message: l10n.adminRejectReasonNotice,
                  emphasis: true,
                ),
                const SizedBox(height: AGQSpacing.lg),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: _maxLength,
                  textCapitalization: TextCapitalization.sentences,
                  keyboardType: TextInputType.multiline,
                  style: AGQTypography.body.copyWith(color: AGQColors.fg),
                  decoration: InputDecoration(
                    labelText: l10n.adminRejectReasonLabel,
                    labelStyle: AGQTypography.bodySm.copyWith(
                      color: AGQColors.fgTertiary,
                    ),
                    counterStyle: AGQTypography.caption.copyWith(
                      color: AGQColors.fgTertiary,
                    ),
                    filled: true,
                    fillColor: AGQColors.surface2,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AGQRadii.chip),
                      borderSide: const BorderSide(color: AGQColors.hairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AGQRadii.chip),
                      borderSide: const BorderSide(color: AGQColors.red400),
                    ),
                  ),
                ),
                if (!ready) ...[
                  const SizedBox(height: AGQSpacing.sm),
                  ScriptBody(
                    text: l10n.adminRejectReasonTooShort,
                    compact: true,
                    latinStyle: AGQTypography.caption,
                    color: AGQColors.fgTertiary,
                    align: TextAlign.start,
                  ),
                ],
                const SizedBox(height: AGQSpacing.lg),
                AdminHoldToConfirm(
                  label: l10n.adminHoldToSend,
                  enabled: ready,
                  onConfirmed: () =>
                      Navigator.of(context).pop(_controller.text),
                ),
                const SizedBox(height: AGQSpacing.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
