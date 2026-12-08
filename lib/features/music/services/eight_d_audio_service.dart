import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:desktop_music_player/features/music/models/eight_d_effect.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/player/aniplix_player.dart';

/// 8D Audio Service that orchestrates LFO azimuth oscillation and dynamic spatial panning.
///
/// Implements continuous spatial azimuth rotation around the listener's head
/// following the Brown & Duda spherical head model and SonicLab LFO rate standards.
class EightDAudioService {
  EightDAudioService._internal();
  static final EightDAudioService instance = EightDAudioService._internal();

  EightDEffect _effect = const EightDEffect();
  EightDEffect get effect => _effect;

  final ValueNotifier<EightDEffect> effectNotifier =
      ValueNotifier<EightDEffect>(const EightDEffect());

  final ValueNotifier<EightDSnapshot> snapshotNotifier =
      ValueNotifier<EightDSnapshot>(EightDSnapshot.initial());

  EightDSnapshot get currentSnapshot => snapshotNotifier.value;

  AniplixMusicPlayer? _player;
  Timer? _lfoTimer;
  final Stopwatch _stopwatch = Stopwatch();
  double _currentPhase = 0.0;
  bool _isPlaying = false;
  bool _initialized = false;

  // Wet/dry transition level for seamless enable/disable fades (50 ms transition)
  double _wet = 0.0;
  static const double _updateIntervalMs = 25.0; // 40 Hz smooth LFO update rate

  bool get isEnabled => _effect.enabled;
  EightDDirection get direction => _effect.direction;
  double get periodSeconds => _effect.periodSeconds;
  double get currentPhase => _currentPhase;

  /// Initializes settings from storage (SharedPreferences and MusicDBService).
  Future<void> init() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();

      // Read from SharedPreferences with MusicDBService fallback
      final enabledFromPrefs = prefs.getBool('eight_d_enabled');
      final enabledFromDb = await MusicDBService.getSettingBool(
        MusicStrConsts.eightDEnabled,
        defaultValue: false,
      );
      final enabled = enabledFromPrefs ?? enabledFromDb ?? false;

      final dirStrFromPrefs = prefs.getString('eight_d_direction');
      final dirStrFromDb = await MusicDBService.getSettingStr(
        MusicStrConsts.eightDDirection,
        defaultValue: EightDDirection.leftToRight.name,
      );
      final dir = EightDDirection.fromString(dirStrFromPrefs ?? dirStrFromDb);

      final periodFromPrefs = prefs.getDouble('eight_d_period_seconds');
      final periodFromDb = await MusicDBService.getSettingStr(
        MusicStrConsts.eightDPeriodSeconds,
        defaultValue: '${EightDEffect.defaultPeriodSeconds}',
      );
      final period = EightDEffect.normalizePeriod(
        periodFromPrefs ?? double.tryParse(periodFromDb ?? '') ?? EightDEffect.defaultPeriodSeconds,
      );

      _effect = EightDEffect(
        enabled: enabled,
        direction: dir,
        periodSeconds: period,
      );
      effectNotifier.value = _effect;
      _initialized = true;
      unawaited(_applyMpvFilter());

      log("EightDAudioService initialized: enabled=$enabled, dir=${dir.name}, period=$period",
          name: "EightDAudioService");

      if (_effect.enabled && _isPlaying) {
        _startLfo();
      }
    } catch (e) {
      log("EightDAudioService init error: $e", name: "EightDAudioService");
    }
  }

  /// Binds the active music player handler.
  void attachPlayer(AniplixMusicPlayer player) {
    _player = player;
    _isPlaying = player.audioPlayer.playing;
    if (_effect.enabled && _isPlaying) {
      _startLfo();
    }
  }

  /// Unbinds the music player.
  void detachPlayer() {
    _stopLfo();
    _player = null;
  }

  /// Sets playback state (called by AniplixMusicPlayer playback events).
  void setPlaying(bool playing) {
    if (_isPlaying == playing) return;
    _isPlaying = playing;
    if (_isPlaying && _effect.enabled) {
      _startLfo();
    } else {
      _stopLfo();
    }
  }

  /// Toggles or sets the 8D audio enabled state.
  Future<void> setEnabled(bool enabled) async {
    if (_effect.enabled == enabled) return;
    _effect = _effect.copyWith(enabled: enabled);
    effectNotifier.value = _effect;
    await _persistSettings();
    await _applyMpvFilter();

    if (enabled && _isPlaying) {
      _startLfo();
    } else if (!enabled) {
      _stopLfo();
      _resetAudioModulation();
    }
  }

  /// Updates the orbit rotation direction (Left-to-Right or Right-to-Left).
  Future<void> setDirection(EightDDirection direction) async {
    if (_effect.direction == direction) return;
    _effect = _effect.copyWith(direction: direction);
    effectNotifier.value = _effect;
    await _persistSettings();
  }

  /// Updates rotation period in seconds (clamped to 3.0s - 30.0s in 0.5s steps).
  Future<void> setPeriodSeconds(double seconds) async {
    final normalized = EightDEffect.normalizePeriod(seconds);
    if ((_effect.periodSeconds - normalized).abs() < 0.001) return;
    _effect = _effect.copyWith(periodSeconds: normalized);
    effectNotifier.value = _effect;
    await _persistSettings();
    await _applyMpvFilter();
  }

  Future<void> _persistSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('eight_d_enabled', _effect.enabled);
      await prefs.setString('eight_d_direction', _effect.direction.name);
      await prefs.setDouble('eight_d_period_seconds', _effect.periodSeconds);

      // Also persist to MusicDBService
      await MusicDBService.putSettingBool(MusicStrConsts.eightDEnabled, _effect.enabled);
      await MusicDBService.putSettingStr(MusicStrConsts.eightDDirection, _effect.direction.name);
      await MusicDBService.putSettingStr(
        MusicStrConsts.eightDPeriodSeconds,
        _effect.periodSeconds.toString(),
      );
    } catch (e) {
      log("Error persisting 8D settings: $e", name: "EightDAudioService");
    }
  }

  void _startLfo() {
    _lfoTimer?.cancel();
    _stopwatch.reset();
    _stopwatch.start();

    _lfoTimer = Timer.periodic(
      const Duration(milliseconds: 25),
      (_) => _onLfoTick(),
    );
  }

  void _stopLfo() {
    _stopwatch.stop();
    _lfoTimer?.cancel();
    _lfoTimer = null;
    snapshotNotifier.value = EightDSnapshot(
      phaseRadians: _currentPhase,
      pan: 0.0,
      leftGain: 1.0,
      rightGain: 1.0,
      depth: 1.0,
      isPlaying: _isPlaying,
      isEnabled: _effect.enabled,
    );
  }

  /// Core LFO azimuth oscillation tick.
  void _onLfoTick() {
    if (!_effect.enabled || !_isPlaying) {
      _stopLfo();
      return;
    }

    final elapsedSeconds = _stopwatch.elapsedMicroseconds / 1000000.0;
    _stopwatch.reset();
    _stopwatch.start();

    if (elapsedSeconds <= 0) return;

    // Advance phase radians according to LFO angular frequency ω = sign * 2π / T
    _currentPhase = EightDHead.wrapPhase(
      _currentPhase + _effect.radiansPerSecond * elapsedSeconds,
    );

    // Fade-in wet level up to 1.0 (50ms transition)
    const wetStep = (_updateIntervalMs / EightDEffect.transitionMs);
    _wet = (_wet + wetStep).clamp(0.0, 1.0);

    // Compute spherical-head incidence angles for left and right ears
    final thetaLeft = EightDHead.incidence(_currentPhase, EightDHead.leftEarAxis);
    final thetaRight = EightDHead.incidence(_currentPhase, EightDHead.rightEarAxis);

    // Shadow gains from head diffraction model
    final leftShadow = EightDHead.shadowGain(thetaLeft);
    final rightShadow = EightDHead.shadowGain(thetaRight);

    // Azimuth panning: p = sin(θ) where -1.0 is full left, +1.0 is full right
    final pan = math.sin(_currentPhase);

    // Front-to-back 3D depth attenuation: when source is behind (cos(θ) < 0),
    // dip subtly by ~10-12% to create realistic perceptual depth & elevation
    final cosTheta = math.cos(_currentPhase);
    final depth = 1.0 - (cosTheta < 0 ? (-cosTheta * 0.12) : 0.0);

    // Equal-power stereo pan law with spherical-head shadow attenuation
    final leftWeight = math.cos((pan + 1.0) * math.pi / 4.0) * leftShadow * depth;
    final rightWeight = math.sin((pan + 1.0) * math.pi / 4.0) * rightShadow * depth;

    // Apply wet/dry blend
    final effectiveLeft = (1.0 - _wet) + leftWeight * _wet;
    final effectiveRight = (1.0 - _wet) + rightWeight * _wet;

    final snapshot = EightDSnapshot(
      phaseRadians: _currentPhase,
      pan: pan,
      leftGain: effectiveLeft,
      rightGain: effectiveRight,
      depth: depth,
      isPlaying: _isPlaying,
      isEnabled: _effect.enabled,
    );
    snapshotNotifier.value = snapshot;

    _applySpatialAudio(snapshot);
  }

  /// Applies the libmpv spatial filter that drives the 8D orbit on desktop.
  Future<void> _applyMpvFilter() async {
    if (kIsWeb || (!Platform.isWindows && !Platform.isLinux)) return;
    try {
      if (_effect.enabled) {
        final hz = (1.0 / _effect.periodSeconds.clamp(2.0, 20.0))
            .toStringAsFixed(3);
        await JustAudioMediaKit.setAudioFilter('apulsator=mode=sine:hz=$hz');
      } else {
        await JustAudioMediaKit.setAudioFilter('');
      }
    } catch (e) {
      log("EightD mpv filter error: $e", name: "EightDAudioService");
    }
  }

  /// Delivers spatial audio modulation to player service.
  void _applySpatialAudio(EightDSnapshot snapshot) {
    final player = _player;
    if (player == null || !_effect.enabled) return;

    // 1. Panning is skipped on Windows media_kit backend; apply spherical depth volume.
    final baseVol = player.baseVolume;
    final depthScale = ((snapshot.depth) * _wet + (1.0 - _wet)).clamp(0.7, 1.0);
    final targetVol = (baseVol * depthScale).clamp(0.0, 1.0);
    player.audioPlayer.setVolume(targetVol);
  }

  void _resetAudioModulation() {
    _wet = 0.0;
    final player = _player;
    if (player != null) {
      player.audioPlayer.setVolume(player.baseVolume);
    }
  }

  void dispose() {
    _lfoTimer?.cancel();
    _stopwatch.stop();
  }
}
