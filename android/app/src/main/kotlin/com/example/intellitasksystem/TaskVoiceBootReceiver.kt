package com.example.intellitasksystem

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class TaskVoiceBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val allowedActions = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_LOCKED_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
        )

        if (!allowedActions.contains(action)) {
            return
        }

        TaskVoiceAlarmScheduler.rescheduleFromStorage(context)
    }
}
