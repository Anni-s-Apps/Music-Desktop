// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';

class AlbumModel {
  String name;
  String imageURL;
  String source;
  String sourceId;
  String artists;
  String? year;
  String? genre;
  String? country;
  String sourceURL;
  String? description;
  String? language;
  Map extra = {};
  List<MediaItemModel> songs = [];

  AlbumModel({
    required this.name,
    required this.imageURL,
    required this.source,
    required this.sourceId,
    required this.artists,
    this.year,
    required this.sourceURL,
    this.genre,
    this.country,
    this.description,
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
      isAlbum: true,
      lastUpdated: DateTime.now(),
    );
  }

  @override
  String toString() {
    return 'AlbumModel(name: $name, imageURL: $imageURL, source: $source, sourceId: $sourceId, artists: $artists, year: $year, sourceURL: $sourceURL)';
  }

  AlbumModel copyWith({
    String? name,
    String? imageURL,
    String? source,
    String? sourceId,
    String? artists,
    String? year,
    String? genre,
    String? country,
    String? sourceURL,
    String? description,
    String? language,
    List<MediaItemModel>? songs,
    Map? extra,
  }) {
    return AlbumModel(
      name: name ?? this.name,
      imageURL: imageURL ?? this.imageURL,
      source: source ?? this.source,
      sourceId: sourceId ?? this.sourceId,
      artists: artists ?? this.artists,
      year: year ?? this.year,
      genre: genre ?? this.genre,
      country: country ?? this.country,
      sourceURL: sourceURL ?? this.sourceURL,
      description: description ?? this.description,
      language: language ?? this.language,
      songs: songs ?? this.songs,
      extra: extra ?? this.extra,
    );
  }
}

List<AlbumModel> saavnMap2Albums(Map<String, dynamic> json) {
  List<AlbumModel> albums = [];
  if (json['Albums'] != null && json['Albums'] is List) {
    for (final album in (json['Albums'] as List)) {
      if (album is! Map) continue;
      final img = album['image'] ?? album['thumbnail'] ?? '';
      albums.add(AlbumModel(
          name: album['title']?.toString() ?? '',
          imageURL: img.toString(),
          source: 'saavn',
          sourceId: album['id']?.toString() ?? album['browseId']?.toString() ?? '',
          artists: (album['artist']?.toString() ??
                  album['artists']?.toString() ??
                  album['album_artist']?.toString()) ??
              '',
          year: album['year']?.toString(),
          sourceURL: album['perma_url']?.toString() ?? '',
          genre: album['genre']?.toString(),
          country: album['country']?.toString(),
          description: album['subtitle']?.toString(),
          extra: {'token': album['token']?.toString() ?? ''}));
    }
  }
  return albums;
}

List<AlbumModel> ytmMap2Albums(List items) {
  List<AlbumModel> albums = [];
  for (var item in items) {
    if (item is! Map) continue;
    try {
      albums.add(AlbumModel(
        name: item['title']?.toString() ?? '',
        imageURL: item['thumbnail']?.toString() ?? item['image']?.toString() ?? '',
        source: 'youtube',
        sourceId: item['browseId']?.toString() ?? '',
        artists: item['artists']?.toString() ?? '',
        sourceURL: item['perma_url']?.toString() ?? '',
        description: item['subtitle']?.toString(),
      ));
    } catch (e) { /* ignored */ }
  }
  return albums;
}
