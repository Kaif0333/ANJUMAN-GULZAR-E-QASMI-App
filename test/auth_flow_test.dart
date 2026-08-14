import 'package:anjuman_gulzar_e_qasmi/core/l10n/app_language.dart';
import 'package:anjuman_gulzar_e_qasmi/core/motion/motion_scope.dart';
import 'package:anjuman_gulzar_e_qasmi/core/perf/perf.dart';
import 'package:anjuman_gulzar_e_qasmi/core/prefs/prefs.dart';
import 'package:anjuman_gulzar_e_qasmi/features/auth/presentation/auth_screens.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/app_theme.dart';
import 'package:anjuman_gulzar_e_qasmi/theme/nastaliq_metrics.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart'
    show
        BackButton,
        Directionality,
        Locale,
        MaterialApp,
        MediaQuery,
        Size,
        TextDirection,
        TextEditingValue,
        TextFormField,
        TextScaler,
        TextSelection,
        ThemeMode,
        Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The two forms every member meets before anything else.
///
/// There is deliberately no Firebase in these tests. That is not a gap — it is
/// the point of the hardest assertion here: when the backend cannot be
/// reached, the form must say so and must still be holding every character the
/// member typed. Silence, or a cleared form, is the failure mode that would
/// actually cost the Anjuman a member on launch day.
void main() {
  late SharedPreferences prefs;
  late AppLocalizations l10n;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Widget host(
    Widget screen, {
    Locale locale = const Locale('en'),
    double scale = 1,
  }) => ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: MaterialApp(
      themeMode: ThemeMode.dark,
      darkTheme: AgqTheme.dark(metrics: AGQNastaliqMetrics.fallback),
      localizationsDelegates: const [
        // Before the global delegates, exactly as the real app wires it:
        // this is what forces ur_Latn to LTR.
        UrLatnWidgetsLocalizationsDelegate(),
        ...AppLocalizations.localizationsDelegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      // Reduced: the stagger and press animations collapse to zero, so the
      // tests assert on content rather than on timing.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: MotionScope(reduced: true, tier: DeviceTier.b, child: child!),
      ),
      home: screen,
    ),
  );

  /// A phone-width, absurdly tall surface.
  ///
  /// Width 360 is the real budget Android this app is built for, so a
  /// horizontal overflow here is a horizontal overflow on a member's phone.
  /// The height is what makes the whole ListView build: at the 800x600 default
  /// a membership application is cut in half and the submit button is never
  /// constructed at all, so nothing below the fold can be asserted on.
  Future<void> pumpScreen(
    WidgetTester tester,
    Widget screen, {
    Locale locale = const Locale('en'),
    double scale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 4800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(screen, locale: locale, scale: scale));
    await tester.pump();
  }

  Future<void> fill(WidgetTester tester, String label, String value) async {
    await tester.enterText(find.widgetWithText(TextFormField, label), value);
    await tester.pump();
  }

  Future<void> fillValidApplication(WidgetTester tester) async {
    await fill(tester, l10n.fieldFullName, 'Kaif Abbas Rizvi');
    await fill(tester, l10n.fieldEmail, 'kaif@example.com');
    await fill(tester, l10n.fieldPhone, '9876543210');
    await fill(tester, l10n.fieldAddress, 'Chowk, Allahabad');
    await fill(tester, l10n.fieldYearOfBirth, '1990');
    await fill(tester, l10n.fieldPassword, 'khidmat2024');
    await fill(tester, l10n.fieldConfirmPassword, 'khidmat2024');
  }

  Future<void> tapPrimary(WidgetTester tester) async {
    final button = find.byType(AuthPrimaryButton);
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    await tester.pump();
  }

  group('AsciiDigitsFormatter', () {
    TextEditingValue at(String text, [int? caret]) => TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: caret ?? text.length),
    );

    const digits = AsciiDigitsFormatter();
    const withPlus = AsciiDigitsFormatter(allowLeadingPlus: true);

    test('accepts Eastern and Extended Arabic-Indic digits', () {
      // An Urdu keyboard emits these. FilteringTextInputFormatter.digitsOnly
      // would swallow every keystroke and leave the member staring at an
      // empty field with no explanation.
      expect(digits.formatEditUpdate(at(''), at('٩٨٧٦')).text, '9876');
      expect(digits.formatEditUpdate(at(''), at('۹۸۷۶')).text, '9876');
    });

    test('strips separators the way the server does', () {
      expect(
        digits.formatEditUpdate(at(''), at('98765 43210')).text,
        '9876543210',
      );
      expect(digits.formatEditUpdate(at(''), at('98-765')).text, '98765');
    });

    test('keeps a plus only at the head of a country code', () {
      expect(withPlus.formatEditUpdate(at(''), at('+91')).text, '+91');
      expect(withPlus.formatEditUpdate(at(''), at('9+1')).text, '91');
      expect(digits.formatEditUpdate(at(''), at('+91')).text, '91');
    });

    test('carries the caret across the rewrite', () {
      // Correcting a typo in the middle of a number must not throw the cursor
      // to the end — that is how a member ends up with 98765432109876543210.
      final out = digits.formatEditUpdate(at('1234'), at('12a34', 3));
      expect(out.text, '1234');
      expect(out.selection.baseOffset, 2);
    });
  });

  group('REG', () {
    testWidgets('the 18+ declaration gates submission', (tester) async {
      var submitted = false;
      await pumpScreen(
        tester,
        RegisterScreen(onSubmitted: () => submitted = true),
      );

      await fillValidApplication(tester);
      await tapPrimary(tester);

      expect(
        find.text(l10n.errAdultRequired),
        findsOneWidget,
        reason: 'a complete form with the declaration unticked must be refused',
      );
      expect(submitted, isFalse);
    });

    testWidgets('a year of birth under 18 is refused on the client too', (
      tester,
    ) async {
      await pumpScreen(tester, RegisterScreen(onSubmitted: () {}));

      await fillValidApplication(tester);
      await fill(tester, l10n.fieldYearOfBirth, '${DateTime.now().year - 10}');
      await tester.pump();

      // AC-REG-3. The server enforces the declaration; this is the half the
      // member can actually see and correct.
      expect(find.text(l10n.errAdultRequired), findsOneWidget);
    });

    testWidgets('the two passwords must agree', (tester) async {
      await pumpScreen(tester, RegisterScreen(onSubmitted: () {}));

      await fillValidApplication(tester);
      await fill(tester, l10n.fieldConfirmPassword, 'khidmat2025');
      await tapPrimary(tester);

      expect(find.text(l10n.errPasswordMismatch), findsOneWidget);
    });

    testWidgets('a backend that cannot be reached says so and keeps every '
        'character the member typed', (tester) async {
      var submitted = false;
      await pumpScreen(
        tester,
        RegisterScreen(onSubmitted: () => submitted = true),
      );

      await fillValidApplication(tester);
      await tester.tap(find.bySemanticsLabel(l10n.adultDeclaration));
      await tester.pump();
      await tapPrimary(tester);
      await tester.pumpAndSettle();

      expect(
        find.text(l10n.errUnknown),
        findsOneWidget,
        reason: 'a failed submission must never be silent',
      );
      expect(submitted, isFalse);
      expect(
        find.text('Kaif Abbas Rizvi'),
        findsOneWidget,
        reason: 'an error must never clear the form',
      );
      expect(find.text('Chowk, Allahabad'), findsOneWidget);
    });

    testWidgets('the recovery state sends the application alone', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        RegisterScreen(onSubmitted: () {}, resumeEmail: 'kaif@example.com'),
      );

      // FR-086: the Auth account already exists, so the passwords are gone and
      // the button no longer offers to create an account.
      expect(find.text(l10n.regApplicationNotSent), findsOneWidget);
      expect(
        find.widgetWithText(TextFormField, l10n.fieldPassword),
        findsNothing,
      );
      expect(
        find.widgetWithText(TextFormField, l10n.fieldConfirmPassword),
        findsNothing,
      );
      expect(find.text(l10n.actionSendApplication), findsOneWidget);
      expect(find.text('kaif@example.com'), findsOneWidget);
    });
  });

  group('LOG', () {
    testWidgets('offers the way to membership and the way back into an '
        'account', (tester) async {
      await pumpScreen(tester, LoginScreen(onSubmitted: () {}));

      // Spec §4.3 names all three by hand.
      expect(find.text(l10n.loginNewHere), findsOneWidget);
      expect(find.text(l10n.actionForgotPassword), findsOneWidget);
      expect(find.text(l10n.committeeSignIn), findsOneWidget);
    });

    testWidgets('forgot password opens a screen that can be left again', (
      tester,
    ) async {
      await pumpScreen(tester, LoginScreen(onSubmitted: () {}));

      final link = find.text(l10n.actionForgotPassword);
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();

      expect(find.text(l10n.fpwTitle), findsOneWidget);
      expect(
        find.byType(BackButton),
        findsOneWidget,
        reason: 'a pushed route must always offer its own way back',
      );
    });

    testWidgets('a sign-in that cannot reach the backend reports it and keeps '
        'the address', (tester) async {
      var submitted = false;
      await pumpScreen(
        tester,
        LoginScreen(onSubmitted: () => submitted = true),
      );

      await fill(tester, l10n.fieldEmail, 'kaif@example.com');
      await fill(tester, l10n.fieldPassword, 'khidmat2024');
      await tapPrimary(tester);
      await tester.pumpAndSettle();

      expect(find.text(l10n.errUnknown), findsOneWidget);
      expect(submitted, isFalse);
      expect(find.text('kaif@example.com'), findsOneWidget);
    });
  });

  group('all three locales', () {
    // ur is the only right-to-left language the app ships. Roman Urdu carries
    // the `ur` code but a Latin script, and Flutter would give it RTL unless
    // the delegate forces otherwise (docs/16 §E) — which is exactly the trap
    // that makes this worth asserting rather than assuming.
    const cases = <(Locale, TextDirection)>[
      (Locale('en'), TextDirection.ltr),
      (Locale('ur'), TextDirection.rtl),
      (
        Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
        TextDirection.ltr,
      ),
    ];

    for (final (locale, direction) in cases) {
      final name = locale.scriptCode == null
          ? locale.languageCode
          : '${locale.languageCode}_${locale.scriptCode}';

      testWidgets('$name lays the forms out $direction at 200% text scale', (
        tester,
      ) async {
        for (final screen in <Widget>[
          RegisterScreen(onSubmitted: () {}),
          LoginScreen(onSubmitted: () {}),
          const ForgotPasswordScreen(),
        ]) {
          await pumpScreen(tester, screen, locale: locale, scale: 2);
          await tester.pump();

          final resolved = find
              .byType(TextFormField)
              .evaluate()
              .first
              .findAncestorWidgetOfExactType<Directionality>();
          expect(resolved, isNotNull);
          expect(resolved!.textDirection, direction);
          expect(
            tester.takeException(),
            isNull,
            reason:
                'no clipping or overflow is allowed in $name at 200% — this '
                'is the scale older members actually run',
          );
        }
      });
    }
  });
}
