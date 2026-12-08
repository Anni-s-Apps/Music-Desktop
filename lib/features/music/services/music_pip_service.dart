import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/player/aniplix_player.dart';

/// Music Picture-in-Picture (system PiP window with art/lyrics + prev/play/next).
///
/// Armed only while the Now Playing screen is open; the native side then
/// auto-enters PiP when the user goes Home (Android 12+ auto-enter, older
/// versions via onUserLeaveHint) or when [enter] is called.
class MusicPipService {
  MusicPipService._();
  static final MusicPipService instance = MusicPipService._();

  static const MethodChannel _ch = MethodChannel('com.devstudio.aniplix/music_pip');

  /// True while the activity is in the system PiP window.
  final ValueNotifier<bool> inPip = ValueNotifier<bool>(false);

  /// Current synced-lyrics line (fed by MusicLyricsProvider).
  final ValueNotifier<String> lyricLine = ValueNotifier<String>('');

  /// 'art' | 'blur' | 'lyrics'
  final ValueNotifier<String> thumbnail = ValueNotifier<String>('art');

  /// Mirrors the 'Music PiP' setting so UI (Now Playing button) can hide itself.
  final ValueNotifier<bool> enabledNotifier = ValueNotifier<bool>(true);

  AniplixMusicPlayer? _player;
  AniplixMusicPlayer? get player => _player;
  StreamSubscription? _playSub;
  bool _armed = false;
  bool _enabled = true;
  bool _auto = true;
  String _ratio = 'square';
  bool _bound = false;

  void _bindChannel() {
    if (_bound) return;
    _bound = true;
    _ch.setMethodCallHandler((call) async {
      final p = _player;
      if (call.method == 'pipMode') {
        final args = call.arguments;
        inPip.value = args is Map && args['inPip'] == true;
      } else if (call.method == 'action' && p != null) {
        final a = (call.arguments as Map)['action'];
        if (a == 'play_pause') {
          p.audioPlayer.playing ? await p.pause() : await p.play();
        } else if (a == 'next') {
          await p.skipToNext();
        } else if (a == 'previous') {
          await p.skipToPrevious();
        }
      }
    });
  }

  Future<void> loadSettings() async {
    _enabled = await MusicDBService.getSettingBool(MusicStrConsts.musicPipEnabled, defaultValue: true) ?? true;
    enabledNotifier.value = _enabled;
    _auto = await MusicDBService.getSettingBool(MusicStrConsts.musicPipAutoEnter, defaultValue: true) ?? true;
    _ratio = await MusicDBService.getSettingStr(MusicStrConsts.musicPipRatio, defaultValue: 'square') ?? 'square';
    thumbnail.value = await MusicDBService.getSettingStr(MusicStrConsts.musicPipThumb, defaultValue: 'art') ?? 'art';
  }

  /// Call once when the music player exists: PiP then works from ANY screen
  /// while a song is playing (native side skips it while a video player is open).
  Future<void> arm(AniplixMusicPlayer player) async {
    _bindChannel();
    _player = player;
    await loadSettings();
    _armed = true;
    _playSub?.cancel();
    _playSub = player.audioPlayer.playingStream.listen((_) => _push());
    await _push();
  }

  Future<void> _push() async {
    final p = _player;
    try {
      await _ch.invokeMethod('configure', {
        'armed': _armed && _enabled,
        'playing': p?.audioPlayer.playing ?? false,
        'autoEnter': _auto,
        'ratioW': 1,
        'ratioH': 1,
      }..addAll(_ratio == 'wide' ? {'ratioW': 16, 'ratioH': 9} : {}));
    } catch (_) {}
  }

  /// Manual 'PiP' button.
  Future<bool> enter() async {
    await loadSettings();
    await _push();
    try {
      return (await _ch.invokeMethod('enter')) == true;
    } catch (_) {
      return false;
    }
  }

  /// Settings page calls this after a change so it applies immediately.
  Future<void> refresh() async {
    await loadSettings();
    await _push();
  }
}
