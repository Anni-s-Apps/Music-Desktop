import 'dart:async';
import 'package:desktop_music_player/features/desktop/services/discord_rpc_service.dart';
import 'package:desktop_music_player/features/music/services/music_pip_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';
import 'package:desktop_music_player/features/music/services/player/aniplix_player.dart';
import 'package:desktop_music_player/features/music/services/player/player_initializer.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/eight_d_audio_service.dart';

enum PlayerInitState { initial, initializing, initialized }

class ProgressBarStreams {
  Duration currentPos;
  PlaybackEvent currentPlaybackState;
  PlayerState currentPlayerState;
  ProgressBarStreams({
    required this.currentPos,
    required this.currentPlaybackState,
    required this.currentPlayerState,
  });
}

class PlayerProvider extends ChangeNotifier {
  AniplixMusicPlayer? _aniplixPlayer;
  AniplixMusicPlayer get aniplixPlayer => _aniplixPlayer!;
  bool get hasPlayer => _aniplixPlayer != null;
  EightDAudioService get eightDService => EightDAudioService.instance;
  PlayerInitState playerInitState = PlayerInitState.initial;
  bool _showLyrics = false;
  bool get showLyrics => _showLyrics;
  late Stream<ProgressBarStreams> progressStreams;
  late final Future<void> initialized;

  List<String> enabledControls = ["shuffle", "prev", "playPause", "next", "loop"];

  PlayerProvider() {
    initialized = _setupPlayer();
  }

  Future<void> loadControls() async {
    final val = await MusicDBService.getSettingStr("playerControls");
    if (val != null && val.isNotEmpty) {
      enabledControls = val.split(',');
    } else {
      enabledControls = ["shuffle", "prev", "playPause", "next", "loop"];
    }
    notifyListeners();
  }

  Future<void> updateControls(List<String> newControls) async {
    enabledControls = newControls;
    await MusicDBService.putSettingStr("playerControls", newControls.join(','));
    notifyListeners();
  }

  Future<void> _setupPlayer() async {
    playerInitState = PlayerInitState.initializing;
    notifyListeners();
    _aniplixPlayer = await PlayerInitializer().getPlayer();
    await loadControls();
    try {
      await _aniplixPlayer!.restoreSavedQueue();
    } catch (e) {
      debugPrint('Error restoring saved queue: $e');
    }
    playerInitState = PlayerInitState.initialized;
    MusicPipService.instance.arm(_aniplixPlayer!);
    _aniplixPlayer!.mediaItem.listen((item) {
      DiscordRpcService.instance.updateActivity(
        item,
        isPlaying: _aniplixPlayer!.audioPlayer.playing,
        position: _aniplixPlayer!.audioPlayer.position,
      );
    });
    _aniplixPlayer!.audioPlayer.playingStream.listen((playing) {
      DiscordRpcService.instance.updateActivity(
        _aniplixPlayer!.mediaItem.value,
        isPlaying: playing,
        position: _aniplixPlayer!.audioPlayer.position,
      );
    });
    _aniplixPlayer!.audioPlayer.positionStream.listen((pos) {
      if (!_aniplixPlayer!.audioPlayer.playing) return;
      DiscordRpcService.instance.updateActivity(
        _aniplixPlayer!.mediaItem.value,
        isPlaying: true,
        position: pos,
      );
    });
    progressStreams = Rx.defer(
      () => Rx.combineLatest3(
        aniplixPlayer.audioPlayer.positionStream,
        aniplixPlayer.audioPlayer.playbackEventStream,
        aniplixPlayer.audioPlayer.playerStateStream,
        (Duration a, PlaybackEvent b, PlayerState c) => ProgressBarStreams(
          currentPos: a,
          currentPlaybackState: b,
          currentPlayerState: c,
        ),
      ),
      reusable: true,
    );
    notifyListeners();
  }

  void switchShowLyrics({bool? value}) {
    _showLyrics = value ?? !_showLyrics;
    notifyListeners();
  }

  Timer? _sleepTimer;
  Duration? _sleepRemaining;
  Duration? get sleepRemaining => _sleepRemaining;
  bool get hasSleepTimer => _sleepTimer != null;

  void setSleepTimer(Duration duration) {
    _sleepTimer?.cancel();
    _sleepRemaining = duration;
    notifyListeners();

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_sleepRemaining == null || _sleepRemaining!.inSeconds <= 0) {
        aniplixPlayer.pause();
        aniplixPlayer.audioPlayer.setVolume(aniplixPlayer.baseVolume);
        cancelSleepTimer();
        return;
      }
      _sleepRemaining = _sleepRemaining! - const Duration(seconds: 1);
      // Gentle exponential-style fadeout in the last 20 seconds before sleep
      if (_sleepRemaining!.inSeconds <= 20 && _sleepRemaining!.inSeconds > 0) {
        final fraction = (_sleepRemaining!.inSeconds / 20.0).clamp(0.0, 1.0);
        aniplixPlayer.audioPlayer.setVolume(aniplixPlayer.baseVolume * fraction);
      }
      notifyListeners();
    });
  }

  bool get sleepAtEndOfSong => aniplixPlayer.stopAfterCurrent.value;

  void setSleepAtEndOfSong() {
    cancelSleepTimer();
    aniplixPlayer.stopAfterCurrent.value = true;
    notifyListeners();
  }

  void cancelSleepTimer() {
    if (aniplixPlayer.stopAfterCurrent.value) {
      aniplixPlayer.stopAfterCurrent.value = false;
    }
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepRemaining = null;
    if (_aniplixPlayer != null) {
      aniplixPlayer.audioPlayer.setVolume(aniplixPlayer.baseVolume);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    // Do NOT dispose aniplixPlayer or its underlying audioPlayer singleton here!
    // The player is an OS-bound background audio handler managed by AudioService;
    // disposing its audioPlayer permanently destroys ExoPlayer for the entire process.
    super.dispose();
  }
}
