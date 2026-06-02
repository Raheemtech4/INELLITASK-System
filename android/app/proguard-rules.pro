# Keep application components referenced in AndroidManifest.
-keep class com.example.intellitasksystem.IntelliTaskApplication { *; }
-keep class com.example.intellitasksystem.MainActivity { *; }
-keep class com.example.intellitasksystem.TaskVoiceAlarmReceiver { *; }
-keep class com.example.intellitasksystem.TaskVoiceBootReceiver { *; }
-keep class com.example.intellitasksystem.TaskVoiceAnnouncementService { *; }
-keep class com.example.intellitasksystem.TaskVoiceAlarmScheduler { *; }

# Keep Firebase Messaging classes used by manifest/services.
-keep class com.google.firebase.messaging.** { *; }
-dontwarn com.google.firebase.messaging.**
