import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/localized_text.dart';
import '../../../core/motion/pressable_scale.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../core/widgets/sanad_frame.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../data/about_repository.dart';

/// `ABT` — who the Anjuman is, in the member's own language.
///
/// This replaces `showLicensePage`, which was wired here as a placeholder and
/// showed members the Flutter framework's BSD licence, Skia's copyright and a
/// scrolling list of package names. That is a legal notice for developers, not
/// an introduction to a community organisation, and it is the first thing a
/// member taps when they want to know who is behind the app.
///
/// The open-source notices still ship — the OFL that the bundled Nastaliq
/// faces are licensed under REQUIRES the notice to accompany them — but they
/// live one deliberate tap away at the bottom, where somebody looking for them
/// can find them and nobody else has to read them.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = contentLanguageOf(context);
    // Admin-authored copy when the committee has written it. Absent, the
    // screen still introduces the organisation from what ships inside the
    // app — never an empty screen, never a lorem stand-in.
    final about = ref.watch(aboutTextProvider).value ?? AboutText.empty;
    final aboutText = about.story.text(language) ?? '';
    final contactText = about.contact.text(language) ?? '';

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: SceneBand(
        kind: BackdropKind.skyline,
        image: 'committee_band.jpg',
        opacity: 0.35,
        child: SafeArea(
          bottom: false,
          child: ListView(
            key: const PageStorageKey('about'),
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
                onceId: 'about-eyebrow',
                child: Eyebrow(
                  text: l10n.moreAbout,
                  color: AGQColors.accentOn(AGQColors.bg),
                  align: TextAlign.center,
                ),
              ),
              const SizedBox(height: AGQSpacing.lg),

              // The identity plate: the mark, the name in both scripts, and
              // the founding line. The same lockup the splash closes on, so
              // the app introduces itself the way it opened.
              StaggerIn(
                index: 1,
                onceId: 'about-plate',
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AGQColors.surface2,
                    borderRadius: BorderRadius.circular(AGQRadii.cardLg),
                    border: Border.all(color: AGQColors.hairline),
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AGQRadii.cardLg),
                    border: const Border(
                      top: BorderSide(color: AGQColors.hairlineStrong),
                    ),
                  ),
                  child: SanadFrame(
                    emphasised: true,
                    child: Padding(
                      padding: AGQInsets.cardHero,
                      child: Column(
                        children: [
                          Directionality(
                            textDirection: TextDirection.rtl,
                            child: Text(
                              l10n.brandNameUrdu,
                              textAlign: TextAlign.center,
                              style: AGQTokens.of(context).typography.urTitle
                                  .copyWith(color: AGQColors.fg),
                            ),
                          ),
                          const SizedBox(height: AGQSpacing.md),
                          Text(
                            l10n.appTitle,
                            textAlign: TextAlign.center,
                            style: AGQTypography.h2.copyWith(
                              color: AGQColors.fg,
                            ),
                          ),
                          const SizedBox(height: AGQSpacing.md),
                          Eyebrow(
                            text: l10n.establishedLine,
                            align: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AGQSpacing.section),

              StaggerIn(
                index: 2,
                onceId: 'about-tagline',
                child: ScriptBody(
                  text: l10n.welcomeTagline,
                  align: TextAlign.center,
                  color: AGQColors.fgSecondary,
                ),
              ),

              if (aboutText.trim().isNotEmpty) ...[
                const SizedBox(height: AGQSpacing.section),
                StaggerIn(
                  index: 3,
                  onceId: 'about-body',
                  child: _Block(title: l10n.aboutOurStory, body: aboutText),
                ),
              ],

              if (contactText.trim().isNotEmpty) ...[
                const SizedBox(height: AGQSpacing.section),
                StaggerIn(
                  index: 4,
                  onceId: 'about-contact',
                  child: _Block(title: l10n.aboutContact, body: contactText),
                ),
              ],

              const SizedBox(height: AGQSpacing.section),
              StaggerIn(
                index: 5,
                onceId: 'about-version',
                child: _VersionRow(),
              ),

              const SizedBox(height: AGQSpacing.md),
              // The OFL obligation, satisfied without putting a wall of
              // licence text in front of a member who wanted to read about
              // their own organisation.
              StaggerIn(
                index: 6,
                onceId: 'about-licences',
                child: PressableScale(
                  semanticLabel: l10n.aboutOpenSource,
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: l10n.appTitle,
                    applicationLegalese: l10n.establishedLine,
                  ),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: AGQSpacing.rowMin,
                    ),
                    padding: AGQInsets.card,
                    child: Row(
                      children: [
                        Expanded(
                          child: ScriptBody(
                            text: l10n.aboutOpenSource,
                            compact: true,
                            color: AGQColors.fgTertiary,
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AGQColors.fgQuaternary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One titled block of admin-authored prose.
class _Block extends StatelessWidget {
  const _Block({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(text: title),
        const SizedBox(height: AGQSpacing.md),
        // Branches script: committee prose arrives in whichever language the
        // member reads, and Urdu must never be tracked or set in Inter.
        ScriptBody(text: body, color: AGQColors.fgSecondary),
      ],
    );
  }
}

/// The version, shown plainly. A member reporting a problem is asked for it,
/// and hunting through system settings for it is a poor first request.
class _VersionRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: AGQInsets.card,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: ScriptBody(
              text: l10n.aboutVersion,
              compact: true,
              color: AGQColors.fgTertiary,
            ),
          ),
          Text(
            // From --dart-define at build time, so no plugin is added for
            // one line of text and the value cannot drift from the binary.
            const String.fromEnvironment('AGQ_VERSION', defaultValue: '1.0.0'),
            style: AGQTypography.micro.copyWith(color: AGQColors.fgSecondary),
          ),
        ],
      ),
    );
  }
}
