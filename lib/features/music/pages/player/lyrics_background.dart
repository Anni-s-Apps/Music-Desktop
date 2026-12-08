import 'dart:ui';

import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/widgets/player/rain_glass_backdrop.dart';

enum CanvasRainIntensity {
  off('Off', 0.0),
  drizzle('Drizzle', 0.45),
  steady('Steady', 0.80),
  storm('Storm', 1.15);

  const CanvasRainIntensity(this.label, this.strength);
  final String label;
  final double strength;
}

class LyricsBackground extends StatelessWidget {
  final PlayerProvider player;
  final bool showArtwork;
  final CanvasRainIntensity? rainIntensity;
  final double backdropDim;
  final double blurSigma;

  const LyricsBackground({
    super.key,
    required this.player,
    this.showArtwork = true,
    this.rainIntensity,
    this.backdropDim = 0.45,
    this.blurSigma = 20.0,
  });

  @override
  Widget build(BuildContext context) {
    final accentColor = context.appColors.primary;

    return StreamBuilder<MediaItem?>(
      stream: player.aniplixPlayer.mediaItem,
      builder: (context, snapshot) {
        final art = snapshot.data?.artUri?.toString() ?? '';
        final hasArt = art.isNotEmpty && art != 'null' && !art.startsWith('data:');
        final artHigh =
            (showArtwork && hasArt) ? formatImgURL(art, ImageQuality.high) : null;
        final rain = rainIntensity ?? CanvasRainIntensity.off;

        if (rain != CanvasRainIntensity.off) {
          return SizedBox.expand(
            child: RainGlassBackdrop(
              artworkUrl: artHigh,
              accentColor: accentColor,
              rainIntensity: rain,
              backdropDim: backdropDim.clamp(0.0, 0.9),
              blurSigma: blurSigma,
            ),
          );
        }

        return SizedBox.expand(
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accentColor.withValues(alpha: 0.35),
                      const Color(0xFF0E101A),
                    ],
                  ),
                ),
              ),
              if (artHigh != null)
                ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                  child: CachedNetworkImage(
                    imageUrl: artHigh,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ColoredBox(
                color: Colors.black.withValues(alpha: backdropDim.clamp(0.0, 0.9)),
              ),
            ],
          ),
        );
      },
    );
  }
}
