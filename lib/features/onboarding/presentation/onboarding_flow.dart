import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/brand/alam_mark.dart';
import '../../../core/motion/stagger_in.dart';
import '../../../theme/tokens/gradients.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/prefs/prefs.dart';
import '../../../l10n/generated/app_localizations.dart';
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
  const OnboardingFlow({super.key, required this.onDone});

  /// Called with the exit intent: `true` = register, `false` = login.
  final void Function(bool register) onDone;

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
      body: SafeArea(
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
                    ),
                    const _LanguagePage(),
                    _SlidePage(
                      icon: Icons.event_note_outlined,
                      title: l10n.obSlide1Title,
                      body: l10n.obSlide1Body,
                    ),
                    _SlidePage(
                      icon: Icons.menu_book_outlined,
                      title: l10n.obSlide2Title,
                      body: l10n.obSlide2Body,
                    ),
                    _SlidePage(
                      icon: Icons.photo_library_outlined,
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
                  _PrimaryButton(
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
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        double delta = 0;
        if (controller.hasClients && controller.position.haveDimensions) {
          delta = ((controller.page ?? 0) - index).clamp(-1.0, 1.0);
        }
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.001) // perspective — the 07 §10 range
          ..rotateY(-0.35 * delta)
          ..translateByDouble(-40.0 * delta, 0, 80.0 * delta.abs(), 1);
        return Transform(
          transform: matrix,
          alignment: Alignment.center,
          child: Opacity(
            opacity: (1 - delta.abs() * 0.45).clamp(0.0, 1.0),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: AGQInsets.screen,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // The splash's Alam flies here (FR-063) and stays, quietly, above
          // the welcome copy.
          const Hero(
            tag: 'alam',
            child: SizedBox(
              width: 96,
              height: 112,
              child: CustomPaint(painter: _StaticMarkPainter()),
            ),
          ),
          const SizedBox(height: AGQSpacing.section),
          StaggerIn(
            index: 1,
            child: Text(
              l10n.welcomeTitle,
              textAlign: TextAlign.center,
              style: AGQTypography.h1.copyWith(color: AGQColors.fg),
            ),
          ),
          const SizedBox(height: AGQSpacing.lg),
          StaggerIn(
            index: 3,
            child: Text(
              l10n.welcomeTagline,
              textAlign: TextAlign.center,
              style: AGQTypography.bodyLg.copyWith(
                color: AGQColors.fgSecondary,
              ),
            ),
          ),
          const SizedBox(height: AGQSpacing.section),
          StaggerIn(
            index: 5,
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
        ],
      ),
    );
  }
}

/// `LNG` — each option is rendered in its own script, its own typeface and
/// its own direction, so a reader recognises their language without reading
/// a word of any other (spec §3.3).
class _LanguagePage extends ConsumerWidget {
  const _LanguagePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(localeControllerProvider);
    final tokens = _LanguageOption.styles();

    return Padding(
      padding: AGQInsets.screen,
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
          constraints: const BoxConstraints(minHeight: 64),
          padding: AGQInsets.card,
          decoration: BoxDecoration(
            color: selected ? AGQColors.surface4 : AGQColors.surface2,
            borderRadius: BorderRadius.circular(AGQRadii.card),
            border: Border.all(
              color: selected ? AGQColors.red500 : AGQColors.hairline,
            ),
          ),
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
      ),
    );
  }
}

class _SlidePage extends StatelessWidget {
  const _SlidePage({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AGQInsets.screen,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AGQColors.surface3,
              borderRadius: BorderRadius.circular(AGQRadii.cardLg),
              border: Border.all(color: AGQColors.hairline),
            ),
            child: Icon(icon, size: 40, color: AGQColors.silver),
          ),
          const SizedBox(height: AGQSpacing.section),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AGQTypography.h2.copyWith(color: AGQColors.fg),
          ),
          const SizedBox(height: AGQSpacing.md),
          Text(
            body,
            textAlign: TextAlign.center,
            style: AGQTypography.body.copyWith(color: AGQColors.fgSecondary),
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

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onTap});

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

/// The settled Alam for Hero destinations: fully drawn, flat silver — the
/// sheen belongs to the splash alone.
class _StaticMarkPainter extends CustomPainter {
  const _StaticMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = AGQGradients.alamSimple.createShader(Offset.zero & size);
    canvas.drawPath(AlamMark.path(size), paint);
  }

  @override
  bool shouldRepaint(_StaticMarkPainter old) => false;
}
