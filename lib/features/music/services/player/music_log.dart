import 'dart:developer' as dev;

import 'package:desktop_music_player/core/services/logging/app_logger.dart';

/// Playback diagnostics. Lines are kept in the in-app log buffer (tag MUSIC), so
/// Settings > "send debug logs" delivers them, and are also visible in logcat
/// (`adb logcat | grep MUSIC`).
void mlog(String message, {String level = 'INFO'}) {
  AppLogger.instance.log('[MUSIC] $message', tag: 'MUSIC', level: level);
  dev.log(message, name: 'MUSIC');
}
