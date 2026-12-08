import './song_model.dart';

MediaItemModel fromYtVidSongMap2MediaItem(Map<dynamic, dynamic> songItem) {
  final rawId = (songItem["id"] ?? 'Unknown').toString();
  final cleanVid = rawId.replaceAll("youtube", '');
  final rawDuration = songItem["duration"];
  int durationSec = 120;
  if (rawDuration is int) {
    durationSec = rawDuration;
  } else if (rawDuration is num) {
    durationSec = rawDuration.toInt();
  } else if (rawDuration != null && rawDuration != "null") {
    durationSec = int.tryParse(rawDuration.toString()) ?? 120;
  }

  return MediaItemModel(
      id: rawId,
      title: (songItem["title"] ?? 'Unknown').toString(),
      album: (songItem["album"] ?? 'Unknown').toString(),
      artist: (songItem["artist"] ?? 'Unknown').toString(),
      artUri: Uri.tryParse(
          songItem["image"]?.toString() ?? "https://img.youtube.com/vi/$cleanVid/hqdefault.jpg") ??
          Uri.parse("https://img.youtube.com/vi/$cleanVid/hqdefault.jpg"),
      genre: 'video',
      duration: Duration(seconds: durationSec),
      extras: {
        "url": (songItem["url"] ?? 'Unknown').toString(),
        "source": "youtube",
        "perma_url": songItem["perma_url"]?.toString(),
        "language": (songItem["language"] ?? 'Unknown').toString(),
        "artistsID": songItem["album_id"]?.toString(),
        "isVideo": "true",
        "playVideo": "true",
      });
}

List<MediaItemModel> fromYtVidSongMapList2MediaItemList(
    List<dynamic> songList) {
  List<MediaItemModel> mediaList = [];
  mediaList = songList
      .map((e) => fromYtVidSongMap2MediaItem(e as Map<dynamic, dynamic>))
      .toList();
  return mediaList;
}
