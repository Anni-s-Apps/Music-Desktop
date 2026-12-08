// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/album_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';

class ArtistModel {
  String name;
  String imageUrl;
  String sourceURL;
  String source;
  String sourceId;
  String? description;
  String? genre;
  String? country;
  String? subscribers;
  List<MediaItemModel> songs;
  List<AlbumModel> albums;
  Map extra;

  ArtistModel({
    required this.name,
    required this.imageUrl,
    required this.source,
    required this.sourceId,
    required this.sourceURL,
    this.description,
    this.genre,
    this.country,
    this.subscribers,
    this.songs = const [],
    this.albums = const [],
    this.extra = const {},
  });

  @override
  String toString() {
    return 'ArtistModel(name: $name, imageUrl: $imageUrl, source: $source, sourceId: $sourceId)';
  }

  MediaPlaylist get playlist {
    return MediaPlaylist(
      playlistName: name,
      description: description ?? '',
      source: source,
      permaURL: sourceURL,
      imgUrl: imageUrl,
      mediaItems: songs,
      artists: name,
      isAlbum: false,
      lastUpdated: DateTime.now(),
    );
  }

  ArtistModel copyWith({
    String? name,
    String? imageUrl,
    String? sourceURL,
    String? source,
    String? sourceId,
    String? description,
    String? genre,
    String? country,
    String? subscribers,
    List<MediaItemModel>? songs,
    List<AlbumModel>? albums,
    Map? extra,
  }) {
    return ArtistModel(
      name: name ?? this.name,
      imageUrl: imageUrl ?? this.imageUrl,
      sourceURL: sourceURL ?? this.sourceURL,
      source: source ?? this.source,
      sourceId: sourceId ?? this.sourceId,
      description: description ?? this.description,
      genre: genre ?? this.genre,
      country: country ?? this.country,
      subscribers: subscribers ?? this.subscribers,
      songs: songs ?? this.songs,
      albums: albums ?? this.albums,
      extra: extra ?? this.extra,
    );
  }
}

List<ArtistModel> saavnMap2Artists(Map<String, dynamic> json) {
  List<ArtistModel> artists = [];
  if (json['Artists'] != null) {
    json['Artists'].forEach((artist) {
      artists.add(ArtistModel(
        name: artist['title'],
        imageUrl: artist['image'],
        source: 'saavn',
        sourceId: artist['artistId'],
        sourceURL: artist['perma_url'],
        genre: artist['genre'],
        country: artist['country'],
        description: artist['subtitle'],
      ));
    });
  }
  return artists;
}

List<ArtistModel> ytmMap2Artists(List items) {
  List<ArtistModel> artists = [];
  for (var artist in items) {
    if (artist is! Map) continue;
    artists.add(ArtistModel(
      name: artist['title']?.toString() ?? '',
      imageUrl: artist['thumbnail']?.toString() ?? '',
      source: 'ytm',
      sourceId: artist['browseId']?.toString() ?? '',
      sourceURL: artist['perma_url']?.toString() ?? '',
      description: artist['subtitle']?.toString() ?? '',
    ));
  }
  return artists;
}
