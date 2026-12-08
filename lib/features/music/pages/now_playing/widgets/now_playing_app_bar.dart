import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_fullscreen_video_player.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/widgets/player/audio_quality_badge.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class NowPlayingAppBar extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback onDismiss;

  const NowPlayingAppBar({
    super.key,
    required this.onDismiss,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: AppIcon(
          AppIcons.chevronDown,
          color: theme.appColors.onSurface,
          size: 28,
        ),
        onPressed: onDismiss,
      ),
      title: Consumer<PlayerProvider>(
        builder: (context, player, _) {
          return StreamBuilder<String>(
            stream: player.aniplixPlayer.queueTitle,
            builder: (context, snapshot) {
              final queueTitle = (snapshot.data?.isNotEmpty == true) ? snapshot.data! : tr.tNowPlaying;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tr.tPlayingFrom,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: theme.appColors.onSurface.withValues(alpha: 0.60),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    queueTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: theme.appColors.onSurface,
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
      actions: [
        Consumer<PlayerProvider>(
          builder: (context, player, _) {
            return StreamBuilder<MediaItem?>(
              stream: player.aniplixPlayer.mediaItem,
              builder: (context, snapshot) {
                final mediaItem = snapshot.data;
                if (mediaItem == null) return const SizedBox.shrink();
                final model = mediaItem2MediaItemModel(mediaItem);

                return FutureBuilder<bool?>(
                  future: MusicDBService.getSettingBool('showWatchVideoButton', defaultValue: true),
                  builder: (context, settingSnap) {
                    final showBtn = settingSnap.data ?? true;

                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (model.isYouTubeTrack && showBtn)
                          IconButton(
                            icon: AppIcon(
                              AppIcons.movie,
                              color: theme.appColors.onSurface,
                              size: 22,
                            ),
                            tooltip: tr.tWatchVideo,
                            onPressed: () {
                              MusicFullscreenVideoPlayer.open(context, model);
                            },
                          ),
                        const AudioQualityBadge(),
                        IconButton(
                          icon: AppIcon(
                            AppIcons.moreVert,
                            color: theme.appColors.onSurface,
                            size: 24,
                          ),
                          onPressed: () => showDefaultOptionsSheet(context, model),
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }
}
