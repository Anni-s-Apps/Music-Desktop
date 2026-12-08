import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
class PlayPauseButton extends StatelessWidget {
  final double size;
  final VoidCallback? onPlay;
  final VoidCallback? onPause;
  final bool isPlaying;
  final bool isLoading;

  const PlayPauseButton({
    super.key,
    this.size = 26,
    this.onPlay,
    this.onPause,
    this.isPlaying = false,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return IconButton(
      iconSize: size,
      onPressed: isLoading
          ? null
          : (isPlaying ? onPause : onPlay),
      icon: isLoading
          ? SizedBox(
              width: size * 0.8,
              height: size * 0.8,
              child: CircularProgressIndicator(
                strokeWidth: 2.0,
                color: theme.appColors.onSurface,
              ),
            )
          : AppIcon(
              isPlaying ? AppIcons.pause : AppIcons.play,
              size: size,
              color: theme.appColors.onSurface,
            ),
    );
  }
}
