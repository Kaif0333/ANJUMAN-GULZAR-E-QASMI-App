import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/brand/alam_mark.dart';
import '../../../core/widgets/agq_button.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/atmosphere.dart';
import '../../../core/motion/motion_scope.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../theme/tokens/gradients.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/prefs/prefs.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/agq_tokens.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';

/// `WEL` → `LNG` → three slides — docs/02-SPECIFICATION.md §3.2–3.4.
///
/// One PageView so slide state survives, chrome stays put and only content
/// moves. Notification permission is deliberately NOT requested here —
/// Android 13+ never re-prompts after a refusal, so it is asked later at a
/// moment of value.
class OnboardingFlow extends ConsumerStatefulWidget {
  const OnboardingFlow({super.key, required this.onDone, this.onDevSkip});

  /// Called with the exit intent: `true` = register, `false` = login.
  final void Function(bool register) onDone;

  /// Dev builds only: jump straight into the approved shell - no forms, no
  /// OTP, no gates. Null in prod, so the button never exists there.
  final VoidCallback? onDevSkip;

  @override
  ConsumerState<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends ConsumerState<OnboardingFlow> {
  final _page = PageController();
  int _index = 0;

  static const _pages = 5; // WEL, LNG, slide×3

  void _next() {
    if (_index >= _pages - 1) {
      _seen();
      widget.onDone(true);
      return;
    }
    _page.nextPage(duration: AGQDur.page, curve: AGQCurve.signature);
  }

  void _seen() {
    ref.read(sharedPreferencesProvider).setBool('onboardingSeen', true);
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AGQColors.bg,
      body: Atmosphere(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _page,
                  onPageChanged: (i) => setState(() => _index = i),
                  // The chooser must be visited; free swiping past it is fine,
                  // skipping the whole flow is not.
                  children: [
                    for (final (i, page) in [
                      _WelcomePage(
                        onLogin: () {
                          _seen();
                          widget.onDone(false);
                        },
                        onDevSkip: widget.onDevSkip == null
                            ? null
                            : () {
                                _seen();
                                widget.onDevSkip!();
                              },
                      ),
                      const _LanguagePage(),
                      _SlidePage(
                        icon: Icons.event_note_outlined,
                        backdrop: BackdropKind.flags,
                        title: l10n.obSlide1Title,
                        body: l10n.obSlide1Body,
                      ),
                      _SlidePage(
                        icon: Icons.menu_book_outlined,
                        backdrop: BackdropKind.skyline,
                        title: l10n.obSlide2Title,
                        body: l10n.obSlide2Body,
                      ),
                      _SlidePage(
                        icon: Icons.photo_library_outlined,
                        backdrop: BackdropKind.flames,
                        title: l10n.obSlide3Title,
                        body: l10n.obSlide3Body,
                      ),
                    ].indexed)
                      _ParallaxPage(controller: _page, index: i, child: page),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AGQSpacing.gutter,
                  end: AGQSpacing.gutter,
                  bottom: AGQSpacing.xl,
                  top: AGQSpacing.md,
                ),
                child: Column(
                  children: [
                    _Dots(index: _index, count: _pages),
                    const SizedBox(height: AGQSpacing.lg),
                    AgqButton.primary(
                      label: _index >= _pages - 1
                          ? l10n.actionGetStarted
                          : l10n.actionContinue,
                      onTap: _next,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 3D page transition: a leaving page recedes and rotates away in
/// perspective; the incoming one arrives from depth. Matrix4 with a real
/// perspective entry — the 0-KB 3D this product is built on (07 §10).
class _ParallaxPage extends StatelessWidget {
  const _ParallaxPage({
    required this.controller,
    required this.index,
    required this.child,
  });

  final PageController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MotionScope.of(context).reduced;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        double delta = 0;
        if (!reduced &&
            controller.hasClients &&
            controller.position.haveDimensions) {
          delta = ((controller.page ?? 0) - index).clamp(-1.0, 1.0);
        }
        if (delta == 0) return child!;
        // Depth without shear: the leaving page recedes (scale + drift) and
        // dims; NOTHING rotates - the Alam and Nastaliq may never be sheared
        // (brief restraint rule 4, 06 section 9.4 rule 7). Drift follows the
        // reading direction; collapsed entirely under reduce-motion.
        final drift = 36.0 * delta * (rtl ? 1 : -1);
        return Transform.translate(
          offset: Offset(drift, 0),
          child: Transform.scale(
            scale: 1.0 - 0.06 * delta.abs(),
            child: Opacity(
              opacity: (1 - delta.abs() * 0.40).clamp(0.0, 1.0),
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({required this.onLogin, this.onDevSkip});

  final VoidCallback onLogin;
  final VoidCallback? onDevSkip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Backdrop(
      kind: BackdropKind.skyline,
      image: 'welcome_bg.jpg',
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: AGQInsets.screen,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // The splash's Alam flies here (FR-063) and stays, quietly, above
                  // the name it stands for.
                  const Hero(
                    tag: 'alam',
                    child: SizedBox(
                      width: 88,
                      height: 100,
                      child: CustomPaint(painter: _StaticMarkPainter()),
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.xl),
                  // The organisation's own Urdu name, set large in Nastaliq — the
                  // most beautiful asset this brand owns, treated as the hero.
                  StaggerIn(
                    index: 1,
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        l10n.brandNameUrdu,
                        textAlign: TextAlign.center,
                        style: AGQTokens.of(context).typography.urTitle
                            .copyWith(fontSize: 34, color: AGQColors.fg),
                      ),
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.md),
                  StaggerIn(
                    index: 3,
                    child: Center(
                      child: Eyebrow(
                        text: l10n.appTitle,
                        align: TextAlign.center,
                      ),
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.section),
                  StaggerIn(
                    index: 5,
                    child: Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AGQSpacing.lg,
                        vertical: AGQSpacing.md,
                      ),
                      child: Text(
                        l10n.welcomeTagline,
                        textAlign: TextAlign.center,
                        style: AGQTypography.bodyLg.copyWith(
                          color: AGQColors.fgSecondary,
                          height: 1.8,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AGQSpacing.xl),
                  StaggerIn(
                    index: 7,
                    child: TextButton(
                      onPressed: onLogin,
                      child: Text(
                        l10n.alreadyHaveAccount,
                        style: AGQTypography.body.copyWith(
                          color: AGQColors.accentOn(AGQColors.bg),
                        ),
                      ),
                    ),
                  ),
                  if (onDevSkip != null)
                    StaggerIn(
                      index: 9,
                      child: TextButton(
                        onPressed: onDevSkip,
                        child: Text(
                          'Developer: skip everything →', // dev builds only
                          style: AGQTypography.bodySm.copyWith(
                            color: AGQColors.fgQuaternary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `LNG` — each option is rendered in its own script, its own typeface and
/// its own direction, so a reader recognises their language without reading
/// a word of any other (spec §3.3).
/// Centres its child while it fits and scrolls it when it does not — the
/// onboarding pages are centred compositions inside a PageView, which
/// overflows rather than scrolls when the viewport gets short.
class _ScrollSafe extends StatelessWidget {
  const _ScrollSafe({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: AGQInsets.screen,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            // The gutter is inside the scroll view, so the centring box must
            // discount it or the content sits low by that much.
            minHeight: (constraints.maxHeight - AGQSpacing.xl * 2).clamp(
              0.0,
              double.infinity,
            ),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _LanguagePage extends ConsumerWidget {
  const _LanguagePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(localeControllerProvider);
    final tokens = _LanguageOption.styles();

    // Scrolls only when it must: the three language cards plus the flow's
    // own bottom chrome need ~465 dp, which a resized desktop window or a
    // split-screen phone can drop below (the welcome page carries the same
    // guard).
    return _ScrollSafe(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            l10n.chooseLanguageTitle,
            textAlign: TextAlign.center,
            style: AGQTypography.h2.copyWith(color: AGQColors.fg),
          ),
          const SizedBox(height: AGQSpacing.sm),
          Text(
            l10n.chooseLanguageSubtitle,
            textAlign: TextAlign.center,
            style: AGQTypography.bodySm.copyWith(color: AGQColors.fgTertiary),
          ),
          const SizedBox(height: AGQSpacing.section),
          for (final option in tokens) ...[
            _LanguageOption(
              option: option,
              selected: current == option.language,
              onTap: () => ref
                  .read(localeControllerProvider.notifier)
                  .set(option.language),
            ),
            const SizedBox(height: AGQSpacing.md),
          ],
        ],
      ),
    );
  }
}

class _LanguageOptionSpec {
  const _LanguageOptionSpec(
    this.language,
    this.label,
    this.style,
    this.direction,
  );

  final AppLanguage language;
  final String label;
  final TextStyle style;
  final TextDirection direction;
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _LanguageOptionSpec option;
  final bool selected;
  final VoidCallback onTap;

  /// The three options carry their OWN scripts — these labels never
  /// translate, so they come from constants + the ARB's invariant keys.
  static List<_LanguageOptionSpec> styles() => [
    _LanguageOptionSpec(
      AppLanguage.en,
      'English',
      AGQTypography.h3.copyWith(color: AGQColors.fg),
      TextDirection.ltr,
    ),
    _LanguageOptionSpec(
      AppLanguage.ur,
      'اردو',
      TextStyle(
        fontFamily: AGQFonts.gulzar,
        fontFamilyFallback: AGQFonts.fallback,
        fontSize: 19,
        height: 2.0,
        color: AGQColors.fg,
      ),
      TextDirection.rtl,
    ),
    _LanguageOptionSpec(
      AppLanguage.urLatn,
      'Roman Urdu',
      AGQTypography.h3.copyWith(color: AGQColors.fg),
      TextDirection.ltr,
    ),
  ];

  /// A large ghost of the option's own first letter, set in its own script —
  /// the card wears its identity as a watermark.
  String get _watermark => switch (option.language) {
    AppLanguage.en => 'A',
    AppLanguage.ur => 'ا',
    AppLanguage.urLatn => 'R',
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: option.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AGQRadii.card),
        child: AnimatedContainer(
          duration: AGQDur.quick,
          curve: AGQCurve.micro,
          constraints: const BoxConstraints(minHeight: 76),
          decoration: BoxDecoration(
            color: selected ? AGQColors.surface4 : AGQColors.surface2,
            borderRadius: BorderRadius.circular(AGQRadii.card),
            border: Border.all(
              color: selected ? AGQColors.red500 : AGQColors.hairline,
            ),
            gradient: selected
                ? const LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [AGQColors.redA08, AGQColors.transparent],
                  )
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AGQRadii.card),
            child: Stack(
              children: [
                PositionedDirectional(
                  end: AGQSpacing.sm,
                  top: AGQSpacing.xs,
                  bottom: AGQSpacing.xs,
                  child: IgnorePointer(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Text(
                        _watermark,
                        style: TextStyle(
                          fontFamily: option.language == AppLanguage.ur
                              ? AGQFonts.gulzar
                              : AGQFonts.inter,
                          fontSize: 40,
                          color: selected
                              ? AGQColors.redA18
                              : AGQColors.hairlineStrong,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: AGQInsets.card,
                  child: Row(
                    children: [
                      Expanded(
                        child: Directionality(
                          textDirection: option.direction,
                          child: Text(
                            option.label,
                            textAlign: TextAlign.start,
                            style: option.style,
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        duration: AGQDur.quick,
                        opacity: selected ? 1 : 0,
                        child: const Icon(
                          Icons.check_circle,
                          color: AGQColors.red400,
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlidePage extends StatelessWidget {
  const _SlidePage({
    required this.icon,
    required this.backdrop,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final BackdropKind backdrop;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final ur = lookupAppLocalizations(const Locale('ur'));
    final l10nHere = AppLocalizations.of(context);
    final watermark = title == l10nHere.obSlide1Title
        ? ur.navMajalis
        : title == l10nHere.obSlide2Title
        ? ur.navNohas
        : ur.navGallery;

    return Backdrop(
      kind: backdrop,
      image: switch (backdrop) {
        BackdropKind.flags => 'slide_majalis.jpg',
        BackdropKind.skyline => 'slide_nohas.jpg',
        BackdropKind.flames => 'slide_gallery.jpg',
      },
      child: Stack(
        children: [
          PositionedDirectional(
            top: AGQSpacing.xl,
            end: AGQSpacing.md,
            start: AGQSpacing.section,
            child: IgnorePointer(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: SizedBox(
                  height: 120,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    alignment: AlignmentDirectional.topEnd,
                    child: Text(
                      watermark,
                      style: const TextStyle(
                        fontFamily: AGQFonts.gulzar,
                        fontFamilyFallback: [
                          AGQFonts.nastaliqFallback,
                          AGQFonts.naskh,
                        ],
                        fontSize: 64,
                        color: AGQColors.hairlineStrong,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          _ScrollSafe(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // The mockup's circular icon chip: hairline ring, crimson
                // glyph.
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AGQColors.redA08,
                    border: Border.all(color: AGQColors.redA18, width: 1.5),
                  ),
                  child: Icon(icon, size: 36, color: AGQColors.red300),
                ),
                const SizedBox(height: AGQSpacing.section),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AGQTypography.h1.copyWith(color: AGQColors.fg),
                ),
                const SizedBox(height: AGQSpacing.md),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: AGQTypography.body.copyWith(
                    color: AGQColors.fgSecondary,
                    height: 1.7,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.index, required this.count});

  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: AGQDur.quick,
            curve: AGQCurve.standard,
            margin: const EdgeInsetsDirectional.symmetric(horizontal: 3),
            width: i == index ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == index ? AGQColors.red400 : AGQColors.fgQuaternary,
              borderRadius: BorderRadius.circular(AGQRadii.badge),
            ),
          ),
      ],
    );
  }
}

/// The settled Alam for Hero destinations: fully drawn, flat silver — the
/// sheen belongs to the splash alone.
class _StaticMarkPainter extends CustomPainter {
  const _StaticMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..shader = AGQGradients.alamSimple.createShader(Offset.zero & size);
    canvas.drawPath(AlamMark.path(size), paint);
  }

  @override
  bool shouldRepaint(_StaticMarkPainter old) => false;
}
