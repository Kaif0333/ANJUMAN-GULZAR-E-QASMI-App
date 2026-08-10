import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/env/flavor.dart';
import 'ui/ui.dart';

/// The single, ordered startup sequence. Both entrypoints call this and nothing
/// else. See docs/03-ARCHITECTURE.md §8.
///
/// Order matters:
///   1. Bind the framework before touching any platform channel.
///   2. Record the flavor, so every later step reads the right configuration.
///   3. Install error handlers **early**, so failures in steps 4+ are captured.
///   4. Lock orientation and system chrome.
///   5. Load persisted preferences (language, onboarding, effect tier).
///   6. Firebase, App Check, Firestore settings.        [added on Day 2]
///   7. Shader precache + font warm-up.                 [added on Day 1]
///   8. Server-time offset.                             [added on Day 2]
///   9. runApp.
Future<void> bootstrap(Flavor flavor) async {
  final binding = WidgetsFlutterBinding.ensureInitialized();

  // Hold the native splash until the first frame is genuinely ready, so the
  // Alam draw-on animation starts on a painted surface rather than a flash of
  // background. Released in AgqApp once startup completes.
  binding.deferFirstFrame();

  Env.init(flavor, buildFlavor: appFlavor);

  await runZonedGuarded(
    () async {
      FlutterError.onError = (details) {
        FlutterError.presentError(details);
        // TODO(day-2): forward to the logger + Crashlytics.
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        debugPrint('Uncaught platform error: $error\n$stack');
        return true;
      };

      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Color(0x00000000),
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: Color(0xFF0B0B0B),
          systemNavigationBarIconBrightness: Brightness.light,
        ),
      );

      // TODO(day-1): load persisted prefs (language, onboarding seen, tier).
      // TODO(day-2): Firebase.initializeApp + App Check + Firestore settings.
      // TODO(day-1): precache fragment shaders and the Nastaliq metrics probe.
      // TODO(day-2): fetch the server-time offset.

      runApp(
        ProviderScope(
          child: AgqApp(onReady: binding.allowFirstFrame),
        ),
      );
    },
    (error, stack) {
      debugPrint('Uncaught zone error: $error\n$stack');
      // TODO(day-2): forward to the logger + Crashlytics.
    },
  );
}
