import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:just_audio/just_audio.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/widgets/library/add_to_playlist_sheet.dart';
import 'package:desktop_music_player/features/music/widgets/player/sleep_timer_sheet.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:desktop_music_player/features/music/pages/settings/music_settings_page.dart';
import 'package:desktop_music_player/features/music/services/music_haptics_service.dart';

class NowPlayingControls extends StatefulWidget {
  final MediaItemModel model;
  final VoidCallback onQueueTap;
  final VoidCallback? onInfoTap;
  final bool isVideoMode;
  final Stream<Duration>? videoPositionStream;
  final Stream<Duration>? videoDurationStream;
  final Stream<bool>? videoPlayingStream;
  final Duration? currentVideoPosition;
  final Duration? currentVideoDuration;
  final bool? isVideoPlaying;
  final ValueChanged<Duration>? onVideoSeek;
  final VoidCallback? onVideoPlayPause;

  const NowPlayingControls({
    super.key,
    required this.model,
    required this.onQueueTap,
    this.onInfoTap,
    this.isVideoMode = false,
    this.videoPositionStream,
    this.videoDurationStream,
    this.videoPlayingStream,
    this.currentVideoPosition,
    this.currentVideoDuration,
    this.isVideoPlaying,
    this.onVideoSeek,
    this.onVideoPlayPause,
  });

  @override
  State<NowPlayingControls> createState() => _NowPlayingControlsState();
}

class _NowPlayingControlsState extends State<NowPlayingControls> {
  Timer? _prevHoldTimer;
  Timer? _nextHoldTimer;

  void _startPrevHold(PlayerProvider player) {
    debugPrint('🔘 [Controls] ⏮️ PREVIOUS button long-press started (-5s hold)');
    if (widget.isVideoMode && widget.onVideoSeek != null) {
      final cur = widget.currentVideoPosition ?? Duration.zero;
      final target = cur - const Duration(seconds: 5);
      widget.onVideoSeek!(target < Duration.zero ? Duration.zero : target);
      _prevHoldTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        final c = widget.currentVideoPosition ?? Duration.zero;
        final t = c - const Duration(seconds: 5);
        widget.onVideoSeek!(t < Duration.zero ? Duration.zero : t);
      });
    } else {
      player.aniplixPlayer.seekNSecBackward(const Duration(seconds: 5));
      _prevHoldTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        player.aniplixPlayer.seekNSecBackward(const Duration(seconds: 5));
      });
    }
  }

  void _startNextHold(PlayerProvider player) {
    debugPrint('🔘 [Controls] ⏭️ NEXT button long-press started (+5s hold)');
    if (widget.isVideoMode && widget.onVideoSeek != null) {
      final cur = widget.currentVideoPosition ?? Duration.zero;
      final target = cur + const Duration(seconds: 5);
      widget.onVideoSeek!(target);
      _nextHoldTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        final c = widget.currentVideoPosition ?? Duration.zero;
        final t = c + const Duration(seconds: 5);
        widget.onVideoSeek!(t);
      });
    } else {
      player.aniplixPlayer.seekNSecForward(const Duration(seconds: 5));
      _nextHoldTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        player.aniplixPlayer.seekNSecForward(const Duration(seconds: 5));
      });
    }
  }

  void _stopPrevHold() {
    _prevHoldTimer?.cancel();
    _prevHoldTimer = null;
  }

  void _stopNextHold() {
    _nextHoldTimer?.cancel();
    _nextHoldTimer = null;
  }

  @override
  void dispose() {
    _prevHoldTimer?.cancel();
    _nextHoldTimer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final player = context.watch<PlayerProvider>();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Seek Bar ────────────────────────────────────────────────────────
        StreamBuilder<Duration>(
          stream: player.aniplixPlayer.audioPlayer.positionStream,
          builder: (context, posSnap) {
            final position = posSnap.data ?? player.aniplixPlayer.audioPlayer.position;

            return StreamBuilder<Duration?>(
              stream: player.aniplixPlayer.audioPlayer.durationStream,
              builder: (context, durSnap) {
                final duration = durSnap.data ??
                    (player.aniplixPlayer.audioPlayer.duration ?? Duration.zero);
                final progress = duration.inMilliseconds > 0
                    ? position.inMilliseconds / duration.inMilliseconds
                    : 0.0;

                return Column(
                  children: [
                    SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 3.5,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 5.5,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 14,
                        ),
                        activeTrackColor: theme.appColors.onSurface,
                        inactiveTrackColor: theme.appColors.onSurface.withValues(
                          alpha: 0.12,
                        ),
                        thumbColor: theme.appColors.onSurface,
                        overlayColor: theme.appColors.onSurface.withValues(
                          alpha: 0.08,
                        ),
                      ),
                      child: Slider(
                        value: progress.clamp(0.0, 1.0),
                        onChanged: duration == Duration.zero
                            ? null
                            : (value) {
                                final newPos = Duration(
                                  milliseconds: (value * duration.inMilliseconds)
                                      .round(),
                                );
                                debugPrint('🔘 [Controls] 🎚️ Seek bar dragged to: ${_formatDuration(newPos)} / ${_formatDuration(duration)} | isVideoMode: ${widget.isVideoMode}');
                                if (widget.isVideoMode && widget.onVideoSeek != null) {
                                  widget.onVideoSeek!(newPos);
                                } else {
                                  player.aniplixPlayer.seek(newPos);
                                }
                              },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatDuration(position),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: theme.appColors.onSurface.withValues(
                                alpha: 0.50,
                              ),
                            ),
                          ),
                          Text(
                            _formatDuration(duration),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: theme.appColors.onSurface.withValues(
                                alpha: 0.50,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),

        const SizedBox(height: 12),

        // ── Primary Playback Buttons (Shuffle, Prev, Play/Pause, Next, Loop) ─
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Shuffle
            StreamBuilder<bool>(
              stream: player.aniplixPlayer.shuffleMode,
              builder: (context, snapshot) {
                final isShuffled = snapshot.data ?? false;
                return IconButton(
                  icon: AppIcon(
                    AppIcons.shuffle,
                    color: isShuffled
                        ? context.appColors.primaryAccent
                        : theme.appColors.onSurface.withValues(alpha: 0.55),
                    size: 22,
                  ),
                  onPressed: () {
                    MusicHapticsService.instance.triggerControl();
                    final nextState = !isShuffled;
                    debugPrint('🔘 [Controls] 🔀 Shuffle button tapped | Current: $isShuffled -> Next: $nextState');
                    player.aniplixPlayer.toggleShuffle();
                  },
                );
              },
            ),

            // Previous (tap = prev song, hold = seek -5s repeatedly)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  MusicHapticsService.instance.triggerControl();
                  debugPrint('🔘 [Controls] ⏮️ PREVIOUS button tapped | Current song: "${player.aniplixPlayer.currentMedia.title}"');
                  player.aniplixPlayer.skipToPrevious();
                },
                onLongPressStart: (_) => _startPrevHold(player),
                onLongPressEnd: (_) => _stopPrevHold(),
                onLongPressCancel: () => _stopPrevHold(),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: AppIcon(
                    AppIcons.skipPrev,
                    color: theme.appColors.onSurface,
                    size: 32,
                  ),
                ),
              ),
            ),

            // Play / Pause Circle (No background, only icon)
            StreamBuilder<String?>(
              stream: player.aniplixPlayer.loadingMediaId,
              builder: (context, loadSnap) {
                final isLoading = loadSnap.data != null;
                return StreamBuilder<ProcessingState>(
                  stream: player.aniplixPlayer.audioPlayer.processingStateStream,
                  builder: (context, procSnap) {
                    final procState = procSnap.data ?? player.aniplixPlayer.audioPlayer.processingState;
                    final isCompleted = procState == ProcessingState.completed;
                    final hasNext = player.aniplixPlayer.hasNextSong;
                    final showReplay = isCompleted && !hasNext;

                    return StreamBuilder<bool>(
                      stream: widget.isVideoMode && widget.videoPlayingStream != null
                          ? widget.videoPlayingStream!
                          : player.aniplixPlayer.audioPlayer.playingStream,
                      builder: (context, snapshot) {
                        final isAudioPlaying = player.aniplixPlayer.audioPlayer.playing;
                        final isVideoPlaying = widget.isVideoPlaying ?? false;
                        final rawPlaying = widget.isVideoMode
                            ? (snapshot.data ?? (isVideoPlaying || isAudioPlaying))
                            : (snapshot.data ?? isAudioPlaying);
                        final effectivePlaying = rawPlaying && !isCompleted;

                        return MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: isLoading
                                ? null
                                : () {
                                    MusicHapticsService.instance.triggerControl();
                                    debugPrint('🔘 [Controls] ▶️ PLAY/PAUSE/REPLAY button tapped | isVideoMode: ${widget.isVideoMode} | showReplay: $showReplay | effectivePlaying: $effectivePlaying');
                                    if (widget.isVideoMode && widget.onVideoPlayPause != null) {
                                      widget.onVideoPlayPause!.call();
                                    } else {
                                      if (showReplay) {
                                        debugPrint('🔘 [Controls] 🔄 Replaying song from start...');
                                        player.aniplixPlayer.seek(Duration.zero);
                                        player.aniplixPlayer.play();
                                      } else if (effectivePlaying) {
                                        debugPrint('🔘 [Controls] ⏸️ Pausing music player...');
                                        player.aniplixPlayer.pause();
                                      } else {
                                        debugPrint('🔘 [Controls] ▶️ Resuming music player...');
                                        player.aniplixPlayer.play();
                                      }
                                    }
                                  },
                            behavior: HitTestBehavior.opaque,
                            child: SizedBox(
                              width: 64,
                              height: 64,
                              child: Center(
                                child: isLoading
                                    ? SizedBox(
                                        width: 28,
                                        height: 28,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: theme.appColors.onSurface,
                                        ),
                                      )
                                    : AppIcon(
                                        showReplay
                                            ? AppIcons.refresh
                                            : (effectivePlaying
                                                ? AppIcons.pause
                                                : AppIcons.play),
                                        color: theme.appColors.onSurface,
                                        size: 48,
                                      ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),

            // Next (tap = next song, hold = seek +5s repeatedly)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  MusicHapticsService.instance.triggerControl();
                  debugPrint('🔘 [Controls] ⏭️ NEXT button tapped | Current song: "${player.aniplixPlayer.currentMedia.title}"');
                  player.aniplixPlayer.skipToNext();
                },
                onLongPressStart: (_) => _startNextHold(player),
                onLongPressEnd: (_) => _stopNextHold(),
                onLongPressCancel: () => _stopNextHold(),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: AppIcon(
                    AppIcons.skipNext,
                    color: theme.appColors.onSurface,
                    size: 32,
                  ),
                ),
              ),
            ),

            // Loop
            StreamBuilder<LoopMode>(
              stream: player.aniplixPlayer.loopMode,
              builder: (context, snapshot) {
                final mode = snapshot.data ?? LoopMode.off;
                final isActive = mode != LoopMode.off;
                return IconButton(
                  icon: AppIcon(
                    mode == LoopMode.one
                        ? AppIcons.repeatOne
                        : AppIcons.repeat,
                    color: isActive
                        ? context.appColors.primaryAccent
                        : theme.appColors.onSurface.withValues(alpha: 0.55),
                    size: 22,
                  ),
                  onPressed: () {
                    MusicHapticsService.instance.triggerControl();
                    final nextMode = mode == LoopMode.off
                        ? LoopMode.all
                        : mode == LoopMode.all
                        ? LoopMode.one
                        : LoopMode.off;
                    debugPrint('🔘 [Controls] 🔁 Loop button tapped | Current: $mode -> Next: $nextMode');
                    player.aniplixPlayer.setLoopMode(nextMode);
                  },
                );
              },
            ),
          ],
        ),

        const SizedBox(height: 8),

        const SizedBox(height: 6),

        // ── Actions Row ─────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Info Button
            IconButton(
              icon: AppIcon(
                AppIcons.info,
                color: theme.appColors.onSurface.withValues(alpha: 0.70),
                size: 22,
              ),
              onPressed: widget.onInfoTap ?? () {},
            ),



            // Add to Playlist Button
            IconButton(
              icon: AppIcon(
                AppIcons.playlist,
                color: theme.appColors.onSurface.withValues(alpha: 0.70),
                size: 22,
              ),
              onPressed: () => showAddToPlaylistSheet(context, widget.model),
            ),

            // Radio Mode Button
            FutureBuilder<bool?>(
              future: MusicDBService.getSettingBool(MusicStrConsts.autoPlay, defaultValue: true),
              builder: (context, snapshot) {
                final autoPlay = snapshot.data ?? true;
                return IconButton(
                  icon: AppIcon(
                    AppIcons.radio,
                    color: autoPlay
                        ? context.appColors.primaryAccent
                        : theme.appColors.onSurface.withValues(alpha: 0.70),
                    size: 22,
                  ),
                  onPressed: () async {
                    await MusicDBService.putSettingBool(MusicStrConsts.autoPlay, !autoPlay);
                    if (mounted) setState(() {});
                  },
                );
              },
            ),

            // Sleep Timer Button
            IconButton(
              icon: AppIcon(
                AppIcons.clock,
                color: theme.appColors.onSurface.withValues(alpha: 0.70),
                size: 22,
              ),
              onPressed: () => showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => SleepTimerSheet(),
              ),
            ),

            // Settings Button
            IconButton(
              icon: AppIcon(
                AppIcons.settings,
                color: theme.appColors.onSurface.withValues(alpha: 0.70),
                size: 22,
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => MusicSettingsPage()),
              ),
            ),

            // Up Next Queue Button
            IconButton(
              icon: AppIcon(
                AppIcons.queue,
                color: theme.appColors.onSurface.withValues(alpha: 0.70),
                size: 22,
              ),
              onPressed: widget.onQueueTap,
            ),
          ],
        ),
      ],
    );
  }
}
