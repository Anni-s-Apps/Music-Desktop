import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:rxdart/rxdart.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';

/// Service managing device System Volume (AudioManager.STREAM_MUSIC)
/// and in-app volume slider settings (style, enabled state, hardware interception).
class SystemVolumeService with WidgetsBindingObserver {
  static final SystemVolumeService instance = SystemVolumeService._();
  SystemVolumeService._();

  static const MethodChannel _volumeChannel = MethodChannel(
    'com.devstudio.aniplix/volume',
  );
  static const EventChannel _eventsChannel = EventChannel(
    'com.devstudio.aniplix/volume_events',
  );

  final BehaviorSubject<double> _volumeSubject =
      BehaviorSubject<double>.seeded(0.5);
  final BehaviorSubject<double> _ringSubject =
      BehaviorSubject<double>.seeded(0.5);
  final BehaviorSubject<double> _notificationSubject =
      BehaviorSubject<double>.seeded(0.5);
  final BehaviorSubject<double> _alarmSubject =
      BehaviorSubject<double>.seeded(0.5);

  final BehaviorSubject<String> _styleSubject =
      BehaviorSubject<String>.seeded('segmented');
  final BehaviorSubject<bool> _enabledSubject =
      BehaviorSubject<bool>.seeded(true);
  final BehaviorSubject<bool> _multiStreamEnabledSubject =
      BehaviorSubject<bool>.seeded(true);
  final BehaviorSubject<double> _yPositionSubject =
      BehaviorSubject<double>.seeded(0.5);
  final PublishSubject<void> _previewSubject = PublishSubject<void>();
  final PublishSubject<void> _overlayTriggerSubject = PublishSubject<void>();
  final PublishSubject<String> _keyForwardSubject = PublishSubject<String>();

  /// Volume key presses handed over by the native side while a boost-capable
  /// player is open ('up' / 'down'). See [setForwardVolumeKeys].
  Stream<String> get keyForwardStream => _keyForwardSubject.stream;

  /// Reactive stream of media volume (0.0 to 1.0).
  Stream<double> get volumeStream => _volumeSubject.stream;
  double get currentVolume => _volumeSubject.value;
  Stream<double> get mediaVolumeStream => _volumeSubject.stream;
  double get mediaVolume => _volumeSubject.value;

  /// Reactive stream of ringtone volume (0.0 to 1.0).
  Stream<double> get ringVolumeStream => _ringSubject.stream;
  double get ringVolume => _ringSubject.value;

  /// Reactive stream of notification volume (0.0 to 1.0).
  Stream<double> get notificationVolumeStream => _notificationSubject.stream;
  double get notificationVolume => _notificationSubject.value;

  /// Reactive stream of alarm volume (0.0 to 1.0).
  Stream<double> get alarmVolumeStream => _alarmSubject.stream;
  double get alarmVolume => _alarmSubject.value;

  /// Reactive stream of slider style ('segmented' or 'fluid').
  Stream<String> get styleStream => _styleSubject.stream;
  String get currentStyle => _styleSubject.value;

  /// Reactive stream of whether in-app volume slider is enabled.
  Stream<bool> get enabledStream => _enabledSubject.stream;
  bool get isEnabled => _enabledSubject.value;

  /// Reactive stream of whether multi-stream mixer is enabled.
  Stream<bool> get multiStreamEnabledStream =>
      _multiStreamEnabledSubject.stream;
  bool get isMultiStreamEnabled => _multiStreamEnabledSubject.value;

  /// Reactive stream of vertical overlay placement ratio (0.15 to 0.85, 0.5 = center).
  Stream<double> get yPositionStream => _yPositionSubject.stream;
  double get currentYPosition => _yPositionSubject.value;

  /// Stream triggered to show a temporary 2s preview of the slider overlay.
  Stream<void> get previewStream => _previewSubject.stream;

  /// Stream triggered whenever a volume change or key event should display the overlay.
  Stream<void> get overlayTriggerStream => _overlayTriggerSubject.stream;

  /// Triggers the overlay slider to appear immediately.
  void triggerOverlay() {
    _overlayTriggerSubject.add(null);
  }

  StreamSubscription? _eventSubscription;
  bool _isInitialized = false;
  bool _isAppResumed = true;
  DateTime? _lastResumeAt;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasResumed = _isAppResumed;
    _isAppResumed = state == AppLifecycleState.resumed;
    if (_isAppResumed && !wasResumed) {
      _lastResumeAt = DateTime.now();
    }
  }

  bool get _canTriggerOverlayFromEvent {
    if (!_isAppResumed) return false;
    final resumedAt = _lastResumeAt;
    if (resumedAt != null &&
        DateTime.now().difference(resumedAt) <
            const Duration(milliseconds: 1500)) {
      return false;
    }
    return true;
  }

  /// Initializes system volume listener, loads saved preferences, and fetches initial volume.
  Future<void> init() async {
    if (_isInitialized) return;
    _isInitialized = true;
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null) {
      _isAppResumed = lifecycle == AppLifecycleState.resumed;
    }

    // Load persisted settings
    try {
      final enabled = await MusicDBService.getSettingBool(
        MusicStrConsts.inAppVolumeSlider,
        defaultValue: true,
      );
      _enabledSubject.add(enabled ?? true);

      final style = await MusicDBService.getSettingStr(
        MusicStrConsts.inAppVolumeSliderStyle,
        defaultValue: 'segmented',
      );
      _styleSubject.add(style ?? 'segmented');

      final multiStream = await MusicDBService.getSettingBool(
        MusicStrConsts.multiStreamVolumeEnabled,
        defaultValue: !(Platform.isWindows || Platform.isLinux || Platform.isMacOS),
      );
      _multiStreamEnabledSubject.add(
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)
            ? false
            : (multiStream ?? true),
      );

      final yPosStr = await MusicDBService.getSettingStr(
        MusicStrConsts.inAppVolumeSliderYPosition,
        defaultValue: '0.5',
      );
      final yPos = double.tryParse(yPosStr ?? '0.5') ?? 0.5;
      _yPositionSubject.add(yPos.clamp(0.15, 0.85));
    } catch (_) {}

    // Native Android volume channels are not available on desktop.
    if (!Platform.isAndroid && !Platform.isIOS) {
      _volumeSubject.add(JustAudioMediaKit.activeAppVolume);
      return;
    }

    // 1. Fetch all stream volumes immediately
    await getAllStreamVolumes();

    // 2. Enable hardware interception if enabled in settings
    if (_enabledSubject.value) {
      setHardwareVolumeInterceptionEnabled(true);
    }

    // 3. Listen to broadcast events from Android VOLUME_CHANGED_ACTION and hardware buttons
    try {
      bool isFirstEvent = true;
      _eventSubscription = _eventsChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          final shouldTrigger = !isFirstEvent;
          isFirstEvent = false;

          if (event is num) {
            final vol = event.toDouble().clamp(0.0, 1.0);
            _volumeSubject.add(vol);
            if (shouldTrigger) _overlayTriggerSubject.add(null);
          } else if (event is Map) {
            final fwd = event['keyForward'];
            if (fwd is String) {
              _keyForwardSubject.add(fwd);
              return;
            }
            final all = event['all'];
            if (all is Map) {
              if (all['media'] is num) {
                final v = (all['media'] as num).toDouble().clamp(0.0, 1.0);
                _volumeSubject.add(v);
              }
              if (all['ring'] is num) {
                final v = (all['ring'] as num).toDouble().clamp(0.0, 1.0);
                _ringSubject.add(v);
              }
              if (all['notification'] is num) {
                final v =
                    (all['notification'] as num).toDouble().clamp(0.0, 1.0);
                _notificationSubject.add(v);
              }
              if (all['alarm'] is num) {
                final v = (all['alarm'] as num).toDouble().clamp(0.0, 1.0);
                _alarmSubject.add(v);
              }
            } else {
              final stream = event['stream'] as String? ?? 'media';
              final vol =
                  (event['volume'] as num?)?.toDouble().clamp(0.0, 1.0);
              if (vol != null) {
                switch (stream) {
                  case 'ring':
                    _ringSubject.add(vol);
                    break;
                  case 'notification':
                    _notificationSubject.add(vol);
                    break;
                  case 'alarm':
                    _alarmSubject.add(vol);
                    break;
                  default:
                    _volumeSubject.add(vol);
                    break;
                }
              }
            }
            final triggerOverlay = event['triggerOverlay'] == true;
            if (shouldTrigger && triggerOverlay && _canTriggerOverlayFromEvent) {
              _overlayTriggerSubject.add(null);
            }
          }
        },
        onError: (dynamic err) {
          // Gracefully ignore if native event channel is not yet registered
        },
      );
    } catch (_) {
      // Ignored
    }
  }

  /// Sets whether the in-app volume slider is enabled.
  Future<void> setSliderEnabled(bool enabled) async {
    _enabledSubject.add(enabled);
    await MusicDBService.putSettingBool(MusicStrConsts.inAppVolumeSlider, enabled);
    setHardwareVolumeInterceptionEnabled(enabled);
  }

  /// Sets whether the multi-stream audio mixer is enabled.
  Future<void> setMultiStreamEnabled(bool enabled) async {
    _multiStreamEnabledSubject.add(enabled);
    await MusicDBService.putSettingBool(
      MusicStrConsts.multiStreamVolumeEnabled,
      enabled,
    );
  }

  /// Sets the in-app volume slider style ('segmented' or 'fluid').
  Future<void> setSliderStyle(String style) async {
    _styleSubject.add(style);
    await MusicDBService.putSettingStr(MusicStrConsts.inAppVolumeSliderStyle, style);
    triggerPreview();
  }

  /// Triggers a 2-second preview overlay display.
  void triggerPreview() {
    _previewSubject.add(null);
  }

  /// Queries Android AudioManager for current STREAM_MUSIC volume (0.0 to 1.0).
  Future<double> getSystemVolume() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      return _volumeSubject.value;
    }
    try {
      final res = await _volumeChannel.invokeMethod('getSystemVolume');
      if (res is num) {
        final vol = res.toDouble().clamp(0.0, 1.0);
        _volumeSubject.add(vol);
        return vol;
      }
    } catch (_) {
      // Return cached fallback
    }
    return _volumeSubject.value;
  }

  /// Fetches all 4 audio stream levels from Android AudioManager.
  Future<Map<String, double>> getAllStreamVolumes() async {
    try {
      final res = await _volumeChannel.invokeMethod('getAllStreamVolumes');
      if (res is Map) {
        if (res['media'] is num) {
          _volumeSubject.add((res['media'] as num).toDouble().clamp(0.0, 1.0));
        }
        if (res['ring'] is num) {
          _ringSubject.add((res['ring'] as num).toDouble().clamp(0.0, 1.0));
        }
        if (res['notification'] is num) {
          _notificationSubject
              .add((res['notification'] as num).toDouble().clamp(0.0, 1.0));
        }
        if (res['alarm'] is num) {
          _alarmSubject.add((res['alarm'] as num).toDouble().clamp(0.0, 1.0));
        }
        return {
          'media': _volumeSubject.value,
          'ring': _ringSubject.value,
          'notification': _notificationSubject.value,
          'alarm': _alarmSubject.value,
        };
      }
    } catch (_) {}
    return {
      'media': _volumeSubject.value,
      'ring': _ringSubject.value,
      'notification': _notificationSubject.value,
      'alarm': _alarmSubject.value,
    };
  }

  /// Sets Android AudioManager volume for a specific stream ('media', 'ring', 'notification', 'alarm').
  Future<void> setStreamVolume(String stream, double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    switch (stream.toLowerCase()) {
      case 'ring':
      case 'ringtone':
        _ringSubject.add(clamped);
        break;
      case 'notification':
      case 'notif':
        _notificationSubject.add(clamped);
        break;
      case 'alarm':
        _alarmSubject.add(clamped);
        break;
      default:
        _volumeSubject.add(clamped);
        break;
    }
    try {
      await _volumeChannel.invokeMethod('setStreamVolume', {
        'stream': stream,
        'volume': clamped,
      });
    } catch (_) {
      // Ignored
    }
  }

  /// Convenience setters
  Future<void> setMediaVolume(double volume) =>
      setStreamVolume('media', volume);
  Future<void> setRingVolume(double volume) =>
      setStreamVolume('ring', volume);
  Future<void> setNotificationVolume(double volume) =>
      setStreamVolume('notification', volume);
  Future<void> setAlarmVolume(double volume) =>
      setStreamVolume('alarm', volume);

  /// Sets Android AudioManager STREAM_MUSIC volume (0.0 to 1.0).
  /// Flag 0 ensures no default ugly Android system volume UI pops up.
  Future<void> setSystemVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    _volumeSubject.add(clamped);
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      await JustAudioMediaKit.setAppVolume(clamped);
      return;
    }
    try {
      await _volumeChannel.invokeMethod('setSystemVolume', {'volume': clamped});
    } catch (_) {
      // Ignored
    }
  }

  /// Increments media volume by one step (1/15th of max), triggering the overlay even at 100%.
  Future<void> stepVolumeUp([double step = 1.0 / 15.0]) async {
    triggerOverlay();
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final nextVol = (_volumeSubject.value + step).clamp(0.0, 1.0);
      _volumeSubject.add(nextVol);
      await JustAudioMediaKit.setAppVolume(nextVol);
      return;
    }
    try {
      final r = await _volumeChannel.invokeMethod('stepSystemVolume', {'dir': 1});
      if (r is num) {
        _volumeSubject.add(r.toDouble().clamp(0.0, 1.0));
        return;
      }
    } catch (_) {
      // fall through to the percentage path
    }
    final nextVol = (_volumeSubject.value + step).clamp(0.0, 1.0);
    _volumeSubject.add(nextVol);
    try {
      await _volumeChannel.invokeMethod('setSystemVolume', {'volume': nextVol});
    } catch (_) {}
  }

  /// Decrements media volume by one step (1/15th of max), triggering the overlay even at 0%.
  Future<void> stepVolumeDown([double step = 1.0 / 15.0]) async {
    triggerOverlay();
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final nextVol = (_volumeSubject.value - step).clamp(0.0, 1.0);
      _volumeSubject.add(nextVol);
      await JustAudioMediaKit.setAppVolume(nextVol);
      return;
    }
    try {
      final r = await _volumeChannel.invokeMethod('stepSystemVolume', {'dir': -1});
      if (r is num) {
        _volumeSubject.add(r.toDouble().clamp(0.0, 1.0));
        return;
      }
    } catch (_) {
      // fall through to the percentage path
    }
    final nextVol = (_volumeSubject.value - step).clamp(0.0, 1.0);
    _volumeSubject.add(nextVol);
    try {
      await _volumeChannel.invokeMethod('setSystemVolume', {'volume': nextVol});
    } catch (_) {}
  }

  /// Enables or disables interception of physical hardware volume buttons on Android.
  /// When enabled, pressing volume up/down adjusts stream volume with flag 0,
  /// suppressing the native OS overlay in favor of our in-app volume indicator.
  Future<void> setHardwareVolumeInterceptionEnabled(bool enabled) async {
    try {
      await _volumeChannel.invokeMethod('setHardwareVolumeInterceptionEnabled', {
        'enabled': enabled,
      });
    } catch (_) {
      // Ignored
    }
  }

  /// When true the native side stops changing the system volume on volume keys
  /// and sends them to [keyForwardStream] instead (unified volume + boost).
  Future<void> setForwardVolumeKeys(bool enabled) async {
    try {
      await _volumeChannel.invokeMethod('setForwardVolumeKeys', {'enabled': enabled});
    } catch (_) {
      // Ignored
    }
  }

  /// Connected audio outputs: [{id, kind(speaker|bluetooth|wired|usb), name, active}].
  Future<List<Map<String, dynamic>>> getOutputDevices() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final raw = JustAudioMediaKit.getAudioDevices();
      return raw.map((d) {
        final label = (d['name'] as String? ?? '').toLowerCase();
        String kind = 'speaker';
        if (label.contains('bluetooth') ||
            label.contains('buds') ||
            label.contains('airpods') ||
            label.contains('hands-free')) {
          kind = 'bluetooth';
        } else if (label.contains('headphone') ||
            label.contains('headset') ||
            label.contains('earphone') ||
            label.contains('3.5mm')) {
          kind = 'wired';
        } else if (label.contains('usb')) {
          kind = 'usb';
        }
        return {
          ...d,
          'kind': kind,
        };
      }).toList();
    }
    try {
      final res = await _volumeChannel.invokeMethod('getOutputDevices');
      return (res as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Switches audio output device by platform ID (Android) or deviceName (Desktop).
  Future<bool> selectOutputDevice(int id, {String? deviceName}) async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      if (deviceName != null && deviceName.isNotEmpty) {
        return JustAudioMediaKit.selectAudioDeviceByName(deviceName);
      }
      final list = JustAudioMediaKit.getAudioDevices();
      final match = list.where((d) => d['id'] == id).toList();
      if (match.isEmpty) return false;
      final name = match.first['deviceName'] as String? ?? '';
      if (name.isEmpty) return false;
      return JustAudioMediaKit.selectAudioDeviceByName(name);
    }
    try {
      final ok = await _volumeChannel
          .invokeMethod('selectOutputDevice', {'id': id});
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system media output switcher (fallback when an in-app switch is refused).
  Future<bool> openOutputSwitcher() async {
    try {
      return (await _volumeChannel.invokeMethod('openOutputSwitcher')) == true;
    } catch (_) {
      return false;
    }
  }

  /// Sets and persists vertical placement ratio for the volume overlay.
  Future<void> setYPosition(double yRatio) async {
    final clamped = yRatio.clamp(0.15, 0.85);
    _yPositionSubject.add(clamped);
    try {
      await MusicDBService.putSettingStr(
        MusicStrConsts.inAppVolumeSliderYPosition,
        clamped.toString(),
      );
    } catch (_) {}
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _eventSubscription?.cancel();
  }
}
