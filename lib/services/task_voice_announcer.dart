import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'app_settings_controller.dart';

class TaskVoiceAnnouncer {
  TaskVoiceAnnouncer._();

  static final TaskVoiceAnnouncer instance = TaskVoiceAnnouncer._();

  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  bool _settingsListenerAttached = false;
  List<Map<String, dynamic>> _cachedEnglishVoices =
      const <Map<String, dynamic>>[];
  VoicePreference? _lastAppliedVoicePreference;
  double? _lastAppliedVoiceSpeed;

  void _attachSettingsListener() {
    if (_settingsListenerAttached) return;
    AppSettingsController.instance.addListener(_onSettingsChanged);
    _settingsListenerAttached = true;
  }

  void _onSettingsChanged() {
    if (!_initialized) return;
    unawaited(_applyVoiceSettings(AppSettingsController.instance.value));
  }

  Future<void> _cacheEnglishVoices() async {
    try {
      final dynamic voicesDynamic = await _tts.getVoices;
      if (voicesDynamic is! List) return;

      final englishVoices = <Map<String, dynamic>>[];

      for (final dynamic voice in voicesDynamic) {
        if (voice is! Map) continue;

        final voiceData = Map<String, dynamic>.from(voice);
        final locale = (voiceData['locale']?.toString() ?? '').toLowerCase();
        if (!locale.startsWith('en')) continue;

        englishVoices.add(voiceData);
      }

      _cachedEnglishVoices = englishVoices;
    } catch (error) {
      debugPrint('Voice discovery failed: $error');
      _cachedEnglishVoices = const <Map<String, dynamic>>[];
    }
  }

  Map<String, dynamic>? _firstWhereOrNull(
    bool Function(Map<String, dynamic> voice) test,
  ) {
    for (final voice in _cachedEnglishVoices) {
      if (test(voice)) return voice;
    }
    return null;
  }

  bool _isMaleVoice(Map<String, dynamic> voiceData) {
    final name = (voiceData['name']?.toString() ?? '').toLowerCase();
    final gender = (voiceData['gender']?.toString() ?? '').toLowerCase();
    final identifier = (voiceData['identifier']?.toString() ?? '')
        .toLowerCase();

    return gender.contains('male') ||
        name.contains('male') ||
        name.contains('man') ||
        identifier.contains('male');
  }

  bool _isFemaleVoice(Map<String, dynamic> voiceData) {
    final name = (voiceData['name']?.toString() ?? '').toLowerCase();
    final gender = (voiceData['gender']?.toString() ?? '').toLowerCase();
    final identifier = (voiceData['identifier']?.toString() ?? '')
        .toLowerCase();

    return gender.contains('female') ||
        name.contains('female') ||
        name.contains('woman') ||
        identifier.contains('female');
  }

  Map<String, dynamic>? _selectVoiceForPreference(VoicePreference preference) {
    if (_cachedEnglishVoices.isEmpty) return null;

    final fallback = _cachedEnglishVoices.first;

    switch (preference) {
      case VoicePreference.male:
        return _firstWhereOrNull(_isMaleVoice) ?? fallback;
      case VoicePreference.female:
        return _firstWhereOrNull(_isFemaleVoice) ?? fallback;
      case VoicePreference.system:
        return _firstWhereOrNull((voice) {
              final name = (voice['name']?.toString() ?? '').toLowerCase();
              final identifier = (voice['identifier']?.toString() ?? '')
                  .toLowerCase();
              return name.contains('default') || identifier.contains('default');
            }) ??
            fallback;
      case VoicePreference.auto:
        return _firstWhereOrNull(_isMaleVoice) ?? fallback;
    }
  }

  Future<void> _applyVoiceSettings(
    AppSettings settings, {
    bool force = false,
  }) async {
    final sameVoicePreference =
        _lastAppliedVoicePreference == settings.voicePreference;
    final sameSpeed =
        _lastAppliedVoiceSpeed != null &&
        (_lastAppliedVoiceSpeed! - settings.voiceSpeed).abs() < 0.0001;

    if (!force && sameVoicePreference && sameSpeed) return;

    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(settings.voiceSpeed);

      final selectedVoice = _selectVoiceForPreference(settings.voicePreference);
      if (selectedVoice != null) {
        final voiceName = selectedVoice['name']?.toString();
        final voiceLocale = selectedVoice['locale']?.toString();
        if (voiceName != null && voiceLocale != null) {
          await _tts.setVoice({'name': voiceName, 'locale': voiceLocale});
        }
      }

      _lastAppliedVoicePreference = settings.voicePreference;
      _lastAppliedVoiceSpeed = settings.voiceSpeed;
    } catch (error) {
      debugPrint('Voice settings apply failed: $error');
    }
  }

  Future<void> _initialize() async {
    if (_initialized) return;

    try {
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(false);
      await _cacheEnglishVoices();
      await _applyVoiceSettings(
        AppSettingsController.instance.value,
        force: true,
      );
      _attachSettingsListener();
      _initialized = true;
    } catch (error) {
      debugPrint('Voice announcer setup failed: $error');
    }
  }

  Future<bool> previewVoice({
    String sampleText = 'This is your selected reminder voice.',
  }) async {
    await _initialize();
    if (!_initialized) return false;

    final cleanText = sampleText.trim();
    if (cleanText.isEmpty) return false;

    try {
      await _applyVoiceSettings(AppSettingsController.instance.value);
      await _tts.stop();
      await _tts.speak(cleanText);
      return true;
    } catch (error) {
      debugPrint('Voice preview failed: $error');
      return false;
    }
  }

  Future<void> speakDueTask(String taskTitle) async {
    await _initialize();
    if (!_initialized) return;

    final cleanTitle = taskTitle.trim();
    if (cleanTitle.isEmpty) return;

    try {
      await _applyVoiceSettings(AppSettingsController.instance.value);
      await _tts.stop();
      await _tts.speak('Attention! Your time to do $cleanTitle right now.');
    } catch (error) {
      debugPrint('Voice reminder failed: $error');
    }
  }
}
