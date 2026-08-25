import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'push_intent.dart';

/// Draws a SYSTEM notification for a push that arrives while the app is in
/// the foreground.
///
/// FCM never does this itself: with the app open, Android hands the message
/// to Dart and shows nothing. The committee asked for the banner to land on
/// the phone regardless (2026-08-25), so the app draws it — in the SAME
/// channel the server addressed, so a member's per-category switch (FR-043)
/// still governs it. Backgrounded and killed states are unchanged: there the
/// FCM SDK draws the banner from the `notification` block, as before.
///
/// Tapping the banner resolves the same [PushIntent] as a tap on an FCM
/// notification would, so both paths land in the Notifications centre.
class LocalNotifier {
  LocalNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;
  void Function(PushIntent intent)? _onTap;

  /// The fallback channel when the server named none — matches
  /// `NotificationChannels.kt` and the manifest default.
  static const defaultChannel = 'announcements';

  /// The monochrome small icon the notifications agent added under
  /// `res/drawable-*`. A missing resource falls back to the app icon, which
  /// Android renders as a white square — hence the dedicated asset.
  static const _smallIcon = 'ic_notification';

  Future<void> init({required void Function(PushIntent intent) onTap}) async {
    _onTap = onTap;
    if (_ready) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_smallIcon),
        ),
        onDidReceiveNotificationResponse: _handleTap,
      );
      _ready = true;
    } catch (_) {
      // No plugin on this platform (the Windows review build). Foreground
      // pushes keep the in-app notice; nothing else changes.
    }
  }

  Future<void> show(PushNotice notice) async {
    if (!_ready) return;
    final channel = notice.channelId ?? defaultChannel;
    try {
      await _plugin.show(
        id: notice.intent.hashCode & 0x7fffffff,
        title: notice.title,
        body: notice.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channel,
            channel,
            importance: Importance.high,
            priority: Priority.high,
            icon: _smallIcon,
          ),
        ),
        payload: jsonEncode(notice.intent.toJson()),
      );
    } catch (_) {
      // A refused or malformed show must never surface; the in-app notice
      // has already been drawn by PushHost.
    }
  }

  void _handleTap(NotificationResponse response) {
    final raw = response.payload;
    if (raw == null || raw.isEmpty) return;
    try {
      final intent = PushIntent.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      if (intent != null) _onTap?.call(intent);
    } catch (_) {
      // An unreadable payload is ignored; the member can open the
      // Notifications centre from Home.
    }
  }
}
