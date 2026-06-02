package com.example.intellitasksystem

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

data class TaskVoiceAlarmEntry(
    val taskId: String,
    val taskTitle: String,
    val triggerAtMillis: Long,
)

object TaskVoiceAlarmScheduler {
    private const val prefsName = "task_voice_alarm_prefs"
    private const val alarmsJsonKey = "task_voice_alarm_entries"

    fun replaceAll(context: Context, entries: List<TaskVoiceAlarmEntry>) {
        clearAll(context)

        val now = System.currentTimeMillis()
        val upcoming = entries.filter { it.triggerAtMillis > now }
        for (entry in upcoming) {
            schedule(context, entry)
        }

        persist(context, upcoming)
    }

    fun clearAll(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val stored = readStored(context)
        for (entry in stored) {
            val pendingIntent = buildPendingIntent(context, entry)
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
        persist(context, emptyList())
    }

    fun rescheduleFromStorage(context: Context) {
        val now = System.currentTimeMillis()
        val upcoming = readStored(context).filter { it.triggerAtMillis > now }

        for (entry in upcoming) {
            schedule(context, entry)
        }

        persist(context, upcoming)
    }

    private fun schedule(context: Context, entry: TaskVoiceAlarmEntry) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = buildPendingIntent(context, entry)

        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms() -> {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    entry.triggerAtMillis,
                    pendingIntent,
                )
            }

            Build.VERSION.SDK_INT >= Build.VERSION_CODES.M -> {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    entry.triggerAtMillis,
                    pendingIntent,
                )
            }

            Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT -> {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    entry.triggerAtMillis,
                    pendingIntent,
                )
            }

            else -> {
                alarmManager.set(
                    AlarmManager.RTC_WAKEUP,
                    entry.triggerAtMillis,
                    pendingIntent,
                )
            }
        }
    }

    private fun buildPendingIntent(context: Context, entry: TaskVoiceAlarmEntry): PendingIntent {
        val intent = Intent(context, TaskVoiceAlarmReceiver::class.java).apply {
            action = TaskVoiceAlarmReceiver.actionTaskVoiceAlarm
            putExtra(TaskVoiceAlarmReceiver.extraTaskId, entry.taskId)
            putExtra(TaskVoiceAlarmReceiver.extraTaskTitle, entry.taskTitle)
        }

        return PendingIntent.getBroadcast(
            context,
            requestCodeForTask(entry.taskId),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun requestCodeForTask(taskId: String): Int {
        return taskId.hashCode() and 0x7fffffff
    }

    private fun persist(context: Context, entries: List<TaskVoiceAlarmEntry>) {
        val array = JSONArray()
        for (entry in entries) {
            val item = JSONObject()
            item.put("taskId", entry.taskId)
            item.put("taskTitle", entry.taskTitle)
            item.put("triggerAtMillis", entry.triggerAtMillis)
            array.put(item)
        }

        val prefs = context.getSharedPreferences(prefsName, Context.MODE_PRIVATE)
        prefs.edit().putString(alarmsJsonKey, array.toString()).apply()
    }

    private fun readStored(context: Context): List<TaskVoiceAlarmEntry> {
        val prefs = context.getSharedPreferences(prefsName, Context.MODE_PRIVATE)
        val raw = prefs.getString(alarmsJsonKey, null) ?: return emptyList()

        return try {
            val array = JSONArray(raw)
            buildList {
                for (index in 0 until array.length()) {
                    val item = array.optJSONObject(index) ?: continue
                    val taskId = item.optString("taskId", "").trim()
                    val taskTitle = item.optString("taskTitle", "").trim()
                    val triggerAtMillis = item.optLong("triggerAtMillis", -1)

                    if (taskId.isEmpty() || taskTitle.isEmpty() || triggerAtMillis <= 0) {
                        continue
                    }

                    add(
                        TaskVoiceAlarmEntry(
                            taskId = taskId,
                            taskTitle = taskTitle,
                            triggerAtMillis = triggerAtMillis,
                        ),
                    )
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }
}
