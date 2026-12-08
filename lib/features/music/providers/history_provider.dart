import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';

class HistoryProvider extends ChangeNotifier {
  MediaPlaylist _mediaPlaylist = const MediaPlaylist(playlistName: "", mediaItems: []);
  StreamSubscription<void>? _watcher;

  HistoryProvider() {
    getRecentlyPlayed();
    _watchRecentlyPlayed();
  }

  MediaPlaylist get mediaPlaylist => _mediaPlaylist;

  Future<void> _watchRecentlyPlayed() async {
    try {
      _watcher = (await MusicDBService.watchRecentlyPlayed()).listen((_) {
        getRecentlyPlayed();
      });
    } catch (_) {}
  }

  void getRecentlyPlayed() async {
    _mediaPlaylist = await MusicDBService.getRecentlyPlayed();
    notifyListeners();
  }

  @override
  void dispose() {
    _watcher?.cancel();
    super.dispose();
  }
}
