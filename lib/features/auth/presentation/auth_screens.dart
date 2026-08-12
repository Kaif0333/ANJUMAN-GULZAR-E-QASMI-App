import 'dart:async' show Timer;

import '../../../core/l10n/bidi.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';

/// `REG` / `LOG` / `OTP` — docs/02-SPECIFICATION.md §4.
///
/// Backend-free by design until the Day-3 gate: forms, validation, focus
/// traversal and autofill are final; `_submit` routes forward with a stub and
/// a `TODO(day-3-backend)`. Registration IS the membership application —
/// there is no separate apply step (ADR-0001).
///
/// Validation is sync and localized (never a hardcoded literal); year of
/// birth only, never a full date (ADR-0007); the 18+ declaration gates
/// submission.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.onSubmitted});

  /// Receives the email so OTP can display it. Backend wiring replaces the
  /// body of `_submit`, not this contract.
  final void Function(String email) onSubmitted;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _adult = false;
  bool _adultError = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    final adultOk = _adult;
    setState(() => _adultError = !adultOk);
    if (!(_form.currentState?.validate() ?? false) || !adultOk) return;
    // TODO(day-3-backend): submitRegistration callable → otpPending.
    widget.onSubmitted(_email.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.regTitle, style: AGQTypography.h3)),
      body: SafeArea(
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: ListView(
            padding: AGQInsets.screen.add(
              const EdgeInsetsDirectional.only(bottom: AGQSpacing.section),
            ),
            children: [
              Text(
                l10n.regSubtitle,
                style: AGQTypography.bodySm.copyWith(
                  color: AGQColors.fgTertiary,
                ),
              ),
              const SizedBox(height: AGQSpacing.xl),
              _Field(
                label: l10n.fieldFullName,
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
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: (v) {
                  final s = v?.trim() ?? '';
                  final ok = RegExp(
                    r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$',
                  ).hasMatch(s);
                  return ok ? null : l10n.errEmail;
                },
              ),
              _Field(
                label: l10n.fieldPhone,
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                validator: (v) {
                  final s = (v ?? '').replaceAll(RegExp(r'[\s-]'), '');
                  final ok = RegExp(
                    r'^(\+?[1-9]\d{7,14}|0?\d{10})$',
                  ).hasMatch(s);
                  return ok ? null : l10n.errPhone;
                },
              ),
              _Field(
                label: l10n.fieldAddress,
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.streetAddress,
                autofillHints: const [AutofillHints.fullStreetAddress],
                validator: (v) => (v == null || v.trim().length < 6)
                    ? l10n.errRequired
                    : null,
              ),
              _Field(
                label: l10n.fieldYearOfBirth,
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                validator: (v) {
                  final y = int.tryParse(v ?? '');
                  // Bounds, not age math: the 18+ gate is the declaration +
                  // server check; a typo like 19 or 2103 is what this catches.
                  return (y == null || y < 1920 || y > 2015)
                      ? l10n.errYear
                      : null;
                },
              ),
              _Field(
                label: l10n.fieldPassword,
                obscure: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                onFieldSubmitted: (_) => _submit(),
                validator: (v) =>
                    ((v ?? '').length < 8) ? l10n.errPasswordShort : null,
              ),
              const SizedBox(height: AGQSpacing.sm),
              Semantics(
                checked: _adult,
                child: InkWell(
                  onTap: () => setState(() {
                    _adult = !_adult;
                    if (_adult) _adultError = false;
                  }),
                  borderRadius: BorderRadius.circular(AGQRadii.chip),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      vertical: AGQSpacing.sm,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          _adult
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          color: _adult
                              ? AGQColors.red400
                              : (_adultError
                                    ? AGQColors.errorFg
                                    : AGQColors.fgTertiary),
                        ),
                        const SizedBox(width: AGQSpacing.md),
                        Expanded(
                          child: Text(
                            l10n.adultDeclaration,
                            style: AGQTypography.bodySm.copyWith(
                              color: AGQColors.fgSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_adultError)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: AGQSpacing.xs),
                  child: Text(
                    l10n.errAdultRequired,
                    style: AGQTypography.caption.copyWith(
                      color: AGQColors.errorFg,
                    ),
                  ),
                ),
              const SizedBox(height: AGQSpacing.xl),
              AuthPrimaryButton(label: l10n.actionRegister, onTap: _submit),
            ],
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSubmitted});

  final void Function(String email) onSubmitted;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_form.currentState?.validate() ?? false)) return;
    // TODO(day-3-backend): signInWithEmailAndPassword.
    widget.onSubmitted(_email.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.logTitle, style: AGQTypography.h3)),
      body: SafeArea(
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: ListView(
            padding: AGQInsets.screen,
            children: [
              const SizedBox(height: AGQSpacing.lg),
              _Field(
                label: l10n.fieldEmail,
                controller: _email,
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: (v) {
                  final ok = RegExp(
                    r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$',
                  ).hasMatch(v?.trim() ?? '');
                  return ok ? null : l10n.errEmail;
                },
              ),
              _Field(
                label: l10n.fieldPassword,
                obscure: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                validator: (v) => ((v ?? '').isEmpty) ? l10n.errRequired : null,
              ),
              const SizedBox(height: AGQSpacing.xl),
              AuthPrimaryButton(label: l10n.actionLogin, onTap: _submit),
            ],
          ),
        ),
      ),
    );
  }
}

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.email, required this.onVerified});

  final String email;
  final VoidCallback onVerified;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  static const _cooldown = 60;
  int _secondsLeft = _cooldown;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _secondsLeft = _cooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        _secondsLeft--;
        if (_secondsLeft <= 0) t.cancel();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _verify() {
    if (_code.text.length != 6) return;
    // TODO(day-3-backend): verifyOtp callable; on success → tiered shell.
    widget.onVerified();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.otpTitle, style: AGQTypography.h3)),
      body: SafeArea(
        child: ListView(
          padding: AGQInsets.screen,
          children: [
            const SizedBox(height: AGQSpacing.lg),
            Text(
              // The email is a technical run inside translated text — it must
              // not be reordered by the bidi algorithm in Urdu.
              l10n.otpSubtitle(AgqBidi.isolate(widget.email)),
              style: AGQTypography.body.copyWith(color: AGQColors.fgSecondary),
            ),
            const SizedBox(height: AGQSpacing.xl),
            // Six digits, one box, centred, tabular — never six separate
            // fields (paste and autofill both break).
            Directionality(
              textDirection: TextDirection.ltr, // codes are always LTR
              child: TextField(
                controller: _code,
                autofocus: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 6,
                style: AGQTypography.numeralHero.copyWith(
                  color: AGQColors.fg,
                  fontSize: 32,
                ),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(counterText: ''),
                onChanged: (v) {
                  if (v.length == 6) _verify();
                },
              ),
            ),
            const SizedBox(height: AGQSpacing.xl),
            AuthPrimaryButton(label: l10n.actionVerify, onTap: _verify),
            const SizedBox(height: AGQSpacing.lg),
            Center(
              child: _secondsLeft > 0
                  ? Text(
                      l10n.resendIn(_secondsLeft),
                      style: AGQTypography.bodySm.copyWith(
                        color: AGQColors.fgQuaternary,
                      ),
                    )
                  : TextButton(
                      onPressed: () {
                        // TODO(day-3-backend): resendOtp callable.
                        _startCooldown();
                      },
                      child: Text(
                        l10n.resendCode,
                        style: AGQTypography.bodySm.copyWith(
                          color: AGQColors.accentOn(AGQColors.bg),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One text field, the house way: directional geometry, 48 dp target,
/// localized errors, disposal owned by the caller only when a controller is
/// passed in.
class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.validator,
    this.controller,
    this.obscure = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.onFieldSubmitted,
  });

  final String label;
  final String? Function(String?) validator;
  final TextEditingController? controller;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final void Function(String)? onFieldSubmitted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AGQSpacing.lg),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        autofillHints: autofillHints,
        inputFormatters: inputFormatters,
        textCapitalization: textCapitalization,
        onFieldSubmitted: onFieldSubmitted,
        validator: validator,
        style: AGQTypography.body.copyWith(color: AGQColors.fg),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: AGQTypography.bodySm.copyWith(
            color: AGQColors.fgTertiary,
          ),
          filled: true,
          fillColor: AGQColors.surface2,
          errorStyle: AGQTypography.caption.copyWith(color: AGQColors.errorFg),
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

/// Shared primary button for the auth flow. 52 dp, haptic on tap.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(AGQRadii.button),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 52),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AGQColors.red500,
            borderRadius: BorderRadius.circular(AGQRadii.button),
          ),
          child: Text(
            label,
            style: AGQTypography.h3.copyWith(color: AGQColors.fg),
          ),
        ),
      ),
    );
  }
}
