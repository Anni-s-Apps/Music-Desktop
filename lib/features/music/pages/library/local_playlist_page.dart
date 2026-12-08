import 'package:flutter/material.dart';
import 'package:desktop_music_player/features/music/pages/details/playlist_detail_page.dart';

/// Legacy alias for LocalPlaylistDetailPage forwarding to the unified [PlaylistDetailPage].
class LocalPlaylistDetailPage extends StatelessWidget {
  final String playlistName;

  const LocalPlaylistDetailPage({
    super.key,
    required this.playlistName,
  });

  @override
  Widget build(BuildContext context) {
    return PlaylistDetailPage(
      playlistName: playlistName,
      type: 'local',
    );
  }
}
