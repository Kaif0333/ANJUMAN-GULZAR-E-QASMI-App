package org.anjumangulzareqasmi.app

import android.app.Application

/**
 * Creates the notification channels the moment the PROCESS starts — not when
 * an Activity does.
 *
 * A `notification` push arriving while the app is killed starts the process
 * with no Activity at all; the FCM SDK then builds the notification against
 * the channel id in the payload. If that channel does not exist yet, Android
 * routes it to the SDK's own "Miscellaneous" fallback, where a member cannot
 * tell a majlis from an announcement and cannot switch either off. Channels
 * are idempotent, so [MainActivity] calling ensure() again costs nothing.
 */
class AnjumanApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        NotificationChannels.ensure(this)
    }
}
