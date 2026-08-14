import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/env/flavor.dart';
import 'firebase_options_dev.dart' as dev;
import 'firebase_options_prod.dart' as prod;
import 'core/perf/perf.dart';
import 'core/prefs/prefs.dart';
import 'core/security/app_check.dart';
import 'core/shaders/shader_cache.dart';
import 'theme/nastaliq_metrics.dart';
import 'theme/tokens/colors.dart';
import 'ui/ui.dart';

/// The single, ordered startup sequence. Both entrypoints call this and nothing
/// else. See docs/03-ARCHITECTURE.md §8.
///
/// Order matters:
///   1. Bind the framework before touching any platform channel.
///   2. Record the flavor, so every later step reads the right configuration.
///   3. Install error handlers **early**, so failures in steps 4+ are captured.
///   4. Lock orientation and system chrome.
///   5. Register bundled-font licences (OFL requires the notice to ship).
///   6. Classify the device tier and arm the jank watchdog.
///   7. Probe the Nastaliq natural line-height (never hardcoded — 06 §11.2).
///   8. Firebase/backend, then App Check. Server-time offset.  [Day 2-3]
///   9. runApp.
Future<void> bootstrap(Flavor flavor) async {
  final binding = WidgetsFlutterBinding.ensureInitialized();

  // Hold the native splash until the first frame is genuinely ready, so the
  // Alam draw-on animation starts on a painted surface rather than a flash of
  // background. Released in AgqApp once startup completes.
  binding.deferFirstFrame();

  Env.init(flavor, buildFlavor: appFlavor);

  // Exactly two error handlers. PlatformDispatcher.onError already catches
  // what runZonedGuarded used to, without splitting the app into two zones.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    // TODO(day-2): forward to the logger + Crashlytics.
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught platform error: $error\n$stack');
    // TODO(day-2): forward to the logger + Crashlytics.
    return true;
  };

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AGQColors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AGQColors.bg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // OFL §2: the licence text must accompany the fonts. Registered lazily so
  // the 17 KB of text is only read when the licence page is opened.
  LicenseRegistry.addLicense(() async* {
    const families = {
      'Inter': 'assets/licenses/OFL-Inter.txt',
      'Gulzar': 'assets/licenses/OFL-Gulzar.txt',
      'Noto Naskh Arabic': 'assets/licenses/OFL-NotoNaskhArabic.txt',
      'Noto Nastaliq Urdu': 'assets/licenses/OFL-NotoNastaliqUrdu.txt',
    };
    for (final entry in families.entries) {
      yield LicenseEntryWithLineBreaks([
        entry.key,
      ], await rootBundle.loadString(entry.value));
    }
  });

  // Shader compilation overlaps the splash animation (AC-SPL-4).
  unawaited(ShaderCache.ensureLoaded());

  // Tier classification + jank watchdog — Day 1, never retrofitted (07 §7).
  final perf = await Perf.init();

  // One prefs instance for the whole app, injected at the composition root.
  final prefs = await SharedPreferences.getInstance();

  // The measured natural line-height of the bundled faces. Deliberately after
  // ensureInitialized and before runApp so the very first Urdu paint is
  // correct rather than corrected.
  final metrics = AGQNastaliqMetrics.probe();

  // Step 8 — the backend. Deliberately non-fatal: a member opening the app in
  // a basement with no signal, or on a platform we have not configured, must
  // still reach the Noha library and the Gallery, which are bundled assets.
  // A backend that cannot start is a degraded app, never a dead one.
  await _initFirebase(flavor);

  // App Check — STAGE 1 ONLY of the four-stage rollout in docs/05-SECURITY.md
  // §7: integrate (1) -> monitor with everything unenforced (2) -> flip the
  // services one per day (3) -> enforceAppCheck on the callables, last (4).
  // We are moving 0 -> 1. This call mints tokens so the console has something
  // to count; it ENFORCES NOTHING, and nothing may be enforced — not a
  // service in the console, not a callable — until stage 2 has shown >= 98 %
  // verified requests for 7 consecutive days.
  //
  // Non-fatal on exactly the same terms as Firebase above, and for the same
  // reason: an attestation that cannot be obtained must never come between a
  // member and the Noha library. See lib/core/security/app_check.dart, whose
  // closing block records what the sideloaded event APK will do to those
  // monitoring numbers.
  await AppCheck.activate();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: AgqApp(
        perf: perf,
        metrics: metrics,
        onReady: binding.allowFirstFrame,
      ),
    ),
  );
}

/// Brings up Firebase for the running flavour, and refuses to take the app
/// down with it if anything goes wrong.
///
/// Both flavours point at the SAME Firebase project — the client created one,
/// not the two the architecture assumed — but at different Android
/// applicationIds (`…app` and `…app.dev`), so their data and their App Check
/// registrations stay distinct. Splitting into a second project later is a
/// config change here, not a code change.
Future<void> _initFirebase(Flavor flavor) async {
  try {
    await Firebase.initializeApp(
      options: flavor == Flavor.dev
          ? dev.DefaultFirebaseOptions.currentPlatform
          : prod.DefaultFirebaseOptions.currentPlatform,
    );
  } on UnsupportedError catch (e) {
    // A platform we have not configured (any desktop target other than
    // Windows today). The bundled content still works; anything needing the
    // backend surfaces its own offline state.
    debugPrint(
      'Firebase not configured for this platform — running '
      'backend-free. $e',
    );
  } catch (e, stack) {
    debugPrint('Firebase init failed, continuing backend-free: $e\n$stack');
  }
}
