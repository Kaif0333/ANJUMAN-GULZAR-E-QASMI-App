import 'dart:ui' show FragmentShader;

import '../../../core/brand/brand_wordmark.dart';
import '../../../core/brand/logo_mark.dart';
import '../../../core/motion/motion_scope.dart';
import '../../../core/perf/perf.dart';
import '../../../core/shaders/shader_cache.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../ui/ui.dart';

/// `SPL` — docs/02-SPECIFICATION.md §3.1, as amended by ADR-0021 D9.
///
/// The logo is the client's own artwork now, not a path, so the draw-on is
/// re-thought for a bitmap and keeps the brief's restraint: the mark arrives
/// on a composed fade while it settles 1.04 → 1.00, a single silver sheen
/// crosses the standard at t = 0.75 of the arrival, and the wordmark with the
/// identity line rise beneath it at +900 ms. Minimum 1400 ms, maximum 1800 ms
/// (FR-061); no progress indicator, no percentage, and the mark never spins
/// or loops (AC-SPL-2).
///
/// Cost on a budget phone: one image, one `ScaleTransition`, and — on tiers
/// A/B only — one `ShaderMask` the size of the mark for the 425 ms the sheen
/// is alive. Tier C gets fade and settle, nothing else. Reduce-motion
/// (07 §6): the mark is simply there; the wordmark cross-fades in over
/// 150 ms; nothing is removed.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.next});

  /// Builds the destination once the splash completes (WEL or HOM per
  /// FR-003; the caller owns that decision).
  final WidgetBuilder next;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _total = Duration(milliseconds: 1800);

  /// The mark's width on the splash; the welcome page receives it at 120.
  static const _markSize = 200.0;

  late final AnimationController _c;

  // Phases, as fractions of the 1800 ms controller (spec §3.1).
  static const _fadeEnd = 700 / 1800; // the mark is fully present
  static const _settleEnd = 1100 / 1800; // the old draw window: 1.04 → 1.00
  static const _sheenStart = 825 / 1800; // t = 0.75 of the arrival
  static const _sheenEnd = 1250 / 1800;
  static const _textStart = 900 / 1800;
  static const _textEnd = 1520 / 1800; // 620 ms fade

  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<double> _sheen;
  late final Animation<double> _text;

  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The logo is a 200 KB bitmap; decoded lazily it would flash the
    // silhouette fallback for a frame or two on the very first launch.
    if (!_precached) {
      _precached = true;
      precacheImage(const AssetImage(LogoMark.asset), context);
    }
  }

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: _total);
    _fade = CurvedAnimation(
      parent: _c,
      curve: const Interval(0, _fadeEnd, curve: AGQCurve.entrance),
    );
    _scale = Tween<double>(begin: 1.04, end: 1.0).animate(
      CurvedAnimation(
        parent: _c,
        curve: const Interval(0, _settleEnd, curve: AGQCurve.standard),
      ),
    );
    _sheen = CurvedAnimation(
      parent: _c,
      curve: const Interval(_sheenStart, _sheenEnd, curve: AGQCurve.signature),
    );
    _text = CurvedAnimation(
      parent: _c,
      curve: const Interval(_textStart, _textEnd, curve: AGQCurve.entrance),
    );
    _c.addStatusListener((status) {
      // ONLY the full-motion path may hand off on completion. animateTo
      // reports `completed` when ANY forward simulation finishes, not just
      // one that reached 1.0 — and with OS animations disabled Flutter also
      // scales the duration by 0.05, so the reduced path's 150 ms fade ends
      // in ~8 ms. Handing off there would flash the splash for one frame
      // and break FR-061's 1400 ms floor for exactly the users who most
      // need a steady screen.
      if (status == AnimationStatus.completed && !_reduced) _handoff();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MotionScope.of(context).reduced) {
        // The mark is simply present (the sheen has already passed), the
        // wordmark fades in over 150 ms - then HELD: FR-061's 1400 ms
        // minimum applies to every path, so the handoff beat is identical
        // with and without motion.
        _reduced = true;
        _c.value = _sheenEnd;
        _c.animateTo(_textEnd, duration: const Duration(milliseconds: 150));
        Future<void>.delayed(const Duration(milliseconds: 1400), () {
          if (mounted) _handoff();
        });
      } else {
        _c.forward();
      }
    });
  }

  /// Set before the reduced-motion animation starts, so the status listener
  /// can tell the two paths apart.
  bool _reduced = false;
  bool _handedOff = false;

  void _handoff() {
    if (!mounted || _handedOff) return;
    _handedOff = true;
    // FR-063: the mark flies to the welcome page as a Hero; the rest of the
    // screen cross-fades over 420 ms.
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: AGQDur.reveal,
        pageBuilder: (context, _, _) => widget.next(context),
        transitionsBuilder: (context, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: AGQCurve.arrive),
          child: child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Tier via MotionScope, which always exists (installed in the MaterialApp
    // builder) — PerfScope is absent in widget tests.
    final scope = MotionScope.of(context);
    final tier = scope.tier;
    // The mark is never mirrored (spec §3.1 RTL); the sheen travels with the
    // reading direction instead (07 §8.1).
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final sheenAllowed = !scope.reduced && tier != DeviceTier.c;

    return Scaffold(
      backgroundColor: AGQColors.bgMarketing,
      body: Backdrop(
        kind: BackdropKind.skyline,
        image: 'splash_bg.jpg',
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ScaleTransition(
                scale: _scale,
                child: FadeTransition(
                  opacity: _fade,
                  child: Hero(
                    tag: 'alam',
                    child: SizedBox(
                      width: _markSize + 40,
                      height: _markSize * LogoMark.aspect + 28,
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (context, child) => CustomPaint(
                          // The grain plate breathes life into the black
                          // behind the mark — tier A only, bounded (07 §8.2).
                          painter: tier == DeviceTier.a
                              ? _GrainPlatePainter(
                                  shader: ShaderCache.grainVignette,
                                  time: _c.value * 1.8,
                                )
                              : null,
                          child: child,
                        ),
                        child: Center(
                          child: _SheenMark(
                            size: _markSize,
                            sweep: sheenAllowed ? _sheen : null,
                            rtl: rtl,
                            glow: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AGQSpacing.section),
              AnimatedBuilder(
                animation: _text,
                builder: (context, child) => Opacity(
                  opacity: _text.value,
                  child: Transform.translate(
                    offset: Offset(0, 14 * (1 - _text.value)),
                    child: child,
                  ),
                ),
                child: ExcludeSemantics(
                  // Animated copy is excluded; the static Semantics sibling
                  // below speaks (06 §9.4 rule 9). The badge on the logo
                  // already carries the Urdu name as artwork, so beneath it
                  // sits the full name in the member's own language and the
                  // identity line — nothing the logo already says (D6).
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AGQSpacing.section,
                    ),
                    child: Column(
                      children: [
                        const BrandWordmark.full(align: TextAlign.center),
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
              Semantics(label: l10n.appTitle, child: const SizedBox.shrink()),
            ],
          ),
        ),
      ),
    );
  }
}

/// The logo with the brief's silver sheen laid over it as a gradient mask —
/// a band of light crossing the standard once, at the 110° lean the brief
/// specifies (70° in RTL), clipped to the silver so the badge never flashes.
///
/// Built once; only the band's stops move, driven by [sweep]. Null [sweep]
/// (tier C, reduce-motion) renders the plain mark with no mask at all.
class _SheenMark extends StatelessWidget {
  const _SheenMark({
    required this.size,
    required this.sweep,
    required this.rtl,
    required this.glow,
  });

  final double size;
  final Animation<double>? sweep;
  final bool rtl;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final mark = LogoMark(size: size, glow: glow);
    final sweep = this.sweep;
    if (sweep == null) return mark;

    // The same mark again, masked to the band and laid over itself: srcIn
    // keeps the band only where the bitmap has alpha, so the light falls on
    // the metal and nothing else. A second small image layer beats a blur
    // or a full-screen shader on every phone this ships to.
    return Stack(
      children: [
        mark,
        Positioned.fill(
          child: ClipRect(
            clipper: const _TopFractionClipper(LogoMark.alamExtent),
            child: AnimatedBuilder(
              animation: sweep,
              builder: (context, child) {
                // Head position −0.30 → 1.30 with a ±0.10 band: the brief's
                // tight 40/50/60 % stops, parked off the mark at both ends.
                final head = -0.30 + 1.60 * sweep.value;
                double stop(double v) => v.clamp(0.0, 1.0);
                return ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (bounds) => LinearGradient(
                    // CSS 110°: left to right with a 20° lean. Mirrored for
                    // RTL so the light travels with the reading direction.
                    begin: Alignment(rtl ? 0.94 : -0.94, -0.34),
                    end: Alignment(rtl ? -0.94 : 0.94, 0.34),
                    colors: const [
                      AGQColors.transparent,
                      AGQColors.sheenHighlight,
                      AGQColors.transparent,
                    ],
                    stops: [stop(head - 0.10), stop(head), stop(head + 0.10)],
                  ).createShader(bounds),
                  child: child,
                );
              },
              child: LogoMark(size: size),
            ),
          ),
        ),
      ],
    );
  }
}

/// Clips to the top [fraction] of the box.
class _TopFractionClipper extends CustomClipper<Rect> {
  const _TopFractionClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width, size.height * fraction);

  @override
  bool shouldReclip(_TopFractionClipper old) => old.fraction != fraction;
}

class _GrainPlatePainter extends CustomPainter {
  const _GrainPlatePainter({required this.shader, required this.time});

  final FragmentShader? shader;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final s = shader;
    if (s == null) return;
    s
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time)
      ..setFloat(3, 0.045) // uGrain
      ..setFloat(4, 0.55) // uVignette
      ..setFloat(5, 0.35) // uVigStart
      ..setFloat(6, 15.0) // uSeed
      ..setFloat(7, 1.0); // uOpacity
    canvas.drawRect(Offset.zero & size, Paint()..shader = s);
  }

  @override
  bool shouldRepaint(_GrainPlatePainter old) =>
      old.time != time || old.shader != shader;
}
