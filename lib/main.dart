import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'screens/auth_flow_page.dart';
import 'services/app_settings_controller.dart';
import 'services/auth_service.dart';
import 'services/firebase_push_notification_service.dart';
import 'services/task_reminder_notifications.dart';
import 'services/task_voice_announcer.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final firebaseEnabled = await _initializeFirebaseSafely();
  if (firebaseEnabled) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  await AppAuthService.instance.initialize(firebaseEnabled: firebaseEnabled);
  await AppSettingsController.instance.initialize();

  try {
    await TaskReminderNotifications.instance.initialize();
    await FirebasePushNotificationService.instance.initialize(
      firebaseEnabled: firebaseEnabled,
    );
  } catch (error) {
    debugPrint('Notification setup skipped: $error');
  }

  runApp(IntelliTaskApp(firebaseEnabled: firebaseEnabled));
}

Future<bool> _initializeFirebaseSafely() async {
  try {
    await Firebase.initializeApp();
    return true;
  } catch (error, stackTrace) {
    debugPrint('Firebase initialization skipped: $error');
    debugPrintStack(stackTrace: stackTrace);
    return false;
  }
}

class IntelliTaskApp extends StatefulWidget {
  const IntelliTaskApp({super.key, required this.firebaseEnabled});

  final bool firebaseEnabled;

  @override
  State<IntelliTaskApp> createState() => _IntelliTaskAppState();
}

class _IntelliTaskAppState extends State<IntelliTaskApp> {
  final AppSettingsController _settingsController =
      AppSettingsController.instance;
  StreamSubscription<String?>? _notificationTapSubscription;

  @override
  void initState() {
    super.initState();

    _notificationTapSubscription = TaskReminderNotifications
        .instance
        .notificationTapPayloads
        .listen(_handleNotificationPayload);

    final pendingPayloads = TaskReminderNotifications.instance
        .takePendingTapPayloads();
    for (final payload in pendingPayloads) {
      _handleNotificationPayload(payload);
    }
  }

  @override
  void dispose() {
    _notificationTapSubscription?.cancel();
    super.dispose();
  }

  void _handleNotificationPayload(String? payload) {
    final title = TaskReminderNotifications.instance.parseTaskTitleFromPayload(
      payload,
    );
    if (title == null || title.isEmpty) return;
    unawaited(TaskVoiceAnnouncer.instance.speakDueTask(title));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: _settingsController,
      builder: (context, settings, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'IntelliTask System',
        builder: (context, child) {
          if (child == null) return const SizedBox.shrink();
          return Container(
            color: Theme.of(context).colorScheme.surface,
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: child,
            ),
          );
        },
        theme: _buildTheme(Brightness.light),
        darkTheme: _buildTheme(Brightness.dark),
        themeMode: settings.themeMode,
        home: AuthFlowPage(firebaseEnabled: widget.firebaseEnabled),
      ),
    );
  }
}

ThemeData _buildTheme(Brightness brightness) {
  final isLight = brightness == Brightness.light;

  const primary = Color(0xFF3F68FF);
  const primaryDark = Color(0xFF6E8BFF);
  const onPrimary = Colors.white;

  const secondary = Color(0xFF47D8FF);
  const secondaryDark = Color(0xFF72E2FF);
  const onSecondary = Color(0xFF081524);

  const tertiary = Color(0xFF7B6BFF);
  const tertiaryDark = Color(0xFF9D91FF);
  const onTertiary = Color(0xFF2A1800);

  const error = Color(0xFFFF6B86);
  const errorDark = Color(0xFFFF9AA9);
  const onError = Colors.white;

  const surface = Color(0xFFEFF4FF);
  const surfaceDark = Color(0xFF050916);
  const onSurface = Color(0xFF18213D);
  const onSurfaceDark = Color(0xFFF7F9FF);

  const surfaceContainerHighest = Color(0xFFDDE9FF);
  const surfaceContainerHighestDark = Color(0xFF101727);

  const outline = Color(0xFFADC1F0);
  const outlineDark = Color(0xFF25304B);

  final scheme = isLight
      ? ColorScheme(
          brightness: Brightness.light,
          primary: primary,
          onPrimary: onPrimary,
          primaryContainer: const Color(0xFFD9E2FF),
          onPrimaryContainer: const Color(0xFF1A2977),
          secondary: secondary,
          onSecondary: onSecondary,
          secondaryContainer: const Color(0xFFD8F6FF),
          onSecondaryContainer: const Color(0xFF0C3142),
          tertiary: tertiary,
          onTertiary: onTertiary,
          tertiaryContainer: const Color(0xFFE4DFFF),
          onTertiaryContainer: const Color(0xFF2E2478),
          error: error,
          onError: onError,
          errorContainer: const Color(0xFFFFD8DF),
          onErrorContainer: const Color(0xFF701529),
          surface: surface,
          onSurface: onSurface,
          surfaceContainerHighest: surfaceContainerHighest,
          onSurfaceVariant: const Color(0xFF5C6E99),
          outline: outline,
          outlineVariant: const Color(0xFFCFDBF5),
          shadow: Colors.black,
          scrim: Colors.black,
          inverseSurface: const Color(0xFF101727),
          onInverseSurface: const Color(0xFFF7F9FF),
          inversePrimary: const Color(0xFFABC0FF),
        )
      : ColorScheme(
          brightness: Brightness.dark,
          primary: primaryDark,
          onPrimary: const Color(0xFF14236F),
          primaryContainer: const Color(0xFF16264F),
          onPrimaryContainer: const Color(0xFFDDE4FF),
          secondary: secondaryDark,
          onSecondary: const Color(0xFF0A3443),
          secondaryContainer: const Color(0xFF102A3C),
          onSecondaryContainer: const Color(0xFFD6F7FF),
          tertiary: tertiaryDark,
          onTertiary: const Color(0xFF251E6C),
          tertiaryContainer: const Color(0xFF2A235E),
          onTertiaryContainer: const Color(0xFFE8E3FF),
          error: errorDark,
          onError: const Color(0xFF6C1730),
          errorContainer: const Color(0xFF49202D),
          onErrorContainer: const Color(0xFFFFD8DF),
          surface: surfaceDark,
          onSurface: onSurfaceDark,
          surfaceContainerHighest: surfaceContainerHighestDark,
          onSurfaceVariant: const Color(0xFF96A3C6),
          outline: outlineDark,
          outlineVariant: const Color(0xFF1D2840),
          shadow: Colors.black,
          scrim: Colors.black,
          inverseSurface: const Color(0xFFF2F6FF),
          onInverseSurface: const Color(0xFF131C34),
          inversePrimary: primary,
        );

  final baseText = GoogleFonts.poppinsTextTheme(
    ThemeData(brightness: brightness).textTheme,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    textTheme: baseText,
    scaffoldBackgroundColor: isLight ? surface : surfaceDark,
    canvasColor: isLight ? surface : surfaceDark,
    appBarTheme: AppBarTheme(
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: isLight ? surface : surfaceDark,
      foregroundColor: isLight ? onSurface : onSurfaceDark,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: isLight ? Colors.white : const Color(0xFF101727),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isLight ? const Color(0xFFE8F0FF) : const Color(0xFF151D2E),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      hintStyle: TextStyle(
        color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: isLight ? primary : primaryDark,
        foregroundColor: onPrimary,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: isLight ? Colors.white : const Color(0xFF0F1628),
      indicatorColor: scheme.primaryContainer,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? scheme.primary : scheme.onSurfaceVariant,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          color: selected ? scheme.primary : scheme.onSurfaceVariant,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
        );
      }),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: isLight ? primary : primaryDark,
      foregroundColor: onPrimary,
      extendedTextStyle: const TextStyle(fontWeight: FontWeight.w700),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerHighest,
      selectedColor: scheme.primary,
      secondarySelectedColor: scheme.primary,
      labelStyle: TextStyle(color: scheme.onSurface),
      secondaryLabelStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return scheme.primary;
        }
        return Colors.transparent;
      }),
      side: BorderSide(color: scheme.outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: isLight
          ? scheme.surfaceContainerHighest
          : const Color(0xFF151D2E),
      contentTextStyle: TextStyle(
        color: isLight ? scheme.onSurface : const Color(0xFFF7F9FF),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: isLight ? primary : primaryDark,
      linearTrackColor: scheme.surfaceContainerHighest,
    ),
  );
}
