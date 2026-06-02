package com.example.intellitasksystem

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

class TaskVoiceAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != actionTaskVoiceAlarm) {
            return
        }

        val taskTitle = intent.getStringExtra(extraTaskTitle)?.trim().orEmpty()
        if (taskTitle.isEmpty()) {
            return
        }

        showTaskDueNotification(context, taskTitle)

        val serviceIntent = Intent(context, TaskVoiceAnnouncementService::class.java).apply {
            action = TaskVoiceAnnouncementService.actionSpeakTaskReminder
            putExtra(TaskVoiceAnnouncementService.extraTaskTitle, taskTitle)
        }

        ContextCompat.startForegroundService(context, serviceIntent)
    }

    private fun showTaskDueNotification(context: Context, taskTitle: String) {
        val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)

        val contentIntent = PendingIntent.getActivity(
            context,
            taskTitle.hashCode(),
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val channelId = context.getString(R.string.default_notification_channel_id)
        val notification = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(taskTitle)
            .setContentText("Task reminder: it is time to do this task.")
            .setStyle(
                NotificationCompat.BigTextStyle()
                    .bigText("Task reminder: it is time to do this task."),
            )
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .setDefaults(Notification.DEFAULT_ALL)
            .setVibrate(longArrayOf(0, 250, 150, 250))
            .build()

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(taskTitle.hashCode() and 0x7fffffff, notification)
    }

    companion object {
        const val actionTaskVoiceAlarm = "com.example.intellitasksystem.ACTION_TASK_VOICE_ALARM"
        const val extraTaskId = "extra_task_id"
        const val extraTaskTitle = "extra_task_title"
    }
}
