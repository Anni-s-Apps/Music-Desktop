// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';

class PlaylistOnlModel {
  final String source;
  final String sourceId;
  final String name;
  final String imageURL;
  final String artists;
  final String sourceURL;
  final String? year;
  final String? description;
  final String? language;
  final Map extra;
  final List<MediaItemModel> songs;

  PlaylistOnlModel({
    required this.source,
    required this.sourceId,
    required this.name,
    required this.imageURL,
    required this.artists,
    required this.sourceURL,
    this.description,
    this.year,
    this.language,
    this.extra = const {},
    this.songs = const [],
  });

  MediaPlaylist get playlist {
    return MediaPlaylist(
      playlistName: name,
      source: source,
      permaURL: sourceURL,
      imgUrl: imageURL,
      mediaItems: songs,
      artists: artists,
      description: description,
      isAlbum: false,
      lastUpdated: DateTime.now(),
    );
  }

  PlaylistOnlModel copyWith({
    String? source,
    String? sourceId,
    String? name,
    String? imageURL,
    String? artists,
    String? sourceURL,
    String? year,
    String? description,
    String? language,
    Map? extra,
    List<MediaItemModel>? songs,
  }) {
    return PlaylistOnlModel(
      source: source ?? this.source,
      sourceId: sourceId ?? this.sourceId,
      name: name ?? this.name,
      imageURL: imageURL ?? this.imageURL,
      artists: artists ?? this.artists,
      sourceURL: sourceURL ?? this.sourceURL,
      year: year ?? this.year,
      description: description ?? this.description,
      language: language ?? this.language,
      extra: extra ?? this.extra,
      songs: songs ?? this.songs,
    );
  }

  @override
  String toString() {
    return 'PlaylistOnlModel(name: $name, imageURL: $imageURL, artists: $artists, sourceURL: $sourceURL)';
  }
}

List<PlaylistOnlModel> saavnMap2Playlists(Map<String, dynamic> json) {
  List<PlaylistOnlModel> playlists = [];
  if (json['Playlists'] != null && json['Playlists'] is List) {
    for (final playlist in (json['Playlists'] as List)) {
      if (playlist is! Map) continue;
      final img = playlist['image'] ?? playlist['thumbnail'] ?? '';
      playlists.add(PlaylistOnlModel(
        name: playlist['title']?.toString() ?? '',
        imageURL: img.toString(),
        sourceURL: playlist['perma_url']?.toString() ?? '',
        description: playlist['subtitle']?.toString() ?? '',
        artists: playlist['artist']?.toString() ?? playlist['artists']?.toString() ?? 'Various Artists',
        source: 'saavn',
        sourceId: playlist['id']?.toString() ?? playlist['playlistId']?.toString() ?? '',
        year: playlist['year']?.toString(),
        language: playlist['language']?.toString(),
      ));
    }
  }
  return playlists;
}

List<PlaylistOnlModel> ytmMap2Playlists(List items) {
  List<PlaylistOnlModel> playlists = [];
  for (var playlist in items) {
    if (playlist is! Map) continue;
    playlists.add(PlaylistOnlModel(
      source: "youtube",
      sourceId: playlist['playlistId']?.toString() ?? playlist['id']?.toString() ?? '',
      name: playlist['title']?.toString() ?? '',
      imageURL: playlist['thumbnail']?.toString() ?? playlist['image']?.toString() ?? '',
      sourceURL: playlist['perma_url']?.toString() ?? '',
      artists: playlist['subtitle']?.toString() ?? playlist['artists']?.toString() ?? '',
    ));
  }
  return playlists;
}

List<PlaylistOnlModel> ytvMap2Playlists(Map<String, dynamic> json) {
  List<PlaylistOnlModel> playlists = [];
  if (json['playlists'] != null) {
    json['playlists'].forEach((playlist) {
      playlists.add(PlaylistOnlModel(
        source: "youtube",
        sourceId: playlist['id'],
        name: playlist['title'],
        imageURL: playlist['image'],
        artists: "Unknown",
        sourceURL: 'https://www.youtube.com/playlist?list=${playlist['id']}',
      ));
    });
  }
  return playlists;
}
