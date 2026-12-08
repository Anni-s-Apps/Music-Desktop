import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/pages/details/youtube_playlist_page.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_options_sheet.dart';
import '../../models/simp_models.dart';

class SimpQuickPicksWidget extends StatelessWidget {
  final SimpHomeItem item;

  const SimpQuickPicksWidget({super.key, required this.item});

  void _onOptionsTap(BuildContext context, SimpContent content) {
    final videoId = content.videoId;
    if (videoId == null || videoId.isEmpty) return;
    final song = MediaItemModel(
      id: 'youtube$videoId',
      title: content.title,
      artist: content.subtitle,
      album: content.title,
      artUri: Uri.parse(content.primaryImage),
      extras: {
        'url': '',
        'perma_url': 'https://music.youtube.com/watch?v=$videoId',
        'source': 'youtube',
        'isVideo': 'true',
        'playVideo': 'true',
      },
    );
    showDefaultOptionsSheet(context, song);
  }

  void _onItemTap(BuildContext context, SimpContent content) {
    final videoId = content.videoId;
    if (videoId != null && videoId.isNotEmpty) {
      final mediaItems = item.contents
          .where((c) => c.videoId != null && c.videoId!.isNotEmpty)
          .map((c) => MediaItemModel(
                id: 'youtube${c.videoId}',
                title: c.title,
                artist: c.subtitle,
                album: c.title,
                artUri: Uri.parse(c.primaryImage),
                extras: {
                  'url': '',
                  'perma_url': 'https://music.youtube.com/watch?v=${c.videoId}',
                  'source': 'youtube',
                  'isVideo': 'true',
                  'playVideo': 'true',
                },
              ))
          .toList();

      final targetIndex = mediaItems.indexWhere((m) => m.id == 'youtube$videoId');
      final player = context.read<PlayerProvider>();

      player.aniplixPlayer.loadPlaylist(
        MediaPlaylist(
          mediaItems: mediaItems,
          playlistName: item.title,
        ),
        idx: targetIndex >= 0 ? targetIndex : 0,
        doPlay: true,
      );
      return;
    }

    final playlistId = content.playlistId ?? content.browseId;
    if (playlistId != null && playlistId.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => YoutubePlaylistPage(
            imgPath: content.primaryImage,
            title: content.title,
            subtitle: content.subtitle,
            type: "playlist",
            id: playlistId,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contents = item.contents;
    final columnCount = (contents.length / 3).ceil();

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.subtitle != null)
                  Text(
                    item.subtitle!.toUpperCase(),
                    style: TextStyle(
                      color: theme.appColors.onSurface.withValues(alpha: 0.4),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                Text(
                  item.title,
                  style: TextStyle(
                    color: theme.appColors.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10),
          SizedBox(
            height: 175,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: columnCount,
              itemBuilder: (context, idx) {
                final startIndex = idx * 3;
                final endIndex = (startIndex + 3 < contents.length) ? startIndex + 3 : contents.length;
                final columnItems = contents.sublist(startIndex, endIndex);

                return Container(
                  width: 260,
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: columnItems.map((content) {
                      final img = content.primaryImage;
                      final hasVideo = content.videoId != null && content.videoId!.isNotEmpty;
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _onItemTap(context, content),
                          onLongPress: hasVideo ? () => _onOptionsTap(context, content) : null,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color: theme.appColors.onSurface.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: img.isNotEmpty
                                          ? CachedNetworkImage(
                                              imageUrl: img,
                                              width: 42,
                                              height: 42,
                                              fit: BoxFit.cover,
                                              errorWidget: (context, url, error) => Container(
                                                width: 42,
                                                height: 42,
                                                color: Theme.of(context).brightness == Brightness.dark
                                                    ? Colors.white.withValues(alpha: 0.05)
                                                    : Colors.black.withValues(alpha: 0.05),
                                                child: AppIcon(AppIcons.musicNote, color: context.appColors.icons.secondary, size: 20),
                                              ),
                                            )
                                          : Container(
                                              width: 42,
                                              height: 42,
                                              color: Theme.of(context).brightness == Brightness.dark
                                                  ? Colors.white.withValues(alpha: 0.05)
                                                  : Colors.black.withValues(alpha: 0.05),
                                              child: AppIcon(AppIcons.musicNote, color: context.appColors.icons.secondary, size: 20),
                                            ),
                                    ),
                                  ],
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        content.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: theme.appColors.onSurface,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        content.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: theme.appColors.onSurface.withValues(alpha: 0.5),
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (hasVideo)
                                  IconButton(
                                    icon: AppIcon(
                                      AppIcons.moreVert,
                                      size: 16,
                                      color: theme.appColors.onSurface.withValues(alpha: 0.45),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                    onPressed: () => _onOptionsTap(context, content),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
