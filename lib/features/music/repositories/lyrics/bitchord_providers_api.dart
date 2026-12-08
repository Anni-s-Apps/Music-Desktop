import 'dart:convert';
import 'dart:developer';
import 'package:http/http.dart' as http;
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:desktop_music_player/features/music/repositories/lyrics/genius_lyrics_parser.dart';

const Duration _providerTimeout = Duration(seconds: 10);

/// Fetch lyrics from LRC.RED (Apple Music recording-level timings)
Future<Lyrics?> getLrcRedLyrics(String title, String artist, {Duration? duration}) async {
  try {
    final Uri uri = Uri.parse('https://lyrics-api.boidu.dev/getLyrics')
        .replace(queryParameters: {'title': title, 'artist': artist});
    final response = await http.get(uri).timeout(_providerTimeout);
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      final synced = json['ttml'] ?? json['syncedLyrics'] ?? json['lrc'];
      final plain = json['plainLyrics'] ?? json['text'] ?? '';
      if ((synced != null && synced.toString().isNotEmpty) || plain.isNotEmpty) {
        return Lyrics(
          id: 'lrc_red_${artist}_$title',
          artist: artist,
          title: title,
          lyricsPlain: plain,
          lyricsSynced: synced?.toString(),
          provider: LyricsProvider.lrcRed,
        );
      }
    }
  } catch (e) {
    log("LRC.RED fetch error: $e", name: "LrcRedApi");
  }

  // Fallback endpoint for LRC.RED synced lyrics
  try {
    final Uri uri = Uri.parse('https://lrclib.net/api/get')
        .replace(queryParameters: {'track_name': title, 'artist_name': artist});
    final response = await http.get(uri).timeout(_providerTimeout);
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      final synced = json['syncedLyrics'] ?? json['plainLyrics'];
      final plain = json['plainLyrics'] ?? '';
      if (synced != null && synced.toString().isNotEmpty) {
        return Lyrics(
          id: 'lrc_red_${artist}_$title',
          artist: artist,
          title: title,
          lyricsPlain: plain,
          lyricsSynced: synced.toString(),
          provider: LyricsProvider.lrcRed,
        );
      }
    }
  } catch (e) {
    log("LRC.RED fallback fetch error: $e", name: "LrcRedApi");
  }

  return null;
}

/// Fetch lyrics from BiniLyrics
Future<Lyrics?> getBiniLyrics(String title, String artist) async {
  try {
    final Uri uri = Uri.parse('https://lyrics-api.binimum.org/search')
        .replace(queryParameters: {'q': '$artist $title'});
    final response = await http.get(uri).timeout(_providerTimeout);
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      if (json is List && json.isNotEmpty) {
        final item = json.first;
        return Lyrics(
          id: item['id']?.toString() ?? 'bini_${artist}_$title',
          artist: artist,
          title: title,
          lyricsPlain: item['plainLyrics'] ?? item['text'] ?? '',
          lyricsSynced: item['syncedLyrics'] ?? item['lrc'],
          provider: LyricsProvider.biniLyrics,
        );
      }
    }
  } catch (e) {
    log("BiniLyrics fetch error: $e", name: "BiniLyricsApi");
  }
  return null;
}

/// Fetch lyrics from PaxSenix API
Future<Lyrics?> getPaxSenixLyrics(String title, String artist) async {
  try {
    final Uri uri = Uri.parse('https://api.paxsenix.org/lyrics/search')
        .replace(queryParameters: {'title': title, 'artist': artist});
    final response = await http.get(uri).timeout(_providerTimeout);
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      if (json['lyrics'] != null) {
        final item = json['lyrics'];
        return Lyrics(
          id: 'paxsenix_${artist}_$title',
          artist: artist,
          title: title,
          lyricsPlain: item['plain'] ?? '',
          lyricsSynced: item['synced'] ?? item['lrc'],
          provider: LyricsProvider.paxSenix,
        );
      }
    }
  } catch (e) {
    log("PaxSenix fetch error: $e", name: "PaxSenixApi");
  }
  return null;
}

/// Fetch lyrics from Musixmatch
Future<Lyrics?> getMusixmatchLyrics(String title, String artist) async {
  try {
    final Uri uri = Uri.parse('https://apic.musixmatch.com/ws/1.1/macro.community.lyrics.get')
        .replace(queryParameters: {
      'format': 'json',
      'q_track': title,
      'q_artist': artist,
      'app_id': 'community-app-v1.0',
    });
    final response = await http.get(uri).timeout(_providerTimeout);
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      final body = json['message']?['body']?['macro_calls']?['track.subtitles.get']?['message']?['body'];
      if (body != null && body['subtitle_list'] is List && (body['subtitle_list'] as List).isNotEmpty) {
        final sub = (body['subtitle_list'] as List).first['subtitle'];
        return Lyrics(
          id: 'musixmatch_${artist}_$title',
          artist: artist,
          title: title,
          lyricsPlain: sub['subtitle_body'] ?? '',
          lyricsSynced: sub['subtitle_body'] ?? '',
          provider: LyricsProvider.musixmatch,
        );
      }
    }
  } catch (e) {
    log("Musixmatch fetch error: $e", name: "MusixmatchApi");
  }
  return null;
}

/// Fetch lyrics from KuGou
Future<Lyrics?> getKuGouLyrics(String title, String artist) async {
  try {
    final Uri uri = Uri.parse('https://lyrics.kugou.com/search')
        .replace(queryParameters: {'keyword': '$artist - $title', 'ver': '1'});
    final response = await http.get(uri).timeout(_providerTimeout);
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      final candidates = json['candidates'];
      if (candidates is List && candidates.isNotEmpty) {
        final candidate = candidates.first;
        final String id = candidate['id'].toString();
        final String accesskey = candidate['accesskey'].toString();

        final downloadUri = Uri.parse('https://lyrics.kugou.com/download')
            .replace(queryParameters: {'ver': '1', 'client': 'pc', 'id': id, 'accesskey': accesskey, 'fmt': 'lrc'});
        final dlResponse = await http.get(downloadUri).timeout(_providerTimeout);
        if (dlResponse.statusCode == 200) {
          final dlJson = jsonDecode(dlResponse.body);
          final String base64Content = dlJson['content'] ?? '';
          if (base64Content.isNotEmpty) {
            final lrcText = utf8.decode(base64.decode(base64Content));
            return Lyrics(
              id: 'kugou_$id',
              artist: artist,
              title: title,
              lyricsPlain: lrcText.replaceAll(RegExp(r'\[\d{2}:\d{2}\.\d{2,3}\]'), '').trim(),
              lyricsSynced: lrcText,
              provider: LyricsProvider.kugou,
            );
          }
        }
      }
    }
  } catch (e) {
    log("KuGou fetch error: $e", name: "KuGouApi");
  }
  return null;
}

/// Browser-like headers: genius.com serves its full lyrics page to normal
/// browsers and rejects bare/library user agents.
const Map<String, String> _geniusHeaders = {
  'User-Agent':
      'Mozilla/5.0 (Linux; Android 14; V2311) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36',
  'Accept-Language': 'en-US,en;q=0.9',
};

/// Fetch lyrics from Genius.
///
/// 1. search Genius for the song (only real *song* hits that match the title),
/// 2. download the song page and parse the lyrics containers,
/// 3. return the lyric TEXT. If anything fails (blocked, not found, instrumental)
///    this returns null so the repository falls through to the next provider
///    and the UI shows its normal "no lyrics" state. It never returns a bare link.
Future<Lyrics?> getGeniusLyrics(String title, String artist) async {
  try {
    Map<String, dynamic>? song;
    for (final endpoint in const ['search/multi', 'search/song']) {
      final Uri uri = Uri.parse('https://genius.com/api/$endpoint').replace(queryParameters: {'q': '$artist $title'});
      final response = await http.get(uri, headers: {..._geniusHeaders, 'Accept': 'application/json'}).timeout(_providerTimeout);
      if (response.statusCode != 200) continue;
      song = GeniusLyricsParser.pickSongHit(jsonDecode(response.body), title, artist);
      if (song != null) break;
    }
    if (song == null) return null;

    final String pageUrl = song['url'].toString();
    final page = await http
        .get(Uri.parse(pageUrl), headers: {..._geniusHeaders, 'Accept': 'text/html,application/xhtml+xml'})
        .timeout(const Duration(seconds: 15));
    if (page.statusCode != 200) return null;

    final String? text = GeniusLyricsParser.parseSongPage(utf8.decode(page.bodyBytes, allowMalformed: true));
    if (text == null || text.isEmpty) return null;

    return Lyrics(
      id: song['id']?.toString() ?? 'genius_${artist}_$title',
      artist: artist,
      title: title,
      lyricsPlain: text,
      provider: LyricsProvider.genius,
      url: pageUrl,
      img: song['song_art_image_url']?.toString(),
    );
  } catch (e) {
    log("Genius fetch error: $e", name: "GeniusApi");
  }
  return null;
}
