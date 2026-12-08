// ignore_for_file: file_names, avoid_renaming_method_parameters, experimental_member_api
import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:math' as math;
import 'package:desktop_music_player/features/music/models/saavn_model.dart';
import 'package:desktop_music_player/features/music/models/yt_music_model.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/saavn_api.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/player/queue_persistence_service.dart';
import 'package:desktop_music_player/features/music/services/player/ytstream_source.dart';
import 'package:desktop_music_player/features/music/services/player/music_log.dart';
import 'package:desktop_music_player/features/music/services/player/playback_supervisor.dart';
import 'package:audio_service/audio_service.dart';
import 'package:easy_debounce/easy_throttle.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/global_conts.dart';
import 'package:desktop_music_player/core/services/app_media_coordinator.dart';
import 'package:desktop_music_player/features/music/services/home_widget_service.dart';
import 'package:desktop_music_player/features/music/services/music_haptics_service.dart';
import 'package:desktop_music_player/features/music/services/system_volume_service.dart';
import 'package:desktop_music_player/features/music/services/eight_d_audio_service.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
List<int> generateRandomIndices(int length) {
  List<int> indices = List<int>.generate(length, (i) => i);
  indices.shuffle();
  return indices;
}

class AniplixMusicPlayer extends BaseAudioHandler
    with SeekHandler, QueueHandler {
  static const String _toggleLikeAction = 'toggleLike';
  static const String _likedNotificationIcon =
      'drawable/ic_notification_favorite';
  static const String _unlikedNotificationIcon =
      'drawable/ic_notification_favorite_border';
  static const String _toggleShuffleAction = 'toggleShuffle';
  static const String _cycleRepeatAction = 'cycleRepeat';

  late AudioPlayer audioPlayer;
  AndroidLoudnessEnhancer? _loudness;

  /// Soft Mode: the music alone plays quieter (own saved %), the phone's
  /// media volume stays untouched. Toggled from Now Playing.
  final BehaviorSubject<bool> softMode = BehaviorSubject<bool>.seeded(false);
  final BehaviorSubject<double> softPercent =
      BehaviorSubject<double>.seeded(0.3);

  /// Player volume the music should sit at when nothing else changes it.
  double get baseVolume => softMode.value ? softPercent.value : 1.0;

  /// 8D Audio spatial surround effect service
  EightDAudioService get eightDService => EightDAudioService.instance;

  Future<void> _loadSoftMode() async {
    try {
      final pct = await MusicDBService.getSettingStr(MusicStrConsts.softModePercent);
      final on = await MusicDBService.getSettingBool(MusicStrConsts.softModeOn);
      final parsed = double.tryParse(pct ?? '');
      if (parsed != null) softPercent.add(parsed.clamp(0.05, 1.0));
      softMode.add(on ?? false);
      await audioPlayer.setVolume(baseVolume);
    } catch (e) {
      log("Failed to load Soft Mode: $e", name: "AniplixPlayer");
    }
  }

  Future<void> setSoftMode(bool on) async {
    softMode.add(on);
    await audioPlayer.setVolume(baseVolume);
    await MusicDBService.putSettingBool(MusicStrConsts.softModeOn, on);
  }

  Future<void> setSoftPercent(double pct, {bool persist = true}) async {
    final v = pct.clamp(0.05, 1.0);
    softPercent.add(v);
    if (softMode.value) await audioPlayer.setVolume(v);
    if (persist) {
      await MusicDBService.putSettingStr(MusicStrConsts.softModePercent, v.toString());
    }
  }

  /// Software boost above 100% (1.0 = off, 2.0 = +6 dB) through the Android
  /// loudness enhancer. just_audio's own volume cannot go above 1.0.
  Future<void> setBoostGain(double gain) async {
    final l = _loudness;
    if (l == null) return;
    try {
      if (gain <= 1.0001) {
        await l.setTargetGain(0.0);
        await l.setEnabled(false);
      } else {
        await l.setTargetGain(20 * (math.log(gain) / math.ln10));
        await l.setEnabled(true);
      }
    } catch (e) {
      log("Failed to set boost: $e", name: "AniplixPlayer");
    }
  }
  BehaviorSubject<bool> fromPlaylist = BehaviorSubject<bool>.seeded(false);
  BehaviorSubject<bool> isOffline = BehaviorSubject<bool>.seeded(false);
  BehaviorSubject<bool> shuffleMode = BehaviorSubject<bool>.seeded(false);
  BehaviorSubject<String?> loadingMediaId = BehaviorSubject<String?>.seeded(null);
  int _activePlayToken = 0;
  bool _autoAdvanceInProgress = false;

  // ── Retry & auto-skip: don't let a failed song stop the queue ──
  static const int _maxSourceRetries = 3;
  int _consecutiveFailures = 0;

  /// Bumped on every new play request (list tap, search, reels, artist page...).
  /// The mini player uses it to re-appear after it was swiped away.
  final ValueNotifier<int> playEpoch = ValueNotifier<int>(0);
  bool _notificationDismissed = false;

  // ── AB Section Repeat Looper ──
  final ValueNotifier<Duration?> abPointA = ValueNotifier<Duration?>(null);
  final ValueNotifier<Duration?> abPointB = ValueNotifier<Duration?>(null);
  final ValueNotifier<bool> isAbLooping = ValueNotifier<bool>(false);
  bool _isSeekingAbLoop = false;

  void setAbPointA([Duration? pos]) {
    final newPos = pos ?? audioPlayer.position;
    debugPrint('🔁 [ABLoop] setAbPointA: pos=$newPos (audioPlayer.position=${audioPlayer.position})');
    abPointA.value = newPos;
    if (abPointB.value != null && abPointB.value! <= newPos) {
      debugPrint('🔁 [ABLoop] Point B (${abPointB.value}) was <= new Point A ($newPos). Clearing Point B.');
      abPointB.value = null;
    }
    isAbLooping.value = abPointA.value != null && abPointB.value != null;
    debugPrint('🔁 [ABLoop] Point A set! Current State -> Point A: ${abPointA.value}, Point B: ${abPointB.value}, isLooping: ${isAbLooping.value}');
  }

  void setAbPointB([Duration? pos]) {
    final newPos = pos ?? audioPlayer.position;
    debugPrint('🔁 [ABLoop] setAbPointB: pos=$newPos (audioPlayer.position=${audioPlayer.position})');
    if (abPointA.value != null && newPos <= abPointA.value!) {
      final oldA = abPointA.value!;
      debugPrint('🔁 [ABLoop] Point B ($newPos) is earlier than Point A ($oldA). Swapping A and B!');
      abPointA.value = newPos;
      abPointB.value = oldA;
    } else {
      abPointB.value = newPos;
    }
    isAbLooping.value = abPointA.value != null && abPointB.value != null;
    debugPrint('🔁 [ABLoop] Point B set! Current State -> Point A: ${abPointA.value}, Point B: ${abPointB.value}, isLooping: ${isAbLooping.value}');
    if (isAbLooping.value && abPointA.value != null && audioPlayer.position >= abPointB.value!) {
      _isSeekingAbLoop = true;
      debugPrint('🔁 [ABLoop] Current position (${audioPlayer.position}) >= Point B (${abPointB.value}). Seeking to Point A (${abPointA.value})...');
      audioPlayer.seek(abPointA.value!).then((_) {
        Future.delayed(const Duration(milliseconds: 300), () {
          _isSeekingAbLoop = false;
        });
      }).catchError((_) {
        _isSeekingAbLoop = false;
      });
    }
  }

  void clearAbLoop([String reason = 'unspecified']) {
    debugPrint('🛑 [ABLoop] clearAbLoop called! Reason: $reason | Previous -> Point A: ${abPointA.value}, Point B: ${abPointB.value}, isLooping: ${isAbLooping.value}');
    debugPrint('🛑 [ABLoop] Caller StackTrace:\n${StackTrace.current}');
    abPointA.value = null;
    abPointB.value = null;
    isAbLooping.value = false;
    _isSeekingAbLoop = false;
  }

  // ── Background / error self-healing ─────────────────────────────────
  late final PlaybackSupervisor _supervisor;
  bool _locksHeld = false;
  bool _pausedByInterruption = false;
  Duration _lastKnownPosition = Duration.zero;
  String? _lastKnownPositionMediaId;
  static const MethodChannel _batteryChannel =
      MethodChannel('com.devstudio.aniplix/battery');

  BehaviorSubject<List<MediaItem>> relatedSongs =
      BehaviorSubject<List<MediaItem>>.seeded([]);
  BehaviorSubject<LoopMode> loopMode =
      BehaviorSubject<LoopMode>.seeded(LoopMode.off);
  int currentPlayingIdx = 0;
  int shuffleIdx = 0;
  List<int> shuffleList = [];

  bool get hasNextSong {
    if (loopMode.value == LoopMode.all) return true;
    if (shuffleMode.value) {
      return shuffleIdx < (queue.value.length - 1);
    } else {
      return currentPlayingIdx < (queue.value.length - 1);
    }
  }

  double _previousVolume = 1.0;
  bool _wasPlayingBeforeVolumeMute = false;
  bool isSmoothPauseEnabled = true;
  bool isSmoothPausing = false;
  bool _isCurrentMediaLiked = false;
  int smoothPauseDuration = 500;

  // ── New playback features ─────────────────────────────────────────
  bool normalizeVolume = false;
  bool skipSilence = false;
  int crossfadeDuration = 0; // seconds, 0 = disabled
  bool playVideoTrack = false;
  final BehaviorSubject<String?> currentVideoStreamUrl = BehaviorSubject<String?>.seeded(null);
  final BehaviorSubject<VideoStreamResult?> currentVideoStreamResult = BehaviorSubject<VideoStreamResult?>.seeded(null);
  final BehaviorSubject<bool> isVideoMode = BehaviorSubject<bool>.seeded(false);

  // ── Freeze prevention: pause-time tracking ────────────────────────
  DateTime? _lastPauseTime;
  static const Duration _pauseThreshold = Duration(minutes: 15);
  Timer? _loadingTimeoutTimer;
  // Must cover resolve (15 s) + load (12 s) of ONE attempt plus the retry backoff,
  // otherwise this watchdog aborts a perfectly valid slower load (e.g. in the
  // background on a throttled network).
  static const Duration _loadingTimeout = Duration(seconds: 45);
  // ignore: unused_field
  bool _isLoadingTimedOut = false;

  AniplixMusicPlayer() {
    MusicDBService.getSettingBool(MusicStrConsts.smoothPauseEffect)
        .then((value) {
      isSmoothPauseEnabled = value ?? true;
    });
    MusicDBService.getSettingStr(MusicStrConsts.smoothPauseDuration)
        .then((value) {
      smoothPauseDuration = int.tryParse(value ?? "500") ?? 500;
    });
    MusicDBService.getSettingBool(MusicStrConsts.normalizeVolume)
        .then((value) {
      normalizeVolume = value ?? false;
    });
    MusicDBService.getSettingBool(MusicStrConsts.skipSilence)
        .then((value) {
      skipSilence = value ?? false;
    });
    MusicDBService.getSettingStr(MusicStrConsts.crossfadeDuration)
        .then((value) {
      crossfadeDuration = int.tryParse(value ?? '0') ?? 0;
    });
    MusicDBService.getSettingBool(MusicStrConsts.playVideoTrack)
        .then((value) {
      playVideoTrack = value ?? false;
    });

    AudioPipeline? pipeline;
    if (!kIsWeb && Platform.isAndroid) {
      try {
        _loudness = AndroidLoudnessEnhancer();
        pipeline = AudioPipeline(androidAudioEffects: [_loudness!]);
      } catch (e) {
        log("Failed to initialize AudioPipeline: $e", name: "AniplixPlayer");
      }
    }

    if (pipeline != null) {
      audioPlayer = AudioPlayer(
        // Interruptions (calls, other apps taking focus, headphones unplugged) are
        // handled in ONE place: PlayerInitializer. Two handlers racing each other
        // was one cause of songs staying paused after a short interruption.
        handleInterruptions: false,
        handleAudioSessionActivation: true,
        audioPipeline: pipeline,
      );
    } else {
      audioPlayer = AudioPlayer(
        // Interruptions (calls, other apps taking focus, headphones unplugged) are
        // handled in ONE place: PlayerInitializer. Two handlers racing each other
        // was one cause of songs staying paused after a short interruption.
        handleInterruptions: false,
        handleAudioSessionActivation: true,
      );
    }
    audioPlayer.setVolume(1);
    unawaited(_loadSoftMode());

    _supervisor = PlaybackSupervisor(
      engine: _JustAudioEngine(audioPlayer),
      isLoading: () => loadingMediaId.value != null,
      invalidateStream: () async {
        if (queue.value.isEmpty || currentPlayingIdx >= queue.value.length) return;
        final item = queue.value[currentPlayingIdx];
        final src = item.extras?['source']?.toString().toLowerCase() ?? '';
        if (src.contains('youtube') || item.id.contains('youtube')) {
          await invalidateAudioStream(item.id);
        }
      },
      reload: ({Duration? startAt, required bool autoPlay}) async {
        if (queue.value.isEmpty || currentPlayingIdx >= queue.value.length) return;
        await prepare4play(
          idx: currentPlayingIdx,
          doPlay: autoPlay,
          keepPlaying: true,
          startAt: startAt,
        );
      },
    );

    audioPlayer.playbackEventStream.listen((event) {
      _broadcastPlayerEvent(event);
    }, onError: (Object e, StackTrace st) {
      // ExoPlayer reported an error mid-playback (expired/closed stream URL,
      // network drop while the app was in the background...). Rebuild the
      // source at the same position instead of leaving the player stuck.
      log('Playback error: $e', name: 'AniplixPlayer');
      mlog('player error ${e.runtimeType}: $e | pos=${audioPlayer.position} lastKnown=$_lastKnownPosition state=${audioPlayer.processingState} playing=${audioPlayer.playing}', level: 'ERROR');
      unawaited(_recoverFromPlaybackError());
    });

    audioPlayer.setLoopMode(LoopMode.off);

    Rx.combineLatest2(
      audioPlayer.sequenceStream,
      audioPlayer.currentIndexStream,
      (sequence, index) {
        if (sequence == null || sequence.isEmpty) return null;
        final safeIndex = (index ?? 0).clamp(0, sequence.length - 1);
        return sequence[safeIndex].tag as MediaItem;
      },
    ).whereType<MediaItem>().listen((currentItem) {
      final prevId = mediaItem.valueOrNull?.id;
      if (prevId != null && prevId != currentItem.id) {
        clearAbLoop('songChanged: prev=$prevId, next=${currentItem.id}');
      }
      mediaItem.add(currentItem);
      unawaited(_refreshCurrentMediaLikeStatus());
      _syncHomeWidget();
    });

    audioPlayer.processingStateStream.listen((state) {
      mlog('state=$state pos=${audioPlayer.position} dur=${audioPlayer.duration} playing=${audioPlayer.playing}');
      if (state == ProcessingState.completed) {
        EasyThrottle.throttle(
          'skipNext',
          const Duration(milliseconds: 800),
          _handleTrackCompleted,
        );
      }
    });

    Duration? dbgPrevPos;
    audioPlayer.positionStream.listen((event) {
      // Diagnostics for the "song restarts 2-3 times at start" bug: log every
      // backwards jump of the playback position while the player is playing.
      final prev = dbgPrevPos;
      dbgPrevPos = event;
      if (prev != null &&
          audioPlayer.playing &&
          event < prev - const Duration(milliseconds: 300)) {
        mlog('position JUMP BACK $prev -> $event state=${audioPlayer.processingState} id=${mediaItem.valueOrNull?.id}', level: 'WARN');
      }
      if (audioPlayer.processingState == ProcessingState.ready) {
        _lastKnownPosition = event;
        _lastKnownPositionMediaId = mediaItem.valueOrNull?.id;
      }
      if (audioPlayer.playing) {
        MusicHapticsService.instance.triggerBeat();
      }

      // AB Section Repeat Looper
      if (isAbLooping.value && abPointA.value != null && abPointB.value != null && !_isSeekingAbLoop) {
        final start = abPointA.value!;
        final end = abPointB.value!;
        if (end > start && event >= end) {
          _isSeekingAbLoop = true;
          debugPrint('🔁 [ABLoop] Loop Triggered! Hit Point B ($event >= $end). Seeking back to Point A ($start)...');
          audioPlayer.seek(start).then((_) {
            Future.delayed(const Duration(milliseconds: 300), () {
              _isSeekingAbLoop = false;
            });
          }).catchError((e) {
            debugPrint('⚠️ [ABLoop] Seek error: $e');
            _isSeekingAbLoop = false;
          });
        }
      }

      EasyThrottle.throttle('loadRelatedSongs', const Duration(seconds: 5),
          () async => check4RelatedSongs());

      EasyThrottle.throttle('syncHomeWidgetProgress', const Duration(seconds: 1), () {
        _syncHomeWidget();
      });

      if (event.inSeconds % 10 == 0 && queue.value.isNotEmpty) {
        _saveQueueState();
      }

      // Gapless next-song preloader (SuvMusic parity: pre-resolve 20s before song ends)
      final currentDur = mediaItem.value?.duration ?? audioPlayer.duration;
      if (currentDur != null && currentDur.inSeconds > 25 && event >= currentDur - const Duration(seconds: 20)) {
        EasyThrottle.throttle('preloadNextTrack', const Duration(seconds: 15), () {
          _preloadNextQueueTrack();
        });
      }
    });

    queue.listen((e) {
      shuffleList = generateRandomIndices(e.length);
    });

    audioPlayer.playingStream.listen((playing) {
      EightDAudioService.instance.setPlaying(playing);
      _syncCommunityLiveActivity(playing);
    });
    EightDAudioService.instance.attachPlayer(this);

    _setupVolumeBasedPlaybackControl();
  }

  void _setupVolumeBasedPlaybackControl() async {
    await SystemVolumeService.instance.init();
    _previousVolume = SystemVolumeService.instance.currentVolume;

    SystemVolumeService.instance.volumeStream.listen((currentVolume) async {
      final shouldPauseOnMute = await MusicDBService.getSettingBool(
        MusicStrConsts.pauseMusicOnMediaMuted,
        defaultValue: true,
      );
      if (shouldPauseOnMute != true) {
        _previousVolume = currentVolume;
        return;
      }

      if (currentVolume == 0.0 && _previousVolume > 0.0) {
        if (audioPlayer.playing) {
          _wasPlayingBeforeVolumeMute = true;
          pause();
        } else {
          _wasPlayingBeforeVolumeMute = false;
        }
      } else if (currentVolume > 0.0 && _previousVolume == 0.0) {
        if (_wasPlayingBeforeVolumeMute && !audioPlayer.playing) {
          play();
          _wasPlayingBeforeVolumeMute = false;
        }
      }
      _previousVolume = currentVolume;
    });
  }

  // ── Freeze prevention: loading timeout ───────────────────────────
  void _startLoadingTimeout() {
    _cancelLoadingTimeout();
    _isLoadingTimedOut = false;
    _loadingTimeoutTimer = Timer(_loadingTimeout, () {
      if (loadingMediaId.value != null) {
        log("⚠️ Loading timed out after ${_loadingTimeout.inSeconds}s → resetting player", name: "AniplixPlayer");
        _isLoadingTimedOut = true;
        loadingMediaId.add(null);
        _activePlayToken++;
        // Try to stop and clear the stuck state
        audioPlayer.stop().catchError((_) {});
      }
    });
  }

  void _cancelLoadingTimeout() {
    _loadingTimeoutTimer?.cancel();
    _loadingTimeoutTimer = null;
  }

  void _broadcastPlayerEvent(PlaybackEvent event) {
    bool isPlaying = audioPlayer.playing;
    final controls = <MediaControl>[
      MediaControl.skipToPrevious,
      isPlaying ? MediaControl.pause : MediaControl.play,
      MediaControl.skipToNext,
    ];
    if (queue.value.isNotEmpty) {
      controls.add(
        MediaControl.custom(
          androidIcon: _isCurrentMediaLiked
              ? _likedNotificationIcon
              : _unlikedNotificationIcon,
          label: _isCurrentMediaLiked ? tr.tUnlike : tr.tLike98b8,
          name: _toggleLikeAction,
        ),
      );
    }
    playbackState.add(PlaybackState(
      controls: controls,
      processingState: switch (event.processingState) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
      androidCompactActionIndices: const [0, 1, 2],
      systemActions: const {MediaAction.seek},
      updatePosition: audioPlayer.position,
      playing: isPlaying,
      bufferedPosition: audioPlayer.bufferedPosition,
      speed: audioPlayer.speed,
    ));
    _syncPlaybackLocks(isPlaying);
    _syncHomeWidget();
  }

  /// Holds a Wi-Fi lock (and asks the OS for the battery-optimisation exemption
  /// once) while audio is playing. audio_service already holds a CPU wake lock;
  /// the Wi-Fi radio is what dozes first when the screen is off, which stalls
  /// the YouTube/Saavn stream and ends in a silent pause.
  void _syncPlaybackLocks(bool playing) {
    if (kIsWeb || !Platform.isAndroid || playing == _locksHeld) return;
    _locksHeld = playing;
    _batteryChannel
        .invokeMethod('setPlaybackLocks', {'active': playing})
        .catchError((Object e) {
      log('setPlaybackLocks failed: $e', name: 'AniplixPlayer');
      return null;
    });
    if (playing) unawaited(_askBatteryExemptionOnce());
  }

  /// Phones like the vivo V2311 (Funtouch OS) freeze or kill background apps
  /// that are not exempt from battery optimisation, even with a foreground
  /// service. The helper existed in the app but was never called, so the
  /// exemption was never requested. Ask exactly once, a few seconds after the
  /// first song starts (system dialog, user can say no).
  Future<void> _askBatteryExemptionOnce() async {
    try {
      final asked = await MusicDBService.getSettingBool(
          'battery_exemption_asked_v1', defaultValue: false);
      if (asked == true) return;
      await Future.delayed(const Duration(seconds: 4));
      if (!audioPlayer.playing) return;
      final ignoring =
          await _batteryChannel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
      await MusicDBService.putSettingBool('battery_exemption_asked_v1', true);
      if (ignoring == true) return;
      await _batteryChannel.invokeMethod('requestIgnoreBatteryOptimization');
    } catch (e) {
      log('battery exemption request failed: $e', name: 'AniplixPlayer');
    }
  }

  void _syncHomeWidget() {
    final item = mediaItem.value;
    final pos = audioPlayer.position.inSeconds;
    final dur = audioPlayer.duration?.inSeconds ?? item?.duration?.inSeconds ?? 0;

    final currentQueue = queue.value;
    final upcomingList = <Map<String, dynamic>>[];
    final startIndex = currentPlayingIdx + 1;
    for (int i = startIndex; i < currentQueue.length && i < startIndex + 5; i++) {
      final qItem = currentQueue[i];
      upcomingList.add({
        'title': qItem.title,
        'artist': qItem.artist ?? '',
        'artworkUri': qItem.artUri?.toString(),
        'index': i,
      });
    }

    AniPlixHomeWidgetService.updateWidget(
      title: item?.title ?? tr.tAniplixMusic,
      artist: item?.artist ?? tr.tSelectATrack,
      isPlaying: audioPlayer.playing,
      artworkUri: item?.artUri?.toString(),
      positionSeconds: pos,
      durationSeconds: dur,
      upcomingQueueJson: jsonEncode(upcomingList),
    );
  }

  void _broadcastCurrentPlaybackState() {
    _broadcastPlayerEvent(audioPlayer.playbackEvent);
  }

  Future<void> _refreshCurrentMediaLikeStatus({bool forceNotify = false}) async {
    if (queue.value.isEmpty || currentPlayingIdx >= queue.value.length) {
      final wasLiked = _isCurrentMediaLiked;
      _isCurrentMediaLiked = false;
      if (wasLiked || forceNotify) _broadcastCurrentPlaybackState();
      return;
    }
    final media = currentMedia;
    final mediaId = media.id;
    try {
      final isLiked =
          await MusicDBService.isMediaLiked(MediaItem2MediaItemDB(media));
      if (queue.value.isEmpty || currentPlayingIdx >= queue.value.length) return;
      if (currentMedia.id != mediaId) return;
      if (_isCurrentMediaLiked != isLiked || forceNotify) {
        _isCurrentMediaLiked = isLiked;
        _broadcastCurrentPlaybackState();
      }
    } catch (e) {
      log("Failed to refresh like state: $e", name: "AniplixPlayer");
    }
  }

  Future<void> _toggleCurrentMediaLike() async {
    if (queue.value.isEmpty || currentPlayingIdx >= queue.value.length) return;
    final media = currentMedia;
    final nextLikeState = !_isCurrentMediaLiked;
    final mediaItemDB = MediaItem2MediaItemDB(media);
    try {
      if (nextLikeState) {
        await MusicDBService.addMediaItem(
          mediaItemDB,
          MusicDBService.likedPlaylist,
        );
      }
      await MusicDBService.likeMediaItem(mediaItemDB, isLiked: nextLikeState);
    } catch (e) {
      log("Failed to toggle like: $e", name: "AniplixPlayer");
    } finally {
      await _refreshCurrentMediaLikeStatus(forceNotify: true);
    }
  }

  MediaItemModel get currentMedia => queue.value.isNotEmpty
      ? mediaItem2MediaItemModel(queue.value[currentPlayingIdx])
      : mediaItemModelNull;

  @override
  Future<dynamic> customAction(String name,
      [Map<String, dynamic>? extras]) async {
    if (name == _toggleLikeAction) {
      await _toggleCurrentMediaLike();
      return null;
    }
    if (name == _toggleShuffleAction) {
      await toggleShuffle();
      _broadcastCurrentPlaybackState();
      return null;
    }
    if (name == _cycleRepeatAction) {
      // in order -> repeat all -> repeat one -> shuffle -> in order
      if (shuffleMode.value) {
        await shuffle(false);
        setLoopMode(LoopMode.off);
      } else {
        switch (loopMode.value) {
          case LoopMode.off:
            setLoopMode(LoopMode.all);
          case LoopMode.all:
            setLoopMode(LoopMode.one);
          case LoopMode.one:
            setLoopMode(LoopMode.off);
            await shuffle(true);
        }
      }
      _broadcastCurrentPlaybackState();
      return null;
    }
    return super.customAction(name, extras);
  }

  @override
  Future<void> play() async {
    try {
      // ── Freeze prevention: check if paused too long → reload song ──
      if (_lastPauseTime != null) {
        final pauseDuration = DateTime.now().difference(_lastPauseTime!);
        if (pauseDuration > _pauseThreshold) {
          debugPrint('🎵 Paused for ${pauseDuration.inMinutes} min (>${_pauseThreshold.inMinutes} min) → reloading song to refresh expired URL');
          _lastPauseTime = null;
          _cancelLoadingTimeout();
          // Reload the current song from scratch (re-fetch URL)
          if (queue.value.isNotEmpty && currentPlayingIdx < queue.value.length) {
            await prepare4play(idx: currentPlayingIdx, doPlay: true);
            return;
          }
        }
      }
      _lastPauseTime = null;
      _pausedByInterruption = false;

      // Self-heal: the player has no source (stopped by the OS/swipe-away,
      // failed load, process revived) but the queue still has the item the UI
      // shows. A bare audioPlayer.play() on an idle player silently does
      // nothing - that was the "UI says paused/playing, song does not resume,
      // needs repair" symptom. Rebuild the source at the last known position.
      if (_needsSourceReload()) {
        debugPrint('🎵 play(): player is idle with a queued item -> reloading source');
        await prepare4play(
          idx: currentPlayingIdx,
          doPlay: true,
          startAt: _resumePositionForCurrent(),
        );
        return;
      }

      final mediaId = currentMedia.id;
      debugPrint('🎵 play() called, mediaId: $mediaId');
      AppMediaCoordinator.instance.claimFocus(owner: this, onPause: pause);
      if (mediaId.isNotEmpty) {
        debugPrint('🎵 setMedia called BEFORE play');
      }
      mlog('play() id=$mediaId pos=${audioPlayer.position} state=${audioPlayer.processingState}');
      _supervisor.watchPlayback();
      await audioPlayer.play();
    } catch (e) {
      log("Error during play: $e", name: "AniplixPlayer");
      rethrow;
    }
  }


  /// Before retrying a failed load: forget the (possibly expired / 403) stream
  /// URL and drop the native player so the retry starts from a clean engine.
  Future<void> _resetBeforeRetry() async {
    try {
      final item = queue.value.isNotEmpty && currentPlayingIdx < queue.value.length
          ? queue.value[currentPlayingIdx]
          : mediaItem.valueOrNull;
      if (item != null) {
        final src = item.extras?['source']?.toString().toLowerCase() ?? '';
        if (src.contains('youtube') || item.id.contains('youtube')) {
          await invalidateAudioStream(item.id);
        }
      }
    } catch (_) {}
    await _supervisor.hardReset();
  }

  bool _needsSourceReload() {
    return queue.value.isNotEmpty &&
        currentPlayingIdx >= 0 &&
        currentPlayingIdx < queue.value.length &&
        loadingMediaId.value == null &&
        audioPlayer.processingState == ProcessingState.idle;
  }

  Duration? _resumePositionForCurrent() {
    final id = queue.value[currentPlayingIdx].id;
    if (_lastKnownPositionMediaId == id && _lastKnownPosition > const Duration(seconds: 1)) {
      // Resume half a second before where it broke.
      return _lastKnownPosition - const Duration(milliseconds: 500);
    }
    return null;
  }

  /// Rebuilds the current source (fresh stream URL) at the same position after
  /// a mid-playback error. Bounded by the supervisor's budget.
  Future<void> _recoverFromPlaybackError() async {
    if (loadingMediaId.value != null) return;
    if (queue.value.isEmpty || currentPlayingIdx >= queue.value.length) return;
    final resumeAt = _resumePositionForCurrent();
    mlog('recover: reason=error resumeAt=$resumeAt lastKnown=$_lastKnownPosition id=${queue.value[currentPlayingIdx].id}', level: 'WARN');
    final ok = await _supervisor.recover(
      reason: 'error',
      resumeAt: resumeAt,
    );
    mlog('recover: done ok=$ok recoveries=${_supervisor.recoveries}');
  }

  // ── Interruptions (single owner: PlayerInitializer calls these) ────────
  Future<void> onInterruptionBegin({required bool transient}) async {
    if (!audioPlayer.playing) {
      _pausedByInterruption = false;
      return;
    }
    _pausedByInterruption = transient;
    try {
      await audioPlayer.pause();
    } catch (e) {
      log('interruption pause failed: $e', name: 'AniplixPlayer');
    }
  }

  Future<void> onInterruptionEnd({required bool autoResume}) async {
    final shouldResume = _pausedByInterruption && autoResume && !audioPlayer.playing;
    _pausedByInterruption = false;
    if (shouldResume) {
      await play();
    }
  }

  Future<void> onBecomingNoisy() async {
    _pausedByInterruption = false;
    if (audioPlayer.playing) {
      try {
        await audioPlayer.pause();
      } catch (_) {}
    }
  }

  /// The user came back to the app: make the notification/UI state equal to
  /// what the engine really does, and repair what the background broke.
  Future<void> onAppResumed() async {
    try {
      _broadcastCurrentPlaybackState();
      if (loadingMediaId.value != null) return;
      final st = audioPlayer.processingState;
      if (audioPlayer.playing && st != ProcessingState.completed) {
        _supervisor.watchPlayback(); // proves the engine is really advancing
      }
      if (audioPlayer.playing && st == ProcessingState.idle && queue.value.isNotEmpty) {
        // "Playing" but nothing is loaded: the stream died while we were away.
        await _recoverFromPlaybackError();
      } else if (audioPlayer.playing && st == ProcessingState.completed) {
        // The track ended while the app was throttled and the advance was missed.
        EasyThrottle.throttle('skipNext', const Duration(milliseconds: 800), _handleTrackCompleted);
      }
    } catch (e) {
      log('onAppResumed failed: $e', name: 'AniplixPlayer');
    }
  }

  Future<void> check4RelatedSongs() async {
    try {
      final autoPlay =
          await MusicDBService.getSettingBool(MusicStrConsts.autoPlay);
      if (autoPlay != null && !autoPlay) {
        return;
      }

      if (queue.value.isNotEmpty &&
          (queue.value.length - currentPlayingIdx) < 2 &&
          loopMode.value != LoopMode.all) {
        final extras = currentMedia.extras ?? {};
        final source = extras["source"]?.toString() ??
            (currentMedia.id.contains('youtube') ? 'youtube' : 'saavn');

        if (source == "saavn") {
          String pid = currentMedia.id;
          if (!RegExp(r'^\d+$').hasMatch(pid)) {
            try {
              String? token = currentMedia.extras?["perma_url"]?.toString().split('/').last;
              if (token != null && (token.contains('?') || token.isEmpty)) token = null;

              if (token == null) {
                final searchRes = await SaavnAPI().fetchSongSearchResults(searchQuery: currentMedia.title, count: 3);
                final List? searchSongs = searchRes['songs'] as List?;
                if (searchSongs != null && searchSongs.isNotEmpty) {
                  final String? permaUrl = searchSongs[0]['perma_url']?.toString();
                  if (permaUrl != null) {
                    token = permaUrl.split('/').last;
                  }
                }
              }

              if (token != null && token.isNotEmpty) {
                final songData = await SaavnAPI().getSongFromToken(token, 'song');
                if (songData['songs'] != null && (songData['songs'] as List).isNotEmpty) {
                  final rawSong = songData['songs'][0];
                  final resolvedId = rawSong['id']?.toString() ?? 
                                     rawSong['mediaID']?.toString();
                  if (resolvedId != null) {
                    pid = resolvedId;
                  }
                }
              }
            } catch (err) {
              log("⚠️ [RelatedSongs] Failed to resolve Saavn token: $err", name: "AniplixPlayer");
            }
          }

          var songs = await compute(SaavnAPI().getRelated, pid);
          if (songs['total'] == 0 || songs['songs'] == null || (songs['songs'] as List).isEmpty) {
            songs = await compute(SaavnAPI().getRelatedViaRadio, pid);
          }

          if (songs['total'] > 0) {
            final List<MediaItem> temp =
                fromSaavnSongMapList2MediaItemList(songs['songs']);
            final relatedList = temp.sublist(1);
            relatedSongs.add(relatedList);
          }
        } else if (source.contains("youtube")) {
          final songs = await YTMusic()
              .getRelatedSongs(currentMedia.id.replaceAll('youtube', ''));
          if (songs.isNotEmpty) {
            final List<MediaItem> temp = ytmMapList2MediaItemList(songs);
            final relatedList = temp.sublist(1);
            relatedSongs.add(relatedList);
          }
        }
      }
      await loadRelatedSongs();
    } catch (e) {
      log("❌ [RelatedSongs] Error checking related songs: $e", name: "AniplixPlayer");
    }
  }

  Future<void> loadRelatedSongs() async {
    if (relatedSongs.value.isNotEmpty) {
      if ((queue.value.length - currentPlayingIdx) < 3 &&
          loopMode.value != LoopMode.all) {
        final itemsCount = relatedSongs.value.length;
        log("🚀 [RelatedSongs] Queue space low. Appending $itemsCount similar songs...", name: "AniplixPlayer");
        await addQueueItems(relatedSongs.value, atLast: true);
        fromPlaylist.add(false);
        relatedSongs.add([]);
      }
    }
  }

  @override
  Future<void> seek(Duration position) async {
    mlog('seek($position) playing=${audioPlayer.playing} state=${audioPlayer.processingState} from=${StackTrace.current.toString().split('\n').skip(1).take(3).map((l) => l.trim()).join(' <- ')}');
    audioPlayer.seek(position);
  }

  Future<void> seekNSecForward(Duration n) async {
    if ((audioPlayer.duration ?? Duration.zero) >= audioPlayer.position + n) {
      await audioPlayer.seek(audioPlayer.position + n);
    } else {
      await audioPlayer.seek(audioPlayer.duration ?? Duration.zero);
    }
  }

  Future<void> seekNSecBackward(Duration n) async {
    if (audioPlayer.position - n >= Duration.zero) {
      await audioPlayer.seek(audioPlayer.position - n);
    } else {
      await audioPlayer.seek(Duration.zero);
    }
  }

  void setLoopMode(LoopMode loopMode) {
    if (loopMode == LoopMode.one) {
      audioPlayer.setLoopMode(LoopMode.one);
    } else {
      audioPlayer.setLoopMode(LoopMode.off);
    }
    this.loopMode.add(loopMode);
  }

  Future<void> shuffle(bool shuffle) async {
    shuffleMode.add(shuffle);
    if (shuffle) {
      shuffleIdx = 0;
      shuffleList = generateRandomIndices(queue.value.length);
    }
  }

  Future<void> toggleShuffle() async {
    await shuffle(!shuffleMode.value);
  }

  Future<void> loadPlaylist(MediaPlaylist mediaList,
      {int idx = 0, bool doPlay = false, bool shuffling = false}) async {
    _activePlayToken++;
    try {
      await audioPlayer.pause();
    } catch (_) {}
    currentVideoStreamResult.add(null);
    currentVideoStreamUrl.add(null);
    isVideoMode.add(false);

    // Check if the clicked song is a downloaded song inside Downloads playlist
    if (mediaList.playlistName == "Downloads" && idx >= 0 && idx < mediaList.mediaItems.length) {
      final targetSong = mediaList.mediaItems[idx];
      final down = await MusicDBService.getDownloadDB(targetSong);
      if (down != null) {
        // Yes, the song is downloaded! Load all downloaded songs instead
        final downloaded = await MusicDBService.getDownloadedSongs();
        if (downloaded.isNotEmpty) {
          final downloadedIndex = downloaded.indexWhere((s) => s.id == targetSong.id);
          mediaList = MediaPlaylist(
            mediaItems: downloaded,
            playlistName: "Downloads",
          );
          idx = downloadedIndex != -1 ? downloadedIndex : 0;
        }
      }
    }

    fromPlaylist.add(true);
    queue.add([]);
    relatedSongs.add([]);
    queue.add(mediaList.mediaItems);
    queueTitle.add(mediaList.playlistName);
    shuffle(shuffling || shuffleMode.value);
    await prepare4play(idx: idx, doPlay: doPlay);
    _saveQueueState();
  }

  @override
  Future<void> pause() async {
    try {
      AppMediaCoordinator.instance.releaseFocus(this);
      // Cancel a source that is still loading. Otherwise its late completion
      // can call play() after the user already paused the player.
      _activePlayToken++;
      _pausedByInterruption = false;
      loadingMediaId.add(null);
      final initialVolume = audioPlayer.volume;
      // In video mode, NEVER do smooth pause: video must pause immediately without volume stutter
      if (isSmoothPauseEnabled && !isVideoMode.value && audioPlayer.playing && initialVolume > 0.1) {
        isSmoothPausing = true;
        int durationMs = smoothPauseDuration;
        const msPerStep = 20;
        int steps = durationMs ~/ msPerStep;
        if (steps < 1) steps = 1;
        final stepVolume = initialVolume / steps;
        double currentTargetVolume = initialVolume;
        for (int i = 1; i <= steps; i++) {
          if (!audioPlayer.playing) break;
          currentTargetVolume -= stepVolume;
          if (currentTargetVolume < 0.0) currentTargetVolume = 0.0;
          audioPlayer.setVolume(currentTargetVolume);
          await Future.delayed(const Duration(milliseconds: msPerStep));
        }
      }
      await audioPlayer.pause();
      _lastPauseTime = DateTime.now();
      debugPrint('🎵 pause() called, pause time tracked');
      if (initialVolume > 0.1) {
        await audioPlayer.setVolume(initialVolume);
      }
      isSmoothPausing = false;
    } catch (e) {
      isSmoothPausing = false;
      log("Error during pause: $e", name: "AniplixPlayer");
    }
  }

  Future<AudioSource> getAudioSource(MediaItem mediaItem) async {
    log("📁 [getAudioSource] Resolving source for track: '${mediaItem.title}' (ID: ${mediaItem.id})", name: "AniplixPlayer");
    final url = mediaItem.extras?["url"];
    final urlStr = url?.toString() ?? '';
    final isLocalPath = urlStr.startsWith('/') ||
        urlStr.startsWith('file://') ||
        RegExp(r'^[A-Za-z]:[/\\]').hasMatch(urlStr);
    if (urlStr.isNotEmpty && isLocalPath) {
      final cleanPath = urlStr.startsWith('file://')
          ? Uri.parse(urlStr).toFilePath()
          : urlStr;
      final file = File(cleanPath);
      if (await file.exists()) {
        log("💾 [getAudioSource] Local file found at: '$cleanPath'. Playing offline.", name: "AniplixPlayer");
        isOffline.add(true);
        return AudioSource.uri(Uri.file(cleanPath), tag: mediaItem);
      }
    }

    final down = await MusicDBService.getDownloadDB(
        mediaItem2MediaItemModel(mediaItem));
    if (down != null) {
      final offlinePath = '${down.filePath}/${down.fileName}';
      log("💾 [getAudioSource] Downloaded track found in DB. Playing offline path: '$offlinePath'", name: "AniplixPlayer");
      isOffline.add(true);
      return AudioSource.uri(Uri.file(offlinePath), tag: mediaItem);
    } else {
      isOffline.add(false);

      final sourceStr = mediaItem.extras?["source"]?.toString().toLowerCase() ?? '';
      final isYoutube = sourceStr == 'youtube' ||
          mediaItem.id.contains('youtube') ||
          mediaItem.id.startsWith('yt') ||
          mediaItem.id.startsWith('MP') ||
          mediaItem.id.length == 11 ||
          (mediaItem.extras?['perma_url']?.toString() ?? '').contains('youtube');

      if (isYoutube) {
        String? qualitySetting =
            await MusicDBService.getSettingStr(MusicStrConsts.strmQuality);
        if (qualitySetting == null || qualitySetting.isEmpty) {
          qualitySetting = await MusicDBService.getSettingStr(MusicStrConsts.ytStrmQuality);
        }
        final quality = (qualitySetting ?? "high").toLowerCase();
        var id = mediaItem.id.replaceAll(RegExp(r'^(youtube_|youtube|yt_|yt)'), '').replaceAll(RegExp(r'^_+'), '');
        if (id.startsWith("MPED")) {
          id = id.replaceFirst("MPED", "");
        }

        log("📺 [getAudioSource] Resolved as YouTube stream (Video ID: '$id', Quality: '$quality'). Returning YouTubeAudioSource.", name: "AniplixPlayer");
        currentVideoStreamUrl.add(null);

        // Return YouTubeAudioSource directly to bypass LockCachingAudioSource's
        // lack of proper user-agent/headers which causes 403 Forbidden errors.
        // YouTubeAudioSource fetches the stream internally using YoutubeExplode
        // (which sets correct headers) or falls back to Invidious/Piped.
        return YouTubeAudioSource(videoId: id, quality: quality, tag: mediaItem);
      } else {
        currentVideoStreamUrl.add(null);
        var streamUrl = url?.toString() ?? '';
        if (streamUrl.isEmpty) {
          log("📡 [getAudioSource] Stream URL is empty for JioSaavn song '${mediaItem.title}'. Fetching dynamically...", name: "AniplixPlayer");
          final songData = await SaavnAPI().fetchSongDetails(mediaItem.id);
          if (songData != null && songData['url'] != null) {
            streamUrl = songData['url'].toString();
            log("📡 [getAudioSource] Successfully retrieved JioSaavn stream URL dynamically: $streamUrl", name: "AniplixPlayer");
          }
        }

        if (streamUrl.isEmpty) {
          log("❌ [getAudioSource] Failed to resolve any streaming URL for JioSaavn track '${mediaItem.title}'", name: "AniplixPlayer");
          throw Exception("No streaming URL available for ${mediaItem.title}");
        }

        log("🎵 [getAudioSource] Resolved as JioSaavn stream. Returning LockCachingAudioSource for stream URL: $streamUrl", name: "AniplixPlayer");
        try {
          String? kurl = await getJsQualityURL(streamUrl);
          // ignore: experimental_member_use
          return LockCachingAudioSource(
            Uri.parse(kurl!),
            tag: mediaItem,
          );
        } catch (e) {
          // ignore: experimental_member_use
          return LockCachingAudioSource(
            Uri.parse(streamUrl),
            tag: mediaItem,
          );
        }
      }
    }
  }

  /// Resolves + warms the stream of the next [ahead] queue items. Called on
  /// every track start (and by the reels screen as the user swipes), not only
  /// 20 s before the end, so skipping/swiping to the next item starts at once.
  void prefetchAround(int index, {int ahead = 2}) {
    final q = queue.value;
    if (q.isEmpty) return;
    for (var k = 1; k <= ahead; k++) {
      final i = index + k;
      if (i < 0 || i >= q.length) break;
      final item = q[i];
      final src = item.extras?['source']?.toString().toLowerCase() ?? '';
      final isYt = src.contains('youtube') || item.id.contains('youtube');
      if (isYt) {
        unawaited(warmYouTubeStream(item.id.replaceAll('youtube', '')));
      }
    }
  }

  Future<void> _preloadNextQueueTrack() async {
    final enabled = await MusicDBService.getSettingBool(
      MusicStrConsts.preloadNextTrack,
      defaultValue: true,
    );
    if (enabled != true) return;

    final q = queue.value;
    if (q.isEmpty) return;
    final nextIdx = shuffleMode.value
        ? (shuffleIdx + 1 < shuffleList.length ? shuffleList[shuffleIdx + 1] : -1)
        : (currentPlayingIdx + 1 < q.length ? currentPlayingIdx + 1 : -1);

    if (nextIdx >= 0 && nextIdx < q.length) {
      final nextSong = q[nextIdx];
      final id = nextSong.id;
      if (id.contains('youtube') || !id.startsWith('http')) {
        final cleanId = id.replaceAll('youtube', '');
        prefetchYouTubeStream(cleanId);
      }
    }
  }

  Future<void> fetchVideoStreamForCurrentMedia({String targetQuality = '720p'}) async {
    final item = mediaItem.value;
    if (item == null) {
      currentVideoStreamResult.add(null);
      currentVideoStreamUrl.add(null);
      return;
    }

    final id = item.id;
    if (id.contains('youtube') || !id.startsWith('http')) {
      final cleanId = id.replaceAll('youtube', '');
      debugPrint("🎬 [AniplixPlayer] fetchVideoStreamForCurrentMedia started for '${item.title}' (cleanId: $cleanId, quality: $targetQuality)");
      try {
        final res = await getVideoStreamResult(cleanId, targetQuality: targetQuality);
        currentVideoStreamResult.add(res);
        currentVideoStreamUrl.add(res?.videoUrl);
        debugPrint("🎬 [AniplixPlayer] ✅ Video stream pre-fetch completed for '${item.title}' (Resolution: ${res?.resolution}, Available: ${res?.availableResolutions})");
      } catch (e) {
        debugPrint("⚠️ [AniplixPlayer] Failed to pre-fetch video stream: $e");
        log("Failed to fetch video stream: $e", name: "AniplixPlayer");
      }
    }
  }

  void setVideoQuality(String resolution) {
    final current = currentVideoStreamResult.value;
    if (current != null) {
      final updated = current.copyWithQuality(resolution);
      currentVideoStreamResult.add(updated);
      currentVideoStreamUrl.add(updated.videoUrl);
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < queue.value.length) {
      final targetSong = queue.value[index];
      debugPrint('''
🎵 [AniplixPlayer] 👆 skipToQueueItem triggered for queue index: $index
   🎵 Song: "${targetSong.title}" (Artist: ${targetSong.artist}, ID: ${targetSong.id})
   📍 Previous Index: $currentPlayingIdx -> New Index: $index
''');
      // Avoid reloading the track that is already loaded & active. Redundant
      // reloads (e.g. reels auto-scroll firing onPageChanged for the current
      // song) would pause the audio and could leave it stuck.
      if (index == currentPlayingIdx &&
          loadingMediaId.value == null &&
          audioPlayer.processingState != ProcessingState.idle) {
        debugPrint('🎵 [AniplixPlayer] Track at index $index is already playing. Skipping reload.');
        return super.skipToQueueItem(index);
      }
      currentPlayingIdx = index;
      await prepare4play(idx: index, doPlay: true);
    }
    return super.skipToQueueItem(index);
  }

  Future<void> playAudioSource({
    required AudioSource audioSource,
    required String mediaId,
    bool doPlay = true,
    int? token,
    bool keepPlaying = false,
    Duration? startAt,
  }) async {
    // Use direct audioPlayer.pause() here (not the smooth-pause overridden
    // pause()) so that track transitions are instant and the user doesn't
    // hear the current song fade out when skipping to the next one.
    //
    // keepPlaying (auto-advance / error recovery): do NOT pause. A pause here
    // flips playbackState.playing to false, which makes audio_service leave the
    // foreground state and drop its wake lock while the next stream is still
    // being resolved over the network. In the background that is exactly when
    // the OS freezes/kills the app or the load times out, and the song ends up
    // "paused" when the user comes back.
    if (!keepPlaying) {
      final paused = await _supervisor.guardOk(
          'playAudioSource.pause', () => audioPlayer.pause(), const Duration(seconds: 2));
      if (!paused && audioPlayer.playing) {
        await _supervisor.hardReset();
      }
    }
    // Video streams are only resolved when video mode is actually on (nothing
    // else reads them); resolving a 720p video manifest on EVERY track start
    // competed with the audio stream for the same YouTube endpoints.
    if (isVideoMode.value) {
      fetchVideoStreamForCurrentMedia();
    }
    if (token != null && token != _activePlayToken) return;
    if (doPlay) {
      AppMediaCoordinator.instance.claimFocus(owner: this, onPause: pause);
    }
    mlog('play start id=$mediaId startAt=$startAt doPlay=$doPlay keepPlaying=$keepPlaying');
    // NOTE: no seek(0) on the OLD source here. While the previous track was
    // still "playing" (auto-advance) that seek restarted the old song audibly.
    if (token != null && token != _activePlayToken) return;

    try {
      // Skip Silence: start ~0.8s in (just_audio has no waveform access). The
      // start position is passed to setAudioSource itself so the new track
      // begins there directly: no extra load(), no seek(0), no second seek, which
      // used to be audible as 'plays ~1s, restarts, plays ~1s, restarts'.
      var initial = startAt ?? Duration.zero;
      if (skipSilence && startAt == null) {
        Duration? knownDur;
        for (final q in queue.value) {
          if (q.id == mediaId) {
            knownDur = q.duration;
            break;
          }
        }
        if (knownDur == null || knownDur.inSeconds > 6) {
          initial = const Duration(milliseconds: 800);
        }
      }
      try {
        await audioPlayer
            .setAudioSource(audioSource, initialPosition: initial, preload: true)
            .timeout(const Duration(seconds: 25));
      } on TimeoutException catch (e) {
        log("Audio load timed out: $e", name: "AniplixPlayer");
        try {
          await audioPlayer.stop();
        } catch (_) {}
        rethrow;
      }
      if (token != null && token != _activePlayToken) return;
      mlog('play loaded id=$mediaId dur=${audioPlayer.duration} start=$initial');

      // ── Volume Normalization: target perceived loudness at ~85% ──────
      if (normalizeVolume) {
        // just_audio doesn't expose loudness metadata; apply a modest
        // conservative volume reduction to prevent sudden loud bursts.
        // Full normalization requires audio analysis — this is a safe
        // approximation that evens out most inter-track volume jumps.
        await audioPlayer.setVolume(0.88 * baseVolume);
      } else {
        await audioPlayer.setVolume(baseVolume);
      }

      if (doPlay && !audioPlayer.playing) {
        debugPrint('🎵 playAudioSource: doPlay=true, playing=false → calling play()');
        unawaited(play());
      } else if (doPlay && audioPlayer.playing) {
        debugPrint('🎵 playAudioSource: doPlay=true, playing=true → setMedia + startTicker');
        final mediaId = currentMedia.id;
        if (mediaId.isNotEmpty) {
          // Player already playing, stream won't re-emit. Force start ticker.
          _syncCommunityLiveActivity(true);
        }
      } else {
        debugPrint('🎵 playAudioSource: doPlay=$doPlay, playing=${audioPlayer.playing} → NO TRACKING');
      }
    } catch (e) {
      log("Error playing audio: $e", name: "AniplixPlayer");
      try {
        await audioPlayer.stop();
      } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<void> playMediaItem(MediaItem mediaItem, {bool doPlay = true}) async {
    final token = ++_activePlayToken;
    _onNewPlayRequest();
    if (doPlay) {
      AppMediaCoordinator.instance.claimFocus(owner: this, onPause: pause);
    }
    debugPrint('''
🎵 [AniplixPlayer] 👆 playMediaItem requested!
   🎵 Song: "${mediaItem.title}" (Artist: ${mediaItem.artist}, ID: ${mediaItem.id})
   ▶️ doPlay: $doPlay | ActiveToken: $token
''');
    try {
      await audioPlayer.pause();
    } catch (_) {}

    final existingIdx = queue.value.indexWhere((item) => item.id == mediaItem.id);
    if (existingIdx != -1) {
      currentPlayingIdx = existingIdx;
    } else {
      final updatedQueue = List<MediaItem>.from(queue.value)..insert(0, mediaItem);
      queue.add(updatedQueue);
      currentPlayingIdx = 0;
    }

    this.mediaItem.add(mediaItem);
    currentVideoStreamResult.add(null);
    currentVideoStreamUrl.add(null);
    playbackState.add(playbackState.value.copyWith(
      processingState: AudioProcessingState.loading,
      updatePosition: Duration.zero,
    ));

    loadingMediaId.add(mediaItem.id);
    _startLoadingTimeout();
    try {
      var attempts = 0;
      bool succeeded = false;
      while (!succeeded && attempts < _maxSourceRetries) {
        attempts++;
        if (token != _activePlayToken) return;
        try {
          final audioSource = await getAudioSource(mediaItem).timeout(const Duration(seconds: 15));
          if (token != _activePlayToken) return;
          await playAudioSource(
              audioSource: audioSource, mediaId: mediaItem.id, doPlay: doPlay, token: token);
          if (token != _activePlayToken) return;
          succeeded = true;
          _consecutiveFailures = 0;
          // Don't await — fetch related songs in background after playback starts.
          unawaited(check4RelatedSongs().catchError(
            (e) => log('Background related songs error: $e', name: 'AniplixPlayer'),
          ));
        } catch (e) {
          log("Error in playMediaItem attempt $attempts/$_maxSourceRetries: $e", name: "AniplixPlayer");
          if (token != _activePlayToken) return;
          await _resetBeforeRetry();
          if (attempts < _maxSourceRetries) {
            await Future.delayed(Duration(milliseconds: 700 * attempts));
          }
        }
      }

      if (!succeeded) {
        _consecutiveFailures++;
        log("⛔ [playMediaItem] Giving up on '${mediaItem.title}' after $_maxSourceRetries attempts.", name: "AniplixPlayer");
        if (token != _activePlayToken) return;
        if (_consecutiveFailures < 5 && hasNextSong) {
          await skipToNext(isManualSkip: false);
        } else {
          _consecutiveFailures = 0;
          await stop();
        }
      }
    } catch (e) {
      log("Error in playMediaItem: $e", name: "AniplixPlayer");
      rethrow;
    } finally {
      // Always clear loading state to avoid stuck notification.
      _cancelLoadingTimeout();
      if (loadingMediaId.value != null) {
        loadingMediaId.add(null);
      }
    }
  }

  Future<void> prepare4play({
    int idx = 0,
    bool doPlay = false,
    bool keepPlaying = false,
    Duration? startAt,
  }) async {
    if (queue.value.isNotEmpty && idx >= 0 && idx < queue.value.length) {
      final token = ++_activePlayToken;
      _onNewPlayRequest();
      if (!keepPlaying) {
        // Guarded: a hung native call here used to freeze the whole play path
        // (every later tap and every new song did nothing until the app was killed).
        final paused = await _supervisor.guardOk(
            'prepare4play.pause', () => audioPlayer.pause(), const Duration(seconds: 2));
        if (!paused && audioPlayer.playing) {
          await _supervisor.hardReset();
        }
      }

      currentPlayingIdx = idx;
      final targetItem = queue.value[idx];
      final media = currentMedia;

      mediaItem.add(targetItem);
      currentVideoStreamResult.add(null);
      currentVideoStreamUrl.add(null);

      playbackState.add(playbackState.value.copyWith(
        processingState: AudioProcessingState.loading,
        updatePosition: Duration.zero,
      ));

      log("⚡ [prepare4play] Initiating playback for track index $idx (doPlay: $doPlay), Title: '${media.title}' (Token: $token)", name: "AniplixPlayer");
      loadingMediaId.add(media.id);
      _startLoadingTimeout();
      unawaited(_refreshCurrentMediaLikeStatus(forceNotify: true));

      var attempts = 0;
      bool succeeded = false;
      while (!succeeded && attempts < _maxSourceRetries) {
        attempts++;
        if (token != _activePlayToken) {
          log("⚡ [prepare4play] Aborted playback because _activePlayToken changed ($token != $_activePlayToken)", name: "AniplixPlayer");
          return;
        }
        try {
          final startTime = DateTime.now();
          final audioSource = await getAudioSource(media).timeout(const Duration(seconds: 15));
          final resolveTime = DateTime.now().difference(startTime);
          log("⚡ [prepare4play] AudioSource resolved successfully in ${resolveTime.inMilliseconds}ms for '${media.title}'", name: "AniplixPlayer");
          if (token != _activePlayToken) return;

          await playAudioSource(
            audioSource: audioSource,
            mediaId: media.id,
            doPlay: doPlay,
            token: token,
            keepPlaying: keepPlaying,
            startAt: startAt,
          );
          if (token != _activePlayToken) return;

          succeeded = true;
          _consecutiveFailures = 0;
          MusicDBService.putRecentlyPlayed(MediaItem2MediaItemDB(media));
          _saveQueueState();
          final startedIdx = idx;
          // Let the current song grab the network first, then warm the next ones.
          unawaited(Future.delayed(const Duration(seconds: 2), () {
            if (currentPlayingIdx == startedIdx) prefetchAround(startedIdx);
          }));
        } catch (e) {
          log("❌ [prepare4play] Attempt $attempts/$_maxSourceRetries failed for '${media.title}': $e", name: "AniplixPlayer");
          if (token != _activePlayToken) return;
          await _resetBeforeRetry();
          // Small backoff before retrying so transient network hiccups can recover
          if (attempts < _maxSourceRetries) {
            await Future.delayed(Duration(milliseconds: 700 * attempts));
          }
        }
      }

      // Always clear loading state so the notification never stays stuck.
      _cancelLoadingTimeout();
      if (loadingMediaId.value != null) {
        loadingMediaId.add(null);
      }

      if (!succeeded) {
        _consecutiveFailures++;
        log("⛔ [prepare4play] Giving up on '${media.title}' after $_maxSourceRetries attempts. Skipping to next track.", name: "AniplixPlayer");
        if (token != _activePlayToken) return;
        // Skip the broken track automatically so the queue keeps playing, up to 5 consecutive failures
        if (_consecutiveFailures < 5 && hasNextSong) {
          await skipToNext(isManualSkip: false);
        } else {
          _consecutiveFailures = 0;
          await stop();
        }
      }
    }
  }

  @override
  Future<void> rewind() async {
    if (audioPlayer.processingState == ProcessingState.ready) {
      await audioPlayer.seek(Duration.zero);
    } else if (audioPlayer.processingState == ProcessingState.completed) {
      await prepare4play(idx: currentPlayingIdx);
    }
  }

  @override
  Future<void> skipToNext({bool isManualSkip = true}) async {
    if (!shuffleMode.value) {
      if (currentPlayingIdx < (queue.value.length - 1)) {
        currentPlayingIdx++;
        prepare4play(idx: currentPlayingIdx, doPlay: true, keepPlaying: !isManualSkip);
      } else if (loopMode.value == LoopMode.all) {
        currentPlayingIdx = 0;
        prepare4play(idx: currentPlayingIdx, doPlay: true, keepPlaying: !isManualSkip);
      }
    } else {
      if (shuffleIdx < (queue.value.length - 1)) {
        shuffleIdx++;
        prepare4play(idx: shuffleList[shuffleIdx], doPlay: true, keepPlaying: !isManualSkip);
      } else if (loopMode.value == LoopMode.all) {
        shuffleIdx = 0;
        prepare4play(idx: shuffleList[shuffleIdx], doPlay: true, keepPlaying: !isManualSkip);
      }
    }
    _saveQueueState();
  }

  @override
  Future<void> stop() async {
    _activePlayToken++;
    _autoAdvanceInProgress = false;
    _cancelLoadingTimeout();
    _supervisor.cancel();
    EightDAudioService.instance.setPlaying(false);
    _syncCommunityLiveActivity(false);
    await _supervisor.guardOk('stop', () => audioPlayer.stop(), const Duration(seconds: 3));
    super.stop();
  }

  void _syncCommunityLiveActivity(bool isPlaying) {}

  Future<void> clearQueue() async {
    _activePlayToken++;
    _autoAdvanceInProgress = false;
    _cancelLoadingTimeout();
    _syncCommunityLiveActivity(false);
    try {
      await audioPlayer.stop();
    } catch (e) {
      log("Error stopping player: $e", name: "AniplixPlayer");
    }
    queue.add([]);
    mediaItem.add(null);
    // Forget every per-session counter so the NEXT play starts from a clean
    // slate (a dismissed mini player must not leave stale indices behind).
    currentPlayingIdx = 0;
    shuffleIdx = 0;
    _consecutiveFailures = 0;
    isSmoothPausing = false;
    if (loadingMediaId.value != null) loadingMediaId.add(null);
    await QueuePersistenceService.clearQueueState();
  }

  /// Called at the start of every new play request. Resets transient state
  /// that a previous stop/dismissal may have left behind and tells listeners
  /// (mini player) that something new is being played.
  void _onNewPlayRequest() {
    _autoAdvanceInProgress = false;
    isSmoothPausing = false;
    if (_notificationDismissed) {
      _notificationDismissed = false;
      _republishSession();
    }
    playEpoch.value = playEpoch.value + 1;
  }

  /// Re-publish the current item + state so the system media notification and
  /// the mini player come back after the notification was swiped away.
  void _republishSession() {
    final item = mediaItem.valueOrNull;
    if (item != null) mediaItem.add(item);
    _broadcastCurrentPlaybackState();
  }

  /// Sleep timer 'end of song': stop after the current track instead of advancing.
  final ValueNotifier<bool> stopAfterCurrent = ValueNotifier<bool>(false);

  Future<void> _handleTrackCompleted() async {
    if (stopAfterCurrent.value) {
      stopAfterCurrent.value = false;
      mlog('sleep timer: end of song reached -> stop');
      try {
        await audioPlayer.pause();
      } catch (_) {}
      return;
    }
    if (_autoAdvanceInProgress) return;
    _autoAdvanceInProgress = true;
    try {
      // Repeat-one mode: replay the current track immediately without skipping.
      if (loopMode.value == LoopMode.one) {
        mlog('repeat-one mode: replaying current track from 0:00');
        await audioPlayer.seek(Duration.zero);
        await audioPlayer.play();
        return;
      }

      final hasNext = queue.value.isNotEmpty &&
          (currentPlayingIdx < queue.value.length - 1 ||
              loopMode.value == LoopMode.all);

      if (hasNext) {
        await skipToNext(isManualSkip: false);
      }

      // Fetch related songs in the background — does NOT block playback.
      unawaited(check4RelatedSongs().then((_) => loadRelatedSongs()).catchError(
        (e) => log('Background related songs fetch error: $e', name: 'AniplixPlayer'),
      ));
    } catch (e) {
      log('Error advancing completed track: $e', name: 'AniplixPlayer');
    } finally {
      _autoAdvanceInProgress = false;
    }
  }

  @override
  Future<void> skipToPrevious({bool isManualSkip = true}) async {
    if (!shuffleMode.value) {
      if (currentPlayingIdx > 0) {
        currentPlayingIdx--;
        prepare4play(idx: currentPlayingIdx, doPlay: true, keepPlaying: !isManualSkip);
      }
    } else {
      if (shuffleIdx > 0) {
        shuffleIdx--;
        prepare4play(idx: shuffleList[shuffleIdx], doPlay: true, keepPlaying: !isManualSkip);
      }
    }
    _saveQueueState();
  }

  /// The app was swiped away from recents. The queue and position are saved and
  /// playback stops, but the player is NOT disposed: the process can outlive the
  /// UI (audio service), and a disposed just_audio player can never play again.
  @override
  Future<void> onTaskRemoved() async {
    _cancelLoadingTimeout();
    await _persistQueueNow();
    try {
      await audioPlayer.stop();
    } catch (e) {
      log('onTaskRemoved stop failed: $e', name: 'AniplixPlayer');
    }
    return super.onTaskRemoved();
  }

  /// The media notification was swiped away (Android 13+ allows this even while
  /// playing). This must NEVER dispose or stop the player: the old code disposed
  /// the just_audio instance here, after which no song could ever play again
  /// and the mini player never reappeared (only killing the app helped).
  /// Playback (if any) continues; the notification comes back with the next state
  /// change, and any new play request re-publishes it right away.
  @override
  Future<void> onNotificationDeleted() async {
    _notificationDismissed = true;
    await _persistQueueNow();
    // Intentionally no super.onNotificationDeleted(): the base class calls stop().
  }

  Future<void> _persistQueueNow() async {
    if (queue.value.isEmpty) return;
    try {
      await QueuePersistenceService.saveQueueState(
        queue: queue.value,
        currentIndex: currentPlayingIdx,
        currentPosition: audioPlayer.position,
        playlistName: queueTitle.value,
      );
    } catch (e) {
      log('persist queue failed: $e', name: 'AniplixPlayer');
    }
  }

  @override
  Future<void> insertQueueItem(int index, MediaItem mediaItem) async {
    List<MediaItem> temp = queue.value;
    if (index < queue.value.length) {
      temp.insert(index, mediaItem);
    } else {
      temp.add(mediaItem);
    }
    queue.add(temp);
    if (currentPlayingIdx >= index) currentPlayingIdx++;
    _saveQueueState();
  }

  @override
  Future<void> addQueueItem(MediaItem mediaItem) async {
    if (queue.value.any((e) => e.id == mediaItem.id)) return;
    queueTitle.add("Queue");
    final wasEmpty = queue.value.isEmpty;
    final newQueue = List<MediaItem>.from(queue.value)..add(mediaItem);
    queue.add(newQueue);
    if (wasEmpty) {
      await prepare4play(idx: 0, doPlay: true);
    }
    _saveQueueState();
  }

  @override
  Future<void> updateQueue(List<MediaItem> queue,
      {bool doPlay = false}) async {
    this.queue.add(List<MediaItem>.from(queue));
    await prepare4play(idx: 0, doPlay: doPlay);
    _saveQueueState();
  }

  Future<void> replaceTrackInQueue(String oldMediaId, MediaItem newTrack) async {
    final currentList = List<MediaItem>.from(queue.value);
    final index = currentList.indexWhere((item) => item.id == oldMediaId);
    if (index != -1) {
      currentList[index] = newTrack is MediaItemModel
          ? newTrack
          : mediaItem2MediaItemModel(newTrack);
      queue.add(currentList);
      if (currentPlayingIdx == index) {
        await prepare4play(idx: index, doPlay: audioPlayer.playing);
      }
      _saveQueueState();
    }
  }

  @override
  Future<void> addQueueItems(List<MediaItem> mediaItems,
      {String queueName = "Queue", bool atLast = false}) async {
    if (mediaItems.isEmpty) return;
    final wasEmpty = queue.value.isEmpty;
    final existingIds = queue.value.map((e) => e.id).toSet();
    final toAdd = mediaItems.where((m) => !existingIds.contains(m.id)).toList();
    if (toAdd.isEmpty) return;

    if (fromPlaylist.value) fromPlaylist.add(false);
    final newQueue = List<MediaItem>.from(queue.value)..addAll(toAdd);
    queue.add(newQueue);
    queueTitle.add(queueName);
    if (wasEmpty && newQueue.isNotEmpty) {
      await prepare4play(idx: 0, doPlay: true);
    }
    _saveQueueState();
  }

  Future<void> addPlayNextItem(MediaItem mediaItem) async {
    if (queue.value.isNotEmpty) {
      if (queue.value.any((e) => e.id == mediaItem.id)) return;
      final newQueue = List<MediaItem>.from(queue.value);
      final insertIdx = (currentPlayingIdx + 1).clamp(0, newQueue.length);
      newQueue.insert(insertIdx, mediaItem);
      queue.add(newQueue);
      queueTitle.add("Queue");
      _saveQueueState();
    } else {
      await updateQueue([mediaItem], doPlay: true);
    }
  }

  Future<void> addPlayNextItems(List<MediaItem> mediaItems) async {
    if (mediaItems.isEmpty) return;
    if (queue.value.isNotEmpty) {
      final existingIds = queue.value.map((e) => e.id).toSet();
      final toInsert = mediaItems.where((m) => !existingIds.contains(m.id)).toList();
      if (toInsert.isEmpty) return;
      final newQueue = List<MediaItem>.from(queue.value);
      final insertIdx = (currentPlayingIdx + 1).clamp(0, newQueue.length);
      newQueue.insertAll(insertIdx, toInsert);
      queue.add(newQueue);
      queueTitle.add("Queue");
      _saveQueueState();
    } else {
      await updateQueue(mediaItems, doPlay: true);
    }
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    if (index < queue.value.length) {
      List<MediaItem> temp = List<MediaItem>.from(queue.value);
      temp.removeAt(index);
      queue.add(temp);
      if (currentPlayingIdx == index) {
        if (index < queue.value.length) {
          prepare4play(idx: index, doPlay: true);
        } else if (index > 0) {
          prepare4play(idx: index - 1, doPlay: true);
        }
      } else if (currentPlayingIdx > index) {
        currentPlayingIdx--;
      }
      _saveQueueState();
    }
  }

  Future<void> removeQueueItems(Set<String> mediaIds) async {
    if (mediaIds.isEmpty || queue.value.isEmpty) return;
    final currentId = (currentPlayingIdx >= 0 && currentPlayingIdx < queue.value.length)
        ? queue.value[currentPlayingIdx].id
        : null;
    final newQueue = queue.value.where((m) => !mediaIds.contains(m.id)).toList();
    if (newQueue.isEmpty) {
      await stop();
      queue.add([]);
      currentPlayingIdx = 0;
      _saveQueueState();
      return;
    }
    final newIdx = currentId != null ? newQueue.indexWhere((m) => m.id == currentId) : 0;
    queue.add(newQueue);
    currentPlayingIdx = newIdx != -1 ? newIdx : 0;
    if (newIdx == -1) {
      await prepare4play(idx: 0, doPlay: audioPlayer.playing);
    }
    _saveQueueState();
  }

  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    final currentQueue = queue.value;
    if (oldIndex < 0 || oldIndex >= currentQueue.length) return;
    if (newIndex < 0 || newIndex > currentQueue.length) return;

    final temp = List<MediaItem>.from(currentQueue);
    if (oldIndex < newIndex) newIndex--;
    newIndex = newIndex.clamp(0, temp.length - 1);
    final item = temp.removeAt(oldIndex);
    temp.insert(newIndex, item);
    queue.add(temp);
    if (currentPlayingIdx == oldIndex) {
      currentPlayingIdx = newIndex;
    } else if (oldIndex < currentPlayingIdx && newIndex >= currentPlayingIdx) {
      currentPlayingIdx--;
    } else if (oldIndex > currentPlayingIdx && newIndex <= currentPlayingIdx) {
      currentPlayingIdx++;
    }
    _saveQueueState();
  }

  void _saveQueueState() {
    if (queue.value.isEmpty) return;
    EasyThrottle.throttle(
      'saveQueueState',
      const Duration(milliseconds: 500),
      () async {
        try {
          await QueuePersistenceService.saveQueueState(
            queue: queue.value,
            currentIndex: currentPlayingIdx,
            currentPosition: audioPlayer.position,
            playlistName: queueTitle.value,
          );
        } catch (e) {
          log('Failed to save queue: $e', name: 'AniplixPlayer');
        }
      },
    );
  }

  Future<bool> restoreSavedQueue() async {
    try {
      if (queue.value.isNotEmpty) return false;
      final savedState = await QueuePersistenceService.restoreQueueState();
      if (savedState == null || savedState.isEmpty) return false;
      final isRecent = await QueuePersistenceService.isSavedQueueRecent();
      if (!isRecent) {
        await QueuePersistenceService.clearQueueState();
        return false;
      }
      queue.add(savedState.queue);
      queueTitle.add(savedState.playlistName ?? 'Queue');
      fromPlaylist.add(true);
      try {
        await prepare4play(idx: savedState.currentIndex, doPlay: false);
        if (savedState.currentPosition.inSeconds > 5) {
          await seek(savedState.currentPosition);
        }
      } catch (e) {
        log('⚠️ Non-fatal error preparing saved track during restore: $e', name: 'AniplixPlayer');
        await QueuePersistenceService.clearQueueState();
      }
      return true;
    } catch (e) {
      log('Error restoring queue: $e', name: 'AniplixPlayer');
      return false;
    }
  }
}


/// Adapter so [PlaybackSupervisor] can watch the real just_audio player.
class _JustAudioEngine implements PlayerEngine {
  final AudioPlayer _p;
  _JustAudioEngine(this._p);

  @override
  bool get playing => _p.playing;

  @override
  EngineState get state => switch (_p.processingState) {
        ProcessingState.idle => EngineState.idle,
        ProcessingState.loading => EngineState.loading,
        ProcessingState.buffering => EngineState.buffering,
        ProcessingState.ready => EngineState.ready,
        ProcessingState.completed => EngineState.completed,
      };

  @override
  Duration get position => _p.position;

  @override
  Future<void> stop() => _p.stop();
}
