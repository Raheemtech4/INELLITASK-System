import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum VoicePreference { auto, male, female, system }

class AppSettings {
  const AppSettings({
    required this.themeMode,
    required this.notificationsEnabled,
    required this.voicePreference,
    required this.voiceSpeed,
  });

  final ThemeMode themeMode;
  final bool notificationsEnabled;
  final VoicePreference voicePreference;
  final double voiceSpeed;

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? notificationsEnabled,
    VoicePreference? voicePreference,
    double? voiceSpeed,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      voicePreference: voicePreference ?? this.voicePreference,
      voiceSpeed: voiceSpeed ?? this.voiceSpeed,
    );
  }
}

class AppSettingsController extends ValueNotifier<AppSettings> {
  AppSettingsController._()
    : super(
        const AppSettings(
          themeMode: ThemeMode.dark,
          notificationsEnabled: true,
          voicePreference: VoicePreference.auto,
          voiceSpeed: defaultVoiceSpeed,
        ),
      );

  static final AppSettingsController instance = AppSettingsController._();

  static const double minVoiceSpeed = 0.3;
  static const double maxVoiceSpeed = 1.2;
  static const double defaultVoiceSpeed = 0.5;

  static const String _themeModeStorageKey = 'intellitask_theme_mode';
  static const String _notificationsStorageKey =
      'intellitask_notifications_enabled';
  static const String _voicePreferenceStorageKey =
      'intellitask_voice_preference';
  static const String _voiceSpeedStorageKey = 'intellitask_voice_speed';

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final rawThemeMode = prefs.getString(_themeModeStorageKey);
    final notificationsEnabled =
        prefs.getBool(_notificationsStorageKey) ?? true;
    final rawVoicePreference = prefs.getString(_voicePreferenceStorageKey);
    final rawVoiceSpeed = prefs.getDouble(_voiceSpeedStorageKey);

    value = AppSettings(
      themeMode: _themeModeFromString(rawThemeMode),
      notificationsEnabled: notificationsEnabled,
      voicePreference: _voicePreferenceFromString(rawVoicePreference),
      voiceSpeed: _normalizeVoiceSpeed(rawVoiceSpeed),
    );
  }

  Future<void> setThemeMode(ThemeMode themeMode) async {
    if (value.themeMode == themeMode) return;
    value = value.copyWith(themeMode: themeMode);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeStorageKey, _themeModeToString(themeMode));
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    if (value.notificationsEnabled == enabled) return;
    value = value.copyWith(notificationsEnabled: enabled);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_notificationsStorageKey, enabled);
  }

  Future<void> setVoicePreference(VoicePreference preference) async {
    if (value.voicePreference == preference) return;
    value = value.copyWith(voicePreference: preference);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _voicePreferenceStorageKey,
      _voicePreferenceToString(preference),
    );
  }

  Future<void> setVoiceSpeed(double speed) async {
    final normalized = _normalizeVoiceSpeed(speed);
    if ((value.voiceSpeed - normalized).abs() < 0.0001) return;

    value = value.copyWith(voiceSpeed: normalized);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_voiceSpeedStorageKey, normalized);
  }

  ThemeMode _themeModeFromString(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
      default:
        return ThemeMode.dark;
    }
  }

  String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
      case ThemeMode.system:
        return 'dark';
    }
  }

  VoicePreference _voicePreferenceFromString(String? value) {
    switch (value) {
      case 'male':
        return VoicePreference.male;
      case 'female':
        return VoicePreference.female;
      case 'system':
        return VoicePreference.system;
      case 'auto':
      default:
        return VoicePreference.auto;
    }
  }

  String _voicePreferenceToString(VoicePreference preference) {
    switch (preference) {
      case VoicePreference.male:
        return 'male';
      case VoicePreference.female:
        return 'female';
      case VoicePreference.system:
        return 'system';
      case VoicePreference.auto:
        return 'auto';
    }
  }

  double _normalizeVoiceSpeed(double? speed) {
    final candidate = speed ?? defaultVoiceSpeed;
    return candidate.clamp(minVoiceSpeed, maxVoiceSpeed);
  }
}
