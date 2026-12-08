import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/pages/explore/music_page.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import 'package:desktop_music_player/features/music/widgets/player/current_lyric_strip.dart';
import 'package:desktop_music_player/features/music/widgets/player/lyrics_provider_sheet.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_fullscreen_page.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/widgets/dashboard/free_song_strip.dart';
import 'package:desktop_music_player/features/music/widgets/dashboard/all_songs_bottom_sheet.dart';
import 'package:desktop_music_player/features/music/widgets/dashboard/dashboard_player_widgets.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class MusicDashboardCard extends StatefulWidget {
  const MusicDashboardCard({super.key});

  @override
  State<MusicDashboardCard> createState() => _MusicDashboardCardState();
}

class _MusicDashboardCardState extends State<MusicDashboardCard>
    with SingleTickerProviderStateMixin {
  late Future<MediaPlaylist> _recentlyPlayedFuture;
  late AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _recentlyPlayedFuture = MusicDBService.getRecentlyPlayed(limit: 15);
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return FutureBuilder<MediaPlaylist>(
      future: _recentlyPlayedFuture,
      builder: (context, recentlyPlayedSnap) {
        final recentlyPlayed = recentlyPlayedSnap.data?.mediaItems ?? [];
        const canOpenMusic = true;

        return Consumer<PlayerProvider>(
              builder: (context, player, _) {
                return StreamBuilder<MediaItem?>(
                  stream: player.playerInitState == PlayerInitState.initialized
                      ? player.aniplixPlayer.mediaItem
                      : null,
                  builder: (context, snapshot) {
                    final mediaItem = snapshot.data;
                    final hasMedia = mediaItem != null;
                    final artUrl = mediaItem?.artUri?.toString();

                    final isPlayingStream =
                        player.playerInitState == PlayerInitState.initialized
                        ? player.aniplixPlayer.audioPlayer.playingStream
                        : const Stream<bool>.empty();
                    final isLoadingStream =
                        player.playerInitState == PlayerInitState.initialized
                        ? player.aniplixPlayer.loadingMediaId
                        : const Stream<String?>.empty();
                    final positionStream =
                        player.playerInitState == PlayerInitState.initialized
                        ? player.aniplixPlayer.audioPlayer.positionStream
                        : const Stream<Duration>.empty();
                    final durationStream =
                        player.playerInitState == PlayerInitState.initialized
                        ? player.aniplixPlayer.audioPlayer.durationStream
                        : const Stream<Duration?>.empty();
                    final bufferedStream =
                        player.playerInitState == PlayerInitState.initialized
                        ? player
                              .aniplixPlayer
                              .audioPlayer
                              .bufferedPositionStream
                        : const Stream<Duration>.empty();

                    return AnimatedBuilder(
                      animation: _glowController,
                      builder: (context, child) {
                        return Container(
                          margin: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDark ? 0.18 : 0.07,
                                ),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: Container(
                                    color: context.appColors.cardBgColor,
                                  ),
                                ),
                                if (!hasMedia)
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: CustomPaint(
                                        painter: _MusicEmptyShaderPainter(
                                          progress: _glowController.value,
                                          primaryColor: theme.appColors.primary,
                                          isDark: isDark,
                                        ),
                                      ),
                                    ),
                                  ),

                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => _openMusic(context, canOpenMusic),
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              AppIcon(
                                                AppIcons.musicNote,
                                                size: 13,
                                                color: theme.appColors.primary,
                                              ),
                                              SizedBox(width: 5),
                                              Text(
                                                tr.tAniplixMusic,
                                                style: AppTypography.outfit(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: theme.appColors.onSurface
                                                      .withValues(alpha: 0.65),
                                                ),
                                              ),
                                            ],
                                          ),
                                          SizedBox(height: 8),

                                          if (hasMedia) ...[
                                            Row(
                                              children: [
                                                Hero(
                                                  tag: 'dashboard_music_art',
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(10),
                                                    child: SizedBox(
                                                      width: 48,
                                                      height: 48,
                                                      child: MusicAlbumArt(
                                                        artUriStr: artUrl!,
                                                        fit: BoxFit.cover,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        mediaItem.title,
                                                        maxLines: 1,
                                                        overflow:
                                                            TextOverflow.ellipsis,
                                                        style: AppTypography.outfit(
                                                          fontSize: 14,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: theme.appColors
                                                              .onSurface,
                                                        ),
                                                      ),
                                                      SizedBox(height: 2),
                                                      Text(
                                                        mediaItem.artist ??
                                                            'Unknown Artist',
                                                        maxLines: 1,
                                                        overflow:
                                                            TextOverflow.ellipsis,
                                                        style: AppTypography.outfit(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          color: theme.appColors
                                                              .onSurface
                                                              .withValues(
                                                                alpha: 0.5,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                CompactPlayPause(
                                                  player: player,
                                                  isPlayingStream: isPlayingStream,
                                                  isLoadingStream: isLoadingStream,
                                                  onPlayFirst: recentlyPlayed.isNotEmpty
                                                      ? () => _playSong(
                                                          context,
                                                          recentlyPlayed.first,
                                                        )
                                                      : () {},
                                                ),
                                              ],
                                            ),
                                            SizedBox(height: 8),

                                            Padding(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 4,
                                              ),
                                              child: ThinProgressBar(
                                                positionStream: positionStream,
                                                durationStream: durationStream,
                                                bufferedStream: bufferedStream,
                                                theme: theme,
                                              ),
                                            ),

                                            // ── Current Lyric Strip (exact same as Music Player) ──
                                            SizedBox(height: 2),
                                            Consumer<MusicLyricsProvider>(
                                              builder: (context, lyricsProv, _) {
                                                final MediaItemModel? songModel =
                                                    lyricsProv.currentMediaItem;
                                                return CurrentLyricStripWidget(
                                                  lyricsLines: lyricsProv
                                                      .lyrics.parsedLyrics?.lyrics,
                                                  currentPosition: player
                                                      .aniplixPlayer
                                                      .audioPlayer
                                                      .position,
                                                  activeProvider:
                                                      lyricsProv.lyrics.provider,
                                                  isPlaying: player
                                                      .aniplixPlayer
                                                      .audioPlayer
                                                      .playing,
                                                  onTap: () {
                                                    if (lyricsProv.status ==
                                                            LyricsStatus.loaded &&
                                                        (lyricsProv
                                                                .lyrics
                                                                .lyricsPlain
                                                                .isNotEmpty ||
                                                            lyricsProv
                                                                    .lyrics
                                                                    .parsedLyrics !=
                                                                null)) {
                                                      Navigator.push(
                                                        context,
                                                        MaterialPageRoute(
                                                          builder: (_) =>
                                                              const LyricsFullscreenPage(),
                                                        ),
                                                      );
                                                    } else if (songModel !=
                                                        null) {
                                                      _showLyricsProviderSheet(
                                                        context,
                                                        lyricsProv,
                                                        songModel,
                                                      );
                                                    } else {
                                                      _openMusic(
                                                        context,
                                                        canOpenMusic,
                                                      );
                                                    }
                                                  },
                                                  onProviderTap: () {
                                                    if (songModel != null) {
                                                      _showLyricsProviderSheet(
                                                        context,
                                                        lyricsProv,
                                                        songModel,
                                                      );
                                                    }
                                                  },
                                                );
                                              },
                                            ),
                                          ] else ...[
                                            Row(
                                              children: [
                                                _buildDefaultIcon(theme),
                                                const SizedBox(width: 14),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.center,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          _AnimatedVisualizerBars(
                                                            progress: _glowController.value,
                                                            color: theme.appColors.primary,
                                                          ),
                                                          const SizedBox(width: 6),
                                                          Text(
                                                            tr.tPopularTracks,
                                                            style: AppTypography.outfit(
                                                              fontSize: 10,
                                                              fontWeight: FontWeight.w800,
                                                              letterSpacing: 0.8,
                                                              color: theme.appColors.primary,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        tr.tAniplixMusic,
                                                        style: AppTypography.outfit(
                                                          fontSize: 16.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: theme.appColors
                                                              .onSurface,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 3),
                                                      Text(
                                                        tr.tAnimeOstsJPop,
                                                        style: AppTypography.outfit(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          color: theme.appColors
                                                              .onSurface
                                                              .withValues(
                                                                alpha: 0.55,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Material(
                                                  color: Colors.transparent,
                                                  child: InkWell(
                                                    onTap: () {
                                                      if (recentlyPlayed.isNotEmpty) {
                                                        _playSong(context, recentlyPlayed.first);
                                                      } else {
                                                        _openMusic(context, canOpenMusic);
                                                      }
                                                    },
                                                    borderRadius: BorderRadius.circular(18),
                                                    splashColor: Colors.white.withValues(alpha: 0.15),
                                                    child: Container(
                                                      height: 36,
                                                      padding: const EdgeInsets.symmetric(horizontal: 14),
                                                      decoration: BoxDecoration(
                                                        color: theme.appColors.primary,
                                                        borderRadius: BorderRadius.circular(18),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          const Icon(
                                                            Icons.play_arrow_rounded,
                                                            size: 16,
                                                            color: Colors.white,
                                                          ),
                                                          const SizedBox(width: 5),
                                                          Text(
                                                            tr.tListen,
                                                            style: AppTypography.outfit(
                                                              fontSize: 12,
                                                              fontWeight: FontWeight.w700,
                                                              color: Colors.white,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],

                                          if (recentlyPlayed.isNotEmpty) ...[
                                            SizedBox(height: 8),
                                            RecentlyPlayedStrip(
                                              songs: recentlyPlayed.take(15).toList(),
                                              totalCount: recentlyPlayed.length,
                                              onPlay: (song) =>
                                                  _playSong(context, song),
                                              onShowAll: () => _showAllSongsSheet(
                                                context,
                                                canOpenMusic,
                                                recentlyPlayed,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(
                                      painter: _MusicGlowBorderPainter(
                                        progress: _glowController.value,
                                        color: theme.appColors.primary,
                                        isDark: isDark,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      }

  void _showLyricsProviderSheet(
    BuildContext context,
    MusicLyricsProvider lyricsProv,
    MediaItemModel song,
  ) {
    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => LyricsProviderSheetWidget(
        currentProvider: lyricsProv.lyrics.provider,
        song: song,
        onSelectProvider: (prov) {
          lyricsProv.changeLyricsProvider(prov);
        },
      ),
    );
  }

  void _showAllSongsSheet(
    BuildContext context,
    bool canOpenMusic,
    List<MediaItemModel> recentlyPlayed,
  ) {
    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AllSongsBottomSheet(
        songs: recentlyPlayed,
        canOpenMusic: canOpenMusic,
        onPlay: (song) => _playSong(context, song),
        onOpenFullMusic: () {
          Navigator.pop(context);
          _openMusic(context, canOpenMusic);
        },
      ),
    );
  }

  void _openMusic(BuildContext context, bool canOpenMusic) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MusicPage(),
      ),
    );
  }

  Future<void> _playSong(BuildContext context, MediaItemModel song) async {
    final player = context.read<PlayerProvider>();
    if (player.playerInitState != PlayerInitState.initialized) {
      await player.initialized;
    }
    if (!context.mounted) return;
    final playlistObj = await _recentlyPlayedFuture;
    final recentlyPlayed = playlistObj.mediaItems;
    final targetIndex = recentlyPlayed.indexWhere((s) => s.id == song.id);
    final playIndex = targetIndex >= 0 ? targetIndex : 0;
    await player.aniplixPlayer.loadPlaylist(
      MediaPlaylist(mediaItems: recentlyPlayed, playlistName: tr.tRecentlyPlayed),
      idx: playIndex,
      doPlay: true,
    );
  }

  Widget _buildDefaultIcon(ThemeData theme) {
    return SizedBox(
      width: 52,
      height: 52,
      child: Image.asset(
        'assets/images/logo/logo.png',
        fit: BoxFit.contain,
      ),
    );
  }
}

// ── Sweeping glow border around the music card ────────────────────────────────
class _MusicGlowBorderPainter extends CustomPainter {
  final double progress;
  final Color color;
  final bool isDark;

  _MusicGlowBorderPainter({
    required this.progress,
    required this.color,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(16));
    final angle = progress * 2 * math.pi;

    final paint = Paint()
      ..shader = SweepGradient(
        colors: [
          color.withValues(alpha: 0.0),
          color.withValues(alpha: isDark ? 0.45 : 0.25),
          color.withValues(alpha: isDark ? 0.85 : 0.55),
          color.withValues(alpha: isDark ? 0.45 : 0.25),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.2, 0.5, 0.8, 1.0],
        transform: GradientRotation(angle),
      ).createShader(rect)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_MusicGlowBorderPainter old) =>
      old.progress != progress || old.isDark != isDark;
}

// ── Ambient Animated Aurora Shader for Empty State ──────────────────────────
class _MusicEmptyShaderPainter extends CustomPainter {
  final double progress;
  final Color primaryColor;
  final bool isDark;

  _MusicEmptyShaderPainter({
    required this.progress,
    required this.primaryColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final angle = progress * 2 * math.pi;
    final wave1X = size.width * (0.35 + 0.25 * math.sin(angle));
    final wave1Y = size.height * (0.5 + 0.25 * math.cos(angle));

    final wave2X = size.width * (0.8 - 0.2 * math.cos(angle));
    final wave2Y = size.height * (0.45 - 0.2 * math.sin(angle));

    // Aurora blob 1 (Primary brand glow)
    final paint1 = Paint()
      ..shader = ui.Gradient.radial(
        Offset(wave1X, wave1Y),
        size.width * 0.50,
        [
          primaryColor.withValues(alpha: isDark ? 0.16 : 0.10),
          primaryColor.withValues(alpha: 0.0),
        ],
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint1);

    // Aurora blob 2 (Sky blue / accent glow)
    final secondaryTint = isDark ? const Color(0xFF0EA5E9) : primaryColor;
    final paint2 = Paint()
      ..shader = ui.Gradient.radial(
        Offset(wave2X, wave2Y),
        size.width * 0.42,
        [
          secondaryTint.withValues(alpha: isDark ? 0.12 : 0.07),
          secondaryTint.withValues(alpha: 0.0),
        ],
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint2);
  }

  @override
  bool shouldRepaint(_MusicEmptyShaderPainter old) =>
      old.progress != progress || old.isDark != isDark;
}

// ── Animated Visualizer / Equalizer Bars ───────────────────────────────────
class _AnimatedVisualizerBars extends StatelessWidget {
  final double progress;
  final Color color;

  const _AnimatedVisualizerBars({
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(4, (i) {
        final phase = progress * 2 * math.pi + (i * 0.9);
        final heightFactor = (0.3 + 0.7 * ((math.sin(phase) + 1) / 2)).clamp(0.25, 1.0);
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 1.2),
          width: 2.2,
          height: 10 * heightFactor,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(1.5),
          ),
        );
      }),
    );
  }
}
