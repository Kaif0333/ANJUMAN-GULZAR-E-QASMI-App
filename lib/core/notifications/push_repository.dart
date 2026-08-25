/// The ONLY file in the app that imports `firebase_messaging` (contract §6,
/// the repository rule). Everything else — screens, the shell, the host
/// widget — reads [PushPermission] and [PushIntent], neither of which knows
/// Firebase exists.
///
/// Nothing here asks for permission by itself. `requestPermission()` is called
/// exactly once, by [PushHost], the first time a signed-in member reaches the
/// shell — the system dialog, and only the system dialog (ADR-0021 D5).
/// Android 13+ never shows it again after a refusal (docs/16 §C), so the
/// flag that records the ask lives in prefs and Settings opens the system
/// page from then on.
///
/// **No background isolate handler is registered, deliberately.** The server
/// sends a `notification` payload, so Android and iOS display it from the
/// system tray with no Dart running, and the durable record is already written
/// to `users/{uid}/notifications` by the Function (FR-045). A background
/// handler would spin up a second Dart VM on every message — a measurable cost
/// on the tier-C devices this app is built for — to do nothing at all.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
// `services.dart` for the one platform channel this app has. Not routed
// through `ui/ui.dart`: that barrel is the Material seam (ADR-0010), and this
// file is already the app's messaging-platform seam.
import 'package:flutter/services.dart' show MethodChannel, PlatformException;
import 'package:url_launcher/url_launcher.dart';

import 'push_intent.dart';

/// `MainActivity.kt` — opens this app's page in the system notification
/// settings. The one way back after a refusal on Android 13+.
const String kPushPlatformChannel = 'org.anjumangulzareqasmi.app/notifications';
const String kOpenNotificationSettings = 'openNotificationSettings';

/// The build identity written to `users/{uid}/tokens/{token}.appVersion`,
/// so a per-version push failure is diagnosable (docs/04 §3.2).
///
/// `package_info_plus` is on the approved list but is not installed, and
/// pulling in a platform plugin nine days before a sideloaded release is a
/// worse trade than a constant. `test/push_token_test.dart` parses
/// `pubspec.yaml` and fails the build if this drifts from it, which is the
/// property that actually matters.
const String kAppVersion = '1.1.2+4';

/// Prefs keys. `lastSeenAt` is written at most once per 24 h (FR-042) — never
/// on every launch, which would be one write per member per app open.
///
/// Two flags record two different facts. [kPushAskedPref] says the OS dialog
/// has been put to the member (so `notDetermined` afterwards reads as a
/// refusal). [kPushFirstEntryAskedPref] says the ONE automatic ask of
/// ADR-0021 D5 has been spent on this install, whether or not the OS ever
/// answered. Kept separate so a tester who declined the old custom sheet —
/// which set the first flag without ever reaching the OS — still gets the
/// system dialog once, exactly like a fresh install.
const String kPushAskedPref = 'pushPermissionAsked';
const String kPushFirstEntryAskedPref = 'askedNotificationPermission';
const String kPushTokenPref = 'pushRegisteredToken';
const String kPushSeenAtPref = 'pushTokenLastSeenAtMs';

/// How the OS currently feels about us, in the app's own vocabulary.
enum PushPermission {
  /// Never asked. The only state in which the sheet may lead to the OS dialog.
  notAsked,

  granted,

  /// Asked and refused. Android will not show the dialog again, so the UI
  /// offers instructions rather than a button that would do nothing.
  denied,

  /// iOS provisional authorisation — notifications arrive quietly.
  provisional,

  /// No messaging on this platform (Windows dev builds), or Firebase never
  /// came up. Never surfaced as an error; the feature is simply not offered.
  unavailable;

  bool get canReceive => this == granted || this == provisional;
}

class PushRepository {
  PushRepository({
    FirebaseMessaging? messaging,
    FirebaseAuth? auth,
    FirebaseFirestore? db,
  }) : _messagingOrNull = messaging,
       _authOrNull = auth,
       _dbOrNull = db;

  final FirebaseMessaging? _messagingOrNull;
  final FirebaseAuth? _authOrNull;
  final FirebaseFirestore? _dbOrNull;

  /// Resolved lazily and defensively. `bootstrap()` deliberately survives a
  /// Firebase that will not start (a basement with no signal, an unconfigured
  /// desktop target), so every entry point here has to tolerate its absence
  /// rather than take the app down with it.
  bool get isAvailable {
    if (_messagingOrNull != null) return true;
    if (!_platformSupportsPush) return false;
    try {
      Firebase.app();
      return true;
    } catch (_) {
      return false;
    }
  }

  static bool get _platformSupportsPush =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// `android` or `ios` — the only two values `firestore.rules` accepts for
  /// `users/{uid}/tokens/{token}.platform`.
  static String? get platformKey => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    _ => null,
  };

  FirebaseMessaging? get _messaging {
    if (_messagingOrNull != null) return _messagingOrNull;
    if (!isAvailable) return null;
    try {
      return FirebaseMessaging.instance;
    } catch (_) {
      return null;
    }
  }

  FirebaseAuth? get _auth {
    if (_authOrNull != null) return _authOrNull;
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  FirebaseFirestore? get _db {
    if (_dbOrNull != null) return _dbOrNull;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  String? get _uid => _auth?.currentUser?.uid;

  /// Whether there is a session to register a token against. Read from Auth
  /// directly rather than from `authTierProvider`, so this file stays free of
  /// a back-dependency on the auth providers — `authRepositoryProvider` calls
  /// into the push side on sign-out, and the two must not form a cycle.
  bool get isSignedIn => _uid != null;

  // ── permission ────────────────────────────────────────────────────────────

  /// Reads the current state WITHOUT prompting.
  ///
  /// `asked` comes from our own prefs rather than the platform, because
  /// Android reports a refusal and a never-asked as the same thing on some
  /// versions. Getting this wrong in the permissive direction would mean
  /// showing a member a button that silently does nothing, forever.
  Future<PushPermission> currentPermission({required bool asked}) async {
    final messaging = _messaging;
    if (messaging == null) return PushPermission.unavailable;
    try {
      final settings = await messaging.getNotificationSettings();
      return _map(settings.authorizationStatus, asked: asked);
    } catch (_) {
      return PushPermission.unavailable;
    }
  }

  /// Shows the OS dialog. Call this ONCE — [PushHost] does, on the member's
  /// first entry to the shell (ADR-0021 D5); Settings may call it again only
  /// while the platform still reports `notDetermined`.
  Future<PushPermission> requestPermission() async {
    final messaging = _messaging;
    if (messaging == null) return PushPermission.unavailable;
    try {
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        // Never provisional-by-default: a quiet notification the member never
        // agreed to is still a notification they never agreed to.
        provisional: false,
      );
      return _map(settings.authorizationStatus, asked: true);
    } catch (_) {
      // FR-070 states: if the platform call throws, treat as denied and carry
      // on. Enrollment is never blocked by a permission dialog.
      return PushPermission.denied;
    }
  }

  static PushPermission _map(
    AuthorizationStatus status, {
    required bool asked,
  }) => switch (status) {
    AuthorizationStatus.authorized => PushPermission.granted,
    AuthorizationStatus.provisional => PushPermission.provisional,
    AuthorizationStatus.denied => PushPermission.denied,
    AuthorizationStatus.notDetermined =>
      asked ? PushPermission.denied : PushPermission.notAsked,
  };

  /// FR-072 — the system page where a refusal can be reversed. Android opens
  /// the app's own notification settings through `MainActivity.kt`; iOS opens
  /// the app's page in Settings. Returns false when the platform could not
  /// open it, so the caller can say so instead of appearing to do nothing.
  Future<bool> openSystemNotificationSettings() async {
    if (!_platformSupportsPush) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final result = await const MethodChannel(
          kPushPlatformChannel,
        ).invokeMethod<bool>(kOpenNotificationSettings);
        return result ?? false;
      }
      return await launchUrl(Uri.parse('app-settings:'));
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  // ── the token registry ────────────────────────────────────────────────────

  Future<String?> currentToken() async {
    final messaging = _messaging;
    if (messaging == null) return null;
    try {
      return await messaging.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Fires when FCM rotates the token. A rotation without a re-register is a
  /// member who silently stops receiving anything.
  Stream<String> get tokenRefreshes {
    final messaging = _messaging;
    if (messaging == null) return const Stream<String>.empty();
    try {
      return messaging.onTokenRefresh;
    } catch (_) {
      return const Stream<String>.empty();
    }
  }

  /// Upserts `users/{uid}/tokens/{token}` in the EXACT shape the deployed
  /// rules demand (docs/05 §5): all four keys and no others, `createdAt` a
  /// timestamp, `lastSeenAt == request.time`, `platform` in `[android, ios]`,
  /// `appVersion` a non-empty string of at most 24 characters.
  ///
  /// The existing document is read first so `createdAt` survives — the rules
  /// permit rewriting it, but "first seen" is diagnostic information and a
  /// registry where every document was created today tells nobody anything.
  ///
  /// Returns false on any failure, including offline. Firestore queues the
  /// write, so "false" here means "not confirmed", never "lost".
  Future<bool> registerToken(String token) async {
    final uid = _uid;
    final db = _db;
    final platform = platformKey;
    if (uid == null || db == null || platform == null) return false;
    if (token.isEmpty) return false;

    final ref = db.doc('users/$uid/tokens/$token');
    try {
      final existing = await ref.get();
      if (existing.exists) {
        await ref.update({
          'lastSeenAt': FieldValue.serverTimestamp(),
          'platform': platform,
          'appVersion': kAppVersion,
        });
      } else {
        await ref.set({
          'createdAt': FieldValue.serverTimestamp(),
          'lastSeenAt': FieldValue.serverTimestamp(),
          'platform': platform,
          'appVersion': kAppVersion,
        });
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// FR-012 — sign-out deletes this device's token document.
  ///
  /// Takes the uid explicitly: by the time `signOut()` has returned there is
  /// no `currentUser` to read it from, and the write would then be denied by
  /// the very rule that protects it.
  Future<void> unregisterToken({String? uid}) async {
    final owner = uid ?? _uid;
    final db = _db;
    if (owner == null || db == null) return;
    final token = await currentToken();
    if (token == null || token.isEmpty) return;
    try {
      await db.doc('users/$owner/tokens/$token').delete();
    } catch (_) {
      // A token we cannot delete is pruned by the Function the first time FCM
      // reports it dead, and by `scheduledJanitor` after 270 days. Never worth
      // failing a sign-out over.
    }
  }

  /// Withdrawal of the `push_notifications` consent, and account deletion,
  /// both need the token gone from FCM as well as from Firestore.
  Future<void> deleteTokenEverywhere({String? uid}) async {
    await unregisterToken(uid: uid);
    try {
      await _messaging?.deleteToken();
    } catch (_) {
      // Best effort — the Firestore side is what actually stops delivery.
    }
  }

  // ── incoming messages ─────────────────────────────────────────────────────

  /// A tap that launched the app from a terminated state. Consumed once.
  Future<PushIntent?> initialIntent() async {
    final messaging = _messaging;
    if (messaging == null) return null;
    try {
      return intentOf(await messaging.getInitialMessage());
    } catch (_) {
      return null;
    }
  }

  /// Taps while the app was merely backgrounded.
  Stream<PushIntent> get openedIntents {
    if (_messaging == null) return const Stream<PushIntent>.empty();
    try {
      return FirebaseMessaging.onMessageOpenedApp
          .map(intentOf)
          .where((i) => i != null)
          .cast<PushIntent>();
    } catch (_) {
      return const Stream<PushIntent>.empty();
    }
  }

  /// Messages arriving while the app is in the FOREGROUND. Neither platform
  /// draws a system notification in this state, so [PushHost] draws a quiet
  /// in-app notice from this stream (ADR-0021 D5) — the feed row is already
  /// written by the Function and the Home bell already carries its dot, but a
  /// member looking at the app when the committee publishes should still see
  /// that something arrived.
  Stream<PushNotice> get foregroundNotices {
    if (_messaging == null) return const Stream<PushNotice>.empty();
    try {
      return FirebaseMessaging.onMessage
          .map(noticeOf)
          .where((n) => n != null)
          .cast<PushNotice>();
    } catch (_) {
      return const Stream<PushNotice>.empty();
    }
  }

  /// Validates a payload into an intent. Static and pure so the whitelist is
  /// testable without a plugin.
  static PushIntent? intentOf(RemoteMessage? message) {
    if (message == null) return null;
    final data = message.data;
    return PushRoutes.resolve(
      type: _string(data['type']),
      refId: _string(data['refId']),
      route: _string(data['route']),
    );
  }

  /// A foreground message as a notice: the validated intent plus the
  /// server-localised title and body from the `notification` block.
  /// Asks the server to push ONE notification to this member's own devices,
  /// through exactly the pipeline announcements use. Nothing is written to
  /// the feed. It exists so a member (or the committee) can prove the whole
  /// chain on a phone in ten seconds instead of publishing a test
  /// announcement to the entire community.
  Future<void> sendTestNotification() =>
      FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('sendTestNotification')
          .call<void>()
          .timeout(const Duration(seconds: 20));

  static PushNotice? noticeOf(RemoteMessage? message) {
    if (message == null) return null;
    return PushNotice.from(
      intent: intentOf(message),
      title: message.notification?.title,
      body: message.notification?.body,
      channelId: message.notification?.android?.channelId,
    );
  }

  static String? _string(Object? value) => value is String ? value : null;
}
