// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:developer';

enum LyricsProvider {
  lrcRed,
  biniLyrics,
  betterLyrics,
  betterLyricsPortato,
  paxSenix,
  paxSenixSpotify,
  paxSenixMusixmatch,
  lyricsPlus,
  unison,
  youtubeTranscript,
  youtubeMusic,
  kugou,
  lrcnet,
  musixmatch,
  genius,
  simpmusic,
  megalobiz,
  embedded,
  sidecar,
  youtube,
  spotify,
  none;

  String get displayName {
    switch (this) {
      case LyricsProvider.lrcRed:
        return 'LRC.RED';
      case LyricsProvider.biniLyrics:
        return 'BiniLyrics';
      case LyricsProvider.betterLyrics:
        return 'BetterLyrics';
      case LyricsProvider.betterLyricsPortato:
        return 'BetterLyrics Portato';
      case LyricsProvider.paxSenix:
        return 'PaxSenix';
      case LyricsProvider.paxSenixSpotify:
        return 'PaxSenix: Spotify';
      case LyricsProvider.paxSenixMusixmatch:
        return 'PaxSenix: Musixmatch';
      case LyricsProvider.lyricsPlus:
        return 'LyricsPlus';
      case LyricsProvider.unison:
        return 'Unison';
      case LyricsProvider.youtubeTranscript:
      case LyricsProvider.youtube:
        return 'YouTube Captions';
      case LyricsProvider.youtubeMusic:
        return 'YouTube Music';
      case LyricsProvider.kugou:
        return 'KuGou';
      case LyricsProvider.lrcnet:
        return 'LRCLIB';
      case LyricsProvider.musixmatch:
        return 'Musixmatch';
      case LyricsProvider.genius:
        return 'Genius';
      case LyricsProvider.simpmusic:
        return 'SimpMusic';
      case LyricsProvider.megalobiz:
        return 'Megalobiz';
      case LyricsProvider.embedded:
        return 'Embedded Tag';
      case LyricsProvider.sidecar:
        return 'Local .lrc File';
      case LyricsProvider.spotify:
        return 'Spotify';
      case LyricsProvider.none:
        return 'None';
    }
  }

  bool get isWordSynced {
    switch (this) {
      case LyricsProvider.lrcRed:
      case LyricsProvider.biniLyrics:
      case LyricsProvider.betterLyrics:
      case LyricsProvider.betterLyricsPortato:
      case LyricsProvider.paxSenix:
      case LyricsProvider.paxSenixMusixmatch:
      case LyricsProvider.lyricsPlus:
      case LyricsProvider.unison:
      case LyricsProvider.simpmusic:
        return true;
      default:
        return false;
    }
  }
}

class Lyrics {
  final String id;
  final String artist;
  final String title;
  final String lyricsPlain;
  final LyricsProvider provider;
  final String? album;
  final String? lyricsSynced;
  ParsedLyrics? parsedLyrics;
  final String? url;
  final String? img;
  final String? duration;
  final String? mediaID;

  Lyrics({
    required this.artist,
    required this.title,
    required this.lyricsPlain,
    required this.id,
    required this.provider,
    this.url,
    this.img,
    this.lyricsSynced,
    this.album,
    this.duration,
    this.parsedLyrics,
    this.mediaID,
  }) {
    if (lyricsSynced != null) {
      parsedLyrics = ParsedLyrics(
        syncedLyrics: lyricsSynced ?? '',
        duration: duration ?? '',
      );
    }
  }

  @override
  String toString() {
    return 'Lyrics{artist: $artist, title: $title, id: $id, mediaID: $mediaID provider: $provider}';
  }

  Lyrics copyWith({
    String? id,
    String? artist,
    String? title,
    String? lyricsPlain,
    LyricsProvider? provider,
    String? album,
    String? lyricsSynced,
    ParsedLyrics? parsedLyrics,
    String? url,
    String? img,
    String? duration,
    String? mediaID,
  }) {
    return Lyrics(
      id: id ?? this.id,
      artist: artist ?? this.artist,
      title: title ?? this.title,
      lyricsPlain: lyricsPlain ?? this.lyricsPlain,
      provider: provider ?? this.provider,
      album: album ?? this.album,
      lyricsSynced: lyricsSynced ?? this.lyricsSynced,
      parsedLyrics: parsedLyrics ?? this.parsedLyrics,
      url: url ?? this.url,
      img: img ?? this.img,
      duration: duration ?? this.duration,
      mediaID: mediaID ?? this.mediaID,
    );
  }
}

class LyricsSearchResults {
  final List<Lyrics>? lyrics;
  final String query;

  LyricsSearchResults({
    this.lyrics,
    required this.query,
  });
}

class ParsedLyric {
  String text;
  Duration start;

  ParsedLyric({
    required this.text,
    required this.start,
  });

  @override
  String toString() {
    return '${start.inSeconds} : $text, ';
  }
}

class ParsedLyrics {
  List<ParsedLyric> lyrics = List.empty(growable: true);
  final String syncedLyrics;
  final String duration;

  ParsedLyrics({
    required this.syncedLyrics,
    required this.duration,
  }) {
    parseLyrics(syncedLyrics);
  }

  void parseLyrics(String syncedLyrics) {
    lyrics.clear();
    if (syncedLyrics.trim().isEmpty) return;

    final lines = syncedLyrics.split('\n');
    // Match timestamps like [00:15.20], [00:15:20], [00:15.200], [0:15.2]
    final timeTagRegex = RegExp(r'\[(\d{1,2}):(\d{2})(?:[\.:](\d{1,3}))?\]');

    for (var line in lines) {
      final matches = timeTagRegex.allMatches(line).toList();
      if (matches.isEmpty) continue;

      final lastMatch = matches.last;
      final text = line.substring(lastMatch.end).trim();

      for (var match in matches) {
        final min = int.parse(match.group(1)!);
        final sec = int.parse(match.group(2)!);
        final rawMilli = match.group(3);
        int milli = 0;
        if (rawMilli != null) {
          if (rawMilli.length == 2) {
            milli = int.parse(rawMilli) * 10;
          } else if (rawMilli.length == 1) {
            milli = int.parse(rawMilli) * 100;
          } else {
            milli = int.parse(rawMilli);
          }
        }

        lyrics.add(
          ParsedLyric(
            text: text,
            start: Duration(
              minutes: min,
              seconds: sec,
              milliseconds: milli,
            ),
          ),
        );
      }
    }

    lyrics.sort((a, b) => a.start.compareTo(b.start));
    log("ParsedLyrics total lines: ${lyrics.length}", name: "ParsedLyrics");
  }

  @override
  String toString() {
    return 'ParsedLyrics{lyrics: $lyrics, duration: $duration}';
  }
}
