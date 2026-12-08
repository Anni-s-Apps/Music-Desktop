import 'dart:convert';
import 'dart:developer';
import 'package:http/http.dart' as http;
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';

/// Fetches lyrics from BetterLyrics API provider.
Future<Lyrics?> getBetterLyrics(
  String title, {
  String? artist,
  Duration? duration,
}) async {
  if (title.isEmpty) return null;

  try {
    final queryParams = {
      'q': '$artist $title'.trim(),
      if (duration != null) 'duration': duration.inSeconds.toString(),
    };

    final uri = Uri.https('api.betterlyrics.org', '/v1/search', queryParams);
    final res = await http.get(uri).timeout(const Duration(seconds: 4));

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      List results = [];
      if (data is List) {
        results = data;
      } else if (data is Map<String, dynamic> && data['data'] is List) {
        results = data['data'];
      }

      if (results.isNotEmpty) {
        final item = results.first as Map<String, dynamic>;
        final synced = item['syncedLyrics'] ?? item['lrc'];
        final plain = item['plainLyrics'] ?? item['lyrics'];

        if ((synced != null && synced.toString().isNotEmpty) ||
            (plain != null && plain.toString().isNotEmpty)) {
          log("BetterLyrics Success for $title", name: "BetterLyricsAPI");
          return Lyrics(
            id: item['id']?.toString() ?? title,
            artist: artist ?? item['artist'] ?? '',
            title: title,
            lyricsPlain: plain?.toString() ?? '',
            lyricsSynced: synced?.toString() ?? '',
            provider: LyricsProvider.betterLyrics,
          );
        }
      }
    }
  } catch (e) {
    log("BetterLyrics API error: $e", name: "BetterLyricsAPI");
  }

  return null;
}

Future<List<Lyrics>> searchBetterLyrics(
  String title, {
  String? artistName,
}) async {
  try {
    final queryParams = {
      'q': '$artistName $title'.trim(),
    };
    final uri = Uri.https('api.betterlyrics.org', '/v1/search', queryParams);
    final res = await http.get(uri).timeout(const Duration(seconds: 4));

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      List results = [];
      if (data is List) {
        results = data;
      } else if (data is Map<String, dynamic> && data['data'] is List) {
        results = data['data'];
      }

      return results.map((item) {
        return Lyrics(
          id: item['id']?.toString() ?? title,
          artist: item['artist'] ?? artistName ?? '',
          title: item['title'] ?? title,
          lyricsPlain: item['plainLyrics'] ?? item['lyrics'] ?? '',
          lyricsSynced: item['syncedLyrics'] ?? item['lrc'],
          provider: LyricsProvider.betterLyrics,
        );
      }).toList();
    }
  } catch (e) {
    log("BetterLyrics Search error: $e", name: "BetterLyricsAPI");
  }

  return [];
}
