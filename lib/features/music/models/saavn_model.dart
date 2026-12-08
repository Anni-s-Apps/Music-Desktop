// ignore_for_file: file_names
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';

MediaItemModel fromSaavnSongMap2MediaItem(Map<dynamic, dynamic> songItem) {
  return MediaItemModel(
      id: songItem["id"] ?? 'Unknown',
      title: songItem["title"] ?? 'Unknown',
      album: songItem["album"] ?? 'Unknown',
      artist: songItem["artist"] ?? 'Unknown',
      artUri: Uri.parse(songItem["image"]),
      genre: songItem["genre"] ?? 'Unknown',
      duration: Duration(
        seconds: (songItem["duration"] == "null" ||
                songItem["duration"] == null ||
                songItem["duration"] == "")
            ? 120
            : int.parse(songItem["duration"]),
      ),
      extras: {
        "url": songItem["url"] ?? 'Unknown',
        "source": "saavn",
        "perma_url": songItem["perma_url"] ?? 'Unknown',
        "language": songItem["language"] ?? 'Unknown',
      });
}

List<MediaItemModel> fromSaavnSongMapList2MediaItemList(List<dynamic> songList) {
  List<MediaItemModel> mediaList = [];
  mediaList = songList
      .map((e) => fromSaavnSongMap2MediaItem(e as Map<dynamic, dynamic>))
      .toList();
  return mediaList;
}

Future<String?> getJsQualityURL(String url, {bool isStreaming = true}) async {
  String ops =
      isStreaming ? MusicStrConsts.strmQuality : MusicStrConsts.downQuality;
  String? kUrl;
  await MusicDBService.getSettingStr(ops).then((value) {
    final normalized = value?.trim().toLowerCase();
    if (normalized == "96 kbps" || normalized == "low") {
      kUrl = url.replaceAll('_160', '_96').replaceAll('_320', '_96');
    } else if (normalized == "160 kbps" || normalized == "medium") {
      kUrl = url.replaceAll('_96', '_160').replaceAll('_320', '_160');
    } else if (normalized == "320 kbps" || normalized == "high" || normalized == "very_high") {
      kUrl = url.replaceAll('_96', '_320').replaceAll('_160', '_320');
    } else {
      // Default to 160 kbps if unrecognized or empty
      kUrl = url.replaceAll('_96', '_160').replaceAll('_320', '_160');
    }
  });
  return kUrl;
}
