import '../../theme/agq_tokens.dart';
import '../../theme/tokens/colors.dart';
import '../../theme/tokens/radii.dart';
import '../../theme/tokens/spacing.dart';
import '../../theme/tokens/type.dart';
import '../../ui/ui.dart';

/// The house text field, shared by every form in the app.
///
/// It lived inside `auth_screens.dart` while registration was the only form.
/// The profile editor is the second one, and two copies of this decoration
/// would drift the moment either is touched — so it moved here whole rather
/// than being reimplemented alongside it.
class AgqField extends StatelessWidget {
  const AgqField({
    super.key,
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
