package org.anjumangulzareqasmi.app

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Every launch, before any Dart runs. Channels are idempotent and must
        // exist BEFORE a push addresses them — a channel FCM cannot find sends
        // the notification to its own "Miscellaneous" fallback, where a member
        // cannot tell majalis from announcements and cannot switch one off.
        NotificationChannels.ensure(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    OPEN_NOTIFICATION_SETTINGS -> result.success(openNotificationSettings())
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * The system page for THIS app's notifications. Android 13+ never shows the
     * runtime dialog a second time after a refusal, so this page is the only
     * way back (docs/16 §C, FR-072). An implicit system action with our own
     * package as the subject — no component of ours is exported for it.
     */
    private fun openNotificationSettings(): Boolean {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.fromParts("package", packageName, null))
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private companion object {
        const val CHANNEL = "org.anjumangulzareqasmi.app/notifications"
        const val OPEN_NOTIFICATION_SETTINGS = "openNotificationSettings"
    }
}
