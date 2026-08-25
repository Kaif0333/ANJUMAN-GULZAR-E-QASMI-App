import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/widgets/glass.dart';
import 'package:anjuman_gulzar_e_qasmi/core/widgets/glass_sheet.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/tokens/colors.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show
        BackdropFilter,
        BoxDecoration,
        Builder,
        Center,
        DecoratedBox,
        Icons,
        MaterialApp,
        Offset,
        Scaffold,
        SizedBox,
        Text,
        TextButton,
        Widget;
import 'package:flutter_test/flutter_test.dart';

/// The liquid-glass material and the sheet built on it.
///
/// What these protect:
///  * the **tier gate** — a real `BackdropFilter` exists on tier A only; tier
///    B is tint and rim with no blur; reduce-motion and tier C collapse to a
///    single flat `DecoratedBox` on `surface3`;
///  * a **glyph plate** is at least the 44 dp floor and announces its label;
///  * a **glass sheet** opens, is glass on tier A, and dismisses on the
///    barrier — and does the same, flat, under reduce-motion.
void main() {
  Widget host({
    bool reduced = false,
    DeviceTier tier = DeviceTier.a,
    required Widget child,
  }) => MaterialApp(
    builder: (context, app) =>
        MotionScope(reduced: reduced, tier: tier, child: app!),
    home: Scaffold(body: Center(child: child)),
  );

  const probe = GlassSurface(child: SizedBox(width: 120, height: 48));

  group('GlassSurface', () {
    testWidgets('tier A renders a real backdrop blur', (tester) async {
      await tester.pumpWidget(host(tier: DeviceTier.a, child: probe));
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('tier B is tint and rim with no blur', (tester) async {
      await tester.pumpWidget(host(tier: DeviceTier.b, child: probe));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        find.descendant(
          of: find.byType(GlassSurface),
          matching: find.byType(DecoratedBox),
        ),
        findsWidgets,
      );
    });

    testWidgets('reduce-motion collapses to one flat surface', (tester) async {
      await tester.pumpWidget(
        host(reduced: true, tier: DeviceTier.a, child: probe),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      final boxes = find.descendant(
        of: find.byType(GlassSurface),
        matching: find.byType(DecoratedBox),
      );
      expect(boxes, findsOneWidget);
      final decoration =
          tester.widget<DecoratedBox>(boxes).decoration as BoxDecoration;
      expect(decoration.color, AGQColors.surface3);
    });

    testWidgets('tier C is flat too', (tester) async {
      await tester.pumpWidget(host(tier: DeviceTier.c, child: probe));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        find.descendant(
          of: find.byType(GlassSurface),
          matching: find.byType(DecoratedBox),
        ),
        findsOneWidget,
      );
    });
  });

  group('GlassGlyph', () {
    testWidgets('meets the touch floor and carries its label', (tester) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        host(
          child: GlassGlyph(
            icon: Icons.search,
            semanticLabel: 'Search albums',
            onTap: () => taps++,
          ),
        ),
      );
      final size = tester.getSize(find.byType(GlassGlyph));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      expect(find.bySemanticsLabel('Search albums'), findsOneWidget);

      await tester.tap(find.byType(GlassGlyph));
      await tester.pumpAndSettle();
      expect(taps, 1);
      semantics.dispose();
    });
  });

  group('showGlassSheet', () {
    Widget opener() => Builder(
      builder: (context) => TextButton(
        onPressed: () => showGlassSheet<void>(
          context: context,
          builder: (_) => const Text('sheet body'),
        ),
        child: const Text('open'),
      ),
    );

    testWidgets('opens as glass on tier A and dismisses on the barrier', (
      tester,
    ) async {
      await tester.pumpWidget(host(tier: DeviceTier.a, child: opener()));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('sheet body'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(GlassSheet),
          matching: find.byType(BackdropFilter),
        ),
        findsOneWidget,
      );

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('sheet body'), findsNothing);
    });

    testWidgets('under reduce-motion it is flat and still dismisses', (
      tester,
    ) async {
      await tester.pumpWidget(host(reduced: true, child: opener()));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('sheet body'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('sheet body'), findsNothing);
    });
  });
}
