import '../../theme/tokens/colors.dart';
import '../../theme/tokens/gradients.dart';
import '../../theme/tokens/radii.dart';
import '../../ui/ui.dart';

/// Painted cinematic backdrops — the app's "photography" until the
/// committee's real photographs arrive (which then layer straight on top).
///
/// Painted, not generated: AI imagery risks garbled pseudo-calligraphy and
/// wrong sacred architecture; a silhouette painting carries no such risk,
/// weighs nothing, stays perfectly on-palette, and reads as intentional.
enum BackdropKind {
  /// Tall mourning banners silhouetted in depth layers.
  flags,

  /// A distant dome-and-minaret skyline at dusk, pure silhouette.
  skyline,

  /// A gathering of small flames in the dark (bokeh discs).
  flames,
}

/// A full-bleed backdrop with the scrim that makes text sit on it.
///
/// [image] names a photo slot under assets/images/ (see
/// docs/IMAGE-PROMPTS.md): when the file exists it IS the scene; until then
/// the painted fallback renders. Dropping the file in is the only step.
class Backdrop extends StatelessWidget {
  const Backdrop({
    super.key,
    required this.kind,
    this.image,
    required this.child,
  });

  final BackdropKind kind;
  final String? image;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(gradient: AGQGradients.azadari),
        ),
        SceneLayer(kind: kind, image: image),
        // The readability scrim: content always sits on near-black.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.45, 1.0],
              colors: [
                AGQColors.scrimModal,
                Color(0x33000000),
                AGQColors.scrimModal,
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.kind);

  final BackdropKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    switch (kind) {
      case BackdropKind.flags:
        _flags(canvas, size);
      case BackdropKind.skyline:
        _skyline(canvas, size);
      case BackdropKind.flames:
        _flames(canvas, size);
    }
  }

  /// Layered banner silhouettes: far layer faintest, near layer darkest —
  /// depth the way a photograph carries it.
  void _flags(Canvas canvas, Size s) {
    final layers = [
      (0.14, [0.10, 0.34, 0.58, 0.82], 0.30, AGQColors.surface3),
      (0.20, [0.22, 0.50, 0.74], 0.22, AGQColors.surface1),
      (0.30, [0.06, 0.62, 0.90], 0.12, const Color(0xFF050505)),
    ];
    for (final (w, xs, top, color) in layers) {
      final paint = Paint()..color = color;
      for (final cx in xs) {
        final x = s.width * cx;
        final flagW = s.width * w;
        final flagTop = s.height * top;
        // pole
        canvas.drawRect(Rect.fromLTWH(x - 1, flagTop, 2.5, s.height), paint);
        // banner: a hanging pennant with a gently curved fly edge
        final path = Path()
          ..moveTo(x, flagTop)
          ..lineTo(x + flagW, flagTop + s.height * 0.015)
          ..quadraticBezierTo(
            x + flagW * 1.06,
            flagTop + s.height * 0.12,
            x + flagW * 0.86,
            flagTop + s.height * 0.24,
          )
          ..lineTo(x, flagTop + s.height * 0.20)
          ..close();
        canvas.drawPath(path, paint);
      }
    }
    // faint crimson ground-glow behind the nearest layer
    canvas.drawRect(
      Rect.fromLTWH(0, s.height * 0.72, s.width, s.height * 0.28),
      Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AGQColors.transparent, AGQColors.redA08],
            ).createShader(
              Rect.fromLTWH(0, s.height * 0.72, s.width, s.height * 0.28),
            ),
    );
  }

  /// Domes and minarets as pure black silhouette on the dusk gradient.
  void _skyline(Canvas canvas, Size s) {
    final paint = Paint()..color = const Color(0xFF060606);
    final base = s.height * 0.78;
    final path = Path()..moveTo(0, s.height);
    void minaret(double cx, double w, double h) {
      path
        ..lineTo(s.width * cx - w / 2, base)
        ..lineTo(s.width * cx - w / 2, base - h)
        ..quadraticBezierTo(
          s.width * cx,
          base - h - w * 1.6,
          s.width * cx + w / 2,
          base - h,
        )
        ..lineTo(s.width * cx + w / 2, base);
    }

    void dome(double cx, double w, double h) {
      path
        ..lineTo(s.width * cx - w / 2, base)
        ..lineTo(s.width * cx - w / 2, base - h * 0.35)
        ..cubicTo(
          s.width * cx - w / 2,
          base - h,
          s.width * cx + w / 2,
          base - h,
          s.width * cx + w / 2,
          base - h * 0.35,
        )
        ..lineTo(s.width * cx + w / 2, base);
      // finial
      canvas.drawRect(
        Rect.fromLTWH(
          s.width * cx - 1,
          base - h - s.height * 0.03,
          2,
          s.height * 0.03,
        ),
        paint,
      );
    }

    path.lineTo(0, base);
    minaret(0.12, s.width * 0.035, s.height * 0.16);
    dome(0.38, s.width * 0.26, s.height * 0.15);
    minaret(0.60, s.width * 0.03, s.height * 0.12);
    dome(0.78, s.width * 0.16, s.height * 0.10);
    minaret(0.93, s.width * 0.032, s.height * 0.14);
    path
      ..lineTo(s.width, base)
      ..lineTo(s.width, s.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  /// Small warm flames in the dark: soft discs at varying depths.
  void _flames(Canvas canvas, Size s) {
    const seeds = [
      (0.12, 0.78, 9.0, 0.55),
      (0.25, 0.84, 5.0, 0.35),
      (0.34, 0.74, 12.0, 0.75),
      (0.47, 0.86, 6.0, 0.40),
      (0.55, 0.79, 10.0, 0.60),
      (0.66, 0.88, 5.0, 0.30),
      (0.74, 0.76, 13.0, 0.80),
      (0.86, 0.83, 7.0, 0.45),
      (0.93, 0.77, 5.0, 0.35),
      (0.20, 0.66, 4.0, 0.25),
      (0.62, 0.68, 4.5, 0.25),
      (0.82, 0.64, 3.5, 0.20),
    ];
    for (final (cx, cy, r, a) in seeds) {
      final center = Offset(s.width * cx, s.height * cy);
      canvas.drawCircle(
        center,
        r * 3,
        Paint()
          ..color = AGQColors.red500.withValues(alpha: 0.10 * a)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = const Color(0xFFE8A13D).withValues(alpha: 0.85 * a)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.kind != kind;
}

/// Bare scene layer: the photo slot when its file exists, the painted scene
/// until then. Embeddable inside any surface (e.g. the majlis scrub plate).
class SceneLayer extends StatelessWidget {
  const SceneLayer({super.key, required this.kind, this.image});

  final BackdropKind kind;
  final String? image;

  @override
  Widget build(BuildContext context) {
    final painted = CustomPaint(
      painter: _BackdropPainter(kind),
      size: Size.infinite,
    );
    final name = image;
    if (name == null) return painted;
    return Image.asset(
      'assets/images/$name',
      fit: BoxFit.cover,
      // Until the client drops the file in, the painted scene stands in —
      // same frame, zero code changes when the image lands.
      errorBuilder: (_, _, _) => painted,
    );
  }
}

/// A scene sitting BEHIND a bounded block of content — the events section on
/// Home, say — rather than behind a whole screen.
///
/// Unlike [SceneBand] it sizes itself to its child, so it works inside a
/// scrolling list. Both edges dissolve into the page ground, so the block
/// reads as lit from behind rather than pasted onto a photograph, and the
/// scrim guarantees the content on top stays legible.
class ScenePanel extends StatelessWidget {
  const ScenePanel({
    super.key,
    required this.kind,
    this.image,
    this.opacity = 1.0,
    this.alignment = Alignment.center,
    this.lift = 1.0,
    required this.child,
  });

  final BackdropKind kind;
  final String? image;

  /// How present the scene is. Prefer leaving this at 1.0 and letting the
  /// scrim do the readability work — dimming a night photograph and then
  /// scrimming it multiplies into pure black.
  final double opacity;

  /// Which slice of the photograph survives the cover crop. Night scenes
  /// carry their subject in the middle band and empty sky at the edges, so
  /// the default is `center`, not `topCenter`.
  final Alignment alignment;

  /// Exposure lift for scenes shot near-black. 1.0 is untouched; ~1.6 gives
  /// a night shrine enough presence to read behind content without turning
  /// the sky grey.
  final double lift;

  final Widget child;

  /// Raises exposure without touching hue: a plain per-channel gain, so the
  /// crimson stays crimson and only the darkness gives way.
  Widget _lifted(Widget scene) {
    if (lift == 1.0) return scene;
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(<double>[
        lift, 0, 0, 0, 0, //
        0, lift, 0, 0, 0, //
        0, 0, lift, 0, 0, //
        0, 0, 0, 1, 0, //
      ]),
      child: scene,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Sized to the child by the loose-fit Positioned.fill below.
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AGQRadii.cardLg),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Opacity(
                    opacity: opacity,
                    child: _lifted(
                      _AlignedScene(
                        kind: kind,
                        image: image,
                        alignment: alignment,
                      ),
                    ),
                  ),
                  // Readability scrim. Light in the middle band on purpose:
                  // the scene has to actually be SEEN there. The cards on
                  // top carry their own surface and hairline, so they hold
                  // against a lit dome without needing the photograph
                  // crushed to black. Both edges still dissolve into the
                  // page so the panel has no seam.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.18, 0.82, 1.0],
                        colors: [
                          AGQColors.bg,
                          Color(0x40000000),
                          Color(0x40000000),
                          AGQColors.bg,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// [SceneLayer] with control over which part of the photograph survives the
/// cover crop.
class _AlignedScene extends StatelessWidget {
  const _AlignedScene({
    required this.kind,
    required this.image,
    required this.alignment,
  });

  final BackdropKind kind;
  final String? image;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final painted = CustomPaint(
      painter: _BackdropPainter(kind),
      size: Size.infinite,
    );
    final name = image;
    if (name == null) return painted;
    return Image.asset(
      'assets/images/$name',
      fit: BoxFit.cover,
      alignment: alignment,
      errorBuilder: (_, _, _) => painted,
    );
  }
}

/// Back-compat name used by embedding sites.
class ScenePaint extends StatelessWidget {
  const ScenePaint({super.key, required this.kind, this.image});

  final BackdropKind kind;
  final String? image;

  @override
  Widget build(BuildContext context) => SceneLayer(kind: kind, image: image);
}

/// A faded scene band behind a screen's content: the scene occupies one
/// edge and dissolves into the ground, so lists stay readable while every
/// screen carries atmosphere.
class SceneBand extends StatelessWidget {
  const SceneBand({
    super.key,
    required this.kind,
    this.image,
    this.height = 260,
    this.bottom = false,
    this.opacity = 0.5,
    required this.child,
  });

  final BackdropKind kind;
  final String? image;
  final double height;
  final bool bottom;
  final double opacity;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        PositionedDirectional(
          top: bottom ? null : 0,
          bottom: bottom ? 0 : null,
          start: 0,
          end: 0,
          height: height,
          child: IgnorePointer(
            child: Opacity(
              opacity: opacity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SceneLayer(kind: kind, image: image),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: bottom
                            ? Alignment.bottomCenter
                            : Alignment.topCenter,
                        end: bottom
                            ? Alignment.topCenter
                            : Alignment.bottomCenter,
                        colors: const [AGQColors.transparent, AGQColors.bg],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
