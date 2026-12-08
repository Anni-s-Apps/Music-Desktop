import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';

class MusicFullscreenVideoPlayer {
  static Future<void> open(BuildContext context, MediaItemModel song) async {
    UnifiedNotification.show(
      context,
      message: 'Fullscreen video player is unavailable on desktop',
    );
  }
}
