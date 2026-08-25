package org.anjumangulzareqasmi.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build

/**
 * The FR-043 notification categories, as Android 8+ channels.
 *
 * The ids are the contract with `functions/src/notify.ts`, which addresses
 * each push to one of them (`android.notification.channelId`). They are
 * created here, natively, on every launch: `createNotificationChannel` is
 * idempotent, it runs before any Dart does, and it needs no plugin — the
 * alternative was a notification library pulled in for three lines of code.
 *
 * Importance is DEFAULT, deliberately, for all three. A heads-up banner that
 * takes over the screen during a majlis is the interruption docs/14 §6.2 is
 * written against; the tray, the sound and the lock screen are enough.
 * Members can raise or lower any channel from the system page the app's
 * Settings row opens.
 */
object NotificationChannels {
    const val MAJLIS_REMINDERS = "majlis_reminders"
    const val ANNOUNCEMENTS = "announcements"
    const val APPLICATION_UPDATES = "application_updates"

    fun ensure(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return

        manager.createNotificationChannels(
            listOf(
                channel(
                    context,
                    MAJLIS_REMINDERS,
                    R.string.notification_channel_majlis,
                    R.string.notification_channel_majlis_description,
                ),
                channel(
                    context,
                    ANNOUNCEMENTS,
                    R.string.notification_channel_announcements,
                    R.string.notification_channel_announcements_description,
                ),
                channel(
                    context,
                    APPLICATION_UPDATES,
                    R.string.notification_channel_application,
                    R.string.notification_channel_application_description,
                ),
            ),
        )
    }

    private fun channel(
        context: Context,
        id: String,
        name: Int,
        description: Int,
    ): NotificationChannel =
        NotificationChannel(id, context.getString(name), NotificationManager.IMPORTANCE_DEFAULT)
            .apply { this.description = context.getString(description) }
}
