import 'dart:ui' show FragmentShader;

import '../../../core/brand/alam_mark.dart';
import '../../../core/motion/motion_scope.dart';
import '../../../core/widgets/eyebrow.dart';
import '../../../core/perf/perf.dart';
import '../../../core/shaders/shader_cache.dart';
import '../../../core/widgets/backdrops.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/tokens/colors.dart';
import '../../../theme/tokens/curves.dart';
import '../../../theme/tokens/durations.dart';
import '../../../theme/tokens/gradients.dart';
import '../../../theme/tokens/radii.dart';
import '../../../theme/tokens/spacing.dart';
import '../../../theme/tokens/type.dart';
import '../../../ui/ui.dart';

/// `SPL` — docs/02-SPECIFICATION.md §3.1.
///
/// The mark draws itself along its own path over 1100 ms with a single silver
/// sheen at t = 0.75, settles 1.04 → 1.00, and the wordmark + identity line
/// fade up at +900 ms. Minimum 1400 ms, maximum 1800 ms (FR-061); no progress
/// indicator, no percentage (AC-SPL-2: the mark never spins, never loops).
///
/// Reduce-motion (07 §6): the path is drawn complete and fades in over
/// 150 ms; the wordmark cross-fades; nothing is removed.
///
/// ⚠ INTERIM MARK. The path below is a deliberately abstract standard — a
/// pole, finial and banner arcs — NOT the organisation's Alam. The real Alam
/// is sacred iconography and is traced from the client's own vector when it
/// arrives, never invented (contract §7). Tracked in docs/16 §K follow-ups.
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

  late final AnimationController _c;

  // Phases, as fractions of the 1800 ms controller (spec §3.1).
  static const _drawEnd = 1100 / 1800;
  static const _sheenStart = 825 / 1800; // t = 0.75 of the draw
  static const _sheenEnd = 1250 / 1800;
  static const _settleEnd = 1500 / 1800;
  static const _textStart = 900 / 1800;
  static const _textEnd = 1520 / 1800; // 620 ms fade

  late final Animation<double> _draw;
  late final Animation<double> _sheen;
  late final Animation<double> _settle;
  late final Animation<double> _text;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: _total);
    _draw = CurvedAnimation(
      parent: _c,
      curve: const Interval(0, _drawEnd, curve: AGQCurve.glide),
    );
    _sheen = CurvedAnimation(
      parent: _c,
      curve: const Interval(_sheenStart, _sheenEnd, curve: AGQCurve.signature),
    );
    _settle = CurvedAnimation(
      parent: _c,
      curve: const Interval(_drawEnd, _settleEnd, curve: AGQCurve.standard),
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
        // Drawn complete, faded in over 150 ms - then HELD: FR-061's
        // 1400 ms minimum applies to every path, so the handoff beat is
        // identical with and without motion.
        _reduced = true;
        _c.value = _settleEnd;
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
    // FR-063 becomes a Hero flight once WEL exists; until then a 420 ms fade.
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
    final tier = MotionScope.of(context).tier;
    // The mark is never mirrored (spec §3.1 RTL); the sheen travels with the
    // reading direction instead (07 §8.1).
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: AGQColors.bgMarketing,
      body: Backdrop(
        kind: BackdropKind.skyline,
        image: 'splash_bg.jpg',
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final scale = 1.04 - 0.04 * _settle.value;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: scale,
                    child: Hero(
                      tag: 'alam',
                      child: SizedBox(
                        width: 200,
                        height: 220, // grain plate + mark, within budget
                        child: CustomPaint(
                          // The grain plate breathes life into the black behind
                          // the mark — tier A only, bounded (07 §8.2).
                          painter: tier == DeviceTier.a
                              ? _GrainPlatePainter(
                                  shader: ShaderCache.grainVignette,
                                  time: _c.value * 1.8,
                                )
                              : null,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: 20,
                              vertical: 14,
                            ),
                            child: CustomPaint(
                              painter: _StandardMarkPainter(
                                progress: _draw.value,
                                sweep: -0.30 + 1.60 * _sheen.value,
                                rtl: rtl,
                                // Tier C: flat silver gradient (07 §7).
                                shader: tier == DeviceTier.c
                                    ? null
                                    : ShaderCache.alamSheen,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  Opacity(
                    opacity: _text.value,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - _text.value)),
                      child: ExcludeSemantics(
                        // Animated copy is excluded; the static Semantics
                        // sibling below speaks (06 §9.4 rule 9). The lockup
                        // mirrors the logo plate: the red badge carrying the
                        // white Urdu name, the identity line beneath.
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: AGQSpacing.gutter,
                                vertical: AGQSpacing.sm,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  AGQRadii.chip,
                                ),
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [AGQColors.red500, AGQColors.red600],
                                ),
                                border: const Border(
                                  top: BorderSide(
                                    color: AGQColors.hairlineEmphasis,
                                  ),
                                ),
                              ),
                              child: Directionality(
                                textDirection: TextDirection.rtl,
                                child: Text(
                                  l10n.brandNameUrdu,
                                  style: TextStyle(
                                    fontFamily: AGQFonts.naskh,
                                    fontVariations: const [
                                      FontVariation('wght', 700),
                                    ],
                                    fontSize: 19,
                                    height: 1.6,
                                    color: AGQColors.fg,
                                  ),
                                ),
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
                  Semantics(
                    label: l10n.appTitle,
                    child: const SizedBox.shrink(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Draws the interim standard mark as a trim-path stroke, shaded by the
/// alam_sheen fragment shader on tiers A/B and by a flat silver gradient on
/// tier C. Dumb painter: every value arrives from the widget.
class _StandardMarkPainter extends CustomPainter {
  const _StandardMarkPainter({
    required this.progress,
    required this.sweep,
    required this.rtl,
    required this.shader,
  });

  /// 0..1 portion of the path that is drawn.
  final double progress;

  /// Sheen head position, -0.30 .. 1.30.
  final double sweep;

  final bool rtl;
  final FragmentShader? shader;

  static Path _mark(Size s) => AlamMark.path(s);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    final s = shader;
    if (s != null) {
      s
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, sweep)
        ..setFloat(3, rtl ? 1.2217 : 1.9199) // 70 deg RTL / 110 deg LTR
        ..setFloat(4, 1.0) // uMetalMix
        ..setFloat(5, 0.0) // uMinLum - graphics, not text
        ..setFloat(6, 1.0); // uOpacity
      paint.shader = s;
    } else {
      // Physical, not Directional, deliberately: the mark itself is never
      // mirrored (spec 3.1 RTL), so its light always falls the same way -
      // and a raw Canvas has no Directionality to resolve against.
      // The committed silver ramp (the brief's own stops) - physical
      // alignment deliberately: the mark is never mirrored.
      paint.shader = AGQGradients.alamSimple.createShader(Offset.zero & size);
    }

    // The standard RISES: a wipe reveal from the base upward, in step with
    // the old draw-on timing. A filled silhouette cannot trim-path, and a
    // half-drawn sacred mark must never look broken - the wipe keeps every
    // revealed part whole.
    final t = progress.clamp(0.0, 1.0);
    canvas.save();
    if (t < 1) {
      canvas.clipRect(
        Rect.fromLTWH(0, size.height * (1 - t), size.width, size.height * t),
      );
    }
    canvas.drawPath(_mark(size), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StandardMarkPainter old) =>
      old.progress != progress ||
      old.sweep != sweep ||
      old.rtl != rtl ||
      old.shader != shader;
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
