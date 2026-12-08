import 'dart:convert';
import 'dart:developer';
import 'package:http/http.dart' as http;
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';

/// Fetches lyrics from SimpMusic API endpoints.
Future<Lyrics?> getSimpMusicLyrics(
  String videoId, {
  String? title,
  String? artist,
}) async {
  if (videoId.isEmpty) return null;

  final endpoints = [
    'https://api.simpmusic.org/lyrics/$videoId',
    'https://chart.simpmusic.org/api/lyrics/$videoId',
  ];

  for (final endpoint in endpoints) {
    try {
      final res = await http.get(Uri.parse(endpoint)).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map<String, dynamic>) {
          final synced = data['syncedLyrics'] ?? data['lyricsSynced'] ?? data['lrc'] ?? data['synced'];
          final plain = data['plainLyrics'] ?? data['lyricsPlain'] ?? data['text'] ?? data['plain'];

          if ((synced != null && synced.toString().isNotEmpty) ||
              (plain != null && plain.toString().isNotEmpty)) {
            log("SimpMusic Lyrics Success for $videoId", name: "SimpMusicAPI");
            return Lyrics(
              id: videoId,
              artist: artist ?? data['artist'] ?? '',
              title: title ?? data['title'] ?? '',
              lyricsPlain: plain?.toString() ?? '',
              lyricsSynced: synced?.toString() ?? '',
              provider: LyricsProvider.simpmusic,
              mediaID: videoId,
            );
          }
        }
      }
    } catch (e) {
      log("SimpMusic API endpoint ($endpoint) error: $e", name: "SimpMusicAPI");
    }
  }

  return null;
}
