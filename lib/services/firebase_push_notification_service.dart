import 'dart:async';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'task_reminder_notifications.dart';

Future<void> _ensureFirebaseInitialized() async {
  if (Firebase.apps.isNotEmpty) return;
  try {
    await Firebase.initializeApp();
  } catch (error, stackTrace) {
    debugPrint('Firebase init in background failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await _ensureFirebaseInitialized();
  await TaskReminderNotifications.instance.initialize(
    requestPermissions: false,
    processLaunchDetails: false,
  );

  // Android handles notification payloads automatically in background/terminated.
  if (message.notification != null && message.data.isEmpty) {
    return;
  }

  await TaskReminderNotifications.instance.showPushNotificationFromMessage(
    message,
    requestPermissions: false,
    processLaunchDetails: false,
  );
}

class FirebasePushNotificationService {
  FirebasePushNotificationService._();

  static final FirebasePushNotificationService instance =
      FirebasePushNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedAppSubscription;
  bool _initialized = false;

  Future<void> initialize({required bool firebaseEnabled}) async {
    if (_initialized || kIsWeb || !firebaseEnabled) return;

    await TaskReminderNotifications.instance.initialize();
    await _requestPushPermissions();
    await _messaging.setAutoInitEnabled(true);

    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
      unawaited(_handleForegroundMessage(message));
    });

    _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen((
      message,
    ) {
      debugPrint('Push message opened app: ${message.messageId}');
    });

    final launchMessage = await _messaging.getInitialMessage();
    if (launchMessage != null) {
      debugPrint('Push launch message: ${launchMessage.messageId}');
    }

    final token = await _messaging.getToken();
    debugPrint('FCM token: $token');

    _initialized = true;
  }

  Future<void> dispose() async {
    await _foregroundSubscription?.cancel();
    await _openedAppSubscription?.cancel();
    _foregroundSubscription = null;
    _openedAppSubscription = null;
    _initialized = false;
  }

  Future<void> _requestPushPermissions() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    debugPrint('Push authorization: ${settings.authorizationStatus}');

    // Explicit Android 13+ runtime permission prompt.
    final androidPlugin =
        TaskReminderNotifications.instance.androidPluginInstance;
    await androidPlugin?.requestNotificationsPermission();
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    await TaskReminderNotifications.instance.showPushNotificationFromMessage(
      message,
    );
  }
}
