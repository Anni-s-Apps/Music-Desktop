import 'package:flutter/material.dart';
import 'package:desktop_music_player/features/music/pages/details/playlist_detail_page.dart';

/// Legacy alias for YoutubePlaylistPage forwarding to the unified [PlaylistDetailPage].
class YoutubePlaylistPage extends StatelessWidget {
  final String imgPath;
  final String title;
  final String subtitle;
  final String type;
  final String id;

  const YoutubePlaylistPage({
    super.key,
    required this.imgPath,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.id,
  });

  @override
  Widget build(BuildContext context) {
    return PlaylistDetailPage(
      id: id,
      title: title,
      subtitle: subtitle,
      imgPath: imgPath,
      type: type,
    );
  }
}
