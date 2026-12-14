import 'dart:async';
import 'dart:developer';
import 'package:desktop_music_player/features/music/services/player/aniplix_player.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:desktop_music_player/features/music/services/home_widget_service.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/music_haptics_service.dart';
import 'package:desktop_music_player/features/music/services/eight_d_audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
import 'windows_media_controls.dart';

class PlayerInitializer with WidgetsBindingObserver {
  static final PlayerInitializer _instance = PlayerInitializer._internal();
  factory PlayerInitializer() => _instance;
  PlayerInitializer._internal();

  static bool _isInitialized = false;
  static AniplixMusicPlayer? aniplixMusicPlayer;
  DateTime? _lastBackgroundTime;
  static const Duration _sessionRebuildThreshold = Duration(minutes: 10);

  Future<void> _initialize() async {
    WidgetsBinding.instance.addObserver(this);
    try {
      final session = await AudioSession.instance;
      // The ONLY interruption handler (the just_audio one is switched off in
      // AniplixMusicPlayer so the two can no longer race each other).
      session.interruptionEventStream.listen((event) async {
        log(
          tr.tAudiosessionInterruptionBeg('${event.type}', '${event.begin}'),
          name: "PlayerInitializer",
        );
        final player = aniplixMusicPlayer;
        if (player == null) return;
        switch (event.type) {
          case AudioInterruptionType.duck:
            // The system lowers the volume itself (androidWillPauseWhenDucked: false).
            break;
          case AudioInterruptionType.pause:
          case AudioInterruptionType.unknown:
            if (event.begin) {
              // `pause` = transient loss (call, notification sound): come back
              // afterwards. `unknown` = another app took over for good: stay paused.
              await player.onInterruptionBegin(
                  transient: event.type == AudioInterruptionType.pause);
            } else if (event.type == AudioInterruptionType.pause) {
              final autoResume = await MusicDBService.getSettingBool(
                MusicStrConsts.autoResumeAfterCall,
                defaultValue: true,
              );
              log("AudioSession interruption ended -> autoResume=$autoResume",
                  name: "PlayerInitializer");
              await player.onInterruptionEnd(autoResume: autoResume != false);
            } else {
              await player.onInterruptionEnd(autoResume: false);
            }
            break;
        }
      });
      // Headset connected -> resume/start playback (setting 'Bluetooth auto-play').
      const MethodChannel('com.devstudio.aniplix/headset_events')
          .setMethodCallHandler((call) async {
        if (call.method != 'headsetConnected') return;
        final player = aniplixMusicPlayer;
        if (player == null) return;
        final isBt = (call.arguments is Map) && call.arguments['bluetooth'] == true;
        final enabled = await MusicDBService.getSettingBool(
            MusicStrConsts.bluetoothAutoPlay,
            defaultValue: false);
        if (enabled != true || !isBt) return;
        if (player.audioPlayer.playing || player.queue.value.isEmpty) return;
        log('Bluetooth connected -> auto-play', name: 'PlayerInitializer');
        await player.play();
      });
      session.becomingNoisyEventStream.listen((_) async {
        log("AudioSession becoming noisy", name: "PlayerInitializer");
        final pauseOnUnplug = await MusicDBService.getSettingBool(
            MusicStrConsts.pauseOnHeadphoneUnplug,
            defaultValue: true);
        if (pauseOnUnplug == false) return;
        aniplixMusicPlayer?.onBecomingNoisy();
      });
      await session.configure(
        AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playback,
          androidAudioAttributes: AndroidAudioAttributes(
            contentType: AndroidAudioContentType.music,
            usage: AndroidAudioUsage.media,
          ),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
          androidWillPauseWhenDucked: false,
        ),
      );
      log("AudioSession configured", name: "PlayerInitializer");


    } catch (e) {
      log("AudioSession config failed: $e", name: "PlayerInitializer");
    }

    // Initialize Music Haptics Service
    await MusicHapticsService.instance.init();

    // Initialize 8D Audio Service
    await EightDAudioService.instance.init();

    aniplixMusicPlayer = await AudioService.init(
      builder: () => AniplixMusicPlayer(),
      config: AudioServiceConfig(
        androidStopForegroundOnPause: true,
        androidNotificationChannelId: 'com.devstudio.xaudio.channel.playback',
        androidNotificationChannelName: tr.tAniplixMusicPlayback,
        androidResumeOnClick: true,
        androidNotificationIcon: 'drawable/ic_notification',
        androidShowNotificationBadge: true,
        notificationColor: Color(0xFF6366F1),
      ),
    );
    WindowsMediaControls.attach(aniplixMusicPlayer!);
    EightDAudioService.instance.attachPlayer(aniplixMusicPlayer!);
    log("AudioService initialized + Tracker attached", name: "PlayerInitializer");

    // Initialize Home Screen Widget Service & set up click callbacks
    await AniPlixHomeWidgetService.init();
    AniPlixHomeWidgetService.onPlayPauseTap = () {
      if (aniplixMusicPlayer != null) {
        if (aniplixMusicPlayer!.audioPlayer.playing) {
          aniplixMusicPlayer!.pause();
        } else {
          aniplixMusicPlayer!.play();
        }
      }
    };
    AniPlixHomeWidgetService.onNextTap = () {
      aniplixMusicPlayer?.skipToNext();
    };
    AniPlixHomeWidgetService.onPrevTap = () {
      aniplixMusicPlayer?.skipToPrevious();
    };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    log("App lifecycle state: $state", name: "PlayerInitializer");
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _lastBackgroundTime = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      _recoverAudioSession();
    }
  }

  Future<void> _recoverAudioSession() async {
    // Always reconcile the player with reality first (UI/notification state,
    // dead stream, missed track advance), whatever the background time was.
    unawaited(aniplixMusicPlayer?.onAppResumed());
    if (_lastBackgroundTime == null) return;
    final backgroundDuration = DateTime.now().difference(_lastBackgroundTime!);
    log("App was in background for ${backgroundDuration.inMinutes}m ${backgroundDuration.inSeconds % 60}s", name: "PlayerInitializer");

    if (backgroundDuration > _sessionRebuildThreshold) {
      log("⚠️ Long background period (${backgroundDuration.inMinutes} min) → rebuilding AudioSession", name: "PlayerInitializer");
      try {
        final session = await AudioSession.instance;
        await session.configure(
          AudioSessionConfiguration(
            avAudioSessionCategory: AVAudioSessionCategory.playback,
            androidAudioAttributes: AndroidAudioAttributes(
              contentType: AndroidAudioContentType.music,
              usage: AndroidAudioUsage.media,
            ),
            androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
            androidWillPauseWhenDucked: false,
          ),
        );
        log("✅ AudioSession rebuilt successfully", name: "PlayerInitializer");
      } catch (e) {
        log("❌ AudioSession rebuild failed: $e", name: "PlayerInitializer");
      }
    }
    _lastBackgroundTime = null;
  }

  Future<AniplixMusicPlayer> getPlayer() async {
    if (!_isInitialized) {
      await _initialize();
      _isInitialized = true;
    }
    return aniplixMusicPlayer!;
  }
}
