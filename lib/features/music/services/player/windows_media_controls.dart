import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'aniplix_player.dart';

/// One Windows session for the lifetime of the desktop audio handler.
class WindowsMediaControls {
  static const _channel = MethodChannel('anrit.music/windows_media');
  static WindowsMediaControls? _current;

  static void attach(AniplixMusicPlayer player) {
    if (!Platform.isWindows || identical(_current?._player, player)) return;
    _current?._detach();
    _current = WindowsMediaControls._(player);
  }

  WindowsMediaControls._(this._player) {
    final audio = _player.audioPlayer;
    _channel.setMethodCallHandler(_command);
    _subscriptions.addAll([
      _player.mediaItem.listen((_) => _schedule()),
      audio.playerStateStream.listen((_) => _schedule()),
      audio.durationStream.listen((_) => _schedule()),
      audio.speedStream.listen((_) => _schedule()),
      audio.positionDiscontinuityStream.listen((_) => _schedule()),
    ]);
    _schedule();
  }

  final AniplixMusicPlayer _player;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  Timer? _pending;
  bool _active = false;
  bool _dirty = false;
  bool _sending = false;
  Object? _lastTrack;

  void _detach() {
    _pending?.cancel();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
  }

  // Coalesce events from the same transition. Windows advances the timeline
  // between updates so there is no position timer while a track plays.
  void _schedule() {
    _dirty = true;
    if (_sending || _pending != null) return;
    _pending = Timer(const Duration(milliseconds: 50), () {
      _pending = null;
      unawaited(_sync());
    });
  }

  Future<void> _sync() async {
    if (!identical(_current, this)) return;
    _sending = true;
    _dirty = false;
    try {
      final audio = _player.audioPlayer;
      final item = _player.mediaItem.value;
      final state = audio.processingState;
      if (item == null || state == ProcessingState.idle ||
          state == ProcessingState.completed) {
        if (_active) await _channel.invokeMethod<void>('clear');
        _active = false;
        _lastTrack = null;
        return;
      }

      final uri = item.artUri;
      final art = uri != null && const {'http', 'https', 'file'}.contains(uri.scheme)
          ? uri.toString()
          : '';
      final track = (item.id, item.title, item.artist, item.album, art);
      final duration = audio.duration ?? item.duration ?? Duration.zero;
      await _channel.invokeMethod<void>('sync', {
        if (track != _lastTrack) ...{
          'title': item.title,
          'artist': item.artist ?? '',
          'album': item.album ?? '',
          'art': art,
        },
        'duration': duration.isNegative ? 0 : duration.inMilliseconds,
        'position': audio.position.inMilliseconds,
        'playing': audio.playing && state == ProcessingState.ready,
        'speed': audio.speed,
      });
      _active = true;
      _lastTrack = track;
    } on PlatformException catch (error) {
      debugPrint('Windows media sync failed: ${error.code}');
      _lastTrack = null;
    } on MissingPluginException {
      debugPrint('Windows media controls require a rebuilt Windows runner.');
    } finally {
      _sending = false;
      if (_dirty && identical(_current, this)) _schedule();
    }
  }

  Future<void> _command(MethodCall call) async {
    if (_player.mediaItem.value == null) return;
    switch (call.method) {
      case 'play':
        if (!_player.audioPlayer.playing) await _player.play();
      case 'pause':
        if (_player.audioPlayer.playing) await _player.pause();
      case 'next':
        await _player.skipToNext();
      case 'previous':
        await _player.skipToPrevious();
      case 'seek':
        final ms = call.arguments;
        final duration = _player.audioPlayer.duration ?? _player.mediaItem.value?.duration;
        if (ms is int && duration != null && duration > Duration.zero) {
          await _player.seek(Duration(milliseconds: ms.clamp(0, duration.inMilliseconds).toInt()));
        }
    }
    _schedule();
  }
}
