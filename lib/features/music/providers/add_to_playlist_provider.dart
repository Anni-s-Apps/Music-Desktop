import 'package:flutter/foundation.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/global_conts.dart';

class AddToPlaylistProvider extends ChangeNotifier {
  MediaItemModel _mediaItemModel = mediaItemModelNull;
  MediaItemModel get mediaItemModel => _mediaItemModel;

  void setMediaItemModel(MediaItemModel mediaItemModel) {
    _mediaItemModel = mediaItemModel;
    notifyListeners();
  }
}
