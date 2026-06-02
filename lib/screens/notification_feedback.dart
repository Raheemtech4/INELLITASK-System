import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void playSimpleNotificationFeedback() {
  if (kIsWeb) return;
  unawaited(SystemSound.play(SystemSoundType.alert));
  unawaited(HapticFeedback.lightImpact());
}

void showSimpleNotification(BuildContext context, String message) {
  playSimpleNotificationFeedback();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

