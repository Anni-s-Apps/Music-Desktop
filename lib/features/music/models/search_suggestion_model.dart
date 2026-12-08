import 'package:flutter/material.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';

enum SuggestionType {
  text,
  song,
  artist,
}

class SearchSuggestion {
  final SuggestionType type;
  final String query;
  final MediaItemModel? song;
  final ArtistModel? artist;

  const SearchSuggestion.text(this.query)
      : type = SuggestionType.text,
        song = null,
        artist = null;

  const SearchSuggestion.song({
    required this.query,
    required this.song,
  })  : type = SuggestionType.song,
        artist = null;

  const SearchSuggestion.artist({
    required this.query,
    required this.artist,
  })  : type = SuggestionType.artist,
        song = null;

  String get displayTitle {
    switch (type) {
      case SuggestionType.song:
        return song?.title ?? query;
      case SuggestionType.artist:
        return artist?.name ?? query;
      case SuggestionType.text:
        return query;
    }
  }

  String? get displaySubtitle {
    switch (type) {
      case SuggestionType.song:
        if (song?.artist?.isNotEmpty == true) {
          return 'Song • ${song!.artist}';
        }
        if (song?.album?.isNotEmpty == true) {
          return 'Song • ${song!.album}';
        }
        return 'Song';
      case SuggestionType.artist:
        if (artist?.subscribers?.isNotEmpty == true) {
          return artist!.subscribers;
        }
        return 'Artist';
      case SuggestionType.text:
        return null;
    }
  }

  String? get displayImageUrl {
    switch (type) {
      case SuggestionType.song:
        return song?.artUri?.toString();
      case SuggestionType.artist:
        return artist?.imageUrl;
      case SuggestionType.text:
        return null;
    }
  }
}

List<SearchSuggestion> parseSearchSuggestions(List<Map<String, dynamic>> rawList) {
  final List<SearchSuggestion> results = [];

  for (final item in rawList) {
    try {
      final type = item['type']?.toString().toUpperCase();

      // 1. Direct Artist Match
      if (type == 'ARTIST' ||
          (item['endpoint'] is Map &&
              item['endpoint']['browseId']?.toString().startsWith('UC') == true)) {
        final name = item['title']?.toString() ?? item['query']?.toString() ?? '';
        if (name.isEmpty) continue;
        final browseId = item['endpoint']?['browseId']?.toString() ??
            item['browseId']?.toString() ??
            '';
        final thumb = _extractThumbnail(item['thumbnails'] ?? item['thumbnail']);
        final subtitle = item['subtitle']?.toString() ?? 'Artist';
        final artist = ArtistModel(
          name: name,
          imageUrl: thumb,
          source: 'ytm',
          sourceId: browseId,
          sourceURL: browseId.isNotEmpty ? 'https://music.youtube.com/channel/$browseId' : '',
          description: subtitle,
          subscribers: subtitle.contains('subscribers') ? subtitle : null,
        );
        results.add(SearchSuggestion.artist(query: name, artist: artist));
      }
      // 2. Direct Song / Video Match
      else if (type == 'SONG' ||
          type == 'VIDEO' ||
          (item['videoId'] != null && item['videoId'].toString().isNotEmpty)) {
        final title = item['title']?.toString() ?? item['query']?.toString() ?? '';
        if (title.isEmpty) continue;
        final videoId = item['videoId']?.toString() ?? '';
        final thumb = _extractThumbnail(item['thumbnails'] ?? item['thumbnail']);
        final subtitle = item['subtitle']?.toString() ?? '';

        String artistName = '';
        if (item['artists'] is List && (item['artists'] as List).isNotEmpty) {
          artistName = (item['artists'] as List)
              .map((a) => a is Map ? (a['name'] ?? '') : a.toString())
              .where((s) => s.isNotEmpty)
              .join(', ');
        } else if (item['artists'] is String) {
          artistName = item['artists'];
        }
        if (artistName.isEmpty && subtitle.isNotEmpty) {
          final parts = subtitle.split('•').map((s) => s.trim()).toList();
          if (parts.length >= 2) {
            artistName = parts[1];
          } else {
            artistName = subtitle;
          }
        }

        final song = MediaItemModel(
          id: videoId.isNotEmpty ? videoId : UniqueKey().toString(),
          title: title,
          album: subtitle,
          artist: artistName,
          artUri: thumb.isNotEmpty ? Uri.tryParse(thumb) : null,
          genre: type ?? 'Song',
          duration: const Duration(seconds: 180),
          extras: {
            "url": "https://www.youtube.com/watch?v=$videoId",
            "source": "youtube",
            "perma_url": "https://www.youtube.com/watch?v=$videoId",
            "subtitle": subtitle,
            "type": type?.toLowerCase() ?? 'song',
          },
        );
        results.add(SearchSuggestion.song(query: title, song: song));
      }
      // 3. Query Text Suggestion
      else {
        final query = item['query']?.toString() ?? item['title']?.toString() ?? '';
        if (query.trim().isNotEmpty) {
          results.add(SearchSuggestion.text(query.trim()));
        }
      }
    } catch (_) {
      final query = item['query']?.toString() ?? item['title']?.toString() ?? '';
      if (query.trim().isNotEmpty) {
        results.add(SearchSuggestion.text(query.trim()));
      }
    }
  }

  return results;
}

String _extractThumbnail(dynamic raw) {
  if (raw == null) return '';
  String url = '';
  if (raw is String) {
    url = raw;
  } else if (raw is List && raw.isNotEmpty) {
    final last = raw.last;
    if (last is Map && last['url'] != null) {
      url = last['url'].toString();
    } else if (last is String) {
      url = last;
    } else {
      final first = raw.first;
      if (first is Map && first['url'] != null) {
        url = first['url'].toString();
      } else if (first is String) {
        url = first;
      }
    }
  } else if (raw is Map && raw['url'] != null) {
    url = raw['url'].toString();
  }
  if (url.startsWith('//')) {
    url = 'https:$url';
  }
  return url;
}
