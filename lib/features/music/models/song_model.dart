// ignore_for_file: public_member_api_docs, sort_constructors_first, file_names, overridden_fields, non_constant_identifier_names
import 'package:desktop_music_player/features/music/services/global_db.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

class MediaItemModel extends MediaItem {
  @override
  late String id;
  @override
  late String title;
  @override
  String? album;
  @override
  Uri? artUri;
  @override
  String? artist;
  @override
  Map<String, dynamic>? extras;
  @override
  String? genre;
  @override
  Duration? duration;

  MediaItemModel({
    required this.id,
    required this.title,
    this.album,
    this.artUri,
    this.artist,
    this.extras,
    this.genre,
    this.duration,
  }) : super(
            id: id,
            title: title,
            album: album,
            artUri: artUri,
            artist: artist,
            extras: extras,
            genre: genre,
            duration: duration);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'album': album,
      'artUri': artUri?.toString(),
      'artist': artist,
      'extras': extras,
      'genre': genre,
      'durationMs': duration?.inMilliseconds,
    };
  }

  factory MediaItemModel.fromMap(Map<String, dynamic> map) {
    return MediaItemModel(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      album: map['album'] as String?,
      artUri: map['artUri'] != null ? Uri.tryParse(map['artUri'] as String) : null,
      artist: map['artist'] as String?,
      extras: map['extras'] != null ? Map<String, dynamic>.from(map['extras'] as Map) : null,
      genre: map['genre'] as String?,
      duration: map['durationMs'] != null
          ? Duration(milliseconds: (map['durationMs'] as num).toInt())
          : null,
    );
  }

  @override
  bool operator ==(covariant MediaItemModel other) {
    if (identical(this, other)) return true;
    return other.id == id &&
        other.title == title &&
        other.album == album &&
        other.artUri == artUri &&
        other.artist == artist &&
        mapEquals(other.extras, extras) &&
        other.genre == genre;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        title.hashCode ^
        album.hashCode ^
        artUri.hashCode ^
        artist.hashCode ^
        extras.hashCode ^
        genre.hashCode;
  }
}

MediaItemModel mediaItem2MediaItemModel(MediaItem mediaItem) {
  return MediaItemModel(
    id: mediaItem.id,
    title: mediaItem.title,
    album: mediaItem.album,
    artUri: mediaItem.artUri,
    artist: mediaItem.artist,
    extras: mediaItem.extras,
    genre: mediaItem.genre,
    duration: mediaItem.duration,
  );
}

MediaItemDB MediaItem2MediaItemDB(MediaItem mediaItem) {
  final isVideo = mediaItem.extras?["isVideo"] == "true" ||
      mediaItem.extras?["playVideo"] == "true" ||
      mediaItem.extras?["type"] == "video" ||
      mediaItem.genre?.toLowerCase() == "video";
  final resolvedGenre = isVideo ? "video" : (mediaItem.genre ?? "Unknown");

  return MediaItemDB(
      title: mediaItem.title,
      album: mediaItem.album ?? "Unknown",
      artist: mediaItem.artist ?? "Unknown",
      artURL: mediaItem.artUri?.toString() ?? "",
      genre: resolvedGenre,
      mediaID: mediaItem.id,
      duration: mediaItem.duration?.inSeconds,
      streamingURL: mediaItem.extras?["url"] ?? "",
      permaURL: mediaItem.extras?["perma_url"] ?? "",
      language: mediaItem.extras?["language"] ?? "Unknown",
      isLiked: false,
      source: mediaItem.extras?["source"] ?? "youtube");
}

MediaItemModel MediaItemDB2MediaItem(MediaItemDB mediaItemDB) {
  final isVideo = mediaItemDB.genre.toLowerCase() == 'video' ||
      mediaItemDB.permaURL.contains('watch?v=');
  final type = isVideo ? 'video' : mediaItemDB.genre;

  return MediaItemModel(
      id: mediaItemDB.mediaID,
      title: mediaItemDB.title,
      album: mediaItemDB.album,
      artist: mediaItemDB.artist,
      duration: mediaItemDB.duration != null
          ? Duration(seconds: mediaItemDB.duration!)
          : const Duration(seconds: 120),
      artUri: Uri.parse(mediaItemDB.artURL),
      genre: mediaItemDB.genre,
      extras: {
        "url": mediaItemDB.streamingURL,
        "source": mediaItemDB.source ?? "youtube",
        "perma_url": mediaItemDB.permaURL,
        "language": mediaItemDB.language,
        "type": type,
        "isVideo": isVideo ? "true" : "false",
        "playVideo": isVideo ? "true" : "false",
      });
}

extension MediaItemYouTubeX on MediaItem {
  bool get isYouTubeTrack {
    final source = extras?['source']?.toString().toLowerCase() ?? '';
    if (source == 'saavn' || source == 'jiosaavn' || source == 'local') return false;
    if (source == 'youtube' || source == 'ytm') return true;

    final perma = extras?['perma_url']?.toString().toLowerCase() ?? '';
    if (perma.contains('jiosaavn') || perma.contains('saavn')) return false;
    if (perma.contains('youtube') || perma.contains('youtu.be')) return true;

    final idLower = id.toLowerCase();
    if (idLower.startsWith('saavn') || idLower.startsWith('local')) return false;
    if (idLower.contains('youtube') || idLower.startsWith('yt') || id.startsWith('MP')) return true;

    // JioSaavn numeric ID (e.g. "4930284")
    if (RegExp(r'^\d+$').hasMatch(id)) return false;

    final url = extras?['url']?.toString().toLowerCase() ?? '';
    if (url.contains('saavn') || url.contains('jiosaavn')) return false;

    // Standard YouTube 11-char video ID
    final cleanId = id.replaceAll('youtube', '');
    if (cleanId.length == 11 && RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(cleanId)) return true;

    return false;
  }
}
