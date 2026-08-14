import 'dart:io' show Platform;

import 'package:anjuman_gulzar_e_qasmi/core/security/app_check.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

/// App Check is at **stage 1** of the rollout in docs/05-SECURITY.md §7 —
/// integrate and monitor, enforce nothing. Two things about that are worth a
/// test rather than a comment:
///
///  1. **A release build must never carry the debug provider.** A debug token
///     is a bypass credential (docs/05 §8); one shipped in the event APK would
///     hand every attacker a permanently valid attestation and make the whole
///     control theatre. This is a one-character mistake (`kDebugMode` where
///     `kReleaseMode` was meant) that no reviewer reliably catches and that
///     `flutter analyze` cannot see.
///  2. **Activation must stay optional.** ADR-0001 promises the Noha library
///     and the Gallery to an applicant whose membership has not been reviewed,
///     and those are bundled assets. A platform that cannot attest must be
///     skipped, never fatal.
void main() {
  group('provider selection', () {
    test('a release build attests for real on both platforms', () {
      expect(
        AppCheck.androidProviderFor(releaseBuild: true).type,
        'playIntegrity',
      );
      expect(
        AppCheck.appleProviderFor(releaseBuild: true).type,
        'appAttestWithDeviceCheckFallback',
      );
    });

    test('a release build never uses the debug provider', () {
      expect(
        AppCheck.androidProviderFor(releaseBuild: true).type,
        isNot('debug'),
      );
      expect(
        AppCheck.appleProviderFor(releaseBuild: true).type,
        isNot('debug'),
      );
    });

    test('debug and profile builds use the debug provider', () {
      expect(AppCheck.androidProviderFor(releaseBuild: false).type, 'debug');
      expect(AppCheck.appleProviderFor(releaseBuild: false).type, 'debug');
    });
  });

  group('platform gate', () {
    test('the two real targets are supported', () {
      expect(AppCheck.supportsPlatform(TargetPlatform.android), isTrue);
      expect(AppCheck.supportsPlatform(TargetPlatform.iOS), isTrue);
    });

    test('platforms with no FirebaseOptions are skipped, not attempted', () {
      // firebase_options_{dev,prod}.dart throw UnsupportedError for these, so
      // Firebase never came up and there is nothing to attach a token to.
      expect(AppCheck.supportsPlatform(TargetPlatform.macOS), isFalse);
      expect(AppCheck.supportsPlatform(TargetPlatform.linux), isFalse);
      expect(AppCheck.supportsPlatform(TargetPlatform.fuchsia), isFalse);
    });

    test('Windows depends on a supplied debug token and nothing else', () {
      // The desktop C++ SDK has no attestation provider and does not
      // auto-generate a debug token, so activating without one buys an
      // invalid-configuration error on every fetch and no signal at all.
      expect(
        AppCheck.supportsPlatform(TargetPlatform.windows),
        Platform.environment.containsKey(AppCheck.windowsDebugTokenVar),
      );
    });
  });

  test('nothing is attempted until bootstrap asks', () {
    AppCheck.debugReset();
    expect(AppCheck.outcome, AppCheckOutcome.notAttempted);
    expect(AppCheck.outcome.isActive, isFalse);
  });
}
