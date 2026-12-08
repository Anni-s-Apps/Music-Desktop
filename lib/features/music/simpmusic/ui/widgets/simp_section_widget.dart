import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/pages/details/artist_detail_page.dart';
import 'package:desktop_music_player/features/music/pages/details/youtube_playlist_page.dart';
import '../../models/simp_models.dart';
import './simp_compact_card.dart';
import './simp_video_card.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
class SimpSectionWidget extends StatelessWidget {
  final SimpHomeItem item;

  const SimpSectionWidget({super.key, required this.item});

  void _onItemTap(BuildContext context, SimpContent content) {
    final videoId = content.videoId;
    final playlistId = content.playlistId;
    final browseId = content.browseId;

    // 1. If it's a song or video track (videoId present), PLAY DIRECTLY!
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

      if (mediaItems.isNotEmpty) {
        player.aniplixPlayer.loadPlaylist(
          MediaPlaylist(
            mediaItems: mediaItems,
            playlistName: item.title,
          ),
          idx: targetIndex >= 0 ? targetIndex : 0,
          doPlay: true,
        );
      } else {
        player.aniplixPlayer.playMediaItem(
          MediaItemModel(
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
          ),
          doPlay: true,
        );
      }
      return;
    }

    // 2. Artist / Channel Page
    if ((browseId != null && (browseId.startsWith("UC") || browseId.startsWith("FEmusic_artist"))) ||
        (playlistId != null && playlistId.startsWith("UC"))) {
      final channelId = (browseId != null && browseId.isNotEmpty) ? browseId : playlistId!;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ArtistDetailPage(
            artist: ArtistModel(
              name: content.title,
              imageUrl: content.primaryImage,
              source: "youtube",
              sourceId: channelId,
              sourceURL: "",
            ),
          ),
        ),
      );
      return;
    }

    // 3. Playlist / Album Page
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
    } else if (browseId != null && browseId.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => YoutubePlaylistPage(
            imgPath: content.primaryImage,
            title: content.title,
            subtitle: content.subtitle,
            type: "album",
            id: browseId,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contents = item.contents;

    if (contents.isEmpty) return const SizedBox.shrink();

    final isVideoSection = contents.any((c) => c.videoId != null && c.videoId!.isNotEmpty);

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.subtitle != null && item.subtitle!.isNotEmpty)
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
          SizedBox(height: 8),
          SizedBox(
            height: isVideoSection ? 165 : 160,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: contents.length,
              itemBuilder: (context, idx) {
                final content = contents[idx];

                if (isVideoSection) {
                  return SimpVideoCard(
                    title: content.title,
                    subtitle: content.subtitle,
                    imageUrl: content.primaryImage,
                    width: 200,
                    onTap: () => _onItemTap(context, content),
                  );
                }

                return SimpCompactCard(
                  title: content.title,
                  subtitle: content.subtitle,
                  imageUrl: content.primaryImage,
                  width: 124,
                  onTap: () => _onItemTap(context, content),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
