import 'package:flutter/foundation.dart' show kDebugMode;

/// Build environment. One flavor == one Firebase project.
///
/// Selected by the entrypoint (`main_dev.dart` / `main_prod.dart`), never by a
/// runtime conditional inside a feature. See docs/03-ARCHITECTURE.md §7.1.
enum Flavor {
  dev(
    name: 'dev',
    displayName: 'AGQ Dev',
    androidApplicationId: 'org.anjumangulzareqasmi.app.dev',
  ),
  prod(
    name: 'prod',
    displayName: 'Anjuman Gulzar E Qasimi',
    androidApplicationId: 'org.anjumangulzareqasmi.app',
  );

  const Flavor({
    required this.name,
    required this.displayName,
    required this.androidApplicationId,
  });

  final String name;
  final String displayName;
  final String androidApplicationId;

  bool get isDev => this == Flavor.dev;
  bool get isProd => this == Flavor.prod;
}

/// The active flavor. Set exactly once by `bootstrap()`.
class Env {
  Env._();

  static Flavor? _flavor;

  static Flavor get flavor {
    final f = _flavor;
    assert(f != null, 'Env.flavor read before bootstrap() ran.');
    return f ?? Flavor.prod;
  }

  static bool get isInitialised => _flavor != null;

  /// Called by `bootstrap()`. Cross-checks the Dart-side flavor against the
  /// Gradle/Xcode product flavor so a mismatched build fails loudly in debug
  /// rather than silently pointing at the wrong Firebase project.
  static void init(Flavor value, {String? buildFlavor}) {
    assert(_flavor == null, 'Env.init called twice.');
    _flavor = value;

    if (kDebugMode && buildFlavor != null && buildFlavor.isNotEmpty) {
      assert(
        buildFlavor == value.name,
        'Flavor mismatch: entrypoint says "${value.name}" but the build was '
        'made with --flavor $buildFlavor. Run with '
        '`flutter run --flavor ${value.name} -t lib/main_${value.name}.dart`.',
      );
    }
  }

  /// Test-only reset.
  static void debugReset() => _flavor = null;

  // ── Non-secret build-time configuration ────────────────────────────────
  // Supplied via --dart-define-from-file=config/<flavor>.json.
  //
  // NOTE: --dart-define is NOT a secret store — values are recoverable from the
  // binary. Only non-secret config belongs here. Firebase client config is
  // public by design; its security comes from Security Rules + App Check.

  /// Public site hosting the privacy policy, account-deletion page and the
  /// App Links / Universal Links association files.
  static const String webBaseUrl = String.fromEnvironment(
    'AGQ_WEB_BASE_URL',
    defaultValue: '',
  );

  /// Point the app at the local Firebase Emulator Suite.
  static const bool useEmulators = bool.fromEnvironment(
    'AGQ_USE_EMULATORS',
    defaultValue: false,
  );

  /// Host for the emulators. `10.0.2.2` from an Android emulator, a LAN IP from
  /// a physical device, `localhost` elsewhere.
  static const String emulatorHost = String.fromEnvironment(
    'AGQ_EMULATOR_HOST',
    defaultValue: 'localhost',
  );

  /// Opt-in to the pseudo-locale (`qps`) language option.
  ///
  /// The pseudo-locale sweep is a named QA gate (`docs/09-QA-TEST-PLAN.md` §11,
  /// and the pre-release checklist in `docs/11-RELEASE-PLAYBOOK.md`): it is how
  /// a hardcoded user-facing string is found. It is **opt-in per build** rather
  /// than permanently on in dev, because a dev flavor that is always pseudo
  /// -localised is unusable for everything else.
  static const bool _pseudoLocale = bool.fromEnvironment('AGQ_PSEUDO_LOCALE');

  /// Exposes the pseudo-locale (`qps`) language option for l10n testing.
  /// Dev flavor only — never offered in production, whatever the define says.
  static bool get showPseudoLocale => flavor.isDev && _pseudoLocale;

  /// The public account-deletion page (`docs/11-RELEASE-PLAYBOOK.md` §7).
  ///
  /// **Derived, never defined.** There is no `AGQ_DELETION_URL`: one define
  /// that can drift from [webBaseUrl] is one more way to ship a dev URL in a
  /// production build.
  static String get deletionUrl => '$webBaseUrl/delete-account';
}
