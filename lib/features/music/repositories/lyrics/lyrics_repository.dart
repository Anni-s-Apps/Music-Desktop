import 'dart:developer';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:desktop_music_player/features/music/services/embedded_lyrics_service.dart';
import './lrcnet_api.dart';
import './simpmusic_api.dart';
import './youtube_captions_api.dart';
import './better_lyrics_api.dart';
import './bitchord_providers_api.dart';

class LyricsRepository {
  /// Fetches lyrics with local file check first, specified [provider], and BitChord's 17-provider priority fallback sequence.
  static Future<Lyrics> getLyrics(
    String title,
    String artist, {
    String? album,
    Duration? duration,
    String? videoId,
    String? filePath,
    LyricsProvider provider = LyricsProvider.lrcRed,
  }) async {
    // 0. Check local file (embedded tags & sidecar .lrc) if filePath provided
    if (filePath != null && filePath.isNotEmpty) {
      final localLyrics = await EmbeddedLyricsService.instance.getLocalLyrics(
        filePath: filePath,
        title: title,
        artist: artist,
        mediaId: videoId,
      );
      if (localLyrics != null) {
        log("Serving local lyrics for '$title'", name: "LyricsRepository");
        return localLyrics;
      }
    }

    Lyrics? result;

    // Direct Primary Provider Attempt
    try {
      result = await _fetchByProvider(provider, title, artist, album: album, duration: duration, videoId: videoId);
    } catch (e) {
      log("Primary lyrics provider ($provider) error: $e", name: "LyricsRepository");
    }

    if (result != null && (result.lyricsPlain.isNotEmpty || (result.lyricsSynced?.isNotEmpty ?? false))) {
      return result;
    }

    // --- BITCHORD EXACT 17-PROVIDER PRIORITY FALLBACK SEQUENCE ---
    log("Primary provider ($provider) returned no lyrics. Executing BitChord 17-provider priority chain...", name: "LyricsRepository");

    final List<LyricsProvider> priorityChain = [
      LyricsProvider.lrcRed,
      LyricsProvider.biniLyrics,
      LyricsProvider.betterLyrics,
      LyricsProvider.betterLyricsPortato,
      LyricsProvider.paxSenix,
      LyricsProvider.paxSenixSpotify,
      LyricsProvider.paxSenixMusixmatch,
      LyricsProvider.lyricsPlus,
      LyricsProvider.unison,
      LyricsProvider.youtubeTranscript,
      LyricsProvider.youtubeMusic,
      LyricsProvider.kugou,
      LyricsProvider.lrcnet,
      LyricsProvider.musixmatch,
      LyricsProvider.genius,
      LyricsProvider.simpmusic,
      LyricsProvider.megalobiz,
    ];

    for (final source in priorityChain) {
      if (source == provider) continue; // Skip primary already attempted
      try {
        final fallbackResult = await _fetchByProvider(source, title, artist, album: album, duration: duration, videoId: videoId);
        if (fallbackResult != null && (fallbackResult.lyricsPlain.isNotEmpty || (fallbackResult.lyricsSynced?.isNotEmpty ?? false))) {
          log("Lyrics successfully fetched from fallback provider: ${source.displayName}", name: "LyricsRepository");
          return fallbackResult;
        }
      } catch (_) {}
    }

    // Default empty result fallback
    return result ??
        Lyrics(
          id: videoId ?? '${artist}_$title',
          artist: artist,
          title: title,
          lyricsPlain: '',
          provider: LyricsProvider.none,
        );
  }

  /// Internal router for individual providers
  static Future<Lyrics?> _fetchByProvider(
    LyricsProvider provider,
    String title,
    String artist, {
    String? album,
    Duration? duration,
    String? videoId,
  }) async {
    switch (provider) {
      case LyricsProvider.lrcRed:
        return await getLrcRedLyrics(title, artist, duration: duration);
      case LyricsProvider.biniLyrics:
        return await getBiniLyrics(title, artist);
      case LyricsProvider.betterLyrics:
      case LyricsProvider.betterLyricsPortato:
        return await getBetterLyrics(title, artist: artist, duration: duration);
      case LyricsProvider.paxSenix:
      case LyricsProvider.paxSenixSpotify:
      case LyricsProvider.paxSenixMusixmatch:
        return await getPaxSenixLyrics(title, artist);
      case LyricsProvider.musixmatch:
        return await getMusixmatchLyrics(title, artist);
      case LyricsProvider.kugou:
        return await getKuGouLyrics(title, artist);
      case LyricsProvider.genius:
        return await getGeniusLyrics(title, artist);
      case LyricsProvider.simpmusic:
        if (videoId != null && videoId.isNotEmpty) {
          return await getSimpMusicLyrics(videoId, title: title, artist: artist);
        }
        return null;
      case LyricsProvider.youtubeTranscript:
      case LyricsProvider.youtube:
      case LyricsProvider.youtubeMusic:
        if (videoId != null && videoId.isNotEmpty) {
          return await getYouTubeCaptionsLyrics(videoId, title: title, artist: artist);
        }
        return null;
      case LyricsProvider.lrcnet:
        return await getLRCNetAPILyrics(
          title,
          artist: artist,
          album: album,
          duration: duration?.inSeconds.toString(),
        );
      default:
        return null;
    }
  }

  /// Direct single-provider check without fallback chain (used for provider status probing)
  static Future<Lyrics?> checkAvailability(
    String title,
    String artist, {
    String? album,
    Duration? duration,
    String? videoId,
    LyricsProvider provider = LyricsProvider.lrcRed,
  }) async {
    try {
      final res = await _fetchByProvider(
        provider,
        title,
        artist,
        album: album,
        duration: duration,
        videoId: videoId,
      );
      if (res != null &&
          (res.lyricsPlain.isNotEmpty ||
              (res.lyricsSynced?.isNotEmpty ?? false))) {
        return res;
      }
    } catch (_) {}
    return null;
  }

  /// Searches for lyrics across available providers.
  static Future<List<Lyrics>> searchLyrics(
    String title,
    String artist, {
    String? album,
    Duration? duration,
    LyricsProvider provider = LyricsProvider.lrcRed,
  }) async {
    List<Lyrics> result = [];
    try {
      final primary = await _fetchByProvider(provider, title, artist, album: album, duration: duration);
      if (primary != null) result.add(primary);
    } catch (e) {
      log("Search lyrics error: $e", name: "LyricsRepository");
    }

    if (result.isEmpty) {
      final fallback = await getLRCNetAPILyrics(
        title,
        artist: artist,
        album: album,
      );
      result.add(fallback);
    }
    return result;
  }
}
