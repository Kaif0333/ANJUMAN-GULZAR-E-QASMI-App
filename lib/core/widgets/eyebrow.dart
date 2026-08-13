import '../../theme/agq_tokens.dart';
import '../../theme/tokens/colors.dart';
import '../../theme/tokens/type.dart';
import '../../ui/ui.dart';

/// Script detection for style branching. Tracking and case-mapping are Latin
/// treatments; applied to Arabic script they SEVER the joined letters
/// (06 §9.3: letterSpacing 0 always; §9.4 rule 7). Every "eyebrow"/overline
/// treatment must route through here so the ur locale can never receive a
/// Latin transform again.
bool isArabicScript(String s) => RegExp(r'[؀-ۿݐ-ݿࢠ-ࣿ]').hasMatch(s);

/// A small tracked uppercase label — but ONLY when the string is Latin.
/// Arabic-script strings render in Naskh at the committed label size, zero
/// tracking, original case, RTL.
class Eyebrow extends StatelessWidget {
  const Eyebrow({super.key, required this.text, this.color, this.align});

  final String text;
  final Color? color;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AGQColors.fgTertiary;
    if (isArabicScript(text)) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Text(
          text,
          textAlign: align ?? TextAlign.start,
          style: AGQTokens.of(context).typography.urLabel.copyWith(color: c),
        ),
      );
    }
    return Text(
      text.toUpperCase(),
      textAlign: align ?? TextAlign.start,
      // The committed overline carries its own +2.2 tracking (06 §9.2) —
      // never overridden per-site with invented values.
      style: AGQTypography.overline.copyWith(color: c),
    );
  }
}

/// Body copy that branches script. The Latin scale carries negative tracking
/// (06 §9.2) which SEVERS joined Arabic letters, so Urdu prose routes to the
/// Nastaliq body style — or, when [compact] (chips, badges, dense captions),
/// to Naskh, because Nastaliq below 16 sp is unreadable and its line height
/// destroys a short row (06 §9.3).
///
/// Any user-facing string that can arrive in Urdu belongs here rather than in
/// a bare `Text(l10n.x, style: AGQTypography.body)`.
class ScriptBody extends StatelessWidget {
  const ScriptBody({
    super.key,
    required this.text,
    this.latinStyle,
    this.color,
    this.align,
    this.compact = false,
  });

  final String text;
  final TextStyle? latinStyle;
  final Color? color;
  final TextAlign? align;

  /// Chips, badges and dense captions — Naskh instead of Nastaliq.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AGQColors.fgSecondary;
    if (isArabicScript(text)) {
      final typography = AGQTokens.of(context).typography;
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Text(
          text,
          textAlign: align ?? TextAlign.start,
          style: (compact ? typography.urLabel : typography.urBody).copyWith(
            color: c,
          ),
        ),
      );
    }
    return Text(
      text,
      textAlign: align ?? TextAlign.start,
      style:
          (latinStyle ?? (compact ? AGQTypography.micro : AGQTypography.body))
              .copyWith(color: c),
    );
  }
}

/// A display title that branches script: Latin gets the Latin display style,
/// Arabic script gets the Nastaliq title style at full size — never sheared,
/// tracked, or case-mapped.
class ScriptTitle extends StatelessWidget {
  const ScriptTitle({
    super.key,
    required this.text,
    this.latinStyle,
    this.color,
    this.align,
  });

  final String text;
  final TextStyle? latinStyle;
  final Color? color;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AGQColors.fg;
    if (isArabicScript(text)) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Text(
          text,
          textAlign: align ?? TextAlign.center,
          style: AGQTokens.of(context).typography.urTitle.copyWith(color: c),
        ),
      );
    }
    return Text(
      text,
      textAlign: align ?? TextAlign.center,
      style: (latinStyle ?? AGQTypography.h2).copyWith(color: c),
    );
  }
}
