import './song_model.dart';

MediaItemModel fromYtSongMap2MediaItem(Map<dynamic, dynamic> songItem) {
  String artists = '';
  List<String> artists0 = List.empty(growable: true);
  List<String> artistsID = List.empty(growable: true);

  try {
    for (var element in (songItem['artists'] as List)) {
      artists0.add(element["name"]);
      artistsID.add(element["id"]);
    }
    artists = artists0.join(',');
  } catch (e) {
    artists = songItem["artist"] ?? 'Unknown';
  }
  final type = songItem["type"]?.toString() ?? songItem["genre"]?.toString() ?? "";
  final isVideo = type.toLowerCase() == 'video';
  return MediaItemModel(
      id: songItem["id"] ?? 'Unknown',
      title: songItem["title"] ?? 'Unknown',
      album: songItem["album"] ?? 'Unknown',
      artist:
          (songItem['artist'] == null || (songItem['artist'] as String).isEmpty)
              ? artists
              : songItem['artist'],
      artUri: Uri.parse(songItem["image"]),
      genre: type.isNotEmpty ? type : (songItem["genre"] ?? 'Unknown'),
      duration: Duration(
        seconds: (songItem["duration"] == "null" ||
                songItem["duration"] == null ||
                songItem["duration"] == "")
            ? 120
            : int.parse(songItem["duration"]),
      ),
      extras: {
        "url": songItem["url"] ?? 'Unknown',
        "source": "youtube",
        "perma_url":
            'https://www.youtube.com/watch?v=${songItem["id"].toString().replaceAll("youtube", '')}',
        "language": songItem["language"] ?? 'Unknown',
        "artistsID": artistsID,
        "type": type,
        "isVideo": isVideo ? "true" : "false",
        "playVideo": isVideo ? "true" : "false",
      });
}

List<MediaItemModel> fromYtSongMapList2MediaItemList(List<dynamic> songList) {
  List<MediaItemModel> mediaList = [];
  mediaList = songList
      .map((e) => fromYtSongMap2MediaItem(e as Map<dynamic, dynamic>))
      .toList();
  return mediaList;
}

MediaItemModel ytmMap2MediaItem(Map song) {
  int durSeconds = 0;
  final durRaw = song["duration"];
  if (durRaw != null) {
    if (durRaw is int) {
      durSeconds = durRaw;
    } else {
      final parsed = int.tryParse(durRaw.toString());
      if (parsed != null) {
        durSeconds = parsed;
      } else {
        // Handle mm:ss or hh:mm:ss strings
        final parts = durRaw.toString().split(':');
        if (parts.length == 2) {
          final m = int.tryParse(parts[0]) ?? 0;
          final s = int.tryParse(parts[1]) ?? 0;
          durSeconds = m * 60 + s;
        } else if (parts.length == 3) {
          final h = int.tryParse(parts[0]) ?? 0;
          final m = int.tryParse(parts[1]) ?? 0;
          final s = int.tryParse(parts[2]) ?? 0;
          durSeconds = h * 3600 + m * 60 + s;
        }
      }
    }
  }

  final type = song["type"]?.toString() ?? "";
  final isVideo = type.toLowerCase() == 'video';
  final albumName = (song["album"] != null && song["album"].toString().isNotEmpty)
      ? song["album"].toString()
      : (song["albumName"]?.toString() ?? "");
  final albumId = song["albumId"]?.toString() ?? song["album_id"]?.toString() ?? "";

  return MediaItemModel(
      id: song["videoId"] ?? song["id"] ?? "",
      title: song["title"] ?? "",
      album: albumName,
      artist: song["artists"]?.toString() ?? song["artist"]?.toString() ?? "",
      artUri: song["thumbnail"] != null ? Uri.tryParse(song["thumbnail"]) : null,
      genre: type,
      duration: Duration(seconds: durSeconds),
      extras: {
        "url": song["perma_url"] ?? "",
        "source": "youtube",
        "perma_url": song["perma_url"] ?? "",
        "subtitle": song["subtitle"] ?? "",
        "artists_map": song["artists_map"],
        "type": type,
        "isVideo": isVideo ? "true" : "false",
        "playVideo": isVideo ? "true" : "false",
        "album_id": albumId,
        "browseId": albumId.isNotEmpty ? albumId : (song["browseId"]?.toString() ?? ""),
      });
}

List<MediaItemModel> ytmMapList2MediaItemList(List songList) {
  List<MediaItemModel> mediaList = [];
  mediaList = songList.map((e) => ytmMap2MediaItem(e)).toList();
  return mediaList;
}
