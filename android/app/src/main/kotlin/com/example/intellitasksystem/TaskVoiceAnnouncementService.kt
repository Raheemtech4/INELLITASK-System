package com.example.intellitasksystem

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.core.app.NotificationCompat
import java.util.Locale

class TaskVoiceAnnouncementService : Service(), TextToSpeech.OnInitListener {
    private var textToSpeech: TextToSpeech? = null
    private var latestTaskTitle: String = ""
    private var isTtsReady: Boolean = false

    override fun onCreate() {
        super.onCreate()
        createServiceChannelIfNeeded()
        textToSpeech = TextToSpeech(this, this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action != actionSpeakTaskReminder) {
            stopSelf()
            return START_NOT_STICKY
        }

        latestTaskTitle = intent.getStringExtra(extraTaskTitle)?.trim().orEmpty()
        if (latestTaskTitle.isEmpty()) {
            stopSelf()
            return START_NOT_STICKY
        }

        val notification = buildForegroundNotification(latestTaskTitle)
        startForeground(serviceNotificationId, notification)

        if (isTtsReady) {
            speakTaskTitle(latestTaskTitle)
        }
        return START_NOT_STICKY
    }

    override fun onInit(status: Int) {
        if (status != TextToSpeech.SUCCESS) {
            stopSelf()
            return
        }

        isTtsReady = true

        textToSpeech?.language = Locale.US
        textToSpeech?.setSpeechRate(0.95f)
        textToSpeech?.setPitch(1.0f)
        textToSpeech?.setOnUtteranceProgressListener(
            object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) = Unit

                override fun onDone(utteranceId: String?) {
                    stopSelf()
                }

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) {
                    stopSelf()
                }
            },
        )

        if (latestTaskTitle.isNotEmpty()) {
            speakTaskTitle(latestTaskTitle)
        }
    }

    private fun speakTaskTitle(taskTitle: String) {
        val tts = textToSpeech ?: return
        val spokenText = "Your time to do $taskTitle"
        tts.speak(spokenText, TextToSpeech.QUEUE_FLUSH, null, "task_due_$taskTitle")
    }

    private fun createServiceChannelIfNeeded() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }

        val manager = getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(serviceChannelId) != null) {
            return
        }

        val channel = NotificationChannel(
            serviceChannelId,
            getString(R.string.voice_service_channel_name),
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = getString(R.string.voice_service_channel_description)
            lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            setSound(null, null)
            enableVibration(false)
        }

        manager.createNotificationChannel(channel)
    }

    private fun buildForegroundNotification(taskTitle: String): Notification {
        val openAppIntent = packageManager.getLaunchIntentForPackage(packageName)
            ?: Intent(this, MainActivity::class.java)
        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        return NotificationCompat.Builder(this, serviceChannelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(getString(R.string.voice_service_notification_title))
            .setContentText("Reminder for: $taskTitle")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setContentIntent(contentIntent)
            .setAutoCancel(true)
            .build()
    }

    override fun onDestroy() {
        textToSpeech?.stop()
        textToSpeech?.shutdown()
        textToSpeech = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        const val actionSpeakTaskReminder = "com.example.intellitasksystem.ACTION_SPEAK_TASK_REMINDER"
        const val extraTaskTitle = "extra_task_title"

        private const val serviceChannelId = "task_voice_service_channel"
        private const val serviceNotificationId = 9091
    }
}
