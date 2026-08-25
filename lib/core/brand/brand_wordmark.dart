import '../../l10n/generated/app_localizations.dart';
import '../../theme/agq_tokens.dart';
import '../../theme/tokens/colors.dart';
import '../../theme/tokens/type.dart';
import '../../ui/ui.dart';
import '../widgets/eyebrow.dart';

/// The organisation's name set as a brand lockup — ADR-0021 D8.
///
/// Not an eyebrow, not a heading: a wordmark. It is drawn in the Gulzar
/// family — the one face in the bundle that sets the Nastaliq and a matching
/// Latin from a single design (docs/06 §0 R1) — so "Gulzar E Qasimi" and
/// «گلزارِ قاسمی» are visibly the same voice, and in the app's only precious
/// material, silver, which the brief reserves for the Alam and the wordmark.
///
/// Language purity (D6) is automatic: the strings come from the ARB of the
/// member's language, so the Nastaliq line exists only for `ur`, and the
/// script of whatever arrives picks the typography — never the locale code,
/// which is the Roman-Urdu trap (docs/16 §E).
class BrandWordmark extends StatelessWidget {
  /// "Gulzar E Qasimi" — the Home header. The word *Anjuman* is dropped here
  /// and nowhere else.
  const BrandWordmark.short({
    super.key,
    this.size = AGQBrandType.wordmark,
    this.color,
    this.align,
  }) : full = false;

  /// "Anjuman Gulzar E Qasimi" — splash, onboarding, About.
  const BrandWordmark.full({
    super.key,
    this.size = AGQBrandType.wordmarkLg,
    this.color,
    this.align,
  }) : full = true;

  final bool full;

  /// Font size. Nastaliq keeps its metric-driven line height at this size.
  final double size;

  final Color? color;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = full ? l10n.appTitle : l10n.brandWordmark;
    final c = color ?? AGQColors.silver;

    if (isArabicScript(text)) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Text(
          text,
          textAlign: align ?? TextAlign.start,
          // urTitle: single-line Nastaliq in a bounded row, `even` leading,
          // zero tracking, natural height — never clipped, never fitted.
          style: AGQTokens.of(
            context,
          ).typography.urTitle.copyWith(fontSize: size, color: c),
        ),
      );
    }
    return Text(
      text,
      textAlign: align ?? TextAlign.start,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.fade,
      style: AGQBrandType.latin(size).copyWith(color: c),
    );
  }
}

/// The lockup's Latin typography — a brand asset like the logo, not a row of
/// the UI type ramp (docs/06 §9.2), so it lives beside the logo rather than
/// in `lib/theme`. Swap [latin] to `AGQTypography.display` and every wordmark
/// in the app follows.
abstract final class AGQBrandType {
  /// Header lockup size — sits against the 48 dp action plates.
  static const double wordmark = 24;

  /// Splash, onboarding and About.
  static const double wordmarkLg = 28;

  /// Gulzar's Latin, title case, untracked: the serif companion to the
  /// Nastaliq the Urdu wordmark is set in.
  static TextStyle latin(double size) => TextStyle(
    fontFamily: AGQFonts.gulzar,
    fontFamilyFallback: AGQFonts.fallback,
    fontSize: size,
    height: 1.2,
    letterSpacing: 0,
  );
}
