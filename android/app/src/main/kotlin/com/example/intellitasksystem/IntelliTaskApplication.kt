package com.example.intellitasksystem

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Application
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build

class IntelliTaskApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        createDefaultPushChannel()
    }

    private fun createDefaultPushChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }

        val manager = getSystemService(NotificationManager::class.java)
        val channelId = getString(R.string.default_notification_channel_id)

        if (manager.getNotificationChannel(channelId) != null) {
            return
        }

        val channel = NotificationChannel(
            channelId,
            getString(R.string.default_notification_channel_name),
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = getString(R.string.default_notification_channel_description)
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 250, 150, 250)
            setShowBadge(true)
            lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
            val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val attributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            setSound(soundUri, attributes)
        }

        manager.createNotificationChannel(channel)
    }
}
