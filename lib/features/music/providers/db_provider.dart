import 'package:flutter/foundation.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/services/music_cloud_sync.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/global_db.dart';

class DBProvider extends ChangeNotifier {
  Future<void> addNewPlaylistToDB(MediaPlaylistDB mediaPlaylistDB) async {
    List<String> list = await getListOfPlaylists();
    if (!list.contains(mediaPlaylistDB.playlistName)) {
      await MusicDBService.addPlaylist(mediaPlaylistDB);
      notifyListeners();
    }
  }

  Future<void> setLike(MediaItem mediaItem, {isLiked = false}) async {
    final mediaItemDB = MediaItem2MediaItemDB(mediaItem);
    await MusicDBService.addMediaItem(mediaItemDB, "Liked");
    await MusicDBService.likeMediaItem(mediaItemDB, isLiked: isLiked);
    notifyListeners();
    // Auto-sync Liked songs playlist to cloud if user has 3-month+ plan
    MusicCloudSync.uploadPlaylistToCloud("Liked");
  }

  Future<bool> isLiked(MediaItem mediaItem) {
    return MusicDBService.isMediaLiked(MediaItem2MediaItemDB(mediaItem));
  }

  Future<MediaPlaylist> getPlaylistItems(MediaPlaylistDB mediaPlaylistDB) async {
    MediaPlaylist mediaPlaylist = MediaPlaylist(
        mediaItems: const [], playlistName: mediaPlaylistDB.playlistName);
    var dbList = await MusicDBService.getPlaylistItems(mediaPlaylistDB);
    final playlist = await MusicDBService.getPlaylist(mediaPlaylistDB.playlistName);
    final info = await MusicDBService.getPlaylistInfo(mediaPlaylistDB.playlistName);
    if (playlist != null) {
      mediaPlaylist = fromPlaylistDB2MediaPlaylist(mediaPlaylistDB, playlistsInfoDB: info);
      if (dbList != null) {
        List<int> rankList = await MusicDBService.getPlaylistItemsRank(mediaPlaylistDB);
        if (rankList.isNotEmpty) {
          dbList = _reorderByRank(dbList, rankList);
        }
        mediaPlaylist.mediaItems.clear();
        for (var element in dbList) {
          mediaPlaylist.mediaItems.add(MediaItemDB2MediaItem(element));
        }
      }
    }
    return mediaPlaylist;
  }

  List<MediaItemDB> _reorderByRank(List<MediaItemDB> orgMediaList, List<int> rankIndex) {
    if (rankIndex.length == orgMediaList.length) {
      return rankIndex.map((e) => orgMediaList.firstWhere((element) => e == (element.id ?? 0))).toList();
    }
    return orgMediaList;
  }

  Future<List<String>> getListOfPlaylists() async {
    List<String> mediaPlaylists = [];
    final albumList = await MusicDBService.getPlaylists4Library();
    for (var element in albumList) {
      mediaPlaylists.add(element.playlistName);
    }
    return mediaPlaylists;
  }

  Future<List<MediaPlaylist>> getListOfPlaylists2() async {
    List<MediaPlaylist> mediaPlaylists = [];
    final albumList = await MusicDBService.getPlaylists4Library();
    for (var element in albumList) {
      mediaPlaylists.add(element);
    }
    return mediaPlaylists;
  }

  Future<void> reorderPositionOfItemInDB(String playlistName, int oldIdx, int newIdx) async {
    await MusicDBService.reorderItemPositionInPlaylist(
        MediaPlaylistDB(playlistName: playlistName), oldIdx, newIdx);
    notifyListeners();
  }

  Future<void> removePlaylistLocally(MediaPlaylistDB mediaPlaylistDB) async {
    await MusicDBService.removePlaylist(mediaPlaylistDB);
    notifyListeners();
  }

  Future<void> removeMediaFromPlaylist(MediaItem mediaItem, MediaPlaylistDB mediaPlaylistDB) async {
    await MusicDBService.removeMediaItemFromPlaylist(
        MediaItem2MediaItemDB(mediaItem), mediaPlaylistDB);
    notifyListeners();
    // Auto-sync updated playlist to cloud in background if user has access
    MusicCloudSync.uploadPlaylistToCloud(mediaPlaylistDB.playlistName);
  }

  Future<int?> addMediaItemToPlaylist(
      MediaItemModel mediaItemModel, MediaPlaylistDB mediaPlaylistDB) async {
    final result = await MusicDBService.addMediaItem(
        MediaItem2MediaItemDB(mediaItemModel), mediaPlaylistDB.playlistName);
    notifyListeners();
    // Auto-sync updated playlist to cloud in background if user has access
    MusicCloudSync.uploadPlaylistToCloud(mediaPlaylistDB.playlistName);
    return result;
  }

  Future<void> setPlayListItemsRank(MediaPlaylistDB mediaPlaylistDB, List<int> rankList) async {
    await MusicDBService.setPlaylistItemsRank(mediaPlaylistDB, rankList);
    notifyListeners();
  }

  Future<void> renamePlaylist(String oldName, String newName) async {
    await MusicDBService.renamePlaylist(oldName, newName);
    notifyListeners();
  }

  Future<void> updatePlaylistDetails(
    String playlistName, {
    String? newDescription,
    String? newArtURL,
  }) async {
    await MusicDBService.updatePlaylistDetails(
      playlistName,
      newDescription: newDescription,
      newArtURL: newArtURL,
    );
    notifyListeners();
  }

  Future<void> updateTrackMediaId(String oldMediaId, String newMediaId, {String? newArtUrl}) async {
    await MusicDBService.updateTrackMediaId(oldMediaId, newMediaId, newArtUrl: newArtUrl);
    notifyListeners();
  }

  Future<void> updateTrackMetadata(String mediaId, {required String title, required String artist, required String artURL}) async {
    await MusicDBService.updateTrackMetadata(mediaId, title: title, artist: artist, artURL: artURL);
    notifyListeners();
  }

  void refresh() {
    notifyListeners();
  }
}
