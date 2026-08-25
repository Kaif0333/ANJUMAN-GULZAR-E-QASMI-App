/// The push lifecycle, as Riverpod providers.
///
/// Screens never touch [PushRepository]; they read [pushPermissionProvider]
/// for what the OS thinks, and [pendingPushIntentProvider] for a tap that has
/// not been acted on yet. Nothing in this file imports a Firebase type.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../prefs/prefs.dart';
import 'push_intent.dart';
import 'push_repository.dart';

final pushRepositoryProvider = Provider<PushRepository>(
  (ref) => PushRepository(),
);

/// FR-042 — `lastSeenAt` is refreshed at most once per 24 h, guarded here in
/// `shared_preferences`. Writing it on every cold start would be one Firestore
/// write per member per app open, for a field whose only consumer is a
/// 270-day janitor sweep.
const Duration kTokenHeartbeat = Duration(hours: 24);

/// What the OS currently permits, plus the one action that can change it.
class PushPermissionController extends AsyncNotifier<PushPermission> {
  @override
  Future<PushPermission> build() async {
    final repo = ref.watch(pushRepositoryProvider);
    final asked = _asked;
    return repo.currentPermission(asked: asked);
  }

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  bool get _asked => _prefs.getBool(kPushAskedPref) ?? false;

  /// Whether the one automatic ask of ADR-0021 D5 is still unspent on this
  /// install. Read by [PushHost]; false forever after [askOnceAtFirstEntry]
  /// has run, whatever the member answered.
  bool get firstEntryAskPending =>
      !(_prefs.getBool(kPushFirstEntryAskedPref) ?? false);

  /// Whether Settings may still put the OS dialog to the member: only while
  /// the platform has genuinely never been asked. After a refusal Android
  /// never shows it again, so the row opens the system page instead.
  bool get canAsk =>
      !_asked &&
      (state.value ?? PushPermission.notAsked) == PushPermission.notAsked;

  /// Shows the OS dialog and records the outcome.
  ///
  /// The prefs flag is written BEFORE the platform call, not after: a member
  /// who answers the dialog and then loses the app to a low-memory kill must
  /// not be asked again on the next launch. One chance, spent deliberately —
  /// but only when there is a platform to spend it on. A desktop dev build,
  /// or a Firebase that never came up, burns nothing.
  Future<PushPermission> request() async {
    final repo = ref.read(pushRepositoryProvider);
    if (!repo.isAvailable) return PushPermission.unavailable;
    await _prefs.setBool(kPushAskedPref, true);
    state = const AsyncValue<PushPermission>.loading();
    final result = await repo.requestPermission();
    state = AsyncValue<PushPermission>.data(result);
    if (result.canReceive) {
      // FR-042 — register the moment the grant lands, not on the next launch.
      unawaited(ref.read(pushTokenServiceProvider).syncNow(force: true));
    }
    return result;
  }

  /// ADR-0021 D5 — the conventional first-launch prompt, once per install.
  ///
  /// Called by [PushHost] the first time a session becomes signed in and the
  /// member has reached the shell. The flag is spent before the dialog is
  /// shown and is never reset — not by a sign-out, not by a refusal, not by a
  /// later grant — so the app asks exactly once and never nags. Settings
  /// shows the state and opens the system page from then on.
  ///
  /// Returns null when nothing was asked: already spent, or no platform.
  Future<PushPermission?> askOnceAtFirstEntry() async {
    if (!firstEntryAskPending) return null;
    if (!ref.read(pushRepositoryProvider).isAvailable) return null;
    await _prefs.setBool(kPushFirstEntryAskedPref, true);
    return request();
  }

  /// Re-reads the platform after a trip to system settings.
  Future<void> refresh() async {
    final repo = ref.read(pushRepositoryProvider);
    state = AsyncValue<PushPermission>.data(
      await repo.currentPermission(asked: _asked),
    );
  }

  /// FR-072 — the system page. False when the platform could not open it.
  Future<bool> openSystemSettings() =>
      ref.read(pushRepositoryProvider).openSystemNotificationSettings();
}

final pushPermissionProvider =
    AsyncNotifierProvider<PushPermissionController, PushPermission>(
      PushPermissionController.new,
    );

/// Keeps `users/{uid}/tokens/{token}` in step with reality.
class PushTokenService {
  PushTokenService(this._ref);

  final Ref _ref;

  StreamSubscription<String>? _refreshSub;

  /// Attaches the rotation listener. Idempotent.
  void start() {
    _refreshSub ??= _ref
        .read(pushRepositoryProvider)
        .tokenRefreshes
        .listen((token) => unawaited(_write(token)));
  }

  Future<void> dispose() async {
    await _refreshSub?.cancel();
    _refreshSub = null;
  }

  /// Upserts the token if the 24 h heartbeat has elapsed, or if the token
  /// itself changed since we last wrote it — a rotation that goes unwritten is
  /// a member who quietly stops receiving anything.
  Future<void> syncNow({bool force = false}) async {
    final repo = _ref.read(pushRepositoryProvider);
    if (!repo.isAvailable || !repo.isSignedIn) return;

    final permission = await repo.currentPermission(
      asked:
          _ref.read(sharedPreferencesProvider).getBool(kPushAskedPref) ?? false,
    );
    if (!permission.canReceive) return;

    final token = await repo.currentToken();
    if (token == null || token.isEmpty) return;

    final prefs = _ref.read(sharedPreferencesProvider);
    final lastToken = prefs.getString(kPushTokenPref);
    final lastSeenMs = prefs.getInt(kPushSeenAtPref) ?? 0;
    final elapsed = DateTime.now().millisecondsSinceEpoch - lastSeenMs;
    final due =
        force ||
        token != lastToken ||
        elapsed >= kTokenHeartbeat.inMilliseconds;
    if (!due) return;

    await _write(token);
  }

  Future<void> _write(String token) async {
    final repo = _ref.read(pushRepositoryProvider);
    final ok = await repo.registerToken(token);
    if (!ok) return; // offline: retried on the next launch, never lost
    final prefs = _ref.read(sharedPreferencesProvider);
    await prefs.setString(kPushTokenPref, token);
    await prefs.setInt(kPushSeenAtPref, DateTime.now().millisecondsSinceEpoch);
  }

  /// FR-012 — called by [AuthRepository] immediately BEFORE the session is
  /// dropped, because after `signOut()` the rules would (correctly) refuse the
  /// delete.
  Future<void> forgetDevice(String uid) async {
    await _ref.read(pushRepositoryProvider).deleteTokenEverywhere(uid: uid);
    final prefs = _ref.read(sharedPreferencesProvider);
    await prefs.remove(kPushTokenPref);
    await prefs.remove(kPushSeenAtPref);
    // `pushPermissionAsked` and `askedNotificationPermission` deliberately
    // SURVIVE a sign-out. The first records what the operating system was
    // told, and the operating system does not forget when a member signs out
    // of an app; the second is the one automatic ask per INSTALL (ADR-0021
    // D5), and signing out and back in is not a new install.
  }
}

final pushTokenServiceProvider = Provider<PushTokenService>((ref) {
  final service = PushTokenService(ref);
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});

/// A validated tap waiting to be acted on.
///
/// Held as state rather than delivered as a callback because the tap can
/// arrive before the shell exists — a cold start from a terminated app is
/// exactly that case. Whoever can navigate reads this, acts, and calls
/// [PendingPushIntent.consume].
class PendingPushIntent extends Notifier<PushIntent?> {
  @override
  PushIntent? build() => null;

  void offer(PushIntent intent) => state = intent;

  void consume() => state = null;
}

final pendingPushIntentProvider =
    NotifierProvider<PendingPushIntent, PushIntent?>(PendingPushIntent.new);
