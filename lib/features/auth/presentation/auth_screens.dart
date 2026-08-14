import 'dart:async' show Timer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../consent/domain/consent_purpose.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/brand/alam_mark.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/bidi.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/prefs/prefs.dart';
import '../../../core/widgets/atmosphere.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/gradients.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/auth_form_repository.dart';

/// `REG` / `LOG` / `FPW` — docs/02-SPECIFICATION.md §4.1, §4.3, §4.4.
///
/// **There is no OTP screen and no email-verification step anywhere in this
/// flow (ADR-0020).** Registration creates the account and files the
/// membership application in one action; the committee's decision is the only
/// gate. Sign-in is email and password, nothing else (FR-100), which is what
/// keeps Sign in with Apple out of scope under App Store Guideline 4.8.
///
/// Every backend call goes through [AuthFormRepository], so no Firebase type
/// is named in this file and every failure arrives as an [AuthFailure] that
/// [_failureMessage] turns into one localized sentence.
///
/// These forms are filled by older members, one-handed, on cheap phones, on
/// event wifi. Three consequences run through the whole file: nothing typed is
/// ever cleared by an error, the submit button is the only thing that changes
/// state while a call is in flight, and every failure says what to do next.

// ─────────────────────────────────────────────────────────────────────────────
// Shared chrome
// ─────────────────────────────────────────────────────────────────────────────

/// One sentence per failure, in the member's own language.
///
/// Deliberately exhaustive over the enum with no `default`: adding a failure
/// mode must not be able to silently fall through to "something went wrong".
String _failureMessage(AppLocalizations l10n, AuthFailure failure) =>
    switch (failure) {
      AuthFailure.emailInUse => l10n.errEmailInUse,
      AuthFailure.weakPassword => l10n.errPasswordWeak,
      AuthFailure.invalidEmail => l10n.errEmail,
      AuthFailure.network => l10n.errNetwork,
      AuthFailure.tooManyRequests => l10n.errTooManyRequests,
      AuthFailure.wrongCredentials => l10n.errSignInFailed,
      AuthFailure.userDisabled => l10n.errUserDisabled,
      AuthFailure.badPhone => l10n.errPhone,
      AuthFailure.badYearOfBirth => l10n.errYear,
      AuthFailure.adultRequired => l10n.errAdultRequired,
      AuthFailure.alreadyApplied => l10n.errAlreadyApplied,
      AuthFailure.unknown => l10n.errUnknown,
    };

/// The auth flow's page frame: the content screens' quiet ground, a bare
/// AppBar so a pushed route always has its back affordance, and a scroll view
/// whose top padding clears the transparent bar.
class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: AGQColors.bg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: Atmosphere(
        dim: true,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: AGQInsets.screen.add(
            EdgeInsetsDirectional.only(
              top: kToolbarHeight + media.padding.top + AGQSpacing.lg,
              bottom: media.padding.bottom + AGQSpacing.huge,
            ),
          ),
          children: children,
        ),
      ),
    );
  }
}

/// The Alam, small and still, at the head of the auth screens — the same mark
/// the splash draws, here simply present. Flat silver ramp, no shader: this
/// sits above a form on a budget phone and must cost nothing.
class _AlamPlate extends StatelessWidget {
  const _AlamPlate();

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: Center(
      child: SizedBox(
        width: 76,
        height: 84,
        child: CustomPaint(painter: _AlamPainter()),
      ),
    ),
  );
}

class _AlamPainter extends CustomPainter {
  const _AlamPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Physical, not directional: the mark is never mirrored (spec §3.1 RTL),
    // so its light always falls the same way.
    canvas.drawPath(
      AlamMark.path(size),
      Paint()
        ..style = PaintingStyle.fill
        ..shader = AGQGradients.alamSimple.createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_AlamPainter old) => false;
}

/// The in-scroll editorial header: eyebrow, title, one line of orientation.
class _AuthHeader extends StatelessWidget {
  const _AuthHeader({required this.title, this.eyebrow, this.subtitle});

  final String title;
  final String? eyebrow;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final eyebrowText = eyebrow;
    final subtitleText = subtitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (eyebrowText != null) ...[
          StaggerIn(
            index: 0,
            child: Eyebrow(text: eyebrowText, align: TextAlign.center),
          ),
          const SizedBox(height: AGQSpacing.sm),
        ],
        StaggerIn(index: 1, child: ScriptTitle(text: title)),
        if (subtitleText != null) ...[
          const SizedBox(height: AGQSpacing.md),
          StaggerIn(
            index: 2,
            child: ScriptBody(
              text: subtitleText,
              color: AGQColors.fgTertiary,
              align: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }
}

/// A message panel above the submit button: the error taxonomy, and the one
/// FR-086 recovery notice.
///
/// It carries no dismiss control on purpose. It clears the moment the member
/// changes anything in the form — for the people this app is built for, a
/// panel that disappears when you start fixing the problem is kinder than one
/// more small target to hit.
class _NoticePanel extends StatelessWidget {
  const _NoticePanel({required this.message, this.tone = _Tone.error});

  final String message;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg, icon) = switch (tone) {
      _Tone.error => (
        AGQColors.errorBg,
        AGQColors.errorBorder,
        AGQColors.errorFg,
        Icons.error_outline,
      ),
      _Tone.warning => (
        AGQColors.warningBg,
        AGQColors.warningBorder,
        AGQColors.warningFg,
        Icons.info_outline,
      ),
      _Tone.success => (
        AGQColors.successBg,
        AGQColors.successBorder,
        AGQColors.successFg,
        Icons.check_circle_outline,
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: AGQInsets.cardCompact,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AGQRadii.card),
          border: Border.all(color: border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: AGQSpacing.md),
            Expanded(
              child: ScriptBody(text: message, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Tone { error, warning, success }

// ─────────────────────────────────────────────────────────────────────────────
// REG — registration IS the membership application (ADR-0001)
// ─────────────────────────────────────────────────────────────────────────────

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({
    super.key,
    required this.onSubmitted,
    this.resumeEmail,
  });

  /// Called once the application is filed. The auth stream drives the tier
  /// from here on, so the member lands in the shell as `applicationPending`.
  final VoidCallback onSubmitted;

  /// Non-null when a previous session created the Auth account but never got
  /// the application through (FR-086). The form opens in its recovery state:
  /// the address is fixed, the passwords are gone, and the button sends the
  /// application alone.
  final String? resumeEmail;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _countryCode = TextEditingController(text: '+91');
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _year = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _adult = false;
  bool _adultError = false;
  bool _busy = false;
  AuthFailure? _failure;

  /// True once the Auth account exists. From that moment the account must
  /// never be created again — only the application still has to be sent.
  late bool _accountCreated = widget.resumeEmail != null;

  /// The three withdrawable purposes, defaulted OFF. Consent that arrives
  /// pre-ticked is not consent — DPDP requires an affirmative act, and a
  /// member who never noticed the switch has not performed one. The two
  /// blocking purposes are not here: they are carried by the 18+ declaration
  /// and by submitting the form at all, and both are recorded server-side
  /// with the same evidence as these.
  final Map<ConsentPurpose, bool> _optionalConsents = {
    for (final p in ConsentPurpose.values.where((p) => p.withdrawable))
      p: false,
  };

  @override
  void initState() {
    super.initState();
    final resume = widget.resumeEmail;
    if (resume != null) _email.text = resume;
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _email,
      _countryCode,
      _phone,
      _address,
      _year,
      _password,
      _confirm,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// E.164 for the wire: `+` then country code then the national number, ASCII
  /// digits only, no separators — exactly what `^\+[1-9][0-9]{7,14}$` in
  /// `functions/src/membership.ts` accepts. A leading national trunk `0`,
  /// which most people in India write, is dropped.
  String get _phoneE164 {
    final code = AgqBidi.strip(_countryCode.text).replaceAll(RegExp(r'\s'), '');
    final national = AgqBidi.strip(
      _phone.text,
    ).replaceAll(RegExp(r'[^0-9]'), '').replaceFirst(RegExp(r'^0+'), '');
    return '${code.startsWith('+') ? code : '+$code'}$national';
  }

  /// The oldest and youngest years a member may claim.
  ///
  /// Read from the device clock, which on budget Android is frequently wrong —
  /// so this is validation courtesy only. `submitRegistration` re-checks the
  /// bounds against server time, and the 18+ gate the server enforces is the
  /// declaration, not this arithmetic.
  static int get _latestYear => DateTime.now().year - 18;
  static int get _earliestYear => DateTime.now().year - 120;

  void _clearNotice() {
    if (_failure != null) setState(() => _failure = null);
  }

  /// Writes all five consent records, each as its own call carrying the exact
  /// notice text rendered on screen — the server hashes that string, so it is
  /// the evidence of what this member actually read (docs/12 §4).
  ///
  /// Deliberately never blocks registration. A member whose account and
  /// application both landed must not be bounced back because a consent write
  /// timed out; Settings reconciles anything missing, and the two blocking
  /// purposes are additionally evidenced by the fields they submitted.
  Future<void> _recordConsents(String locale) async {
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(authFormRepositoryProvider);
    for (final purpose in ConsentPurpose.values) {
      final granted = purpose.withdrawable
          ? (_optionalConsents[purpose] ?? false)
          : true; // carried by submitting the form and ticking 18+
      await repo.recordConsent(
        purpose: purpose.id,
        granted: granted,
        locale: locale,
        noticeText: purpose.evidenceText(l10n),
        version: purpose.version,
      );
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();

    final adultOk = _adult;
    setState(() => _adultError = !adultOk);
    if (!(_form.currentState?.validate() ?? false) || !adultOk) {
      HapticFeedback.mediumImpact();
      return;
    }

    final language = ref.read(localeControllerProvider) ?? AppLanguage.en;
    final prefs = ref.read(sharedPreferencesProvider);
    setState(() {
      _busy = true;
      _failure = null;
    });

    AuthFailure? failure;
    var accountCreated = _accountCreated;
    try {
      final repo = ref.read(authFormRepositoryProvider);
      if (_accountCreated) {
        failure = await repo.sendApplication(
          displayName: _name.text.trim(),
          phoneE164: _phoneE164,
          phoneRaw: '${_countryCode.text.trim()} ${_phone.text.trim()}',
          address: _address.text.trim(),
          yearOfBirth: int.parse(_year.text),
          localePref: language.name,
        );
      } else {
        failure = await repo.register(
          email: _email.text.trim(),
          password: _password.text,
          displayName: _name.text.trim(),
          phoneE164: _phoneE164,
          phoneRaw: '${_countryCode.text.trim()} ${_phone.text.trim()}',
          address: _address.text.trim(),
          yearOfBirth: int.parse(_year.text),
          localePref: language.name,
        );
        // The authority on which half completed — not the exception type, and
        // emphatically not "somebody is signed in". A member who was already
        // signed in when this form failed is STILL signed in, and reading that
        // as "the account was created" writes the durable recovery flag below
        // and bounces them back here on every cold launch afterwards.
        accountCreated = ref.read(authSessionProvider).accountJustCreated;
      }
    } catch (_) {
      // The repository swallows its own errors; reaching here means it could
      // not even be constructed (Firebase absent). Still say something.
      failure = AuthFailure.unknown;
    }

    // `already_registered` is POSITIVE PROOF the application reached the
    // server — the callable only says it when users/{uid} already exists.
    // Treating it as a failure was trapping members on this screen forever:
    // the commonest cause is the first submit committing and its response
    // being lost on event wifi, and every relaunch would bring them back
    // here to be told the same thing again.
    if (failure == AuthFailure.alreadyApplied) {
      await prefs.setBool(kApplicationNotSentPref, false);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _accountCreated = true;
      });
      widget.onSubmitted();
      return;
    }

    // The consent record is the evidence that we had permission BEFORE we
    // processed anything, so it is written as soon as the account exists —
    // even if the application half failed. Each purpose is a separate call
    // carrying the exact notice text that was on screen (docs/12 §4).
    if (accountCreated) {
      await _recordConsents(language.name);
    }

    // FR-086 made durable: if the account exists but the application does
    // not, remember it, so killing the app here does not leave a member
    // sitting in a pending shell the committee will never see.
    await prefs.setBool(
      kApplicationNotSentPref,
      failure != null && accountCreated,
    );

    if (!mounted) return;
    setState(() {
      _busy = false;
      _failure = failure;
      _accountCreated = accountCreated;
    });
    if (failure == null) widget.onSubmitted();
  }

  void _toLogin() {
    final navigator = Navigator.of(context);
    // Came from LOG: go back to it rather than stacking a second copy.
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(onSubmitted: widget.onSubmitted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final failure = _failure;
    return _AuthScaffold(
      children: [
        _AuthHeader(
          title: l10n.regTitle,
          eyebrow: l10n.appTitle,
          subtitle: l10n.regSubtitle,
        ),
        const SizedBox(height: AGQSpacing.section),
        StaggerIn(
          index: 3,
          child: AbsorbPointer(
            // Loading state: the form stays fully visible and keeps every
            // character, it simply stops answering. Never a spinner over the
            // member's own typing.
            absorbing: _busy,
            child: Opacity(
              opacity: _busy ? 0.6 : 1,
              child: Form(
                key: _form,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                onChanged: _clearNotice,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_accountCreated) ...[
                      _NoticePanel(
                        message: l10n.regApplicationNotSent,
                        tone: _Tone.warning,
                      ),
                      const SizedBox(height: AGQSpacing.xl),
                    ],
                    _Field(
                      label: l10n.fieldFullName,
                      controller: _name,
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.name,
                      autofillHints: const [AutofillHints.name],
                      textCapitalization: TextCapitalization.words,
                      validator: (v) => (v == null || v.trim().length < 3)
                          ? l10n.errRequired
                          : null,
                    ),
                    _Field(
                      label: l10n.fieldEmail,
                      controller: _email,
                      // The account exists; the address it was created with
                      // cannot change from here.
                      readOnly: _accountCreated,
                      forceLtr: true,
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      validator: (v) => _emailError(l10n, v),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: _Field(
                            label: l10n.fieldCountryCode,
                            controller: _countryCode,
                            forceLtr: true,
                            textInputAction: TextInputAction.next,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              const AsciiDigitsFormatter(
                                allowLeadingPlus: true,
                              ),
                              LengthLimitingTextInputFormatter(4),
                            ],
                            validator: (v) {
                              final s = (v ?? '').trim();
                              return RegExp(r'^\+?[1-9][0-9]{0,2}$').hasMatch(s)
                                  ? null
                                  : l10n.errCountryCode;
                            },
                          ),
                        ),
                        const SizedBox(width: AGQSpacing.md),
                        Expanded(
                          flex: 5,
                          child: _Field(
                            label: l10n.fieldPhone,
                            controller: _phone,
                            forceLtr: true,
                            textInputAction: TextInputAction.next,
                            keyboardType: TextInputType.phone,
                            autofillHints: const [
                              AutofillHints.telephoneNumberNational,
                            ],
                            inputFormatters: [
                              const AsciiDigitsFormatter(),
                              LengthLimitingTextInputFormatter(15),
                            ],
                            validator: (_) =>
                                RegExp(
                                  r'^\+[1-9][0-9]{7,14}$',
                                ).hasMatch(_phoneE164)
                                ? null
                                : l10n.errPhone,
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        bottom: AGQSpacing.lg,
                      ),
                      child: ScriptBody(
                        text: l10n.fieldPhoneHelp,
                        compact: true,
                        color: AGQColors.fgQuaternary,
                      ),
                    ),
                    _Field(
                      label: l10n.fieldAddress,
                      controller: _address,
                      minLines: 2,
                      maxLines: 3,
                      textInputAction: TextInputAction.newline,
                      keyboardType: TextInputType.streetAddress,
                      autofillHints: const [AutofillHints.fullStreetAddress],
                      validator: (v) => (v == null || v.trim().length < 6)
                          ? l10n.errRequired
                          : null,
                    ),
                    _Field(
                      label: l10n.fieldYearOfBirth,
                      controller: _year,
                      forceLtr: true,
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        const AsciiDigitsFormatter(),
                        LengthLimitingTextInputFormatter(4),
                      ],
                      validator: (v) {
                        final y = int.tryParse(v ?? '');
                        if (y == null || y < _earliestYear) return l10n.errYear;
                        // AC-REG-3: a year implying an age under 18 blocks
                        // submission here as well as on the server.
                        return y > _latestYear ? l10n.errAdultRequired : null;
                      },
                    ),
                    if (!_accountCreated) ...[
                      _Field(
                        label: l10n.fieldPassword,
                        controller: _password,
                        obscure: true,
                        forceLtr: true,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        validator: (v) => ((v ?? '').length < 8)
                            ? l10n.errPasswordShort
                            : null,
                      ),
                      _Field(
                        label: l10n.fieldConfirmPassword,
                        controller: _confirm,
                        obscure: true,
                        forceLtr: true,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        validator: (v) => (v == _password.text)
                            ? null
                            : l10n.errPasswordMismatch,
                      ),
                    ],
                    _AdultDeclaration(
                      checked: _adult,
                      showError: _adultError,
                      onChanged: (value) => setState(() {
                        _adult = value;
                        if (value) _adultError = false;
                      }),
                    ),
                    const SizedBox(height: AGQSpacing.section),
                    // DPDP Rule 3 and docs/12 §3: the notice is shown and the
                    // consents are taken HERE, before a single field is sent.
                    // Collecting the data first and asking afterwards in
                    // Settings would make the consent worthless — the
                    // processing has already happened by then.
                    _ConsentBlock(
                      optional: _optionalConsents,
                      onChanged: (purpose, value) =>
                          setState(() => _optionalConsents[purpose] = value),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (failure != null) ...[
          const SizedBox(height: AGQSpacing.xl),
          _NoticePanel(message: _failureMessage(l10n, failure)),
        ],
        const SizedBox(height: AGQSpacing.xl),
        AuthPrimaryButton(
          label: _accountCreated
              ? l10n.actionSendApplication
              : l10n.actionRegister,
          busy: _busy,
          onTap: _submit,
        ),
        const SizedBox(height: AGQSpacing.md),
        _TextAction(label: l10n.alreadyHaveAccount, onTap: _toLogin),
      ],
    );
  }
}

/// The 18+ self-declaration. Minors are recorded as family members on a
/// parent's record, never as their own account (ADR-0007) — so this gates
/// submission rather than merely warning.
/// The DPDP consent block, shown on registration BEFORE anything is sent.
///
/// Unbundled by construction: one switch per purpose, each with its own
/// notice, because India's DPDP Act has no legitimate-interests basis and a
/// single blanket agreement would invalidate consent for all five at once
/// (docs/12 §4). The two purposes that cannot be declined are shown as
/// statements rather than dead switches — a toggle that refuses to move is a
/// worse explanation than a sentence.
class _ConsentBlock extends StatelessWidget {
  const _ConsentBlock({required this.optional, required this.onChanged});

  final Map<ConsentPurpose, bool> optional;
  final void Function(ConsentPurpose purpose, bool value) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(text: l10n.consentTitle),
        const SizedBox(height: AGQSpacing.md),
        ScriptBody(text: l10n.consentIntro, color: AGQColors.fgSecondary),
        const SizedBox(height: AGQSpacing.lg),

        // Required, and said plainly rather than shown as a locked control.
        for (final purpose in ConsentPurpose.values.where(
          (p) => !p.withdrawable,
        ))
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
            child: Container(
              padding: AGQInsets.card,
              decoration: BoxDecoration(
                color: AGQColors.surface2,
                borderRadius: BorderRadius.circular(AGQRadii.card),
                border: Border.all(color: AGQColors.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: AGQColors.fgTertiary,
                      ),
                      const SizedBox(width: AGQSpacing.sm),
                      Expanded(
                        child: ScriptBody(
                          text: purpose.title(l10n),
                          compact: true,
                          color: AGQColors.fg,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AGQSpacing.xs),
                  ScriptBody(
                    text: purpose.notice(l10n),
                    compact: true,
                    color: AGQColors.fgTertiary,
                  ),
                ],
              ),
            ),
          ),

        // Genuinely optional, and defaulted off.
        for (final purpose in ConsentPurpose.values.where(
          (p) => p.withdrawable,
        ))
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.md),
            child: PressableScale(
              semanticLabel: purpose.title(l10n),
              onTap: () => onChanged(purpose, !(optional[purpose] ?? false)),
              child: Container(
                padding: AGQInsets.card,
                decoration: BoxDecoration(
                  color: AGQColors.surface2,
                  borderRadius: BorderRadius.circular(AGQRadii.card),
                  border: Border.all(
                    color: (optional[purpose] ?? false)
                        ? AGQColors.hairlineStrong
                        : AGQColors.hairline,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ScriptBody(
                            text: purpose.title(l10n),
                            compact: true,
                            color: AGQColors.fg,
                          ),
                          const SizedBox(height: AGQSpacing.xs),
                          ScriptBody(
                            text: purpose.notice(l10n),
                            compact: true,
                            color: AGQColors.fgTertiary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AGQSpacing.md),
                    ExcludeSemantics(
                      child: Switch(
                        value: optional[purpose] ?? false,
                        onChanged: (v) => onChanged(purpose, v),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        ScriptBody(
          text: l10n.consentWithdrawNote,
          compact: true,
          color: AGQColors.fgTertiary,
        ),
      ],
    );
  }
}

class _AdultDeclaration extends StatelessWidget {
  const _AdultDeclaration({
    required this.checked,
    required this.showError,
    required this.onChanged,
  });

  final bool checked;
  final bool showError;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PressableScale(
          onTap: () => onChanged(!checked),
          semanticLabel: l10n.adultDeclaration,
          semanticToggled: checked,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              vertical: AGQSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  checked ? Icons.check_box : Icons.check_box_outline_blank,
                  color: checked
                      ? AGQColors.red400
                      : (showError ? AGQColors.errorFg : AGQColors.fgTertiary),
                ),
                const SizedBox(width: AGQSpacing.md),
                Expanded(
                  child: ExcludeSemantics(
                    child: ScriptBody(
                      text: l10n.adultDeclaration,
                      latinStyle: AGQTypography.bodySm,
                      color: AGQColors.fgSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showError)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AGQSpacing.xs),
            child: ScriptBody(
              text: l10n.errAdultRequired,
              compact: true,
              color: AGQColors.errorFg,
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// LOG — sign in
// ─────────────────────────────────────────────────────────────────────────────

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    required this.onSubmitted,
    this.committee = false,
  });

  final VoidCallback onSubmitted;

  /// FR-101: the documented committee entry point. It is the SAME form with a
  /// different heading and grants nothing — the `admin` claim is server-issued
  /// and a member who signs in here lands on Home exactly as normal.
  final bool committee;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _obscure = true;
  bool _busy = false;
  AuthFailure? _failure;

  /// FR-104: consecutive failures per address, in this session only. Firebase
  /// throttles too, but its threshold is far higher and per-project — this one
  /// exists so a shared family phone cannot be walked through a password list
  /// at full speed.
  final _failures = <String, int>{};
  static const _lockAfter = 5;
  static const _lockSeconds = 30;
  int _lockLeft = 0;
  Timer? _lockTimer;

  @override
  void dispose() {
    _lockTimer?.cancel();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _startLock() {
    _lockTimer?.cancel();
    setState(() => _lockLeft = _lockSeconds);
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        _lockLeft--;
        if (_lockLeft <= 0) t.cancel();
      });
    });
  }

  void _clearNotice() {
    if (_failure != null) setState(() => _failure = null);
  }

  Future<void> _submit() async {
    if (_busy || _lockLeft > 0) return;
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) {
      HapticFeedback.mediumImpact();
      return;
    }

    final email = _email.text.trim().toLowerCase();
    setState(() {
      _busy = true;
      _failure = null;
    });

    AuthFailure? failure;
    try {
      failure = await ref
          .read(authFormRepositoryProvider)
          .signIn(email: email, password: _password.text);
    } catch (_) {
      failure = AuthFailure.unknown;
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _failure = failure;
    });

    if (failure == null) {
      _failures.remove(email);
      widget.onSubmitted();
      return;
    }
    // Only a refused credential counts toward the throttle. A dead network is
    // not an attempt, and locking somebody out for being offline would be
    // both wrong and infuriating.
    if (failure == AuthFailure.wrongCredentials) {
      final count = (_failures[email] ?? 0) + 1;
      _failures[email] = count;
      if (count >= _lockAfter) {
        _failures[email] = 0;
        _startLock();
      }
    }
  }

  void _toRegister() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => RegisterScreen(onSubmitted: widget.onSubmitted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final failure = _failure;
    final locked = _lockLeft > 0;
    return _AuthScaffold(
      children: [
        const _AlamPlate(),
        const SizedBox(height: AGQSpacing.xl),
        _AuthHeader(
          title: widget.committee ? l10n.committeeSignIn : l10n.logTitle,
          eyebrow: l10n.appTitle,
          subtitle: widget.committee ? l10n.committeeSignInNote : null,
        ),
        const SizedBox(height: AGQSpacing.section),
        StaggerIn(
          index: 3,
          child: AbsorbPointer(
            absorbing: _busy,
            child: Opacity(
              opacity: _busy ? 0.6 : 1,
              child: Form(
                key: _form,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                onChanged: _clearNotice,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Field(
                      label: l10n.fieldEmail,
                      controller: _email,
                      forceLtr: true,
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      validator: (v) => _emailError(l10n, v),
                    ),
                    _Field(
                      label: l10n.fieldPassword,
                      controller: _password,
                      obscure: _obscure,
                      forceLtr: true,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) =>
                          ((v ?? '').isEmpty) ? l10n.errRequired : null,
                      trailing: PressableScale(
                        onTap: () => setState(() => _obscure = !_obscure),
                        semanticLabel: _obscure
                            ? l10n.showPassword
                            : l10n.hidePassword,
                        semanticToggled: !_obscure,
                        child: Icon(
                          _obscure ? Icons.visibility_off : Icons.visibility,
                          color: AGQColors.fgTertiary,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (failure != null) ...[
          const SizedBox(height: AGQSpacing.lg),
          _NoticePanel(message: _failureMessage(l10n, failure)),
        ],
        if (locked) ...[
          const SizedBox(height: AGQSpacing.lg),
          _NoticePanel(
            message: l10n.loginLockedFor(_lockLeft),
            tone: _Tone.warning,
          ),
        ],
        const SizedBox(height: AGQSpacing.xl),
        AuthPrimaryButton(
          label: l10n.actionLogin,
          busy: _busy,
          enabled: !locked,
          onTap: _submit,
        ),
        const SizedBox(height: AGQSpacing.sm),
        _TextAction(
          label: l10n.actionForgotPassword,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  ForgotPasswordScreen(initialEmail: _email.text.trim()),
            ),
          ),
        ),
        const SizedBox(height: AGQSpacing.lg),
        Container(height: 1, color: AGQColors.hairline),
        const SizedBox(height: AGQSpacing.lg),
        _TextAction(
          label: l10n.loginNewHere,
          emphasis: true,
          onTap: _toRegister,
        ),
        if (!widget.committee) ...[
          const SizedBox(height: AGQSpacing.section),
          _TextAction(
            label: l10n.committeeSignIn,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => LoginScreen(
                  onSubmitted: widget.onSubmitted,
                  committee: true,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FPW — forgot password
// ─────────────────────────────────────────────────────────────────────────────

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();

  bool _busy = false;
  bool _sent = false;
  AuthFailure? _failure;
  String? _localNotice;

  /// FR-106, client-side so it costs no round trip (AC-FPW-2). Static, so the
  /// cooldown survives leaving and reopening the screen inside one session.
  /// The device clock is the only clock available here; it is a courtesy
  /// limit, and Firebase enforces the real quota.
  static final _lastSent = <String, DateTime>{};
  static final _sendHistory = <String, List<DateTime>>{};
  static const _cooldown = Duration(seconds: 60);
  static const _perHour = 3;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialEmail;
    if (initial != null) _email.text = initial;
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) {
      HapticFeedback.mediumImpact();
      return;
    }
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim().toLowerCase();
    final now = DateTime.now();

    final last = _lastSent[email];
    if (last != null && now.difference(last) < _cooldown) {
      final left = (_cooldown - now.difference(last)).inSeconds + 1;
      setState(() {
        _failure = null;
        _localNotice = l10n.fpwCooldown(left);
      });
      return;
    }
    final recent = (_sendHistory[email] ?? const <DateTime>[])
        .where((t) => now.difference(t) < const Duration(hours: 1))
        .toList();
    if (recent.length >= _perHour) {
      setState(() {
        _failure = null;
        _localNotice = l10n.fpwTooMany;
      });
      return;
    }

    setState(() {
      _busy = true;
      _failure = null;
      _localNotice = null;
    });

    AuthFailure? failure;
    try {
      failure = await ref
          .read(authFormRepositoryProvider)
          .sendPasswordReset(email);
    } catch (_) {
      failure = AuthFailure.unknown;
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _failure = failure;
      // The confirmation is identical whether or not the account exists
      // (FR-105); only a malformed address or a dead network says otherwise.
      _sent = failure == null;
    });
    if (failure == null) {
      _lastSent[email] = now;
      _sendHistory[email] = [...recent, now];
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final failure = _failure;
    final notice = _localNotice;
    return _AuthScaffold(
      children: [
        _AuthHeader(title: l10n.fpwTitle, subtitle: l10n.fpwBody),
        const SizedBox(height: AGQSpacing.section),
        StaggerIn(
          index: 3,
          child: AbsorbPointer(
            absorbing: _busy,
            child: Opacity(
              opacity: _busy ? 0.6 : 1,
              child: Form(
                key: _form,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                onChanged: () {
                  if (_failure != null || _localNotice != null || _sent) {
                    setState(() {
                      _failure = null;
                      _localNotice = null;
                      _sent = false;
                    });
                  }
                },
                child: _Field(
                  label: l10n.fieldEmail,
                  controller: _email,
                  forceLtr: true,
                  textInputAction: TextInputAction.done,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) => _emailError(l10n, v),
                ),
              ),
            ),
          ),
        ),
        if (_sent) _NoticePanel(message: l10n.fpwSent, tone: _Tone.success),
        if (notice != null) _NoticePanel(message: notice, tone: _Tone.warning),
        if (failure != null)
          _NoticePanel(message: _failureMessage(l10n, failure)),
        const SizedBox(height: AGQSpacing.xl),
        AuthPrimaryButton(
          label: l10n.actionSendResetLink,
          busy: _busy,
          onTap: _submit,
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared form parts
// ─────────────────────────────────────────────────────────────────────────────

String? _emailError(AppLocalizations l10n, String? value) {
  final s = (value ?? '').trim();
  return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(s)
      ? null
      : l10n.errEmail;
}

/// Digits, normalized to ASCII as they are typed.
///
/// `FilteringTextInputFormatter.digitsOnly` accepts only `0-9`, which silently
/// swallows every keystroke from an Urdu numeric keyboard — the member sees an
/// empty field and no explanation. Eastern Arabic-Indic (٠-٩) and Extended
/// Arabic-Indic (۰-۹) digits are mapped instead, matching `toAsciiDigits()` on
/// the server (docs/04 §1: only ASCII digits are ever stored).
///
/// The caret is carried across the rewrite rather than dropped at the end, so
/// correcting a typo in the middle of a number does not throw the cursor.
class AsciiDigitsFormatter extends TextInputFormatter {
  const AsciiDigitsFormatter({this.allowLeadingPlus = false});

  /// Country-code fields keep a single leading `+`.
  final bool allowLeadingPlus;

  static const _ascii0 = 0x30;
  static const _eastern0 = 0x0660;
  static const _extended0 = 0x06F0;
  static const _plus = 0x2B;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final buffer = StringBuffer();
    final caret = newValue.selection.baseOffset;
    var newCaret = caret <= 0 ? caret : 0;

    for (var i = 0; i < newValue.text.length; i++) {
      final c = newValue.text.codeUnitAt(i);
      int? keep;
      if (c >= _ascii0 && c <= _ascii0 + 9) {
        keep = c;
      } else if (c >= _eastern0 && c <= _eastern0 + 9) {
        keep = c - _eastern0 + _ascii0;
      } else if (c >= _extended0 && c <= _extended0 + 9) {
        keep = c - _extended0 + _ascii0;
      } else if (allowLeadingPlus && c == _plus && buffer.isEmpty) {
        keep = c;
      }
      if (keep == null) continue;
      buffer.writeCharCode(keep);
      if (caret > i) newCaret = buffer.length;
    }

    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: newCaret < 0 ? text.length : newCaret.clamp(0, text.length),
      ),
    );
  }
}

/// One text field, the house way.
///
/// The label and the error message both arrive in whatever language the app is
/// in, so both branch script: the Latin scale carries negative tracking, and
/// letterSpacing SEVERS joined Arabic letters (06 §9.3). Chrome-sized Urdu
/// goes to Naskh, never Nastaliq, because Nastaliq below 16 sp is unreadable
/// and its line height would blow the field open.
class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.validator,
    required this.controller,
    this.obscure = false,
    this.readOnly = false,
    this.forceLtr = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.onFieldSubmitted,
    this.minLines,
    this.maxLines = 1,
    this.trailing,
  });

  final String label;
  final String? Function(String?) validator;
  final TextEditingController controller;
  final bool obscure;
  final bool readOnly;

  /// Emails, phone numbers, years and passwords are technical runs: they are
  /// entered left-to-right in every locale, including Urdu (spec §4.1 RTL).
  final bool forceLtr;

  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final void Function(String)? onFieldSubmitted;
  final int? minLines;
  final int? maxLines;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // Urdu is the only right-to-left language the app ships; Roman Urdu is
    // forced LTR at the localisation layer. So direction is a reliable read of
    // "is this chrome about to be Arabic script".
    final arabic = Directionality.of(context) == TextDirection.rtl;
    final chrome = arabic
        ? AGQTokens.of(context).typography.urLabel
        : AGQTypography.bodySm;
    final errorText = arabic
        ? AGQTokens.of(context).typography.urLabel
        : AGQTypography.caption;
    final suffix = trailing;

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.lg),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        readOnly: readOnly,
        enableSuggestions: !obscure,
        autocorrect: !obscure,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        autofillHints: autofillHints,
        inputFormatters: inputFormatters,
        textCapitalization: textCapitalization,
        onFieldSubmitted: onFieldSubmitted,
        validator: validator,
        minLines: minLines,
        maxLines: obscure ? 1 : maxLines,
        textDirection: forceLtr ? TextDirection.ltr : null,
        style: AGQTypography.body.copyWith(
          color: readOnly ? AGQColors.fgTertiary : AGQColors.fg,
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: chrome.copyWith(color: AGQColors.fgTertiary),
          floatingLabelStyle: chrome.copyWith(color: AGQColors.fgSecondary),
          filled: true,
          fillColor: readOnly ? AGQColors.surface1 : AGQColors.surface2,
          // Nastaliq and Naskh both need room; a fixed dense height clips the
          // descenders (06 §9.3).
          errorStyle: errorText.copyWith(color: AGQColors.errorFg),
          errorMaxLines: 3,
          suffixIcon: suffix == null
              ? null
              : Padding(
                  padding: const EdgeInsetsDirectional.only(end: AGQSpacing.sm),
                  child: suffix,
                ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AGQRadii.chip),
            borderSide: const BorderSide(color: AGQColors.hairline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AGQRadii.chip),
            borderSide: const BorderSide(color: AGQColors.red400),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AGQRadii.chip),
            borderSide: const BorderSide(color: AGQColors.errorBorder),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AGQRadii.chip),
            borderSide: const BorderSide(color: AGQColors.errorFg),
          ),
        ),
      ),
    );
  }
}

/// The auth flow's primary button: [AgqButton]'s crimson seal, plus the two
/// states a form needs that a plain action button does not — in flight, and
/// held closed by a throttle.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.busy = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool busy;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final live = enabled && !busy;
    final face = Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 54),
      alignment: Alignment.center,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.lg,
        vertical: AGQSpacing.md,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AGQRadii.button),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AGQColors.red500, AGQColors.red600],
        ),
        border: const Border(
          top: BorderSide(color: AGQColors.hairlineEmphasis),
        ),
      ),
      child: busy
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AGQColors.fg,
              ),
            )
          : ScriptBody(
              text: label,
              latinStyle: AGQTypography.h3,
              color: AGQColors.fg,
              align: TextAlign.center,
            ),
    );

    if (!live) {
      return Semantics(
        button: true,
        enabled: false,
        label: label,
        child: ExcludeSemantics(
          child: Opacity(opacity: busy ? 1 : 0.45, child: face),
        ),
      );
    }
    return Semantics(
      button: true,
      label: label,
      child: PressableScale(onTap: onTap, haptic: true, child: face),
    );
  }
}

/// A text link that still answers to a 48 dp thumb.
class _TextAction extends StatelessWidget {
  const _TextAction({
    required this.label,
    required this.onTap,
    this.emphasis = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool emphasis;

  @override
  Widget build(BuildContext context) => PressableScale(
    onTap: onTap,
    semanticLabel: label,
    child: Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        vertical: AGQSpacing.md,
        horizontal: AGQSpacing.sm,
      ),
      child: ExcludeSemantics(
        child: ScriptBody(
          text: label,
          compact: true,
          latinStyle: AGQTypography.bodySm,
          align: TextAlign.center,
          color: emphasis
              ? AGQColors.accentOn(AGQColors.bg)
              : AGQColors.fgTertiary,
        ),
      ),
    ),
  );
}
