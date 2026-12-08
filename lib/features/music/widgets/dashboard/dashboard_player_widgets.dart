import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:just_audio/just_audio.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';

// ─── Thin Progress Bar ──────────────────────────────────────────────────────
class ThinProgressBar extends StatelessWidget {
  final Stream<Duration> positionStream;
  final Stream<Duration?> durationStream;
  final Stream<Duration> bufferedStream;
  final ThemeData theme;

  const ThinProgressBar({
    super.key,
    required this.positionStream,
    required this.durationStream,
    required this.bufferedStream,
    required this.theme,
  });

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration?>(
      stream: durationStream,
      builder: (context, dSnap) {
        final total = dSnap.data ?? Duration.zero;
        final totalMs = total.inMilliseconds.toDouble();

        return StreamBuilder<Duration>(
          stream: positionStream,
          builder: (context, pSnap) {
            final pos = pSnap.data ?? Duration.zero;

            return StreamBuilder<Duration>(
              stream: bufferedStream,
              builder: (context, bSnap) {
                final buf = bSnap.data ?? Duration.zero;

                final frac = totalMs > 0 ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0;
                final bufFrac = totalMs > 0 ? (buf.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0;

                return Column(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        return GestureDetector(
                          onTapDown: totalMs > 0
                              ? (d) {
                                  final f = (d.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0);
                                  context.read<PlayerProvider>().aniplixPlayer.seek(Duration(milliseconds: (f * totalMs).toInt()));
                                }
                              : null,
                          onHorizontalDragUpdate: totalMs > 0
                              ? (d) {
                                  final f = (d.localPosition.dx.clamp(0.0, constraints.maxWidth) / constraints.maxWidth);
                                  context.read<PlayerProvider>().aniplixPlayer.seek(Duration(milliseconds: (f * totalMs).toInt()));
                                }
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: SizedBox(
                              height: 10,
                              child: Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  Container(
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: theme.appColors.onSurface.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                  FractionallySizedBox(
                                    widthFactor: bufFrac,
                                    child: Container(
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: theme.appColors.onSurface.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: constraints.maxWidth,
                                    height: 10,
                                    child: Stack(
                                      alignment: Alignment.centerLeft,
                                      children: [
                                        Container(
                                          width: (frac * (constraints.maxWidth - 10) + 5).clamp(0.0, constraints.maxWidth),
                                          height: 3,
                                          decoration: BoxDecoration(
                                            color: theme.appColors.primary,
                                            borderRadius: BorderRadius.circular(99),
                                          ),
                                        ),
                                        Positioned(
                                          left: (frac * (constraints.maxWidth - 10)).clamp(0.0, constraints.maxWidth - 10),
                                          child: Container(
                                            width: 10,
                                            height: 10,
                                            decoration: BoxDecoration(
                                              color: theme.appColors.primary,
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: theme.appColors.primary.withValues(alpha: 0.35),
                                                  blurRadius: 5,
                                                ),
                                              ],
                                            ),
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
                      },
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _fmt(pos),
                          style: AppTypography.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: theme.appColors.onSurface.withValues(alpha: 0.4),
                          ),
                        ),
                        Text(
                          _fmt(total),
                          style: AppTypography.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: theme.appColors.onSurface.withValues(alpha: 0.4),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

// ─── Compact Play/Pause (inline, fully free) ──────────────────────────
class CompactPlayPause extends StatelessWidget {
  final PlayerProvider player;
  final Stream<bool> isPlayingStream;
  final Stream<String?> isLoadingStream;
  final VoidCallback onPlayFirst;

  const CompactPlayPause({
    super.key,
    required this.player,
    required this.isPlayingStream,
    required this.isLoadingStream,
    required this.onPlayFirst,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<String?>(
      stream: isLoadingStream,
      builder: (context, lSnap) {
        final isLoadingId = lSnap.data;
        return StreamBuilder<bool>(
          stream: isPlayingStream,
          builder: (context, pSnap) {
            final isPlaying = pSnap.data ?? false;
            return StreamBuilder<ProcessingState>(
              stream: player.playerInitState == PlayerInitState.initialized
                  ? player.aniplixPlayer.audioPlayer.processingStateStream
                  : const Stream<ProcessingState>.empty(),
              builder: (context, procSnap) {
                final procState = procSnap.data ?? ProcessingState.idle;
                final isBufferingOrLoading = procState == ProcessingState.loading ||
                    procState == ProcessingState.buffering;
                final showLoading = (isLoadingId != null && !isPlaying) || isBufferingOrLoading;

                final currentId = player.playerInitState == PlayerInitState.initialized
                    ? player.aniplixPlayer.mediaItem.valueOrNull?.id
                    : null;

                final isCompleted = procState == ProcessingState.completed;
                final hasNext = player.playerInitState == PlayerInitState.initialized &&
                    player.aniplixPlayer.hasNextSong;
                final showReplay = isCompleted && !hasNext;

                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: (showLoading || player.playerInitState != PlayerInitState.initialized)
                      ? null
                      : () {
                          if (showReplay) {
                            player.aniplixPlayer.seek(Duration.zero);
                            player.aniplixPlayer.play();
                          } else if (isPlaying) {
                            player.aniplixPlayer.pause();
                          } else if (currentId != null) {
                            player.aniplixPlayer.play();
                          } else {
                            onPlayFirst();
                          }
                        },
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.appColors.primary,
                      boxShadow: [
                        BoxShadow(
                          color: theme.appColors.primary.withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: showLoading
                        ? Padding(
                            padding: const EdgeInsets.all(9),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: theme.appColors.onPrimary,
                            ),
                          )
                        : AppIcon(
                            showReplay
                                ? AppIcons.refresh
                                : (isPlaying ? AppIcons.pause : AppIcons.play),
                            size: 20,
                            color: theme.appColors.onPrimary,
                          ),
                  ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

// ─── Access Pill ────────────────────────────────────────────────────────────
class AccessPill extends StatelessWidget {
  final bool isLoading;
  final bool canOpenMusic;

  const AccessPill({super.key, required this.isLoading, required this.canOpenMusic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unlocked = canOpenMusic && !isLoading;
    final label = isLoading ? 'Checking' : (unlocked ? 'Unlocked' : '3M+');
    final icon = unlocked ? AppIcons.lockOpen : AppIcons.lock;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.appColors.onSurface.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: theme.appColors.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 11, color: context.appColors.icons.secondary),
          SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.outfit(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: theme.appColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
