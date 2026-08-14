import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart' show Firebase;
import 'package:flutter/foundation.dart';

/// What the one startup activation attempt actually did.
///
/// Recorded rather than thrown, because at this stage of the rollout the
/// answer changes nothing a member can see — see [AppCheck].
enum AppCheckOutcome {
  /// [AppCheck.activate] has not run yet.
  notAttempted,

  /// Attestation is armed. Tokens now ride along on Firestore, Storage and
  /// callable requests and are counted in the console. Enforced nowhere.
  active,

  /// Deliberately not activated on this platform — see [AppCheck.activate].
  skipped,

  /// Activation threw or hung. The app carries on unattested; because nothing
  /// is enforced, members notice nothing at all.
  failed;

  bool get isActive => this == AppCheckOutcome.active;
}

/// Firebase App Check — **stage 1 of the four-stage rollout in
/// docs/05-SECURITY.md §7, and only stage 1.**
///
/// ```
///   1. INTEGRATE   ← we are here. Mint tokens so the console can count them.
///   2. MONITOR     enforcement OFF everywhere; >= 98 % verified for 7 days
///   3. ENFORCE     Firestore -> Storage -> Functions, one service per day
///   4. CALLABLES   enforceAppCheck: true, which console enforcement does NOT
///                  imply and which must ship with the matching client change
/// ```
///
/// **Do not flip anything on the strength of this file.** Nothing here enables
/// enforcement, and nothing should: `enforceAppCheck` stays `false` on every
/// callable in `functions/src/**`, and every service in the Firebase console
/// stays unenforced until the stage-2 exit criterion is met on real numbers.
/// Enforcement is a console rollout (docs/03-ARCHITECTURE.md §8), not a build
/// flag — there is deliberately no define, no flavour switch and no remote
/// toggle in this file that could turn it on by accident.
///
/// Activation is **non-fatal by construction**, exactly like `Firebase
/// .initializeApp` in `bootstrap.dart`. An attestation failure, a missing
/// provider, an unconfigured platform or a hung platform channel all resolve
/// to [AppCheckOutcome.failed] or [AppCheckOutcome.skipped] and the app keeps
/// going. That is not laziness: the Noha library and the Gallery are bundled
/// assets that ADR-0001 promises to an applicant whose membership has not even
/// been reviewed yet, and no anti-abuse control may stand between a mourner
/// and a marsiya.
///
/// **App Check answers "is this a genuine build of our app?" — never "may this
/// user read this?"** (docs/05 §7). No Security Rule is ever relaxed because a
/// request carried a token.
final class AppCheck {
  const AppCheck._();

  /// The Windows C++ SDK reads its debug token from this environment
  /// variable when no token is passed in code. Documented on
  /// [WindowsDebugProvider]; the token must first be registered under
  /// *App Check -> Apps -> Manage debug tokens* in the Firebase console.
  static const String windowsDebugTokenVar = 'APP_CHECK_DEBUG_TOKEN';

  static const Duration _activateTimeout = Duration(seconds: 5);

  static AppCheckOutcome _outcome = AppCheckOutcome.notAttempted;

  /// The result of the startup attempt. Read-only, and read by nothing on the
  /// hot path — it exists so a diagnostics surface (or a `debugPrint` while
  /// chasing a token that never appears in the console) has a straight answer
  /// instead of an inference.
  static AppCheckOutcome get outcome => _outcome;

  /// Android attestation provider for a given build.
  ///
  /// docs/05 §7 words this as "debug provider behind `kDebugMode`". We widen
  /// that by one build mode deliberately: `!kReleaseMode` is
  /// `kDebugMode || kProfileMode`, and a **profile** build is neither signed
  /// with the release key nor installed from Play, so Play Integrity would
  /// reject it. Profile builds are how docs/07 §7 says the jank watchdog and
  /// the shaders get measured, and a profiling session should not pour failed
  /// attestations into the stage-2 metrics. The invariant §7 actually cares
  /// about is unchanged and is locked by a test: **a release build never uses
  /// the debug provider**, because a debug token is a bypass credential
  /// (docs/05 §8) and shipping one would hand every attacker a valid token.
  @visibleForTesting
  static AndroidAppCheckProvider androidProviderFor({
    required bool releaseBuild,
  }) => releaseBuild
      ? const AndroidPlayIntegrityProvider()
      : const AndroidDebugProvider();

  /// Apple attestation provider for a given build.
  ///
  /// docs/05 §7 names **App Attest**, which exists only on iOS 14+. The Xcode
  /// project still declares `IPHONEOS_DEPLOYMENT_TARGET = 13.0` (docs/16 §B
  /// says to raise it to 15 and it has not been raised yet), so the plain
  /// `AppleAppAttestProvider` would have nothing to attest with on an iOS 13
  /// device. The fallback variant *is* App Attest wherever App Attest exists
  /// and degrades to DeviceCheck below that, which is the same shape of
  /// decision as everything else in this file. When the deployment target
  /// moves to 15, swap this for `AppleAppAttestProvider()`.
  ///
  /// iOS is not wired up yet regardless — `firebase_options_prod.dart` has no
  /// Apple entry and throws `UnsupportedError` — so this is the pre-wiring
  /// that keeps the iOS release a configuration step rather than a code step.
  @visibleForTesting
  static AppleAppCheckProvider appleProviderFor({required bool releaseBuild}) =>
      releaseBuild
      ? const AppleAppAttestWithDeviceCheckFallbackProvider()
      : const AppleDebugProvider();

  /// Whether App Check can meaningfully run on the platform underfoot.
  ///
  /// - **Android / iOS** — yes, the two real targets.
  /// - **Windows** — only when a debug token is supplied, because the desktop
  ///   C++ SDK supports *no* attestation provider, only the debug one, and it
  ///   does not auto-generate a token the way Android and iOS do. Worse, the
  ///   Windows entry in `firebase_options_dev.dart` is a **web** app
  ///   registration (`appId` `…:web:…`), whose App Check provider would be
  ///   reCAPTCHA, which desktop cannot run either. Activating regardless would
  ///   buy nothing and cost an `invalid-configuration` on every token fetch.
  /// - **Everything else** — macOS, Linux and web have no `FirebaseOptions` at
  ///   all; `Firebase.initializeApp` already threw and was already swallowed.
  @visibleForTesting
  static bool supportsPlatform(TargetPlatform platform) => switch (platform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    TargetPlatform.windows => Platform.environment.containsKey(
      windowsDebugTokenVar,
    ),
    _ => false,
  };

  /// Arms App Check. Called once, from `bootstrap()`, immediately after
  /// Firebase comes up and before `runApp`.
  ///
  /// Awaited rather than fired and forgotten: `activate` installs the provider
  /// factory locally and returns quickly, and the first Firestore read that
  /// the first frame issues should already carry a token — an unattested
  /// opening burst on every launch would quietly hold the stage-2 percentage
  /// below the 98 % exit criterion for reasons that look like an attack.
  /// Bounded by [_activateTimeout] all the same: of the three ways a platform
  /// channel can betray you — throw, reject, hang — only the hang could hold
  /// the splash screen forever, and that is the one failure this app is not
  /// allowed to have.
  static Future<AppCheckOutcome> activate() async {
    // Firebase init is non-fatal (see bootstrap.dart), so it genuinely may not
    // have happened. FirebaseAppCheck.instance would throw "No Firebase App
    // '[DEFAULT]' has been created" — a confusing way to say "no backend".
    if (Firebase.apps.isEmpty) {
      debugPrint(
        'App Check skipped: Firebase did not initialise. The bundled '
        'content still works.',
      );
      return _outcome = AppCheckOutcome.skipped;
    }

    if (!supportsPlatform(defaultTargetPlatform)) {
      debugPrint(
        'App Check skipped on $defaultTargetPlatform. '
        '(Windows: set $windowsDebugTokenVar to a token registered in the '
        'Firebase console to attest desktop runs.)',
      );
      return _outcome = AppCheckOutcome.skipped;
    }

    try {
      await FirebaseAppCheck.instance
          .activate(
            providerAndroid: androidProviderFor(releaseBuild: kReleaseMode),
            providerApple: appleProviderFor(releaseBuild: kReleaseMode),
            // providerWindows is left at its default WindowsDebugProvider(),
            // which reads windowsDebugTokenVar from the environment. We only
            // get here on Windows when that variable is set.
          )
          .timeout(_activateTimeout);

      // Explicit rather than inherited. The default follows Firebase's
      // data-collection default, which a future manifest entry could flip;
      // a silently un-refreshing token would show up as a slow bleed in the
      // verified percentage and would be miserable to diagnose.
      await FirebaseAppCheck.instance
          .setTokenAutoRefreshEnabled(true)
          .timeout(_activateTimeout);

      if (kDebugMode) {
        // The debug provider prints a freshly generated token to logcat /
        // the Xcode console on first run. Register it under
        // App Check -> Apps -> Manage debug tokens, or this build's requests
        // are counted as unverified.
        debugPrint(
          'App Check active (debug provider). Register the token logged by '
          'the Firebase SDK if you have not already.',
        );
      }
      return _outcome = AppCheckOutcome.active;
    } on TimeoutException {
      debugPrint(
        'App Check activation timed out after '
        '${_activateTimeout.inSeconds}s; continuing unattested. Nothing is '
        'enforced, so no member is blocked.',
      );
      return _outcome = AppCheckOutcome.failed;
    } catch (e, stack) {
      debugPrint('App Check activation failed, continuing: $e\n$stack');
      return _outcome = AppCheckOutcome.failed;
    }
  }

  /// Test-only reset of the recorded [outcome].
  @visibleForTesting
  static void debugReset() => _outcome = AppCheckOutcome.notAttempted;
}

// ───────────────────────────────────────────────────────────────────────────
// WHAT TO EXPECT IN THE STAGE-2 MONITORING METRICS
//
// Read this BEFORE judging the ">= 98 % verified requests for 7 consecutive
// days" exit criterion in docs/05 §7, because the first launch of this app is
// a **sideloaded APK handed out at a community event**, and the default
// Play Integrity configuration is built for the opposite case.
//
// 1. A SIDELOADED APK FAILS PLAY INTEGRITY BY DEFAULT — BY DESIGN, NOT BY BUG.
//    Firebase's Play Integrity provider defaults to requiring the
//    `PLAY_RECOGNIZED` app-recognition label, and "apps not published on
//    Google Play are not eligible to receive this label". So every request
//    from the event APK is expected to arrive UNVERIFIED. Left alone, the
//    dashboard will read close to 0 % verified and look exactly like the
//    automated-abuse scenario (threat T7, docs/05 §2) that App Check exists
//    to answer. It is not. Do not respond by enforcing anything.
//
//    The fix is a per-app setting in the Firebase console — App Check ->
//    Apps -> the Android app -> Play Integrity — not a code change:
//      * app recognition: `PLAY_RECOGNIZED` NOT required (this is the one
//        that matters for the sideloaded APK);
//      * app licensing: `LICENSED` is already not required by default, and
//        only a Play install could earn it anyway;
//      * device integrity: optionally require `MEETS_DEVICE_INTEGRITY`, for
//        which every app is eligible, to recover some of the signal given up.
//    Source: https://firebase.google.com/docs/app-check/android/play-integrity-provider
//    This is NOT yet carried by docs/16-RESEARCH-FINDINGS.md §D — it should
//    be, with this citation, before anyone relies on it.
//
// 2. THE SIGNING KEY MUST MATCH. The SHA-256 of the certificate that actually
//    signed the artefact has to be registered on the Firebase Android app.
//    Once the app moves to Play, that is the **Play App Signing** SHA-256, not
//    the upload key (docs/11 §2.2 — already the single most common cause of
//    "works only on debug" in this repo's notes). During the sideloaded phase
//    it is the release keystore's own SHA-256.
//
// 3. DEV AND PROD ARE TWO REGISTRATIONS IN ONE PROJECT. Both flavours point at
//    project `anjuman-gulzar-e-qasimi` with different applicationIds, so the
//    console shows two Android apps with independent App Check settings. A
//    setting changed on prod is NOT inherited by dev. Judge the exit criterion
//    on the prod app's numbers.
//
// 4. UNVERIFIED TRAFFIC YOU SHOULD IGNORE, AND WHERE IT COMES FROM:
//      * Windows desktop runs, unless someone set APP_CHECK_DEBUG_TOKEN;
//      * any debug or profile build whose auto-generated debug token was
//        never registered in the console;
//      * the Firebase emulator and the rules/functions test suites, which do
//        not participate in App Check at all.
//    None of these is an attacker. Count the 7 clean days on the prod app,
//    over real member devices, or the criterion measures our own laptops.
//
// 5. QUOTA. Play Integrity's free tier is 10 000 requests/day (docs/16 §D).
//    ~500 members with a cached token (TTL claimed ~1 h, still `UNVERIFIED`
//    in docs/16 §D) sit far inside it. Watch it during the closed test anyway
//    — quota exhaustion also presents as a wall of unverified requests.
//
// 6. STAGE 4 IS A COUPLED SHIP. `enforceAppCheck: true` on the callables must
//    land together with the client change, and `consumeAppCheckToken: true`
//    additionally requires the client to send
//    `FirebaseAppCheck.instance.getLimitedUseToken()`. Both behaviours are
//    marked `UNVERIFIED` in docs/16 §D; verify them before writing that code.
//    Nothing in this file does any of it.
// ───────────────────────────────────────────────────────────────────────────
