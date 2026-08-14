/// The push lifecycle, as Riverpod providers.
///
/// Screens never touch [PushRepository]; they read [pushPermissionProvider]
/// for what the OS thinks, and [pendingPushIntentProvider] for a tap that has
/// not been acted on yet. Nothing in this file imports a Firebase type.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  bool get _asked =>
      ref.read(sharedPreferencesProvider).getBool(kPushAskedPref) ?? false;

  /// Whether the moment-of-value sheet may still be offered. False once the
  /// member has answered the OS dialog either way: Android never shows it
  /// again, so a second ask is a second dead end.
  bool get canAsk =>
      !_asked &&
      (state.value ?? PushPermission.notAsked) == PushPermission.notAsked;

  /// Shows the OS dialog and records the outcome. Called from exactly one
  /// place — the **Allow notifications** button on the sheet.
  ///
  /// The prefs flag is written BEFORE the platform call, not after: a member
  /// who answers the dialog and then loses the app to a low-memory kill must
  /// not be asked again on the next launch. One chance, spent deliberately.
  Future<PushPermission> request() async {
    final repo = ref.read(pushRepositoryProvider);
    await ref.read(sharedPreferencesProvider).setBool(kPushAskedPref, true);
    state = const AsyncValue<PushPermission>.loading();
    final result = await repo.requestPermission();
    state = AsyncValue<PushPermission>.data(result);
    if (result.canReceive) {
      // FR-042 — register the moment the grant lands, not on the next launch.
      unawaited(ref.read(pushTokenServiceProvider).syncNow(force: true));
    }
    return result;
  }

  /// Records that the member declined our own sheet. The OS dialog was never
  /// shown, so the platform state is untouched — but we do not ask twice
  /// (FR-073: `NPM` is shown at most once automatically).
  Future<void> declineWithoutAsking() async {
    await ref.read(sharedPreferencesProvider).setBool(kPushAskedPref, true);
    state = const AsyncValue<PushPermission>.data(PushPermission.notAsked);
  }

  /// Re-reads the platform after a trip to system settings.
  Future<void> refresh() async {
    final repo = ref.read(pushRepositoryProvider);
    state = AsyncValue<PushPermission>.data(
      await repo.currentPermission(asked: _asked),
    );
  }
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
    // `pushPermissionAsked` deliberately SURVIVES a sign-out. It records what
    // the operating system was told, and the operating system does not forget
    // when a member signs out of an app.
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
