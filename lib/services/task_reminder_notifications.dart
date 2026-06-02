import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/task_item.dart';

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) {
  TaskReminderNotifications.instance.handleNotificationResponse(
    notificationResponse,
  );
}

class TaskReminderNotifications {
  TaskReminderNotifications._();

  static final TaskReminderNotifications instance =
      TaskReminderNotifications._();

  static const String _channelId = 'task_due_reminders_message_v6';
  static const String _channelName = 'Task Due Message Reminders';
  static const String _channelDescription =
      'Written reminders shown when a task reaches its due date and time.';
  static const String firebaseChannelId = 'fcm_high_importance_channel';
  static const MethodChannel _androidVoiceAlarmChannel = MethodChannel(
    'intellitask/voice_alarm',
  );
  static const String _firebaseChannelName = 'IntelliTask Push Notifications';
  static const String _firebaseChannelDescription =
      'General push notifications delivered through Firebase Cloud Messaging.';
  static const Person _reminderPerson = Person(
    name: 'IntelliTask',
    key: 'intellitask_reminder',
    bot: true,
    important: true,
  );

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final StreamController<String?> _notificationTapPayloadController =
      StreamController<String?>.broadcast();
  final List<String?> _pendingTapPayloads = <String?>[];

  bool _initialized = false;

  Stream<String?> get notificationTapPayloads =>
      _notificationTapPayloadController.stream;

  AndroidFlutterLocalNotificationsPlugin? get androidPluginInstance =>
      _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

  List<String?> takePendingTapPayloads() {
    if (_pendingTapPayloads.isEmpty) return const <String?>[];
    final pending = List<String?>.from(_pendingTapPayloads);
    _pendingTapPayloads.clear();
    return pending;
  }

  String _buildPayload({required String taskId, required String taskTitle}) {
    final encodedTitle = Uri.encodeComponent(taskTitle);
    return 'task:$taskId|$encodedTitle';
  }

  String? parseTaskTitleFromPayload(String? payload) {
    if (payload == null || payload.isEmpty || !payload.startsWith('task:')) {
      return null;
    }
    final separatorIndex = payload.indexOf('|');
    if (separatorIndex < 0 || separatorIndex >= payload.length - 1) {
      return null;
    }
    final encodedTitle = payload.substring(separatorIndex + 1);
    if (encodedTitle.isEmpty) return null;
    return Uri.decodeComponent(encodedTitle).trim();
  }

  AndroidNotificationDetails _androidDetails({
    required String title,
    required String body,
    DateTime? sentAt,
  }) {
    return AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.message,
      audioAttributesUsage: AudioAttributesUsage.notification,
      playSound: true,
      enableVibration: true,
      enableLights: true,
      visibility: NotificationVisibility.public,
      vibrationPattern: Int64List.fromList([0, 120, 90, 120]),
      ticker: title,
      styleInformation: MessagingStyleInformation(
        _reminderPerson,
        conversationTitle: 'Task Reminders',
        groupConversation: false,
        messages: <Message>[
          Message(body, sentAt ?? DateTime.now(), _reminderPerson),
        ],
      ),
      channelAction: AndroidNotificationChannelAction.createIfNotExists,
    );
  }

  AndroidNotificationDetails _androidPushDetails({
    required String title,
    required String body,
  }) {
    return AndroidNotificationDetails(
      firebaseChannelId,
      _firebaseChannelName,
      channelDescription: _firebaseChannelDescription,
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.message,
      audioAttributesUsage: AudioAttributesUsage.notification,
      playSound: true,
      enableVibration: true,
      enableLights: true,
      visibility: NotificationVisibility.public,
      vibrationPattern: Int64List.fromList([0, 250, 150, 250]),
      ticker: title,
      styleInformation: BigTextStyleInformation(body),
      channelAction: AndroidNotificationChannelAction.createIfNotExists,
    );
  }

  DarwinNotificationDetails _iosDetails() {
    return const DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      presentBanner: true,
      presentList: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
      threadIdentifier: 'task_reminders',
    );
  }

  Future<void> _scheduleTaskNotification({
    required int notificationId,
    required String title,
    required String body,
    required tz.TZDateTime scheduledAt,
    required String payload,
  }) async {
    var targetTime = scheduledAt;
    final now = tz.TZDateTime.now(tz.local);
    if (!targetTime.isAfter(now)) {
      // Keep target time slightly in the future to avoid immediate-drop edge cases.
      targetTime = now.add(const Duration(seconds: 5));
    }

    final details = NotificationDetails(
      android: _androidDetails(title: title, body: body, sentAt: targetTime),
      iOS: _iosDetails(),
    );

    try {
      await _notifications.zonedSchedule(
        notificationId,
        title,
        body,
        targetTime,
        details,
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.alarmClock,
      );
    } catch (error) {
      debugPrint(
        'Alarm clock scheduling unavailable, using exact scheduling instead: $error',
      );

      try {
        await _notifications.zonedSchedule(
          notificationId,
          title,
          body,
          targetTime,
          details,
          payload: payload,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        );
      } catch (fallbackError) {
        debugPrint(
          'Alarm clock scheduling unavailable, using inexact scheduling instead: $fallbackError',
        );
        await _notifications.zonedSchedule(
          notificationId,
          title,
          body,
          targetTime,
          details,
          payload: payload,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }
  }

  void handleNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (_notificationTapPayloadController.hasListener) {
      _notificationTapPayloadController.add(payload);
      return;
    }
    _pendingTapPayloads.add(payload);
  }

  Future<bool> _requestPlatformPermissions() async {
    var granted = true;

    final androidPlugin = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (defaultTargetPlatform == TargetPlatform.android &&
        androidPlugin != null) {
      final notificationsEnabled = await androidPlugin
          .areNotificationsEnabled();
      if (notificationsEnabled == false) {
        granted =
            (await androidPlugin.requestNotificationsPermission()) ?? false;
      }
      await androidPlugin.requestExactAlarmsPermission();
      final afterRequest = await androidPlugin.areNotificationsEnabled();
      if (afterRequest != null) {
        granted = granted && afterRequest;
      }
    }

    final iosPlugin = _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();

    if (defaultTargetPlatform == TargetPlatform.iOS && iosPlugin != null) {
      granted =
          granted &&
          ((await iosPlugin.requestPermissions(
                alert: true,
                badge: true,
                sound: true,
              )) ??
              false);
    }

    return granted;
  }

  Future<bool> ensurePermissions() async {
    if (kIsWeb) return false;
    await initialize();
    try {
      return await _requestPlatformPermissions();
    } catch (error) {
      debugPrint('Notification permission check failed: $error');
      return false;
    }
  }

  Future<void> initialize({
    bool requestPermissions = true,
    bool processLaunchDetails = true,
  }) async {
    if (_initialized) return;
    if (kIsWeb) {
      _initialized = true;
      return;
    }

    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    final iosInit = DarwinInitializationSettings(
      requestAlertPermission: requestPermissions,
      requestBadgePermission: requestPermissions,
      requestSoundPermission: requestPermissions,
    );

    try {
      await _notifications.initialize(
        InitializationSettings(android: androidInit, iOS: iosInit),
        onDidReceiveNotificationResponse: handleNotificationResponse,
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );

      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.notification,
        ),
      );

      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          firebaseChannelId,
          _firebaseChannelName,
          description: _firebaseChannelDescription,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.notification,
        ),
      );

      if (requestPermissions) {
        await _requestPlatformPermissions();
      }

      if (processLaunchDetails) {
        final launchDetails = await _notifications
            .getNotificationAppLaunchDetails();
        final launchResponse = launchDetails?.notificationResponse;
        if (launchResponse != null) {
          handleNotificationResponse(launchResponse);
        }
      }
    } catch (error) {
      debugPrint('Local notifications unavailable: $error');
    }

    _initialized = true;
  }

  int _notificationIdForTask(String taskId) {
    var hash = 2166136261;
    for (final unit in taskId.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0x7fffffff;
    }
    return hash;
  }

  int _notificationIdForPush(RemoteMessage message) {
    final idSource =
        message.messageId ?? '${DateTime.now().millisecondsSinceEpoch}';
    return _notificationIdForTask('push:$idSource');
  }

  String _pushPayload(RemoteMessage message) {
    return jsonEncode(<String, dynamic>{
      'type': 'fcm',
      'messageId': message.messageId,
      'data': message.data,
    });
  }

  Future<void> showPushNotificationFromMessage(
    RemoteMessage message, {
    bool requestPermissions = true,
    bool processLaunchDetails = true,
  }) async {
    if (kIsWeb) return;
    await initialize(
      requestPermissions: requestPermissions,
      processLaunchDetails: processLaunchDetails,
    );

    final title =
        message.notification?.title ??
        message.data['title']?.toString() ??
        'IntelliTask System';
    final body =
        message.notification?.body ??
        message.data['body']?.toString() ??
        message.data['message']?.toString() ??
        'You have a new notification.';

    await _notifications.show(
      _notificationIdForPush(message),
      title,
      body,
      NotificationDetails(
        android: _androidPushDetails(title: title, body: body),
        iOS: _iosDetails(),
      ),
      payload: _pushPayload(message),
    );
  }

  Future<void> rescheduleForTasks(List<TaskItem> tasks) async {
    if (kIsWeb) return;
    await initialize();
    await _notifications.cancelAll();

    final now = DateTime.now();
    final pendingTasks =
        tasks
            .where((task) => !task.isDone && task.dueAt.isAfter(now))
            .toList(growable: false)
          ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

    await _replaceAndroidVoiceAlarms(pendingTasks);

    for (final task in pendingTasks) {
      final scheduledAt = tz.TZDateTime.from(task.dueAt, tz.local);
      if (scheduledAt.isBefore(tz.TZDateTime.now(tz.local))) {
        continue;
      }

      final notificationId = _notificationIdForTask(task.id);

      await _scheduleTaskNotification(
        notificationId: notificationId,
        title: task.title,
        body: 'Task reminder: time to start this task.',
        scheduledAt: scheduledAt,
        payload: _buildPayload(taskId: task.id, taskTitle: task.title),
      );
    }
  }

  Future<void> clearAll() async {
    if (kIsWeb) return;
    await initialize();
    await _notifications.cancelAll();
    await _clearAndroidVoiceAlarms();
  }

  Future<void> showSimpleDueNow({
    required String taskId,
    required String taskTitle,
  }) async {
    if (kIsWeb) return;
    await initialize();

    await _notifications.show(
      _notificationIdForTask(taskId),
      taskTitle,
      'Task reminder: this task is due now.',
      NotificationDetails(
        android: _androidDetails(
          title: taskTitle,
          body: 'Task reminder: this task is due now.',
        ),
        iOS: _iosDetails(),
      ),
      payload: _buildPayload(taskId: taskId, taskTitle: taskTitle),
    );
  }

  Future<void> _replaceAndroidVoiceAlarms(List<TaskItem> tasks) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    final alarms = tasks
        .where((task) => !task.isDone && task.dueAt.isAfter(DateTime.now()))
        .map(
          (task) => <String, dynamic>{
            'taskId': task.id,
            'taskTitle': task.title,
            'triggerAtMillis': task.dueAt.millisecondsSinceEpoch,
          },
        )
        .toList(growable: false);

    try {
      await _androidVoiceAlarmChannel.invokeMethod<void>('replaceVoiceAlarms', {
        'alarms': alarms,
      });
    } catch (error) {
      debugPrint('Unable to sync Android voice alarms: $error');
    }
  }

  Future<void> _clearAndroidVoiceAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _androidVoiceAlarmChannel.invokeMethod<void>('clearVoiceAlarms');
    } catch (error) {
      debugPrint('Unable to clear Android voice alarms: $error');
    }
  }
}
