import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
// ─── Recently Played Strip ──────────────────────────────────────────────────
class RecentlyPlayedStrip extends StatelessWidget {
  final List<MediaItemModel> songs;
  final int totalCount;
  final ValueChanged<MediaItemModel> onPlay;
  final VoidCallback onShowAll;

  const RecentlyPlayedStrip({
    super.key,
    required this.songs,
    required this.totalCount,
    required this.onPlay,
    required this.onShowAll,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              Text(
                tr.tRecentlyPlayeda7fc,
                style: AppTypography.outfit(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: theme.appColors.onSurface.withValues(alpha: 0.62),
                ),
              ),
              const Spacer(),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: onShowAll,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Text(
                      tr.tViewAll('$totalCount'),
                      style: AppTypography.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: theme.appColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 6),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            itemCount: songs.length,
            separatorBuilder: (_, _) => SizedBox(width: 8),
            itemBuilder: (context, index) {
              final song = songs[index];
              return RecentlyPlayedChip(song: song, onTap: () => onPlay(song));
            },
          ),
        ),
      ],
    );
  }
}

// ─── Recently Played Chip ───────────────────────────────────────────────────
class RecentlyPlayedChip extends StatelessWidget {
  final MediaItemModel song;
  final VoidCallback onTap;

  const RecentlyPlayedChip({super.key, required this.song, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final player = context.watch<PlayerProvider>();
    final isPlaying = player.playerInitState == PlayerInitState.initialized &&
        player.aniplixPlayer.audioPlayer.playing;
    final isCurrentPlaying = player.playerInitState == PlayerInitState.initialized &&
        player.aniplixPlayer.mediaItem.value?.id == song.id;

    final loadingSongId = player.playerInitState == PlayerInitState.initialized
        ? player.aniplixPlayer.loadingMediaId.valueOrNull
        : null;
    final isLoadingThis = loadingSongId == song.id;

    final pillBg = context.appColors.onPrimaryAccent;
    final activePillBg = context.appColors.onPrimaryAccent;
    final activeBorderColor = theme.appColors.primary.withValues(alpha: 0.3);
    final borderColor = isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 38,
          decoration: BoxDecoration(
            color: isCurrentPlaying ? activePillBg : pillBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isCurrentPlaying ? activeBorderColor : borderColor,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(7),
                  bottomLeft: Radius.circular(7),
                ),
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: MusicAlbumArt(
                    artUriStr: song.artUri.toString(),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.outfit(
                                fontSize: 10.5,
                                fontWeight: isCurrentPlaying ? FontWeight.w800 : FontWeight.w600,
                                color: isCurrentPlaying 
                                    ? theme.appColors.primary 
                                    : theme.appColors.onSurface,
                              ),
                            ),
                            Text(
                              song.artist ?? 'AniPlix',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.outfit(
                                fontSize: 9,
                                fontWeight: FontWeight.w500,
                                color: theme.appColors.onSurface.withValues(alpha: 0.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isLoadingThis || (isCurrentPlaying && isPlaying))
                        SizedBox(width: 6),
                      if (isLoadingThis)
                        SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: theme.appColors.primary,
                          ),
                        )
                      else if (isCurrentPlaying && isPlaying)
                        SizedBox(
                          width: 12,
                          height: 10,
                          child: _CompactAudioWaveform(),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Compact Audio Waveform Animation ────────────────────────────────────────
class _CompactAudioWaveform extends StatefulWidget {
  const _CompactAudioWaveform();

  @override
  State<_CompactAudioWaveform> createState() => _CompactAudioWaveformState();
}

class _CompactAudioWaveformState extends State<_CompactAudioWaveform>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = context.appColors.primary;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _bar(12 + math.sin(_controller.value * 2 * math.pi) * 6, color),
            _bar(14 + math.cos(_controller.value * 2 * math.pi) * 8, color),
            _bar(10 + math.sin(_controller.value * 2 * math.pi + 1.0) * 5, color),
          ],
        );
      },
    );
  }

  Widget _bar(double height, Color color) {
    return Container(
      width: 2,
      height: math.max(2.0, height / 1.8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}
