import 'dart:developer';

Map<String, dynamic> isSpotifyUrl(String url) {
  Uri uri;
  try {
    uri = Uri.parse(url);
  } on FormatException catch (_) {
    return {'isSpotify': false, 'type': ''};
  }
  if (uri.host != 'open.spotify.com') {
    return {'isSpotify': false, 'type': ''};
  }
  final pathParts = uri.pathSegments;
  if (pathParts.length < 2) {
    return {'isSpotify': false, 'type': ''};
  }
  final type = pathParts[0];
  return {
    'isSpotify': true,
    'type': type == 'track'
        ? 'track'
        : (type == 'playlist')
            ? 'playlist'
            : 'album'
  };
}

bool isYoutubeLink(String link) {
  return link.contains("youtube.com") || link.contains("youtu.be");
}

String? extractVideoId(String url) {
  try {
    Uri uri = Uri.parse(url);
    if (uri.host == 'youtube.com') return uri.queryParameters['v'];
    if (uri.host == 'youtu.be') return uri.pathSegments.first;
    if (uri.host == 'www.youtube.com' && uri.pathSegments.contains('watch')) {
      return uri.queryParameters['v'];
    }
  } catch (e) {
    log(e.toString());
  }
  return null;
}

String? extractYTMusicId(String url) {
  try {
    Uri uri = Uri.parse(url);
    if (uri.host == 'music.youtube.com') return uri.queryParameters['v'];
  } catch (e) {
    log(e.toString());
  }
  return null;
}

String? extractSpotifyPlaylistId(String url) {
  try {
    Uri uri = Uri.parse(url);
    if (uri.host == 'open.spotify.com') {
      final pathParts = uri.pathSegments;
      if (pathParts.length < 2) return null;
      if (pathParts[0] == 'playlist') return pathParts[1];
    }
  } catch (e) {
    log(e.toString());
  }
  return null;
}

String? extractSpotifyAlbumId(String url) {
  try {
    Uri uri = Uri.parse(url);
    if (uri.host == 'open.spotify.com') {
      final pathParts = uri.pathSegments;
      if (pathParts.length < 2) return null;
      if (pathParts[0] == 'album') return pathParts[1];
    }
  } catch (e) {
    log(e.toString());
  }
  return null;
}

String? extractSpotifyTrackId(String url) {
  try {
    Uri uri = Uri.parse(url);
    if (uri.host == 'open.spotify.com') {
      final pathParts = uri.pathSegments;
      if (pathParts.length < 2) return null;
      if (pathParts[0] == 'track') return pathParts[1];
    }
  } catch (e) {
    log(e.toString(), name: 'extractSpotifyTrackId');
  }
  return null;
}

bool isUrl(String url) {
  try {
    Uri.parse(url);
    return true;
  } catch (e) {
    return false;
  }
}

enum UrlType {
  youtubeVideo,
  youtubePlaylist,
  spotifyTrack,
  spotifyPlaylist,
  spotifyAlbum,
  other
}

UrlType getUrlType(String url) {
  if (isUrl(url)) {
    if (isYoutubeLink(url)) {
      return url.contains("playlist")
          ? UrlType.youtubePlaylist
          : UrlType.youtubeVideo;
    } else {
      final spotifyUrl = isSpotifyUrl(url);
      if (spotifyUrl['isSpotify']) {
        if (spotifyUrl['type'] == 'playlist') return UrlType.spotifyPlaylist;
        if (spotifyUrl['type'] == 'track') return UrlType.spotifyTrack;
        if (spotifyUrl['type'] == 'album') return UrlType.spotifyAlbum;
      }
    }
  }
  return UrlType.other;
}
