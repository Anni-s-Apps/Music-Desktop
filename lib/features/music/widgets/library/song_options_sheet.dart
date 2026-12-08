import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/widgets/heart_burst_emitter.dart';
import 'dart:ui' as ui;
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart'
    hide DownloadProgress;
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/features/music/utils/dload.dart';

import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/album_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/providers/explore_provider.dart';
import 'package:desktop_music_player/features/music/providers/downloader_provider.dart';
import 'package:desktop_music_player/features/music/services/global_db.dart';
import 'package:desktop_music_player/features/music/services/artist_info_service.dart';
import 'package:desktop_music_player/features/music/widgets/library/add_to_playlist_sheet.dart';
import 'package:desktop_music_player/features/music/pages/player/song_info_page.dart';
import 'package:desktop_music_player/features/music/services/artist_resolver.dart';
import 'package:desktop_music_player/features/music/pages/details/album_detail_page.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/providers/db_provider.dart';
import 'package:desktop_music_player/features/music/widgets/library/smart_replace_sheet.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/saavn_api.dart';
import 'package:desktop_music_player/features/music/widgets/player/ringtone_trimmer_sheet.dart';
import 'package:desktop_music_player/features/music/widgets/player/lyrics_provider_sheet.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import 'package:desktop_music_player/features/music/services/player/aniplix_player.dart';
import 'package:desktop_music_player/features/music/widgets/common/artist_avatar_stack.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';

void showQuickQueueSheet(BuildContext context, MediaItemModel song) {
  HapticFeedback.mediumImpact();
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  showModalBottomSheet(
    sheetAnimationStyle: kAnniSheetAnimationStyle,
    context: context,
    isScrollControlled: false,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (sheetContext) {
      final playerProvider = Provider.of<PlayerProvider>(sheetContext, listen: false);
      final player = playerProvider.aniplixPlayer;

      return ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF1E1E24).withValues(alpha: 0.95)
                  : Colors.white.withValues(alpha: 0.95),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05),
                width: 1.0,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle bar
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.2)
                        : Colors.black.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),

                // Song Header Info
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: MusicAlbumArt(
                          artUriStr: song.artUri?.toString() ?? '',
                          fit: BoxFit.cover,
                          cacheWidth: 144,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: theme.appColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Builder(
                            builder: (context) {
                              final split = ArtistSplitResult.fromString(song.artist);
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      split.primaryText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: theme.appColors.onSurface.withValues(alpha: 0.6),
                                      ),
                                    ),
                                  ),
                                  if (split.remainingArtists.isNotEmpty) ...[
                                    const SizedBox(width: 4),
                                    ArtistAvatarStack(
                                      artists: split.remainingArtists,
                                      videoId: song.id,
                                      maxAvatars: 4,
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Primary Quick Action Buttons (Play Next & Add to Queue)
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: theme.appColors.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            player.addPlayNextItem(song);
                            UnifiedNotification.show(
                              context,
                              message: tr.tAddedToNextIn,
                              duration: const Duration(seconds: 1),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppIcon(AppIcons.skipNext, size: 20, color: theme.appColors.primary),
                                const SizedBox(width: 8),
                                Text(
                                  tr.tPlayNext,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: theme.appColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Material(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            player.addQueueItem(song);
                            UnifiedNotification.show(
                              context,
                              message: tr.tAddedToQueue,
                              duration: const Duration(seconds: 1),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppIcon(AppIcons.queue, size: 20, color: theme.appColors.onSurface),
                                const SizedBox(width: 8),
                                Text(
                                  tr.tAddToQueue,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: theme.appColors.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Secondary row: Add to Playlist & More Options
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        showAddToPlaylistSheet(context, song);
                      },
                      icon: AppIcon(AppIcons.playlist, size: 16, color: theme.appColors.onSurface.withValues(alpha: 0.7)),
                      label: Text(
                        tr.tAddToPlaylist,
                        style: TextStyle(fontSize: 12, color: theme.appColors.onSurface.withValues(alpha: 0.7)),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        showDefaultOptionsSheet(context, song);
                      },
                      child: Text(
                        'More options...',
                        style: TextStyle(fontSize: 12, color: theme.appColors.primary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

void showMultiArtistSheet(BuildContext context, MediaItemModel song) {
  final theme = Theme.of(context);
  final rawArtist = song.artist ?? '';
  final videoId = song.id.replaceAll('youtube', '');

  final artistNames = rawArtist
      .split(RegExp(r'[,&]|\s+ft\.?|\s+feat\.?|\s+x\s+', caseSensitive: false))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty && e.toLowerCase() != 'unknown artist')
      .toList();

  if (artistNames.length <= 1) {
    final name = artistNames.isNotEmpty ? artistNames.first : rawArtist;
    ArtistNavigator.openForSong(context, song, artistName: name);
    return;
  }

  showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Container(
        decoration: BoxDecoration(
          color: theme.appColors.surface,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 16,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.appColors.onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Row(
                    children: [
                      AppIcon(
                        AppIcons.group,
                        color: theme.appColors.primary,
                        size: 24,
                      ),
                      SizedBox(width: 10),
                      Text(
                        tr.tTrackArtists9b94('${artistNames.length}'),
                        style: TextStyle(
                          color: theme.appColors.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Text(
                    tr.tSelectAnArtistTo,
                    style: TextStyle(
                      color: theme.appColors.onSurface.withValues(alpha: 0.6),
                      fontSize: 13,
                    ),
                  ),
                ),
                SizedBox(height: 12),
                FutureBuilder<List<ArtistInfo>>(
                  future: ArtistInfoService.getMultiArtistInfo(
                    videoId,
                    rawArtist,
                  ),
                  builder: (context, snapshot) {
                    final infoList = snapshot.data ?? [];
                    return Column(
                      children: artistNames.map((name) {
                        final info = infoList.firstWhere(
                          (i) =>
                              i.authorName.toLowerCase() ==
                                  name.toLowerCase() ||
                              name.toLowerCase().contains(
                                i.authorName.toLowerCase(),
                              ),
                          orElse: () => ArtistInfo(
                            authorName: name,
                            logoUrl: '',
                            subscriberCount: '',
                            channelId: name,
                          ),
                        );
                        final channelId = info.channelId.isNotEmpty
                            ? info.channelId
                            : name;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          leading: CircleAvatar(
                            radius: 22,
                            backgroundColor: theme.appColors.primary
                                .withValues(alpha: 0.15),
                            backgroundImage: info.logoUrl.isNotEmpty
                                ? CachedNetworkImageProvider(info.logoUrl)
                                : null,
                            child: info.logoUrl.isEmpty
                                ? AppIcon(
                                    AppIcons.person,
                                    color: theme.appColors.primary,
                                  )
                                : null,
                          ),
                          title: Text(
                            name,
                            style: TextStyle(
                              color: theme.appColors.onSurface,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            info.subscriberCount.isNotEmpty
                                ? info.subscriberCount
                                : tr.tYoutubeMusicArtist,
                            style: TextStyle(
                              color: theme.appColors.onSurface.withValues(
                                alpha: 0.5,
                              ),
                              fontSize: 12,
                            ),
                          ),
                          trailing: AppIcon(
                            AppIcons.chevronRight,
                            color: theme.appColors.onSurface.withValues(
                              alpha: 0.4,
                            ),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            ArtistNavigator.openForSong(
                              context,
                              song,
                              artistName: name,
                              imageUrl: info.logoUrl,
                              hintId: channelId,
                            );
                          },
                        );
                      }).toList(),
                    );
                  },
                ),
                SizedBox(height: 12),
              ],
            ),
          ),
        ),
      );
    },
  );
}

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

void showDefaultOptionsSheet(
  BuildContext context,
  MediaItemModel song, {
  List<Widget> extraActions = const [],
}) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (sheetContext) {
      final playerProvider = Provider.of<PlayerProvider>(sheetContext, listen: false);
      final player = playerProvider.aniplixPlayer;

      return ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
          child: Container(
            decoration: BoxDecoration(
              color: sheetContext.appColors.sheetBgColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
              border: Border.all(
                color: sheetContext.appColors.borderColorSubtle,
                width: 1.0,
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Material(
              color: Colors.transparent,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Thin drag handle
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: sheetContext.appColors.borderColorSubtle,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Header details card (mini style)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: CachedNetworkImage(
                                imageUrl: formatImgURL(
                                  song.artUri.toString(),
                                  ImageQuality.low,
                                ),
                                fit: BoxFit.cover,
                                placeholder: (context, url) => Container(
                                  color: theme.appColors.surfaceContainerHighest,
                                ),
                                errorWidget: (context, url, error) => Container(
                                  color: theme.appColors.surfaceContainerHighest,
                                  child: AppIcon(AppIcons.musicNote,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  song.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: theme.appColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Builder(
                                  builder: (context) {
                                    final split = ArtistSplitResult.fromString(song.artist);
                                    return Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            split.primaryText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: theme.appColors.onSurface.withValues(
                                                alpha: 0.6,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (split.remainingArtists.isNotEmpty) ...[
                                          const SizedBox(width: 4),
                                          ArtistAvatarStack(
                                            artists: split.remainingArtists,
                                            videoId: song.id,
                                            maxAvatars: 4,
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Interactive Active Song Progress Slider (renders only if current song matches)
                    StreamBuilder<MediaItem?>(
                      stream: player.mediaItem,
                      builder: (context, mediaItemSnap) {
                        final currentItem = mediaItemSnap.data;
                        final isCurrent = currentItem != null && currentItem.id == song.id;

                        if (!isCurrent) return const SizedBox(height: 12);

                        return StreamBuilder<Duration>(
                          stream: player.audioPlayer.positionStream,
                          builder: (context, positionSnap) {
                            final position = positionSnap.data ?? Duration.zero;
                            final duration = player.audioPlayer.duration ?? Duration.zero;

                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                              child: Column(
                                children: [
                                  SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      trackHeight: 3,
                                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                                      activeTrackColor: theme.appColors.primary,
                                      inactiveTrackColor: theme.appColors.onSurface.withValues(alpha: 0.1),
                                      thumbColor: theme.appColors.primary,
                                      valueIndicatorColor: theme.appColors.primary,
                                      trackShape: const RectangularSliderTrackShape(),
                                    ),
                                    child: Slider(
                                      value: position.inMilliseconds.toDouble(),
                                      min: 0.0,
                                      max: duration.inMilliseconds > 0
                                          ? duration.inMilliseconds.toDouble()
                                          : 100.0,
                                      onChanged: (value) {
                                        player.seek(Duration(milliseconds: value.toInt()));
                                      },
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _formatDuration(position),
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: theme.appColors.onSurface.withValues(alpha: 0.5),
                                          ),
                                        ),
                                        Text(
                                          _formatDuration(duration),
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: theme.appColors.onSurface.withValues(alpha: 0.5),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 8),

                    // Quick Action Buttons Row (frosted circles: Like, Play Next, Play/Pause, Download, Share)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          // 1. Favorite Toggle (Fixed reactive state updates)
                          FutureBuilder<bool>(
                            future: MusicDBService.isFavorite(song.id),
                            builder: (context, favSnap) {
                              final isFav = favSnap.data ?? false;
                              bool? localFav;
                              return StatefulBuilder(
                                builder: (context, setTileState) {
                                  localFav ??= isFav;
                                  final currentFav = localFav!;
                                  return _buildQuickAction(
                                    context: context,
                                    icon: currentFav
                                        ? AppIcons.favorite
                                        : AppIcons.favorite,
                                    label: tr.tLike98b8,
                                    iconColor: currentFav ? const Color(0xFFFF2A55) : null,
                                    onTap: () async {
                                      final nextFav = !currentFav;
                                      if (nextFav) {
                                        HeartBurstEmitter.burst(context, showMainHeart: false);
                                      }
                                      await MusicDBService.toggleFavorite(song);
                                      setTileState(() {
                                        localFav = nextFav;
                                      });
                                      if (context.mounted) {
                                        UnifiedNotification.show(
                                          context,
                                          message: !nextFav
                                              ? tr.tRemovedFromFavorites
                                              : tr.tAddedToFavorites,
                                          duration: const Duration(seconds: 1),
                                        );
                                      }
                                    },
                                  );
                                },
                              );
                            },
                          ),
                          // 2. Play Next (Elevated to quick actions for instant 1-tap queueing)
                          _buildQuickAction(
                            context: context,
                            icon: AppIcons.skipNext,
                            label: tr.tPlayNext,
                            onTap: () {
                              Navigator.pop(context);
                              context
                                  .read<PlayerProvider>()
                                  .aniplixPlayer
                                  .addPlayNextItem(song);
                              UnifiedNotification.show(
                                context,
                                message: tr.tAddedToNextIn,
                                duration: const Duration(seconds: 1),
                              );
                            },
                          ),
                          // 3. Play/Pause Toggle
                          StreamBuilder<MediaItem?>(
                            stream: player.mediaItem,
                            builder: (context, mediaItemSnap) {
                              final currentItem = mediaItemSnap.data;
                              final isCurrent = currentItem != null && currentItem.id == song.id;

                              return StreamBuilder<bool>(
                                stream: player.audioPlayer.playingStream,
                                builder: (context, playingSnap) {
                                  final isPlaying = playingSnap.data ?? false;
                                  final icon = isCurrent && isPlaying ? AppIcons.pause : AppIcons.play;
                                  final label = isCurrent && isPlaying ? 'Pause' : 'Play';

                                  return _buildQuickAction(
                                    context: context,
                                    icon: icon,
                                    label: label,
                                    onTap: () {
                                      if (isCurrent) {
                                        if (isPlaying) {
                                          player.pause();
                                        } else {
                                          player.play();
                                        }
                                      } else {
                                        Navigator.pop(context);
                                        player.updateQueue([song], doPlay: true);
                                      }
                                    },
                                  );
                                },
                              );
                            },
                          ),
                          // 3. Download / Delete / Progress Toggle
                          Consumer<DownloaderProvider>(
                            builder: (context, downloader, _) {
                              final isDownloaded = downloader.downloaded.any(
                                (s) => s.id == song.id,
                              );

                              // Check if there is an active task for this song to show real-time progress
                              DownloadProgress? activeDownload;
                              for (final d in downloader.downloads) {
                                if (d.task.song.id == song.id) {
                                  activeDownload = d;
                                  break;
                                }
                              }

                              if (activeDownload != null) {
                                final progress = activeDownload.status.progress; // 0.0 to 1.0
                                final pct = (progress * 100).toInt();
                                final isPaused = activeDownload.status.state == DownloadState.paused;

                                return _buildQuickAction(
                                  context: context,
                                  label: isPaused ? tr.tPaused : '$pct%',
                                  customIcon: Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        value: progress > 0 ? progress : null,
                                        strokeWidth: 2.5,
                                        color: theme.appColors.primary,
                                        backgroundColor: theme.appColors.onSurface.withValues(alpha: 0.1),
                                      ),
                                    ),
                                  ),
                                  onTap: () {
                                    if (isPaused) {
                                      downloader.resumeDownload(activeDownload!.task);
                                    } else {
                                      downloader.pauseDownload(activeDownload!.task);
                                    }
                                  },
                                );
                              }

                              return _buildQuickAction(
                                context: context,
                                icon: isDownloaded
                                    ? AppIcons.delete
                                    : AppIcons.download,
                                label: isDownloaded ? tr.tDelete : tr.tDownload,
                                iconColor: isDownloaded ? context.appColors.icons.accent : null,
                                onTap: isDownloaded
                                    ? () async {
                                        await downloader.deleteDownload(song);
                                        if (context.mounted) {
                                          UnifiedNotification.show(
                                            context,
                                            message: tr.tRemovedFromDownloads(song.title),
                                            duration: const Duration(
                                              seconds: 1,
                                            ),
                                          );
                                        }
                                      }
                                    : () {
                                        downloader.downloadSong(
                                          song,
                                          onMessage: (msg) {
                                            UnifiedNotification.show(
                                              context,
                                              message: msg,
                                              duration: const Duration(
                                                seconds: 1,
                                              ),
                                            );
                                          },
                                        );
                                      },
                              );
                            },
                          ),
                          // 4. Share
                          _buildQuickAction(
                            context: context,
                            icon: AppIcons.share,
                            label: tr.tShare5a95,
                            onTap: () {
                              Navigator.pop(context);
                              final shareUrl =
                                  "https://music.youtube.com/watch?v=${song.id}";
                              Share.share(shareUrl);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Divider(
                      height: 1,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : Colors.black.withValues(alpha: 0.04),
                    ),
                  ),
                  SizedBox(height: 8),

                  // Secondary List Options
                  _buildShadcnTile(
                    context: context,
                    icon: AppIcons.skipNext,
                    title: tr.tPlayNext,
                    onTap: () {
                      Navigator.pop(context);
                      context
                          .read<PlayerProvider>()
                          .aniplixPlayer
                          .addPlayNextItem(song);
                      UnifiedNotification.show(
                        context,
                        message: tr.tAddedToNextIn,
                        duration: const Duration(seconds: 1),
                      );
                    },
                  ),
                  _buildShadcnTile(
                    context: context,
                    icon: AppIcons.playlist,
                    title: tr.tAddToQueue,
                    onTap: () {
                      Navigator.pop(context);
                      context.read<PlayerProvider>().aniplixPlayer.addQueueItem(
                        song,
                      );
                      UnifiedNotification.show(
                        context,
                        message: tr.tAddedToQueue,
                        duration: const Duration(seconds: 1),
                      );
                    },
                  ),
                  _buildShadcnTile(
                    context: context,
                    icon: AppIcons.playlist,
                    title: tr.tAddToPlaylist,
                    onTap: () {
                      Navigator.pop(context);
                      showAddToPlaylistSheet(context, song);
                    },
                  ),
                  _buildShadcnTile(
                    context: context,
                    icon: AppIcons.delete,
                    title: tr.tRemove,
                    subtitle: 'From playlists, history or queue',
                    onTap: () {
                      Navigator.pop(context);
                      showRemoveSongOptionsSheet(context, song);
                    },
                  ),
                  _buildShadcnTile(
                    context: context,
                    icon: AppIcons.repeat,
                    title: 'A-B Repeat Section',
                    trailing: ValueListenableBuilder<bool>(
                      valueListenable: player.isAbLooping,
                      builder: (context, looping, _) {
                        return looping
                            ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: theme.appColors.primary,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text('ACTIVE', style: TextStyle(fontSize: 10, color: theme.appColors.onPrimary, fontWeight: FontWeight.bold)),
                              )
                            : const SizedBox.shrink();
                      },
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _showAbRepeatSheet(context, player);
                    },
                  ),
                  // View Artist
                  if (song.artist != null && song.artist!.isNotEmpty) ...[
                    Builder(
                      builder: (context) {
                        final rawArtist = song.artist ?? '';
                        final isMulti =
                            rawArtist.contains(',') ||
                            rawArtist.contains('&') ||
                            rawArtist.toLowerCase().contains(' feat ') ||
                            rawArtist.toLowerCase().contains(' ft ');
                        return _buildShadcnTile(
                          context: context,
                          icon: AppIcons.person,
                          title: isMulti ? tr.tViewArtists : tr.tViewArtist,
                          onTap: () {
                            Navigator.pop(context);
                            showMultiArtistSheet(context, song);
                          },
                        );
                      },
                    ),
                  ],
                  // View Album
                  if (song.album != null &&
                      song.album!.isNotEmpty &&
                      song.album != 'Unknown') ...[
                    _buildShadcnTile(
                      context: context,
                      icon: AppIcons.album,
                      title: tr.tViewAlbum,
                      subtitle: song.album,
                      onTap: () {
                        Navigator.pop(context);
                        final albumBrowseId =
                            song.extras?['album_id']?.toString().isNotEmpty ==
                                true
                            ? song.extras!['album_id'].toString()
                            : (song.extras?['browseId']
                                          ?.toString()
                                          .isNotEmpty ==
                                      true
                                  ? song.extras!['browseId'].toString()
                                  : song.album!);
                        final albumModel = AlbumModel(
                          name: song.album!,
                          imageURL: song.artUri?.toString() ?? '',
                          source:
                              song.extras?['source']?.toString() ?? 'youtube',
                          sourceId: albumBrowseId,
                          sourceURL: '',
                          artists: song.artist ?? '',
                        );
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AlbumDetailPage(album: albumModel),
                          ),
                        );
                      },
                    ),
                  ],
                  _buildShadcnTile(
                    context: context,
                    icon: AppIcons.copy,
                    title: tr.tCopyInfoToClipboard,
                    onTap: () {
                      Navigator.pop(context);
                      try {
                        Clipboard.setData(
                          ClipboardData(
                            text: "${song.title} by ${song.artist}",
                          ),
                        );
                        UnifiedNotification.show(
                          context,
                          message: tr.tCopiedToClipboard,
                          duration: const Duration(seconds: 1),
                        );
                      } catch (e) {
                        UnifiedNotification.show(
                          context,
                          message: tr.tFailedToCopy54b6('$e'),
                          duration: const Duration(seconds: 4),
                        );
                      }
                    },
                  ),
                  _buildShadcnTile(
                    context: context,
                    icon: AppIcons.subtitles,
                    title: tr.tChangeLyricsProvider,
                    onTap: () {
                      Navigator.pop(context);
                      showLyricsProviderSheet(context);
                    },
                  ),

                  _buildShadcnTile(
                    context: context,
                    icon: AppIcons.info,
                    title: tr.tSongDetails,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SongInfoPage(song: song),
                        ),
                      );
                    },
                  ),
                  _buildShadcnTile(
                    context: context,
                    icon: AppIcons.sync,
                    title: tr.tSmartReplace,
                    onTap: () {
                      Navigator.pop(context);
                      showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (context) => SmartReplaceSheet(track: song),
                      );
                    },
                  ),
                  _buildShadcnTile(
                    context: context,
                    icon: AppIcons.refresh,
                    title: tr.tGetLatestMetadata,
                    onTap: () async {
                      Navigator.pop(context);
                      UnifiedNotification.show(
                        context,
                        message: tr.tRefreshingMetadata,
                        duration: const Duration(milliseconds: 1000),
                      );
                      try {
                        final String source = song.extras?['source'] ?? 'youtube';
                        String newTitle = song.title;
                        String newArtist = song.artist ?? 'Unknown';
                        String newArtUrl = song.artUri?.toString() ?? '';

                        if (source == 'youtube') {
                          final yt = YoutubeExplode();
                          final video = await yt.videos.get(song.id.replaceAll("youtube", ""));
                          newTitle = video.title;
                          newArtist = video.author;
                          newArtUrl = video.thumbnails.highResUrl;
                          yt.close();
                        } else if (source == 'saavn') {
                          final songData = await SaavnAPI().fetchSongDetails(song.id);
                          if (songData != null) {
                            newTitle = songData['title']?.toString() ?? song.title;
                            newArtist = songData['artist']?.toString() ?? song.artist ?? 'Unknown';
                            newArtUrl = songData['image']?.toString() ?? song.artUri?.toString() ?? '';
                          }
                        }

                        // Update DB
                        final dbProvider = context.read<DBProvider>();
                        await dbProvider.updateTrackMetadata(
                          song.id,
                          title: newTitle,
                          artist: newArtist,
                          artURL: newArtUrl,
                        );

                        // Replace in active player queue if playing
                        final playerProvider = context.read<PlayerProvider>();
                        if (playerProvider.hasPlayer) {
                          final updatedItem = song.copyWith(
                            title: newTitle,
                            artist: newArtist,
                            artUri: Uri.parse(newArtUrl),
                          );
                          await playerProvider.aniplixPlayer.replaceTrackInQueue(
                            song.id,
                            updatedItem,
                          );
                        }

                        if (context.mounted) {
                          UnifiedNotification.show(
                            context,
                            message: tr.tMetadataUpdatedFor(newTitle),
                            duration: const Duration(seconds: 4),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          UnifiedNotification.show(
                            context,
                            message: tr.tFailedToUpdateMetadata('$e'),
                            duration: const Duration(seconds: 4),
                          );
                        }
                      }
                    },
                  ),
                  SizedBox(height: 12),
                  // Extra context-specific actions injected by the caller
                  if (extraActions.isNotEmpty) ...[
                    const Divider(height: 1, indent: 20, endIndent: 20),
                    SizedBox(height: 4),
                    ...extraActions,
                    SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    },
  );
}

Widget _buildQuickAction({
  required BuildContext context,
  IconData? icon,
  required String label,
  required VoidCallback onTap,
  Color? iconColor,
  Widget? customIcon,
}) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  return MouseRegion(
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.04)
                : Colors.black.withValues(alpha: 0.04),
            shape: BoxShape.circle,
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.03)
                  : Colors.black.withValues(alpha: 0.03),
              width: 0.8,
            ),
          ),
          child: customIcon ?? AppIcon(
            icon!,
            color:
                iconColor ??
                theme.appColors.onSurface.withValues(alpha: 0.85),
            size: 21,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 58,
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: theme.appColors.onSurface.withValues(alpha: 0.65),
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
    ),
  );
}

Widget _buildShadcnTile({
  required BuildContext context,
  required IconData icon,
  required String title,
  required VoidCallback onTap,
  String? subtitle,
  Widget? trailing,
  Color? iconColor,
}) {
  final theme = Theme.of(context);

  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        child: Row(
          children: [
            AppIcon(
              icon,
              size: 19,
              color: iconColor ?? theme.appColors.onSurface.withValues(alpha: 0.55),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: theme.appColors.onSurface.withValues(alpha: 0.85),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.appColors.onSurface.withValues(alpha: 0.45),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing,
            ],
            const SizedBox(width: 8),
            AppIcon(
              AppIcons.chevronRight,
              size: 16,
              color: theme.appColors.onSurface.withValues(alpha: 0.3),
            ),
          ],
        ),
      ),
    ),
  );
}

void showLyricsProviderSheet(BuildContext context) {
  final lyricsProvider = context.read<MusicLyricsProvider>();

  showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return LyricsProviderSheetWidget(
        currentProvider: lyricsProvider.selectedProvider,
        song: lyricsProvider.currentMediaItem,
        onSelectProvider: (provider) {
          lyricsProvider.changeLyricsProvider(provider);
        },
      );
    },
  );
}

void _showAbRepeatSheet(BuildContext context, AniplixMusicPlayer player) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  showModalBottomSheet(
    sheetAnimationStyle: kAnniSheetAnimationStyle,
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      return Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E24) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.appColors.onSurface.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                AppIcon(AppIcons.repeat, size: 22, color: theme.appColors.primary),
                const SizedBox(width: 8),
                Text(
                  'A-B Repeat Looper',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: theme.appColors.onSurface,
                  ),
                ),
                const Spacer(),
                ValueListenableBuilder<bool>(
                  valueListenable: player.isAbLooping,
                  builder: (context, looping, _) {
                    return looping
                        ? TextButton(
                            onPressed: () {
                              debugPrint('🔘 [ABRepeatUI] Reset button clicked! Clearing loop...');
                              player.clearAbLoop('userReset');
                              Navigator.pop(sheetCtx);
                              UnifiedNotification.show(context, message: 'A-B Loop Cleared', duration: const Duration(seconds: 1));
                            },
                            child: const Text('Reset', style: TextStyle(color: Colors.redAccent)),
                          )
                        : const SizedBox.shrink();
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Set Point A (start) and Point B (end) to continuously loop any part of this song.',
              style: TextStyle(fontSize: 12, color: theme.appColors.onSurface.withValues(alpha: 0.6)),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: player.isAbLooping,
              builder: (context, looping, _) {
                if (!looping) return const SizedBox.shrink();
                final a = player.abPointA.value;
                final b = player.abPointB.value;
                final aStr = a != null ? '${a.inMinutes}:${(a.inSeconds % 60).toString().padLeft(2, '0')}' : '0:00';
                final bStr = b != null ? '${b.inMinutes}:${(b.inSeconds % 60).toString().padLeft(2, '0')}' : '0:00';
                return Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.appColors.primaryAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.appColors.primaryAccent.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.repeat, size: 18, color: Colors.greenAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Looping Active: $aStr ➔ $bStr',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: theme.appColors.onSurface,
                          ),
                        ),
                      ),
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () {
                            debugPrint('🔘 [ABRepeatUI] Banner (X) clicked! Clearing loop...');
                            player.clearAbLoop('bannerClose');
                            UnifiedNotification.show(context, message: 'Loop Cleared', duration: const Duration(seconds: 1));
                          },
                          child: const Icon(Icons.close, size: 16, color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ValueListenableBuilder<Duration?>(
                    valueListenable: player.abPointA,
                    builder: (context, pointA, _) {
                      final str = pointA != null
                          ? '${pointA.inMinutes}:${(pointA.inSeconds % 60).toString().padLeft(2, '0')}'
                          : 'Not set';
                      return OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: BorderSide(color: pointA != null ? theme.appColors.primary : theme.appColors.borderColorSubtle),
                        ),
                        onPressed: () {
                          debugPrint('🔘 [ABRepeatUI] Point A button tapped! audioPlayer.position: ${player.audioPlayer.position}');
                          player.setAbPointA();
                          UnifiedNotification.show(context, message: 'Point A set at ${player.audioPlayer.position.inSeconds}s', duration: const Duration(seconds: 1));
                        },
                        icon: AppIcon(AppIcons.play, size: 16, color: theme.appColors.primary),
                        label: Text('Point A ($str)'),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ValueListenableBuilder<Duration?>(
                    valueListenable: player.abPointB,
                    builder: (context, pointB, _) {
                      final str = pointB != null
                          ? '${pointB.inMinutes}:${(pointB.inSeconds % 60).toString().padLeft(2, '0')}'
                          : 'Not set';
                      return OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: BorderSide(color: pointB != null ? theme.appColors.primary : theme.appColors.borderColorSubtle),
                        ),
                        onPressed: () {
                          debugPrint('🔘 [ABRepeatUI] Point B button tapped! audioPlayer.position: ${player.audioPlayer.position}, Point A: ${player.abPointA.value}');
                          if (player.abPointA.value == null) {
                            UnifiedNotification.show(context, message: 'Please set Point A first', duration: const Duration(seconds: 2));
                            return;
                          }
                          player.setAbPointB();
                          UnifiedNotification.show(context, message: 'A-B Loop Active! Looping section', duration: const Duration(seconds: 2));
                        },
                        icon: AppIcon(AppIcons.repeat, size: 16, color: theme.appColors.primary),
                        label: Text('Point B ($str)'),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

void showRemoveSongOptionsSheet(BuildContext context, MediaItemModel song) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  showModalBottomSheet(
    sheetAnimationStyle: kAnniSheetAnimationStyle,
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (sheetContext) {
      final db = Provider.of<DBProvider>(sheetContext, listen: false);
      final playerProvider = Provider.of<PlayerProvider>(sheetContext, listen: false);
      final player = playerProvider.aniplixPlayer;

      return ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
          child: Container(
            decoration: BoxDecoration(
              color: sheetContext.appColors.sheetBgColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
              border: Border.all(
                color: sheetContext.appColors.borderColorSubtle,
                width: 1.0,
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Material(
              color: Colors.transparent,
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: sheetContext.appColors.borderColorSubtle,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          AppIcon(
                            AppIcons.delete,
                            size: 20,
                            color: Colors.red.shade400,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${tr.tRemove} "${song.title}"',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: sheetContext.appColors.textPrimaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Divider(
                      height: 1,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                    const SizedBox(height: 8),

                    // 1. Remove from Queue (if present in queue)
                    Builder(
                      builder: (ctx) {
                        final currentQueue = player.queue.value;
                        final isInQueue = currentQueue.any((m) => m.id == song.id);
                        if (!isInQueue) return const SizedBox.shrink();

                        return _buildShadcnTile(
                          context: sheetContext,
                          icon: AppIcons.delete,
                          iconColor: Colors.orange.shade400,
                          title: tr.tRemove,
                          subtitle: tr.tQueue,
                          onTap: () async {
                            Navigator.pop(sheetContext);
                            final queue = player.queue.value;
                            final idx = queue.indexWhere((m) => m.id == song.id);
                            if (idx != -1) {
                              await player.removeQueueItemAt(idx);
                              if (context.mounted) {
                                UnifiedNotification.show(
                                  context,
                                  message: tr.tRemovedFromQueue(song.title),
                                  duration: const Duration(seconds: 2),
                                );
                              }
                            }
                          },
                        );
                      },
                    ),

                    // 2. Remove from Recently Played
                    _buildShadcnTile(
                      context: sheetContext,
                      icon: AppIcons.history,
                      iconColor: Colors.amber.shade600,
                      title: tr.tRemove,
                      subtitle: tr.tRecentlyPlayed,
                      onTap: () async {
                        Navigator.pop(sheetContext);
                        await MusicDBService.removeSongFromRecentlyPlayed(song.id);
                        if (context.mounted) {
                          try {
                            context.read<ExploreProvider>().getRecentlyPlayed();
                          } catch (_) {}
                          UnifiedNotification.show(
                            context,
                            message: 'Removed "${song.title}" from ${tr.tRecentlyPlayed}',
                            duration: const Duration(seconds: 2),
                          );
                        }
                      },
                    ),

                    // 3. Playlists containing this song
                    FutureBuilder<List<MediaPlaylist>>(
                      future: db.getListOfPlaylists2(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const SizedBox.shrink();
                        }

                        final userPlaylists = snapshot.data!.where((p) {
                          final name = p.playlistName;
                          if (name == 'recently_played' || name == '_DOWNLOADS') {
                            return false;
                          }
                          return p.mediaItems.any((item) => item.id == song.id);
                        }).toList();

                        if (userPlaylists.isEmpty) {
                          return const SizedBox.shrink();
                        }

                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: userPlaylists.map((playlist) {
                            final isLiked = playlist.playlistName == 'Liked';
                            final displayName = isLiked ? tr.tLikedSongs : playlist.playlistName;

                            return _buildShadcnTile(
                              context: sheetContext,
                              icon: isLiked ? AppIcons.favorite : AppIcons.playlist,
                              iconColor: isLiked ? Colors.red.shade400 : theme.appColors.primary,
                              title: tr.tRemove,
                              subtitle: displayName,
                              onTap: () async {
                                Navigator.pop(sheetContext);
                                if (isLiked) {
                                  await db.setLike(song, isLiked: false);
                                  if (context.mounted) {
                                    UnifiedNotification.show(
                                      context,
                                      message: tr.tRemovedFromFavorites,
                                      duration: const Duration(seconds: 2),
                                    );
                                  }
                                } else {
                                  await db.removeMediaFromPlaylist(
                                    song,
                                    MediaPlaylistDB(playlistName: playlist.playlistName),
                                  );
                                  if (context.mounted) {
                                    UnifiedNotification.show(
                                      context,
                                      message: 'Removed from $displayName',
                                      duration: const Duration(seconds: 2),
                                    );
                                  }
                                }
                              },
                            );
                          }).toList(),
                        );
                      },
                    ),

                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
