import '../../../core/l10n/bidi.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../core/l10n/app_language.dart';
import '../../../ui/ui.dart';
import '../data/admin_models.dart';
import '../data/localized_draft.dart';

/// Input controls for the three content editors.
///
/// The read-only furniture — scaffold, panel, notice, hold-to-confirm, the
/// designed states — lives in `admin_widgets.dart` and is shared with the
/// applications side of the portal. Only the things an admin *types into* are
/// here, so the two halves of the portal cannot drift apart visually.
///
/// The portal's motion register is FR-270: fade only, no translate, no
/// spring, no ambient layer. Nothing below animates position.

/// One labelled block in a form: overline, control, and — where the control
/// has a consequence — the sentence that says what that consequence is.
class EditorField extends StatelessWidget {
  const EditorField({
    super.key,
    required this.label,
    required this.child,
    this.helper,
    this.error,
  });

  final String label;
  final Widget child;
  final String? helper;

  /// Shown instead of [helper] once the field is wrong. Errors are honest and
  /// name the fix (§0.2), never a bare "invalid".
  final String? error;

  @override
  Widget build(BuildContext context) {
    final message = error ?? helper;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(text: label),
          const SizedBox(height: AGQSpacing.sm),
          child,
          if (message != null) ...[
            const SizedBox(height: AGQSpacing.sm),
            ScriptBody(
              text: message,
              compact: true,
              latinStyle: AGQTypography.caption,
              color: error != null ? AGQColors.errorFg : AGQColors.fgTertiary,
              align: TextAlign.start,
            ),
          ],
        ],
      ),
    );
  }
}

/// One text input, house style.
///
/// **Never a fixed height.** A value set in Nastaliq needs whatever vertical
/// space its line height asks for; a bounded box clips the descenders and the
/// contract forbids it outright (§6).
class EditorTextField extends StatelessWidget {
  const EditorTextField({
    super.key,
    required this.controller,
    this.hintText,
    this.multiline = false,
    this.digitsOnly = false,
    this.direction,
    this.style,
    this.onChanged,
    this.enabled = true,
    this.maxLength,
  });

  final TextEditingController controller;
  final String? hintText;
  final bool multiline;
  final bool digitsOnly;

  /// Forced per snippet, not per app: an Urdu field is RTL inside an English
  /// UI, and a Roman Urdu field is LTR inside an Urdu one (`04 §2`).
  final TextDirection? direction;

  final TextStyle? style;
  final ValueChanged<String>? onChanged;
  final bool enabled;

  /// A hard stop in the editor rather than a refusal at save time — the admin
  /// finds out while typing, not after composing 4000 characters (FR-318 sets
  /// the same rule for the noha body).
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final limit = maxLength;
    final field = TextField(
      controller: controller,
      enabled: enabled,
      onChanged: onChanged,
      maxLines: multiline ? null : 1,
      minLines: multiline ? 3 : 1,
      keyboardType: digitsOnly
          ? TextInputType.number
          : (multiline ? TextInputType.multiline : TextInputType.text),
      textCapitalization: digitsOnly
          ? TextCapitalization.none
          : TextCapitalization.sentences,
      inputFormatters: [
        if (digitsOnly) FilteringTextInputFormatter.digitsOnly,
        if (limit != null) LengthLimitingTextInputFormatter(limit),
      ],
      textDirection: direction,
      textAlign: TextAlign.start,
      style: (style ?? AGQTypography.body).copyWith(color: AGQColors.fg),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: AGQTypography.bodySm.copyWith(color: AGQColors.fgQuaternary),
        filled: true,
        fillColor: AGQColors.surface2,
        // The counter would sit under the field in the Material default
        // position, which fights the Nastaliq line box. It is drawn by
        // [TrilingualField] instead, beside the locale tabs.
        counterText: '',
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AGQSpacing.lg,
          vertical: AGQSpacing.md,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AGQRadii.chip),
          borderSide: const BorderSide(color: AGQColors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AGQRadii.chip),
          borderSide: const BorderSide(color: AGQColors.red400),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AGQRadii.chip),
          borderSide: const BorderSide(color: AGQColors.hairlineFaint),
        ),
      ),
    );
    final dir = direction;
    return dir == null
        ? field
        : Directionality(textDirection: dir, child: field);
  }
}

/// **The trilingual field group — FR-272, the portal's central component.**
///
/// Three tabs, `English · اردو · Roman Urdu`, each holding the same field,
/// with a completeness pip per tab. One control, three locales, so a title is
/// never quietly published in one script only without the admin seeing it.
///
/// Three details that are the whole point:
///  * the Urdu tab is **RTL and set in Nastaliq**, in an unbounded box;
///  * the Roman tab is **forced LTR** — Flutter would otherwise inherit RTL
///    from the `ur` language code (`16 §E`);
///  * English is required (FR-272). Urdu and Roman may be left empty, and the
///    helper says plainly what a member reading that language will then see:
///    the English text, through the fallback chain in `04 §2`.
class TrilingualField extends StatefulWidget {
  const TrilingualField({
    super.key,
    required this.label,
    required this.draft,
    required this.maxChars,
    required this.onChanged,
    this.multiline = false,
    this.optional = false,
    this.enabled = true,
    this.error,
  });

  final String label;
  final LocalizedDraft draft;

  /// The per-locale cap, owned by `04 §6/§7` and enforced in the editor.
  final int maxChars;

  /// Fires on every keystroke so the pips, the counter and the save button
  /// stay truthful.
  final VoidCallback onChanged;

  final bool multiline;

  /// Optional fields skip the "English is required" helper.
  final bool optional;

  final bool enabled;
  final String? error;

  @override
  State<TrilingualField> createState() => _TrilingualFieldState();
}

class _TrilingualFieldState extends State<TrilingualField> {
  late final Map<AdminLocale, TextEditingController> _controllers = {
    for (final locale in AdminLocale.values)
      locale: TextEditingController(text: widget.draft[locale]),
  };

  AdminLocale _selected = AdminLocale.en;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _onChanged(String value) {
    widget.draft.set(_selected, value);
    widget.onChanged();
    setState(() {}); // pips and counter
  }

  String _localeName(AppLocalizations l10n, AdminLocale locale) =>
      switch (locale) {
        AdminLocale.en => l10n.languageEnglish,
        AdminLocale.ur => l10n.languageUrdu,
        AdminLocale.urLatn => l10n.languageRomanUrdu,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final typography = AGQTokens.of(context).typography;
    final controller = _controllers[_selected]!;
    final used = controller.text.trim().length;

    return EditorField(
      label: widget.label,
      error: widget.error,
      helper: widget.optional
          ? null
          : (widget.draft.has(AdminLocale.en)
                ? l10n.adminFallbackNotice
                : l10n.adminEnglishRequired),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: AGQSpacing.sm,
                  runSpacing: AGQSpacing.sm,
                  children: [
                    for (final locale in AdminLocale.values)
                      _LocaleTab(
                        label: _localeName(l10n, locale),
                        filled: widget.draft.has(locale),
                        selected: locale == _selected,
                        onTap: () => setState(() => _selected = locale),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AGQSpacing.sm),
              // A count is a technical run: isolated so an Urdu paragraph
              // cannot reorder it, tabular so it does not jitter.
              Text(
                AgqBidi.isolate('$used/${widget.maxChars}'),
                style: AGQTypography.numeralOrnament.copyWith(
                  color: used >= widget.maxChars
                      ? AGQColors.errorFg
                      : AGQColors.fgQuaternary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AGQSpacing.md),
          EditorTextField(
            // Keyed by locale so switching tabs rebuilds the field with the
            // right direction and face instead of animating between them.
            key: ValueKey('${widget.label}-${_selected.key}'),
            controller: controller,
            enabled: widget.enabled,
            multiline: widget.multiline,
            maxLength: widget.maxChars,
            direction: _selected.isRtl ? TextDirection.rtl : TextDirection.ltr,
            style: _selected.isRtl ? typography.urBody : null,
            onChanged: _onChanged,
          ),
        ],
      ),
    );
  }
}

/// One locale tab with its completeness pip (FR-272).
class _LocaleTab extends StatelessWidget {
  const _LocaleTab({
    required this.label,
    required this.filled,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: AGQDur.quick,
        curve: AGQCurve.standard,
        alignment: Alignment.center,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AGQSpacing.md,
          vertical: AGQSpacing.md,
        ),
        decoration: BoxDecoration(
          color: selected ? AGQColors.surface4 : AGQColors.transparent,
          borderRadius: BorderRadius.circular(AGQRadii.chip),
          border: Border.all(
            color: selected ? AGQColors.hairlineEmphasis : AGQColors.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? AGQColors.red500 : AGQColors.transparent,
                // The design system carries no `#2A2A2A` token for the hollow
                // pip; the 20 % hairline reads identically on this ground.
                border: filled
                    ? null
                    : Border.all(color: AGQColors.hairlineEmphasis),
              ),
            ),
            const SizedBox(width: AGQSpacing.sm),
            // Flexible, not fixed: at 200 % text scale on a 360 dp phone the
            // longest label is wider than the tab, and the label must wrap
            // rather than overflow. Verified by the 200 % layout test.
            Flexible(
              child: ScriptBody(
                text: label,
                compact: true,
                color: selected ? AGQColors.fg : AGQColors.fgTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small set of alternatives, all visible. Never a dropdown: an admin
/// choosing a status must be able to see what the other statuses are.
class EditorChoiceRow<T> extends StatelessWidget {
  const EditorChoiceRow({
    super.key,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.enabled = true,
  });

  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Wrap(
          spacing: AGQSpacing.sm,
          runSpacing: AGQSpacing.sm,
          children: [
            for (final option in options)
              _LocaleTab(
                label: labelOf(option),
                filled: option == selected,
                selected: option == selected,
                onTap: () => onSelected(option),
              ),
          ],
        ),
      ),
    );
  }
}

/// Disables a control that must not be reachable — an admin write while the
/// device is offline (FR-279), or a second tap while the first is in flight.
///
/// **Optimistic admin writes are deliberately not offered.** A queued
/// approval or a queued publish that silently applies hours later is worse
/// than a control that says not now.
class EditorGate extends StatelessWidget {
  const EditorGate({super.key, required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: enabled ? 1 : 0.4,
    child: IgnorePointer(ignoring: !enabled, child: child),
  );
}

/// A switch with the consequence of flipping it spelled out beside it.
class EditorSwitchRow extends StatelessWidget {
  const EditorSwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ScriptBody(
            text: label,
            color: AGQColors.fgSecondary,
            align: TextAlign.start,
          ),
        ),
        const SizedBox(width: AGQSpacing.lg),
        Switch(
          value: value,
          onChanged: enabled ? onChanged : null,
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
          trackOutlineColor: const WidgetStatePropertyAll(AGQColors.hairline),
        ),
      ],
    );
  }
}

/// The one thing an admin scanning a list needs to know about a row: whether
/// members can see it. Deliberately not crimson for the unhappy states — red
/// is the brand, not the alarm (`06 §5`), and a draft is not an error.
class EditorStatusPill extends StatelessWidget {
  const EditorStatusPill({super.key, required this.label, this.live = false});

  final String label;

  /// True only for `published`.
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.sm,
        vertical: AGQSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: live ? AGQColors.redA08 : AGQColors.surface4,
        borderRadius: BorderRadius.circular(AGQRadii.badge),
        border: Border.all(color: live ? AGQColors.redA19 : AGQColors.hairline),
      ),
      child: ScriptBody(
        text: label,
        compact: true,
        color: live ? AGQColors.red300 : AGQColors.fgTertiary,
      ),
    );
  }
}

/// Guards a half-typed entry against a stray back gesture. A committee member
/// who has just typed a majlis description on a phone and loses it to an
/// accidental swipe does not type it again — they give up on the app.
Future<bool> confirmDiscard(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final discard = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AGQColors.surface5,
      surfaceTintColor: AGQColors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AGQRadii.cardLg),
        side: const BorderSide(color: AGQColors.hairline),
      ),
      title: ScriptBody(
        text: l10n.adminUnsavedTitle,
        latinStyle: AGQTypography.h3,
        color: AGQColors.fg,
        align: TextAlign.start,
      ),
      content: ScriptBody(
        text: l10n.adminUnsavedBody,
        color: AGQColors.fgSecondary,
        align: TextAlign.start,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: ScriptBody(
            text: l10n.adminKeepEditing,
            compact: true,
            color: AGQColors.fgSecondary,
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: ScriptBody(
            text: l10n.adminDiscard,
            compact: true,
            color: AGQColors.red300,
          ),
        ),
      ],
    ),
  );
  return discard ?? false;
}

// ── shared labels ──────────────────────────────────────────────────────────

/// The locale the admin is working in, as the data layer names it. Read from
/// the app's own language setting rather than `Localizations.localeOf`,
/// because Roman Urdu and Urdu share a language code (`16 §E`).
AdminLocale adminLocaleOf(AppLanguage? language) => switch (language) {
  AppLanguage.ur => AdminLocale.ur,
  AppLanguage.urLatn => AdminLocale.urLatn,
  _ => AdminLocale.en,
};

String majlisStatusLabel(AppLocalizations l10n, MajlisStatus status) =>
    switch (status) {
      MajlisStatus.draft => l10n.adminStatusDraft,
      MajlisStatus.published => l10n.adminStatusPublished,
      MajlisStatus.cancelled => l10n.adminStatusCancelled,
    };

String announcementStatusLabel(
  AppLocalizations l10n,
  AnnouncementStatus status,
) => switch (status) {
  AnnouncementStatus.draft => l10n.adminStatusDraft,
  AnnouncementStatus.published => l10n.adminStatusPublished,
  AnnouncementStatus.archived => l10n.adminStatusArchived,
};

String committeeStatusLabel(AppLocalizations l10n, CommitteeStatus status) =>
    status == CommitteeStatus.published
    ? l10n.adminStatusPublished
    : l10n.adminStatusDraft;

String priorityLabel(AppLocalizations l10n, int priority) => switch (priority) {
  2 => l10n.adminPriorityUrgent,
  1 => l10n.adminPriorityImportant,
  _ => l10n.adminPriorityNormal,
};

/// The Islamic months, in the script of the current locale. Proper nouns:
/// transliterated, never translated (contract §7).
String hijriMonthName(AppLocalizations l10n, int month) => switch (month) {
  1 => l10n.hijriMonth1,
  2 => l10n.hijriMonth2,
  3 => l10n.hijriMonth3,
  4 => l10n.hijriMonth4,
  5 => l10n.hijriMonth5,
  6 => l10n.hijriMonth6,
  7 => l10n.hijriMonth7,
  8 => l10n.hijriMonth8,
  9 => l10n.hijriMonth9,
  10 => l10n.hijriMonth10,
  11 => l10n.hijriMonth11,
  _ => l10n.hijriMonth12,
};

/// A write failure in words an admin can act on. Never silent, never a bare
/// code alone — but the code is always carried, because that is what gets
/// quoted to the developer (§2.7).
String adminFailureMessage(AppLocalizations l10n, AdminFailure failure) =>
    switch (failure.kind) {
      AdminFailureKind.permissionDenied => l10n.adminSaveRefused,
      AdminFailureKind.offline => l10n.adminSaveOffline,
      AdminFailureKind.notSignedIn => l10n.adminNotSignedIn,
      AdminFailureKind.invalidDraft => l10n.adminFixFields,
      AdminFailureKind.backendUnavailable => l10n.adminBackendUnavailable,
      AdminFailureKind.unknown => l10n.adminSaveFailed(failure.code ?? '?'),
    };

/// Why a list could not be loaded. "No backend at all" and "this query
/// failed" are different problems with different fixes, so they never share a
/// sentence.
String adminListErrorMessage(AppLocalizations l10n, Object error) =>
    error is AdminFailure && error.kind == AdminFailureKind.backendUnavailable
    ? l10n.adminBackendUnavailable
    : l10n.adminLoadFailed;

/// The technical detail under that sentence — shown verbatim, because it is
/// what an admin reads out to the developer.
String? adminListErrorDetail(Object error) =>
    error is AdminFailure ? error.code : '$error';

/// A confirmation or a failure, as a floating message.
///
/// The two dwell times below are how long a message stays on screen, not
/// motion durations — `AGQDur` deliberately carries nothing that long, and a
/// failure an admin must be able to read and quote to the developer earns
/// twice the dwell of a success.
void editorMessage(
  BuildContext context,
  String message, {
  bool failed = false,
}) {
  const successDwell = Duration(seconds: 4);
  const failureDwell = Duration(seconds: 8);
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: failed ? AGQColors.errorBg : AGQColors.surface4,
        duration: failed ? failureDwell : successDwell,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AGQRadii.chip),
          side: BorderSide(
            color: failed ? AGQColors.errorBorder : AGQColors.hairline,
          ),
        ),
        content: ScriptBody(
          text: message,
          latinStyle: AGQTypography.bodySm,
          color: failed ? AGQColors.errorFg : AGQColors.fg,
          align: TextAlign.start,
        ),
      ),
    );
}
