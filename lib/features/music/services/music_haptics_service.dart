import 'dart:developer';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';

class MusicHapticsService {
  MusicHapticsService._internal();
  static final MusicHapticsService instance = MusicHapticsService._internal();

  bool _enabled = false;
  String _mode = 'all'; // 'beat', 'controls', 'all'
  String _intensity = 'medium'; // 'light', 'medium', 'heavy'
  bool _initialized = false;
  DateTime _lastBeatHaptic = DateTime.fromMillisecondsSinceEpoch(0);

  bool get isEnabled => _enabled;
  String get mode => _mode;
  String get intensity => _intensity;

  Future<void> init() async {
    try {
      _enabled = await MusicDBService.getSettingBool(
            MusicStrConsts.musicHaptics,
            defaultValue: false,
          ) ??
          false;
      _mode = await MusicDBService.getSettingStr(
            MusicStrConsts.musicHapticsMode,
            defaultValue: 'all',
          ) ??
          'all';
      _intensity = await MusicDBService.getSettingStr(
            MusicStrConsts.musicHapticsIntensity,
            defaultValue: 'medium',
          ) ??
          'medium';
      _initialized = true;
    } catch (e) {
      log("MusicHapticsService init error: $e", name: "MusicHapticsService");
    }
  }

  void updateSettings({bool? enabled, String? mode, String? intensity}) {
    if (enabled != null) _enabled = enabled;
    if (mode != null) _mode = mode;
    if (intensity != null) _intensity = intensity;
  }

  /// Triggers a subtle tactile pulse on music beat intervals
  void triggerBeat() {
    if (!_initialized || !_enabled) return;
    if (_mode == 'controls') return;

    final now = DateTime.now();
    // Throttle to prevent excessive vibrations (minimum 400ms interval)
    if (now.difference(_lastBeatHaptic).inMilliseconds < 400) return;
    _lastBeatHaptic = now;

    switch (_intensity) {
      case 'light':
        HapticFeedback.selectionClick();
        break;
      case 'heavy':
        HapticFeedback.mediumImpact();
        break;
      case 'medium':
      default:
        HapticFeedback.lightImpact();
        break;
    }
  }

  /// Triggers tactile response on player control buttons (play/pause/skip/seek/volume)
  void triggerControl() {
    if (!_initialized || !_enabled) return;
    if (_mode == 'beat') return;

    switch (_intensity) {
      case 'light':
        HapticFeedback.selectionClick();
        break;
      case 'heavy':
        HapticFeedback.heavyImpact();
        break;
      case 'medium':
      default:
        HapticFeedback.mediumImpact();
        break;
    }
  }
}
