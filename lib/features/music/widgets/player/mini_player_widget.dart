import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/widgets/player/mini_player_dismissal.dart';
import 'package:desktop_music_player/features/music/widgets/common/artist_avatar_stack.dart';

class MiniPlayerWidget extends StatefulWidget {
  final VoidCallback? onTap;

  const MiniPlayerWidget({super.key, this.onTap});

  @override
  State<MiniPlayerWidget> createState() => _MiniPlayerWidgetState();
}

class _MiniPlayerWidgetState extends State<MiniPlayerWidget> {
  // Remembers WHICH item was swiped away and during which play session, so the
  // dismissed Dismissible is never rebuilt, but any NEW play request (even of
  // the same song) shows the mini player again.
  final MiniPlayerDismissal _dismissal = MiniPlayerDismissal();

  static String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (context, player, _) {
        if (!player.hasPlayer) return const SizedBox.shrink();
        return ValueListenableBuilder<int>(
          valueListenable: player.aniplixPlayer.playEpoch,
          builder: (context, epoch, _) => StreamBuilder<MediaItem?>(
          stream: player.aniplixPlayer.mediaItem,
          builder: (context, snapshot) {
            final mediaItem = snapshot.data;
            if (mediaItem == null) return const SizedBox.shrink();

            // Swiped away and nothing new was played since: stay hidden.
            if (_dismissal.isHidden(mediaItem.id, epoch)) {
              return const SizedBox.shrink();
            }

            final model = mediaItem2MediaItemModel(mediaItem);

            return Dismissible(
              key: ValueKey(mediaItem.id),
              direction: DismissDirection.down,
              onDismissed: (direction) {
                // Mark as dismissed BEFORE clearQueue triggers any rebuild.
                if (mounted) {
                  setState(() {
                    _dismissal.dismiss(mediaItem.id, epoch);
                  });
                }
                player.aniplixPlayer.clearQueue();
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () {
                    if (widget.onTap != null) widget.onTap!();
                  },
                child: Container(
                  height: 58,
                  decoration: BoxDecoration(
                    color: context.appColors.cardBgColor,
                    border: Border(
                      top: BorderSide(
                        color: context.appColors.borderColorSubtle,
                        width: 1.0,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 12,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 460;
                        return Row(
                          children: [
                            // Ring progress bar + circular album art
                            StreamBuilder<Duration>(
                              stream: player.aniplixPlayer.audioPlayer.positionStream,
                              builder: (context, posSnap) {
                                final pos = posSnap.data ?? Duration.zero;
                                final dur = player.aniplixPlayer.audioPlayer.duration ?? Duration.zero;
                                final progress = dur.inMilliseconds > 0
                                    ? pos.inMilliseconds / dur.inMilliseconds
                                    : 0.0;
                                return Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    SizedBox(
                                      width: 42,
                                      height: 42,
                                      child: CircularProgressIndicator(
                                        value: progress.clamp(0.0, 1.0),
                                        strokeWidth: 2.0,
                                        backgroundColor: context.appColors.borderColorSubtle,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          context.appColors.primaryAccent,
                                        ),
                                      ),
                                    ),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(18),
                                      child: SizedBox(
                                        width: 34,
                                        height: 34,
                                        child: MusicAlbumArt(
                                          artUriStr: model.artUri.toString(),
                                          fit: BoxFit.cover,
                                          cacheWidth: 144,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(width: 10),
                            // Text Info (fixed max width on wide screens so controls & seekbar stay balanced)
                            Expanded(
                              flex: isWide ? 3 : 1,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    model.title,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: context.appColors.textPrimaryColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Builder(
                                    builder: (context) {
                                      final split = ArtistSplitResult.fromString(model.artist);
                                      return Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              split.primaryText,
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1,
                                              style: TextStyle(
                                                color: context.appColors.textSecondaryColor,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                          if (split.remainingArtists.isNotEmpty) ...[
                                            const SizedBox(width: 4),
                                            ArtistAvatarStack(
                                              artists: split.remainingArtists,
                                              videoId: model.id,
                                              avatarSize: 15.0,
                                              maxAvatars: 3,
                                            ),
                                          ],
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            if (isWide) ...[
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: StreamBuilder<Duration>(
                                  stream: player.aniplixPlayer.audioPlayer.positionStream,
                                  builder: (context, posSnap) {
                                    final pos = posSnap.data ?? Duration.zero;
                                    final dur = player.aniplixPlayer.audioPlayer.duration ?? Duration.zero;
                                    final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
                                    final valMs = pos.inMilliseconds.toDouble().clamp(0.0, maxMs);
                                    return Row(
                                      children: [
                                        Text(
                                          _fmt(pos),
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: context.appColors.textSecondaryColor,
                                          ),
                                        ),
                                        Expanded(
                                          child: SliderTheme(
                                            data: SliderTheme.of(context).copyWith(
                                              trackHeight: 2.5,
                                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                                              activeTrackColor: context.appColors.primaryAccent,
                                              inactiveTrackColor: context.appColors.borderColorSubtle,
                                              thumbColor: context.appColors.primaryAccent,
                                            ),
                                            child: Slider(
                                              value: valMs,
                                              max: maxMs,
                                              onChanged: (v) => player.aniplixPlayer.seek(
                                                Duration(milliseconds: v.round()),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Text(
                                          _fmt(dur),
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: context.appColors.textSecondaryColor,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                            const SizedBox(width: 8),
                            // Controls (Previous, Play/Pause, Next)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: AppIcon(
                                    AppIcons.skipPrev,
                                    size: 20,
                                    color: context.appColors.textPrimaryColor,
                                  ),
                                  onPressed: () => player.aniplixPlayer.skipToPrevious(),
                                ),
                                StreamBuilder<String?>(
                                  stream: player.aniplixPlayer.loadingMediaId,
                                  builder: (context, loadSnap) {
                                    final isLoading = loadSnap.data != null;
                                    return StreamBuilder<ProcessingState>(
                                      stream: player.aniplixPlayer.audioPlayer.processingStateStream,
                                      builder: (context, procSnap) {
                                        final procState = procSnap.data ?? ProcessingState.idle;
                                        final isCompleted = procState == ProcessingState.completed;
                                        final hasNext = player.aniplixPlayer.hasNextSong;
                                        final showReplay = isCompleted && !hasNext;

                                        if (isLoading) {
                                          return SizedBox(
                                            width: 36,
                                            height: 36,
                                            child: Center(
                                              child: SizedBox(
                                                width: 16,
                                                height: 16,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2.0,
                                                  valueColor: AlwaysStoppedAnimation<Color>(
                                                    context.appColors.primaryAccent,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          );
                                        }

                                        return StreamBuilder<bool>(
                                          stream: player.aniplixPlayer.audioPlayer.playingStream,
                                          builder: (context, playSnap) {
                                            final isPlaying = playSnap.data ?? false;
                                            return SizedBox(
                                              width: 36,
                                              height: 36,
                                              child: IconButton(
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(),
                                                icon: AppIcon(
                                                  showReplay
                                                      ? AppIcons.refresh
                                                      : (isPlaying ? AppIcons.pause : AppIcons.play),
                                                  size: 20,
                                                  color: context.appColors.textPrimaryColor,
                                                ),
                                                onPressed: () {
                                                  if (showReplay) {
                                                    player.aniplixPlayer.seek(Duration.zero);
                                                    player.aniplixPlayer.play();
                                                  } else if (isPlaying) {
                                                    player.aniplixPlayer.pause();
                                                  } else {
                                                    player.aniplixPlayer.play();
                                                  }
                                                },
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    );
                                  },
                                ),
                                IconButton(
                                  icon: AppIcon(
                                    AppIcons.skipNext,
                                    size: 20,
                                    color: context.appColors.textPrimaryColor,
                                  ),
                                  onPressed: () => player.aniplixPlayer.skipToNext(),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
              ),
            );
          },
          ),
        );
      },
    );
  }
}
