import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/consent_repository.dart';
import '../data/privacy_failure.dart';
import '../domain/consent_purpose.dart';
import 'privacy_message.dart';

/// `CNS` — the DPDP consent experience (docs/12-PRIVACY-COMPLIANCE.md §3–§5).
///
/// Two modes, one screen, because they must show the *same* five notices —
/// the text is hashed as evidence, so a second copy of it anywhere is a
/// second version of what the member agreed to:
///
///  * **Initial** ([onCompleted] non-null) — the step straight after
///    registration. Five unticked checkboxes, none pre-ticked, none bundled.
///    Continuing writes all five decisions, including the refusals.
///  * **Preferences** ([onCompleted] null) — reopened from Settings.
///    Withdrawal is one tap on the same row that granted it (DPDP s.6(4),
///    `AC-SET-2`), with no confirmation, no retention offer, no dark pattern.
///
/// The two blocking purposes are never rendered as a switch that does
/// nothing. They carry a `Required` badge, say plainly why, and route to
/// account deletion — which is what withdrawing them actually means.
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key, this.onCompleted, this.onDeleteAccount});

  /// Non-null puts the screen in initial mode and is called once every
  /// decision has been recorded.
  final VoidCallback? onCompleted;

  /// Opens account deletion. Supplied by Settings; null in the
  /// post-registration flow, where the sheet simply explains and stops.
  final VoidCallback? onDeleteAccount;

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  /// Initial mode only. Starts empty — a consent screen may never arrive
  /// pre-ticked, whatever is already stored (docs/12 §4).
  final _ticked = <ConsentPurpose>{};

  /// Preferences mode: the last value we successfully wrote, shown until the
  /// register stream catches up. Cleared on failure, so a failed toggle
  /// visibly returns to what the server still holds.
  final _written = <ConsentPurpose, bool>{};
  final _busy = <ConsentPurpose>{};

  bool _saving = false;
  bool _missingRequired = false;

  bool get _initial => widget.onCompleted != null;

  /// The locale the notice is being **displayed** in — evidence, not a
  /// preference (docs/04 §7). Falls back to the resolved locale when the
  /// member has never opened the language chooser.
  String get _localeTag {
    final chosen = ref.read(localeControllerProvider);
    if (chosen != null) return chosen.name;
    final locale = Localizations.localeOf(context);
    if (locale.languageCode != 'ur') return AppLanguage.en.name;
    return locale.scriptCode == 'Latn'
        ? AppLanguage.urLatn.name
        : AppLanguage.ur.name;
  }

  void _fail(PrivacyFailure failure, String fallback) {
    final l10n = AppLocalizations.of(context);
    showPrivacyMessage(
      context,
      privacyFailureMessage(l10n, failure, fallback: fallback),
    );
  }

  /// Preferences mode: one tap, written immediately.
  Future<void> _toggle(ConsentPurpose purpose, bool granted) async {
    final l10n = AppLocalizations.of(context);
    final locale = _localeTag;
    setState(() {
      _written[purpose] = granted;
      _busy.add(purpose);
    });
    try {
      await ref
          .read(consentRepositoryProvider)
          .record(
            purpose: purpose,
            granted: granted,
            locale: locale,
            noticeText: purpose.evidenceText(l10n),
          );
      if (!mounted) return;
      setState(() => _busy.remove(purpose));
    } on PrivacyException catch (error) {
      if (!mounted) return;
      setState(() {
        _written.remove(purpose); // the row snaps back to the stored truth
        _busy.remove(purpose);
      });
      _fail(error.failure, l10n.consentSaveFailed);
    }
  }

  /// Initial mode: every purpose is recorded, refusals included. A refusal
  /// carries the same notice hash as a grant, so we can show what the member
  /// was reading when they declined.
  Future<void> _saveAll() async {
    final l10n = AppLocalizations.of(context);
    final locale = _localeTag;
    final required = ConsentPurpose.values.where((p) => !p.withdrawable);
    if (!required.every(_ticked.contains)) {
      setState(() => _missingRequired = true);
      return;
    }
    setState(() {
      _saving = true;
      _missingRequired = false;
    });
    final repository = ref.read(consentRepositoryProvider);
    try {
      for (final purpose in ConsentPurpose.values) {
        await repository.record(
          purpose: purpose,
          granted: _ticked.contains(purpose),
          locale: locale,
          noticeText: purpose.evidenceText(l10n),
        );
      }
      if (!mounted) return;
      setState(() => _saving = false);
      showPrivacyMessage(context, l10n.consentSaved);
      widget.onCompleted?.call();
    } on PrivacyException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _fail(error.failure, l10n.consentSaveFailed);
    }
  }

  /// Tapping a blocking purpose. Calm, and it names the way out.
  void _explainRequired() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: AGQInsets.cardHero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScriptTitle(
                text: l10n.consentWithdrawTitle,
                latinStyle: AGQTypography.h3,
                align: TextAlign.start,
              ),
              const SizedBox(height: AGQSpacing.md),
              ScriptBody(
                text: l10n.consentWithdrawBody,
                latinStyle: AGQTypography.bodySm.copyWith(height: 1.7),
              ),
              if (widget.onDeleteAccount != null) ...[
                const SizedBox(height: AGQSpacing.xl),
                AgqButton.secondary(
                  label: l10n.consentWithdrawAction,
                  onTap: () {
                    Navigator.of(sheet).pop();
                    widget.onDeleteAccount!.call();
                  },
                ),
              ],
              const SizedBox(height: AGQSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Initial mode deliberately does not read the register: this is a fresh
    // act of consent, and a stream error there would block registration for
    // a reason the member cannot act on.
    final register = _initial ? null : ref.watch(consentStateProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SceneBand(
        kind: BackdropKind.skyline,
        opacity: 0.35,
        child: SafeArea(
          bottom: false,
          child: AbsorbPointer(
            absorbing: _saving,
            child: ListView(
              key: const PageStorageKey('consent-list'),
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
                    text: l10n.consentTitle,
                    latinStyle: AGQTypography.h1,
                    align: TextAlign.start,
                  ),
                ),
                const SizedBox(height: AGQSpacing.lg),
                StaggerIn(
                  index: 2,
                  child: ScriptBody(
                    text: l10n.consentIntro,
                    latinStyle: AGQTypography.body.copyWith(height: 1.7),
                  ),
                ),
                const SizedBox(height: AGQSpacing.xl),
                ..._cards(l10n, register),
                if (_initial) ...[
                  const SizedBox(height: AGQSpacing.xl),
                  if (_missingRequired) ...[
                    ScriptBody(
                      text: l10n.consentRequiredMissing,
                      latinStyle: AGQTypography.caption,
                      color: AGQColors.errorFg,
                    ),
                    const SizedBox(height: AGQSpacing.md),
                  ],
                  if (_saving)
                    const _SavingBar()
                  else
                    AgqButton.primary(
                      label: l10n.consentContinueAction,
                      onTap: _saveAll,
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _cards(
    AppLocalizations l10n,
    AsyncValue<Map<String, ConsentRecord>>? register,
  ) {
    // The register failing to load must not hide the notices — the member can
    // still read what each purpose means. Only the state line is unknown.
    final failed = register?.hasError ?? false;
    final loading = register?.isLoading ?? false;
    final records = register?.value ?? const <String, ConsentRecord>{};

    final cards = <Widget>[
      if (failed) ...[
        _RegisterErrorCard(
          message: l10n.consentLoadFailed,
          retryLabel: l10n.actionRetry,
          onRetry: () => ref.invalidate(consentStateProvider),
        ),
        const SizedBox(height: AGQSpacing.lg),
      ],
    ];

    for (var i = 0; i < ConsentPurpose.values.length; i++) {
      final purpose = ConsentPurpose.values[i];
      final stored = records[purpose.id];
      final granted = _initial
          ? _ticked.contains(purpose)
          : (_written[purpose] ?? stored?.granted ?? false);

      cards.add(
        StaggerIn(
          // Header takes 0–1 and the prelude 2–3; rows follow.
          index: 4 + i,
          onceId: 'consent-${purpose.id}',
          child: _PurposeCard(
            title: purpose.title(l10n),
            notice: purpose.notice(l10n),
            badge: purpose.withdrawable
                ? l10n.consentOptionalLabel
                : l10n.consentRequiredLabel,
            requiredNote: purpose.withdrawable
                ? null
                : l10n.consentRequiredNote,
            state: _stateLine(l10n, purpose, stored, granted, loading, failed),
            granted: granted,
            busy: _busy.contains(purpose),
            control: !purpose.withdrawable && !_initial
                ? _PurposeControl.locked
                : (_initial
                      ? _PurposeControl.checkbox
                      : _PurposeControl.toggle),
            onChanged: (value) {
              if (_initial) {
                setState(() {
                  if (value) {
                    _ticked.add(purpose);
                    _missingRequired = false;
                  } else {
                    _ticked.remove(purpose);
                  }
                });
                return;
              }
              _toggle(purpose, value);
            },
            onLockedTap: _explainRequired,
          ),
        ),
      );
      if (i < ConsentPurpose.values.length - 1) {
        cards.add(const SizedBox(height: AGQSpacing.md));
      }
    }
    return cards;
  }

  /// Null in initial mode: nothing has been decided yet, so a state line
  /// would be asserting something untrue.
  String? _stateLine(
    AppLocalizations l10n,
    ConsentPurpose purpose,
    ConsentRecord? stored,
    bool granted,
    bool loading,
    bool failed,
  ) {
    if (_initial || failed) return null;
    if (loading && stored == null) return null;
    if (!granted) return l10n.consentNotAgreed;
    final at = stored?.at;
    if (at == null) return null;
    return l10n.consentAgreedOn(_isoDate(at));
  }
}

/// A calendar date with no locale data behind it.
///
/// `intl`s DateFormat needs `initializeDateFormatting` for `ur`, and CLDR has
/// no `ur_Latn` at all (docs/16 §E). An ISO date is unambiguous in every
/// locale and needs neither — and on a consent record, unambiguous is the
/// whole point.
String _isoDate(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}

enum _PurposeControl { checkbox, toggle, locked }

class _PurposeCard extends StatelessWidget {
  const _PurposeCard({
    required this.title,
    required this.notice,
    required this.badge,
    required this.requiredNote,
    required this.state,
    required this.granted,
    required this.busy,
    required this.control,
    required this.onChanged,
    required this.onLockedTap,
  });

  final String title;
  final String notice;
  final String badge;
  final String? requiredNote;
  final String? state;
  final bool granted;
  final bool busy;
  final _PurposeControl control;
  final ValueChanged<bool> onChanged;
  final VoidCallback onLockedTap;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      padding: AGQInsets.card,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow(
                  text: badge,
                  color: control == _PurposeControl.locked
                      ? AGQColors.fgTertiary
                      : AGQColors.accentOn(AGQColors.surface2),
                ),
                const SizedBox(height: AGQSpacing.sm),
                ScriptTitle(
                  text: title,
                  latinStyle: AGQTypography.h3,
                  align: TextAlign.start,
                ),
                const SizedBox(height: AGQSpacing.sm),
                ScriptBody(
                  text: notice,
                  latinStyle: AGQTypography.bodySm.copyWith(height: 1.65),
                ),
                if (requiredNote != null) ...[
                  const SizedBox(height: AGQSpacing.md),
                  ScriptBody(
                    text: requiredNote!,
                    latinStyle: AGQTypography.caption,
                    color: AGQColors.fgTertiary,
                  ),
                ],
                if (state != null) ...[
                  const SizedBox(height: AGQSpacing.md),
                  ScriptBody(
                    text: state!,
                    latinStyle: AGQTypography.caption,
                    color: AGQColors.fgTertiary,
                    compact: true,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AGQSpacing.md),
          _control(),
        ],
      ),
    );

    // One semantic node per purpose: the notice and its control are a single
    // thing to a screen reader, and reading the whole notice before the
    // toggle is exactly what a consent screen should announce.
    return MergeSemantics(
      child: control == _PurposeControl.locked
          ? PressableScale(
              onTap: onLockedTap,
              semanticLabel: title,
              child: body,
            )
          : body,
    );
  }

  Widget _control() {
    switch (control) {
      case _PurposeControl.locked:
        return SizedBox(
          width: AGQSpacing.tapTarget,
          height: AGQSpacing.tapTarget,
          child: const Icon(
            Icons.lock_outline,
            size: 20,
            color: AGQColors.fgTertiary,
          ),
        );
      case _PurposeControl.checkbox:
        return PressableScale(
          onTap: () => onChanged(!granted),
          semanticLabel: title,
          semanticToggled: granted,
          child: SizedBox(
            width: AGQSpacing.tapTarget,
            height: AGQSpacing.tapTarget,
            child: Icon(
              granted ? Icons.check_box : Icons.check_box_outline_blank,
              size: 24,
              color: granted ? AGQColors.red400 : AGQColors.fgTertiary,
            ),
          ),
        );
      case _PurposeControl.toggle:
        return Switch(
          value: granted,
          onChanged: busy ? null : onChanged,
          // Themed here rather than by ColorScheme: crimson is the brand, and
          // an M3 default switch would draw the seed colour instead.
          thumbColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AGQColors.fg
                : AGQColors.fgTertiary,
          ),
          trackColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AGQColors.red600
                : AGQColors.surface4,
          ),
          trackOutlineColor: WidgetStateProperty.all(AGQColors.hairlineStrong),
        );
    }
  }
}

/// The register could not be read. The notices stay visible above it; only
/// the current state is unknown, and the card says exactly that.
class _RegisterErrorCard extends StatelessWidget {
  const _RegisterErrorCard({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AGQInsets.card,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScriptBody(text: message, latinStyle: AGQTypography.bodySm),
          const SizedBox(height: AGQSpacing.md),
          AgqButton.secondary(label: retryLabel, onTap: onRetry),
        ],
      ),
    );
  }
}

/// The submit button while the five decisions are being written: the control
/// stays in place and the form stays visible — never a full-screen spinner
/// over what the member just decided.
class _SavingBar extends StatelessWidget {
  const _SavingBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 54),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AGQRadii.button),
        border: Border.all(color: AGQColors.hairlineStrong),
      ),
      child: const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AGQColors.fgTertiary,
        ),
      ),
    );
  }
}
