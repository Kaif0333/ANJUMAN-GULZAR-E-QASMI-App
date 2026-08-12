import 'dart:ui' show FragmentShader;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/motion/motion_scope.dart';
import '../../../core/shaders/shader_cache.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';
import '../../gallery/presentation/gallery_screen.dart';
import '../../nohas/presentation/noha_library_screen.dart';

/// The tiered app shell — ADR-0001 made real.
///
/// Five destinations: Home · Majalis · Nohas · Gallery · More. Nohas and
/// Gallery earn permanent slots because they are the two things every member
/// can ALWAYS use. Locked destinations stay VISIBLE with a quiet lock glyph —
/// tapping one opens the respectful locked-feature sheet, never an error,
/// never a dead end (spec §2b).
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  static const _gated = {1}; // Majalis; More rows gate individually.

  void _onDestination(int i) {
    final approved = ref.read(authStateProvider).isApproved;
    if (!approved && _gated.contains(i)) {
      _showLockedSheet();
      return; // the selection does not move
    }
    setState(() => _index = i);
  }

  void _showLockedSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => Padding(
        padding: AGQInsets.cardHero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.lock_outline,
              size: 32,
              color: AGQColors.fgTertiary,
            ),
            const SizedBox(height: AGQSpacing.lg),
            Text(
              l10n.lockedFeatureTitle,
              textAlign: TextAlign.center,
              style: AGQTypography.h3.copyWith(color: AGQColors.fg),
            ),
            const SizedBox(height: AGQSpacing.sm),
            Text(
              l10n.lockedFeatureBody,
              textAlign: TextAlign.center,
              style: AGQTypography.bodySm.copyWith(
                color: AGQColors.fgSecondary,
              ),
            ),
            const SizedBox(height: AGQSpacing.lg),
            _PendingChip(label: l10n.statusPending),
            const SizedBox(height: AGQSpacing.sm),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final approved = ref.watch(authStateProvider).isApproved;

    final pages = [
      const _HomeTab(),
      const SizedBox.shrink(), // Majalis — unreachable while gated
      const NohaLibraryScreen(),
      const GalleryScreen(),
      const _MoreTab(),
    ];

    NavigationDestination dest(
      IconData icon,
      IconData active,
      String label, {
      bool locked = false,
    }) {
      return NavigationDestination(
        icon: locked
            ? Badge(
                backgroundColor: AGQColors.transparent,
                label: const Icon(
                  Icons.lock,
                  size: 10,
                  color: AGQColors.fgQuaternary,
                ),
                child: Icon(icon),
              )
            : Icon(icon),
        selectedIcon: Icon(active),
        label: label,
      );
    }

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: AGQColors.navScrimFlat,
          indicatorColor: AGQColors.redA18,
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? AGQColors.red400
                  : AGQColors.fgTertiary,
            ),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => AGQTypography.micro.copyWith(
              color: states.contains(WidgetState.selected)
                  ? AGQColors.fg
                  : AGQColors.fgTertiary,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _onDestination,
          destinations: [
            dest(Icons.home_outlined, Icons.home, l10n.navHome),
            dest(
              Icons.event_note_outlined,
              Icons.event_note,
              l10n.navMajalis,
              locked: !approved,
            ),
            dest(Icons.menu_book_outlined, Icons.menu_book, l10n.navNohas),
            dest(
              Icons.photo_library_outlined,
              Icons.photo_library,
              l10n.navGallery,
            ),
            dest(Icons.more_horiz, Icons.more_horiz, l10n.navMore),
          ],
        ),
      ),
    );
  }
}

/// Home for the pending tier: the application status card — the screen that
/// decides whether this app succeeds (spec §2b). No spinner, no percentage,
/// no fake ETA. The ember behind it is the product's ONE infinite animation.
class _HomeTab extends ConsumerWidget {
  const _HomeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: ListView(
        padding: AGQInsets.screen,
        children: [
          const SizedBox(height: AGQSpacing.lg),
          Text(
            l10n.greeting,
            style: AGQTypography.h1.copyWith(color: AGQColors.fg),
          ),
          const SizedBox(height: AGQSpacing.xl),
          const _EmberStatusCard(),
        ],
      ),
    );
  }
}

class _EmberStatusCard extends StatefulWidget {
  const _EmberStatusCard();

  @override
  State<_EmberStatusCard> createState() => _EmberStatusCardState();
}

class _EmberStatusCardState extends State<_EmberStatusCard>
    with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final allowed = MotionScope.of(context).ambientAllowed;
    if (allowed && _c == null) {
      _c = AnimationController(vsync: this, duration: AGQDur.ambient)..repeat();
    } else if (!allowed) {
      _c?.dispose();
      _c = null;
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shader = ShaderCache.emberBloom;
    final controller = _c;

    final card = Container(
      padding: AGQInsets.cardHero,
      decoration: BoxDecoration(
        color: AGQColors.surface2,
        borderRadius: BorderRadius.circular(AGQRadii.cardLg),
        border: Border.all(color: AGQColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PendingChip(label: l10n.statusPending),
          const SizedBox(height: AGQSpacing.lg),
          Text(
            l10n.applicationUnderReviewTitle,
            style: AGQTypography.h2.copyWith(color: AGQColors.fg),
          ),
          const SizedBox(height: AGQSpacing.md),
          Text(
            l10n.applicationUnderReviewBody,
            style: AGQTypography.body.copyWith(color: AGQColors.fgSecondary),
          ),
        ],
      ),
    );

    // Tier C / reduce-motion: a static crimson hairline at 30 % (07 §6) —
    // the state is still marked, nothing moves.
    if (controller == null || shader == null) {
      return Stack(
        children: [
          card,
          PositionedDirectional(
            bottom: 0,
            start: AGQSpacing.gutter,
            end: AGQSpacing.gutter,
            child: Container(
              height: 2,
              color: AGQColors.red500.withValues(alpha: 0.30),
            ),
          ),
        ],
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => CustomPaint(
        foregroundPainter: _EmberPainter(
          shader: shader,
          time: controller.value * (AGQDur.ambient.inMilliseconds / 1000),
        ),
        child: card,
      ),
    );
  }
}

class _EmberPainter extends CustomPainter {
  const _EmberPainter({required this.shader, required this.time});

  final FragmentShader shader;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time)
      ..setFloat(3, 0.5) // uCenter.x
      ..setFloat(4, 1.15) // uCenter.y — the ember sits below the frame
      ..setFloat(5, 0.62) // uRadius
      ..setFloat(6, 0.16) // uIntensity
      ..setFloat(7, 0.784) // uColorCore #C8102E r
      ..setFloat(8, 0.063)
      ..setFloat(9, 0.180)
      ..setFloat(10, 0.902) // uColorEdge #E63946 r
      ..setFloat(11, 0.224)
      ..setFloat(12, 0.275);
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(AGQRadii.cardLg),
    );
    canvas
      ..save()
      ..clipRRect(rrect)
      ..drawRect(Offset.zero & size, Paint()..shader = shader)
      ..restore();
  }

  @override
  bool shouldRepaint(_EmberPainter old) =>
      old.time != time || old.shader != shader;
}

class _PendingChip extends StatelessWidget {
  const _PendingChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AGQSpacing.md,
        vertical: AGQSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AGQColors.redA08,
        borderRadius: BorderRadius.circular(AGQRadii.pill),
        border: Border.all(color: AGQColors.redA18),
      ),
      child: Text(
        label,
        style: AGQTypography.micro.copyWith(
          color: AGQColors.accentOn(AGQColors.surface2),
        ),
      ),
    );
  }
}

/// More: profile/settings/about now; Videos, Committee, Donations gated.
class _MoreTab extends ConsumerWidget {
  const _MoreTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final approved = ref.watch(authStateProvider).isApproved;

    Widget row(
      IconData icon,
      String label, {
      bool locked = false,
      VoidCallback? onTap,
    }) {
      return InkWell(
        onTap: locked
            ? () => (context.findAncestorStateOfType<_AppShellState>()!)
                  ._showLockedSheet()
            : onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AGQSpacing.rowMin),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AGQSpacing.gutter,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 24,
                color: locked ? AGQColors.fgQuaternary : AGQColors.fgTertiary,
              ),
              const SizedBox(width: AGQSpacing.lg),
              Expanded(
                child: Text(
                  label,
                  style: AGQTypography.body.copyWith(
                    color: locked ? AGQColors.fgTertiary : AGQColors.fg,
                  ),
                ),
              ),
              Icon(
                locked ? Icons.lock_outline : Icons.chevron_right,
                size: 20,
                color: AGQColors.fgQuaternary,
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      child: ListView(
        padding: const EdgeInsetsDirectional.only(top: AGQSpacing.lg),
        children: [
          row(Icons.person_outline, l10n.moreProfile, onTap: () {}),
          row(Icons.settings_outlined, l10n.moreSettings, onTap: () {}),
          row(Icons.play_circle_outline, l10n.moreVideos, locked: !approved),
          row(Icons.groups_outlined, l10n.moreCommittee, locked: !approved),
          row(
            Icons.volunteer_activism_outlined,
            l10n.moreDonation,
            locked: !approved,
          ),
          row(
            Icons.info_outline,
            l10n.moreAbout,
            onTap: () {
              showLicensePage(context: context, applicationName: l10n.appTitle);
            },
          ),
        ],
      ),
    );
  }
}
