import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_search_page.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/widgets/player/lyrics_share_sheet.dart';

class LyricsBottomControls extends StatelessWidget {
  final PlayerProvider player;
  final bool isDesktop;
  final bool showBackground;
  final VoidCallback onToggleBackground;
  final VoidCallback onSyncTap;
  final VoidCallback onTranslateTap;
  final VoidCallback? onTranslateLongPress;
  final bool translationEnabled;
  final bool isTranslating;

  const LyricsBottomControls({
    super.key,
    required this.player,
    required this.isDesktop,
    required this.showBackground,
    required this.onToggleBackground,
    required this.onSyncTap,
    required this.onTranslateTap,
    this.onTranslateLongPress,
    this.translationEnabled = false,
    this.isTranslating = false,
  });

  @override
  Widget build(BuildContext context) {
    final paddingBottom = MediaQuery.of(context).padding.bottom;
    final isDark = context.isDark;
    final scrimBase = isDark ? Colors.black : context.appColors.pageBgColor;
    final controlInk = context.appTextPrimaryColor;
    final mutedInk = controlInk.withValues(alpha: 0.72);
    final fabBg = isDark ? Colors.white : Colors.black;
    final fabFg = isDark ? Colors.black : Colors.white;

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        paddingBottom > 0 ? paddingBottom + 4 : 12,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            scrimBase.withValues(alpha: isDark ? 0.88 : 0.94),
            Colors.transparent,
          ],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: player.aniplixPlayer.skipToPrevious,
                    icon: AppIcon(AppIcons.skipPrev, color: controlInk),
                    color: controlInk,
                    iconSize: isDesktop ? 28 : 26,
                  ),
                  const SizedBox(width: 20),
                  StreamBuilder<String?>(
                    stream: player.aniplixPlayer.loadingMediaId,
                    builder: (context, loadingSnap) {
                      final isLoading = loadingSnap.data != null;
                      return StreamBuilder<ProcessingState>(
                        stream: player.aniplixPlayer.audioPlayer.processingStateStream,
                        builder: (context, procSnap) {
                          final procState = procSnap.data ??
                              player.aniplixPlayer.audioPlayer.processingState;
                          final isCompleted =
                              procState == ProcessingState.completed;
                          final hasNext = player.aniplixPlayer.hasNextSong;
                          final showReplay = isCompleted && !hasNext;

                          return StreamBuilder<bool>(
                            stream: player.aniplixPlayer.audioPlayer.playingStream,
                            builder: (context, snapshot) {
                              final isPlaying = (snapshot.data ??
                                      player.aniplixPlayer.audioPlayer.playing) &&
                                  !isCompleted;
                              final fabSize = isDesktop ? 52.0 : 48.0;
                              return InkWell(
                                onTap: isLoading
                                    ? null
                                    : () {
                                        if (showReplay) {
                                          player.aniplixPlayer.seek(Duration.zero);
                                          player.aniplixPlayer.play();
                                        } else if (isPlaying) {
                                          player.aniplixPlayer.pause();
                                        } else {
                                          player.aniplixPlayer.play();
                                        }
                                      },
                                customBorder: const CircleBorder(),
                                child: Container(
                                  width: fabSize,
                                  height: fabSize,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: fabBg,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: isDark ? 0.24 : 0.16,
                                        ),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: isLoading
                                      ? Padding(
                                          padding: EdgeInsets.all(
                                            fabSize * 0.28,
                                          ),
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: fabFg.withValues(alpha: 0.7),
                                          ),
                                        )
                                      : AppIcon(
                                          showReplay
                                              ? AppIcons.refresh
                                              : (isPlaying
                                                  ? AppIcons.pause
                                                  : AppIcons.play),
                                          color: fabFg,
                                          size: isDesktop ? 28 : 26,
                                        ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                  const SizedBox(width: 20),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: player.aniplixPlayer.skipToNext,
                    icon: AppIcon(AppIcons.skipNext, color: controlInk),
                    color: controlInk,
                    iconSize: isDesktop ? 28 : 26,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Compact bottom action bar (Image toggle + Search + Sync + Share)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _BottomActionIcon(
                      tooltip: showBackground
                          ? 'Hide Background Image'
                          : 'Show Background Image',
                      onTap: onToggleBackground,
                      child: AppIcon(
                        showBackground
                            ? AppIcons.image
                            : AppIcons.brokenImage,
                        color: showBackground
                            ? mutedInk
                            : context.appColors.primary,
                        size: 19,
                      ),
                    ),
                    _BottomActionIcon(
                      tooltip: tr.tSearchLyrics,
                      onTap: () {
                        final item = player.aniplixPlayer.mediaItem.value;
                        if (item == null) return;
                        showSearch(
                          context: context,
                          delegate: LyricsSearchDelegate(
                            mediaID: item.id,
                            artist: item.artist,
                            album: item.album,
                          ),
                          query: '${item.title} ${item.artist ?? ''}'.trim(),
                        );
                      },
                      child: AppIcon(AppIcons.search, color: mutedInk, size: 19),
                    ),
                    _BottomActionIcon(
                      tooltip: tr.tSyncLyrics,
                      onTap: onSyncTap,
                      child: AppIcon(AppIcons.tune, color: mutedInk, size: 19),
                    ),
                    _BottomActionIcon(
                      tooltip: tr.tShareLyricsCard,
                      onTap: () {
                        final item = player.aniplixPlayer.mediaItem.value;
                        if (item == null) return;
                        final lyrics = context.read<MusicLyricsProvider>().lyrics;
                        final parsed = lyrics.parsedLyrics?.lyrics;
                        final lines = (parsed != null && parsed.isNotEmpty)
                            ? parsed
                            : lyrics.lyricsPlain
                                .split('\n')
                                .where((l) => l.trim().isNotEmpty)
                                .map((l) =>
                                    ParsedLyric(start: Duration.zero, text: l))
                                .toList();
                        if (lines.isEmpty) {
                          UnifiedNotification.show(
                            context,
                            message: 'No lyrics lines available to share',
                            icon: AppIcons.info,
                          );
                          return;
                        }
                        showModalBottomSheet(
                          sheetAnimationStyle: kAnniSheetAnimationStyle,
                          context: context,
                          backgroundColor: Colors.transparent,
                          isScrollControlled: true,
                          builder: (_) => LyricsShareSheetWidget(
                            songTitle: item.title,
                            artistName: item.artist ?? 'Unknown',
                            artUrl: item.artUri?.toString(),
                            lyricsLines: lines,
                          ),
                        );
                      },
                      child: AppIcon(
                        AppIcons.share,
                        color: mutedInk,
                        size: 19,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomActionIcon extends StatelessWidget {
  final String tooltip;
  final VoidCallback? onTap;
  final Widget child;

  const _BottomActionIcon({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      icon: child,
    );
  }
}
