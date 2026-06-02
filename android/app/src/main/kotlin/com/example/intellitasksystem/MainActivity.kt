package com.example.intellitasksystem

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val voiceAlarmChannel = "intellitask/voice_alarm"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, voiceAlarmChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "replaceVoiceAlarms" -> handleReplaceVoiceAlarms(call, result)
                    "clearVoiceAlarms" -> {
                        TaskVoiceAlarmScheduler.clearAll(this)
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun handleReplaceVoiceAlarms(call: MethodCall, result: MethodChannel.Result) {
        val alarms = call.argument<List<Map<String, Any?>>>("alarms")
        if (alarms == null) {
            result.error("invalid_args", "Missing alarms list", null)
            return
        }

        val entries = alarms.mapNotNull { alarm ->
            val taskId = (alarm["taskId"] as? String)?.trim().orEmpty()
            val taskTitle = (alarm["taskTitle"] as? String)?.trim().orEmpty()
            val triggerAtMillis = (alarm["triggerAtMillis"] as? Number)?.toLong() ?: -1L

            if (taskId.isEmpty() || taskTitle.isEmpty() || triggerAtMillis <= 0L) {
                return@mapNotNull null
            }

            TaskVoiceAlarmEntry(
                taskId = taskId,
                taskTitle = taskTitle,
                triggerAtMillis = triggerAtMillis,
            )
        }

        TaskVoiceAlarmScheduler.replaceAll(this, entries)
        result.success(null)
    }
}
