// ignore_for_file: experimental_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:isolate';
import 'package:desktop_music_player/features/music/repositories/youtube/yt_streams.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/player/music_log.dart';
import 'package:desktop_music_player/features/music/services/player/youtube_stream_cache.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:http/http.dart' as http;

/// Multi-quality video stream result with resolution map & optional audio stream
class VideoStreamResult {
  final String videoId;
  final String videoUrl;
  final String? audioUrl;
  final String resolution; // e.g. "1080p", "720p", "480p", "360p"
  final int height;
  final bool isMuxed;
  final List<String> availableResolutions;
  final Map<String, String> resolutionUrls;

  const VideoStreamResult({
    required this.videoId,
    required this.videoUrl,
    this.audioUrl,
    required this.resolution,
    required this.height,
    required this.isMuxed,
    required this.availableResolutions,
    required this.resolutionUrls,
  });

  VideoStreamResult copyWithQuality(String newResolution, {bool preferMuxed = false}) {
    String resolvedRes = newResolution;
    if (preferMuxed) {
      // If a muxed resolution is available at or below requested, prefer it
      final reqH = int.tryParse(newResolution.replaceAll('p', '')) ?? 720;
      final muxedRes = resolutionUrls.keys
          .where((r) {
            final rh = int.tryParse(r.replaceAll('p', '')) ?? 0;
            // Only pick resolutions that have ratebypass=yes (muxed indicator in URL)
            final url = resolutionUrls[r] ?? '';
            return rh > 0 && rh <= reqH && url.contains('ratebypass=yes');
          })
          .toList()
        ..sort((a, b) {
          final ha = int.tryParse(a.replaceAll('p', '')) ?? 0;
          final hb = int.tryParse(b.replaceAll('p', '')) ?? 0;
          return hb.compareTo(ha);
        });
      if (muxedRes.isNotEmpty) resolvedRes = muxedRes.first;
    }
    final newUrl = resolutionUrls[resolvedRes] ?? videoUrl;
    final h = int.tryParse(resolvedRes.replaceAll('p', '')) ?? height;
    final newIsMuxed = (resolutionUrls[resolvedRes] ?? '').contains('ratebypass=yes');
    return VideoStreamResult(
      videoId: videoId,
      videoUrl: newUrl,
      audioUrl: audioUrl,
      resolution: resolvedRes,
      height: h,
      isMuxed: newIsMuxed || isMuxed,
      availableResolutions: availableResolutions,
      resolutionUrls: resolutionUrls,
    );
  }
}

class StreamCacheEntry<T> {
  final T data;
  final int expireAtEpochSeconds;

  StreamCacheEntry(this.data, this.expireAtEpochSeconds);

  bool get isExpired {
    // 5-minute guard (300 seconds) to avoid 403 Forbidden
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return (now + 300) >= expireAtEpochSeconds;
  }
}

// In-flight request deduplication maps (prevents parallel identical queries)
final Map<String, Future<StreamInfo>> _inFlightAudio = {};
final Map<String, Future<VideoStreamResult?>> _inFlightVideo = {};

// In-memory caches with timestamp expiry
final Map<String, StreamCacheEntry<StreamInfo>> _audioMemoryCache = {};
final Map<String, StreamCacheEntry<VideoStreamResult>> _videoMemoryCache = {};
String? _cachedVisitorData;

int _extractExpireEpoch(String url) {
  try {
    final match = RegExp(r'[?&]expire=(\d+)').firstMatch(url);
    if (match != null && match.group(1) != null) {
      return int.parse(match.group(1)!);
    }
  } catch (_) {}
  return (DateTime.now().millisecondsSinceEpoch ~/ 1000) + (5 * 3600);
}

/// Deduplicated and memory-cached audio stream retriever
Future<StreamInfo> getDeduplicatedStreamInfo(String videoId, String quality) async {
  final cacheKey = '$videoId-$quality';

  // 1. In-memory cache check
  final cached = _audioMemoryCache[cacheKey];
  if (cached != null && !cached.isExpired) {
    return cached.data;
  }

  // 2. In-flight request deduplication check
  if (_inFlightAudio.containsKey(cacheKey)) {
    return await _inFlightAudio[cacheKey]!;
  }

  final completer = Completer<StreamInfo>();
  _inFlightAudio[cacheKey] = completer.future;

  try {
    final dbCachedStreams = await getStreamFromCache(videoId);
    if (dbCachedStreams != null) {
      final stream = quality == 'high' ? dbCachedStreams[1] : dbCachedStreams[0];
      final exp = _extractExpireEpoch(stream.url.toString());
      _audioMemoryCache[cacheKey] = StreamCacheEntry(stream, exp);
      completer.complete(stream);
      return stream;
    }

    final vidId = videoId;
    final qlty = quality;
    final token = RootIsolateToken.instance;
    final seedVisitorData = _cachedVisitorData;
    final result = await Isolate.run(
        () => _getStreamInfoBGWithVisitor(vidId, token, qlty, seedVisitorData));
    final audioStream = result.$1;
    if (result.$2 != null && result.$2!.isNotEmpty) {
      _cachedVisitorData = result.$2;
      YoutubeExplode.sharedVisitorData = result.$2;
    }
    final exp = _extractExpireEpoch(audioStream.url.toString());
    _audioMemoryCache[cacheKey] = StreamCacheEntry(audioStream, exp);
    completer.complete(audioStream);
    return audioStream;
  } catch (e, st) {
    completer.completeError(e, st);
    rethrow;
  } finally {
    _inFlightAudio.remove(cacheKey);
  }
}

/// ONE shared HTTP client for every YouTube byte request. The old code created a
/// fresh `http.Client()` per range request and never closed it, so every seek /
/// song leaked sockets and every request paid a new DNS + TLS handshake to the
/// googlevideo edge. A shared client keeps connections alive and pooled.
final http.Client _sharedYtHttp = http.Client();
const String _ytAndroidUA = 'com.google.android.youtube/19.29.1 (Linux; U; Android 11) gzip';

final Set<String> _warmed = <String>{};

/// Resolves the stream URL for [videoId] (cached for its expiry) and reads the
/// first 16 KB, which opens + pools the connection to the media server. When the
/// song is then started, ExoPlayer's first request rides a warm connection.
/// Safe to call repeatedly: each (video, URL) pair is warmed once.
Future<void> warmYouTubeStream(String videoId, {String quality = 'high'}) async {
  try {
    final id = videoId.replaceAll(RegExp(r'^(youtube_|youtube|yt_|yt)'), '');
    final info = await getDeduplicatedStreamInfo(id, quality);
    final url = info.url.toString();
    if (!_warmed.add('$id|$url')) return;
    if (_warmed.length > 64) _warmed.remove(_warmed.first);
    final req = http.Request('GET', info.url)
      ..headers['Range'] = 'bytes=0-16383'
      ..headers['User-Agent'] = _ytAndroidUA;
    final resp = await _sharedYtHttp.send(req).timeout(const Duration(seconds: 8));
    if (resp.statusCode == 200 || resp.statusCode == 206) {
      await resp.stream.drain<void>().timeout(const Duration(seconds: 8));
    }
  } catch (e) {
    dev.log('warmYouTubeStream failed: $e', name: 'AudioStream');
  }
}

/// Drops every cached copy of a video's audio stream URL (memory + database),
/// so the next request re-resolves a fresh URL. Used when a URL turned stale
/// (403, connection closed, expired while the app sat in the background).
Future<void> invalidateAudioStream(String videoId) async {
  final id = videoId.replaceAll(RegExp(r'^(youtube_|youtube|yt_|yt)'), '');
  _audioMemoryCache.removeWhere((key, _) => key.startsWith('$id-'));
  try {
    final cache = await MusicDBService.getYtLinkCache(id);
    if (cache != null && cache.expireAt > 0) {
      await MusicDBService.putYtLinkCache(
          id, cache.lowQURL ?? '', cache.highQURL, 0);
    }
  } catch (e) {
    dev.log('invalidateAudioStream db: $e', name: 'AudioStream');
  }
}

/// Proactive stream preloader for seamless gapless playback
Future<void> prefetchYouTubeStream(String videoId, {String quality = 'high'}) async {
  try {
    final streamInfo = await getDeduplicatedStreamInfo(videoId, quality);
    // True Gapless pre-warming: fetch first chunk (1KB) so TCP handshake, TLS session ticket & DNS are warm
    final req = http.Request('GET', streamInfo.url)
      ..headers['Range'] = 'bytes=0-1024'
      ..headers['User-Agent'] = 'com.google.android.youtube/19.29.37 (Linux; U; Android 14)';
    final resp = await _sharedYtHttp.send(req).timeout(const Duration(seconds: 4));
    await resp.stream.drain().timeout(const Duration(seconds: 2));
    dev.log('⚡ [GaplessPrewarm] Pre-warmed TCP/TLS connection for video: $videoId', name: 'AudioStream');
  } catch (_) {}
}

Future<(StreamInfo, String?)> _getStreamInfoBGWithVisitor(
    String videoId,
    RootIsolateToken? token,
    String quality,
    String? seedVisitorData) async {
  if (seedVisitorData != null && seedVisitorData.isNotEmpty) {
    YoutubeExplode.sharedVisitorData = seedVisitorData;
  }
  final stream = await getStreamInfoBG(videoId, token, quality);
  return (stream, YoutubeExplode.sharedVisitorData);
}

Future<StreamInfo> getStreamInfoBG(
    String videoId, RootIsolateToken? token, String quality) async {
  BackgroundIsolateBinaryMessenger.ensureInitialized(token!);
  final ytExplode = YoutubeExplode();
  try {
    // Helper to check if exception is a rate limit or network issue that affects all clients
    void checkFatalFailure(Object e) {
      final errStr = e.toString();
      if (errStr.contains('RequestLimitExceededException') || 
          errStr.contains('rate limiting') || 
          errStr.contains('rate limit') ||
          errStr.contains('429') ||
          errStr.contains('SocketException') ||
          errStr.contains('Network') ||
          errStr.contains('Connection closed') ||
          errStr.contains('HandshakeException')) {
        dev.log("🚨 [AudioStreamBG] Fatal network/rate-limit error detected. Skipping other clients to fail-fast: $e", name: "AudioStream");
        throw e; // Re-throw to exit getStreamInfoBG immediately and trigger fast fallback
      }
    }

    // sortByBitrate() returns streams ordered highest-bitrate first.
    AudioOnlyStreamInfo? pickAudio(List<AudioOnlyStreamInfo> sorted) {
      if (sorted.isEmpty) return null;
      return quality == 'high' ? sorted.firstOrNull : sorted.lastOrNull;
    }

    // Attempt 1: visionOS client (Primary - unrestricted full-song streams without JS solver)
    try {
      final manifest = await ytExplode.videos.streams.getManifest(
        videoId,
        requireWatchPage: false,
        includeHls: false,
        validateStreams: false,
        ytClients: [YoutubeApiClient.visionOs],
      ).timeout(const Duration(seconds: 15));

      final audioStream = pickAudio(manifest.audioOnly.sortByBitrate());
      if (audioStream != null) return audioStream;
      if (manifest.muxed.isNotEmpty) {
        return manifest.muxed.first;
      }
    } catch (e) {
      dev.log("⚠️ [AudioStreamBG] visionOS client attempt failed: $e", name: "AudioStream");
      checkFatalFailure(e);
    }

    // Attempt 2: AndroidSdkless & Android client fallback (fast, covers kids/restricted cases)
    try {
      final manifest = await ytExplode.videos.streams.getManifest(
        videoId,
        requireWatchPage: false,
        includeHls: false,
        validateStreams: false,
        ytClients: [YoutubeApiClient.androidSdkless, YoutubeApiClient.android],
      ).timeout(const Duration(seconds: 6));

      final supportedAudio = manifest.audioOnly.sortByBitrate();
      // Prefer audio streams that have ratebypass=yes to prevent 403 errors on ranges
      final ratebypassedAudio = supportedAudio.where((s) => s.url.toString().contains('ratebypass=yes')).toList();
      final ratebypassedPick = pickAudio(ratebypassedAudio);
      if (ratebypassedPick != null) return ratebypassedPick;

      // If pure audio streams lack ratebypass, prefer format 18 (manifest.muxed)
      // which has ratebypass=yes and contains AAC stereo audio playable natively
      if (manifest.muxed.isNotEmpty) {
        return manifest.muxed.first;
      }

      final audioStream = pickAudio(supportedAudio);
      if (audioStream != null) return audioStream;
    } catch (e) {
      dev.log("⚠️ [AudioStreamBG] Android client attempt failed: $e", name: "AudioStream");
      checkFatalFailure(e);
    }

    // Attempt 3: AndroidVR & AndroidMusic client fallback
    try {
      final manifest = await ytExplode.videos.streams.getManifest(
        videoId,
        requireWatchPage: false,
        includeHls: false,
        validateStreams: false,
        ytClients: [YoutubeApiClient.androidVr, YoutubeApiClient.androidMusic],
      ).timeout(const Duration(seconds: 6));

      final audioStream = pickAudio(manifest.audioOnly.sortByBitrate());
      if (audioStream != null) return audioStream;
      if (manifest.muxed.isNotEmpty) {
        return manifest.muxed.first;
      }
    } catch (e) {
      dev.log("⚠️ [AudioStreamBG] AndroidVR client attempt failed: $e", name: "AudioStream");
      checkFatalFailure(e);
    }

    // Attempt 4: iOS client fallback
    try {
      final manifest = await ytExplode.videos.streams.getManifest(
        videoId,
        requireWatchPage: false,
        includeHls: false,
        validateStreams: false,
        ytClients: [YoutubeApiClient.ios],
      ).timeout(const Duration(seconds: 6));
      final audioStream = pickAudio(manifest.audioOnly.sortByBitrate());
      if (audioStream != null) return audioStream;
      if (manifest.muxed.isNotEmpty) {
        return manifest.muxed.first;
      }
    } catch (e) {
      dev.log("⚠️ [AudioStreamBG] iOS client attempt failed: $e", name: "AudioStream");
      checkFatalFailure(e);
    }

    // Attempt 5: TV & MWeb client fallback
    try {
      final manifest = await ytExplode.videos.streams.getManifest(
        videoId,
        requireWatchPage: false,
        includeHls: false,
        validateStreams: false,
        ytClients: [YoutubeApiClient.tv, YoutubeApiClient.mweb],
      ).timeout(const Duration(seconds: 6));
      final audioStream = pickAudio(manifest.audioOnly.sortByBitrate());
      if (audioStream != null) return audioStream;
      if (manifest.muxed.isNotEmpty) {
        return manifest.muxed.first;
      }
    } catch (e) {
      dev.log("⚠️ [AudioStreamBG] TV/MWeb client attempt failed: $e", name: "AudioStream");
      checkFatalFailure(e);
    }

    throw Exception('No audio stream available across all YouTube clients for video: $videoId');
  } finally {
    ytExplode.close();
  }
}

/// Evicts a video from memory cache so stale or 403 streams are re-fetched
void invalidateVideoCache(String videoId) {
  String cleanId = videoId.replaceAll('youtube', '');
  final idMatch = RegExp(r'([a-zA-Z0-9_-]{11})').firstMatch(cleanId);
  if (idMatch != null) {
    cleanId = idMatch.group(1)!;
  }
  _videoMemoryCache.remove(cleanId);
  dev.log("🧹 [invalidateVideoCache] Evicted memory cache for '$cleanId'", name: "VideoStream");
}

/// Resolves multi-quality video streams (1080p, 720p, 480p, 360p) with deduplication & caching
Future<VideoStreamResult?> getVideoStreamResult(String videoId, {String targetQuality = '720p', bool preferMuxed = false}) async {
  String cleanId = videoId.replaceAll('youtube', '');
  final idMatch = RegExp(r'([a-zA-Z0-9_-]{11})').firstMatch(cleanId);
  if (idMatch != null) {
    cleanId = idMatch.group(1)!;
  }

  // 1. Check memory cache
  final cached = _videoMemoryCache[cleanId];
  if (cached != null && !cached.isExpired) {
    dev.log("⚡ [getVideoStreamResult] Cache HIT for '$cleanId' (target: $targetQuality, available: ${cached.data.availableResolutions})", name: "VideoStream");
    return cached.data.copyWithQuality(targetQuality, preferMuxed: preferMuxed);
  }

  // 2. In-flight request deduplication
  if (_inFlightVideo.containsKey(cleanId)) {
    dev.log("⏳ [getVideoStreamResult] IN-FLIGHT deduplication wait for '$cleanId'...", name: "VideoStream");
    final res = await _inFlightVideo[cleanId]!;
    return res?.copyWithQuality(targetQuality, preferMuxed: preferMuxed);
  }

  dev.log("📡 [getVideoStreamResult] Fetching new stream manifest for cleanId: '$cleanId' (targetQuality: $targetQuality)...", name: "VideoStream");
  final completer = Completer<VideoStreamResult?>();
  _inFlightVideo[cleanId] = completer.future;

  final ytExplode = YoutubeExplode();
  try {
    final clientConfigs = [
      [YoutubeApiClient.visionOs],
      [YoutubeApiClient.androidSdkless, YoutubeApiClient.android],
      [YoutubeApiClient.tv],
      [YoutubeApiClient.androidSdkless],
      [YoutubeApiClient.ios],
      [YoutubeApiClient.android],
    ];

    StreamManifest? successfulManifest;

    for (final clients in clientConfigs) {
      try {
        final manifest = await ytExplode.videos.streams
            .getManifest(
              cleanId,
              requireWatchPage: false,
              includeHls: false,
              ytClients: clients,
            )
            .timeout(const Duration(seconds: 10));
        if (manifest.muxed.isNotEmpty || manifest.video.isNotEmpty) {
          successfulManifest = manifest;
          break;
        }
      } catch (e) {
        dev.log("⚠️ [getVideoStreamResult] Client $clients attempt failed: $e", name: "VideoStream");
      }
    }

    if (successfulManifest == null) {
      try {
        final manifest = await ytExplode.videos.streams
            .getManifest(cleanId, requireWatchPage: true)
            .timeout(const Duration(seconds: 6));
        if (manifest.muxed.isNotEmpty || manifest.video.isNotEmpty) {
          successfulManifest = manifest;
        }
      } catch (_) {}
    }

    final resolutionMap = <String, String>{};
    final resolutionHeights = <int>{};

    if (successfulManifest != null) {
      final manifest = successfulManifest;
      // 1. Muxed streams (Format 22 = 720p, Format 18 = 360p)
      // These are self-contained H.264 MP4s with ratebypass=yes, 100% reliable in ExoPlayer without 403s
      for (final s in manifest.muxed) {
        final height = s.videoResolution.height;
        if (height <= 0) continue;
        final cleanLabel = '${height}p';
        resolutionMap[cleanLabel] = s.url.toString();
        resolutionHeights.add(height);
      }

      // 2. Video DASH streams (1080p, 480p, etc. or resolutions not covered by muxed)
      // Prefer mp4 container for maximum ExoPlayer hardware decoding compatibility
      for (final s in manifest.video) {
        final height = s.videoResolution.height;
        if (height <= 0) continue;
        final cleanLabel = '${height}p';
        final isCoveredByMuxed = manifest.muxed.any((m) => m.videoResolution.height == height);
        if (!isCoveredByMuxed) {
          if (!resolutionMap.containsKey(cleanLabel) || s.container == StreamContainer.mp4) {
            resolutionMap[cleanLabel] = s.url.toString();
            resolutionHeights.add(height);
          }
        }
      }
    }

    if (resolutionMap.isNotEmpty) {
      final sortedHeights = resolutionHeights.toList()..sort((a, b) => b.compareTo(a));
      final availableResolutions = sortedHeights.map((h) => '${h}p').toList();

      String chosenRes = targetQuality;
      if (preferMuxed && successfulManifest != null) {
        // For inline streaming: pick best available muxed stream (smooth playback)
        // Muxed streams are Format 22 (720p) and Format 18 (360p) — no DASH split
        final muxedHeights = successfulManifest.muxed
            .map((m) => m.videoResolution.height)
            .where((h) => h > 0)
            .toList()
          ..sort((a, b) => b.compareTo(a));
        if (muxedHeights.isNotEmpty) {
          // Pick highest muxed that is <= requested quality
          final reqH = int.tryParse(targetQuality.replaceAll('p', '')) ?? 720;
          final best = muxedHeights.firstWhere((h) => h <= reqH, orElse: () => muxedHeights.last);
          chosenRes = '${best}p';
          dev.log("🎬 [getVideoStreamResult] preferMuxed=true → using muxed '$chosenRes' instead of DASH '$targetQuality'", name: "VideoStream");
        }
      } else if (!resolutionMap.containsKey(chosenRes)) {
        chosenRes = resolutionMap.containsKey('720p') ? '720p' : availableResolutions.first;
      }

      final videoUrl = resolutionMap[chosenRes]!;
      final height = int.tryParse(chosenRes.replaceAll('p', '')) ?? 360;
      final isMuxed = successfulManifest?.muxed.any((m) => m.url.toString() == videoUrl) ?? false;

      dev.log("🎬 [getVideoStreamResult] Stream manifest parsed for '$cleanId' | Available: $availableResolutions | Chosen: $chosenRes (Muxed: $isMuxed)", name: "VideoStream");

      final result = VideoStreamResult(
        videoId: cleanId,
        videoUrl: videoUrl,
        audioUrl: null,
        resolution: chosenRes,
        height: height,
        isMuxed: isMuxed,
        availableResolutions: availableResolutions,
        resolutionUrls: resolutionMap,
      );

      final exp = _extractExpireEpoch(videoUrl);
      _videoMemoryCache[cleanId] = StreamCacheEntry(result, exp);
      completer.complete(result);
      return result;
    }

    dev.log("⚠️ [getVideoStreamResult] Manifest contained no valid video streams for '$cleanId', using fallback...", name: "VideoStream");
    // Fallback: Use getVideoStreamUrlBG
    final fallbackUrl = await getVideoStreamUrlBG(cleanId);
    if (fallbackUrl != null) {
      final res = VideoStreamResult(
        videoId: cleanId,
        videoUrl: fallbackUrl,
        audioUrl: null,
        resolution: '360p',
        height: 360,
        isMuxed: true,
        availableResolutions: const ['360p'],
        resolutionUrls: {'360p': fallbackUrl},
      );
      final exp = _extractExpireEpoch(fallbackUrl);
      _videoMemoryCache[cleanId] = StreamCacheEntry(res, exp);
      completer.complete(res);
      return res;
    }

    completer.complete(null);
    return null;
  } catch (e, st) {
    dev.log("⚠️ [getVideoStreamResult] Stream resolution failed: $e", name: "VideoStream");
    completer.completeError(e, st);
    return null;
  } finally {
    ytExplode.close();
    _inFlightVideo.remove(cleanId);
  }
}

Future<String?> getVideoStreamUrlBG(String videoId) async {
  dev.log('''

================================================================================
🎥 [VIDEO STREAM EXTRACTOR] STARTING EXTRACTION FOR: $videoId
================================================================================
''', name: "VideoStream");

  final ytExplode = YoutubeExplode();
  try {
    // Helper to check if exception is a rate limit or network issue that affects all clients
    void checkFatalFailure(Object e) {
      final errStr = e.toString();
      if (errStr.contains('RequestLimitExceededException') || 
          errStr.contains('rate limiting') || 
          errStr.contains('rate limit') ||
          errStr.contains('429') ||
          errStr.contains('SocketException') ||
          errStr.contains('Network') ||
          errStr.contains('Connection closed') ||
          errStr.contains('HandshakeException')) {
        dev.log("🚨 [VideoStream] Fatal network/rate-limit error detected. Skipping other clients to fail-fast: $e", name: "VideoStream");
        throw e; // Re-throw to exit getVideoStreamUrlBG immediately and trigger fast fallback
      }
    }

    // Attempt 1: visionOS client (Primary - unrestricted direct streams).
    try {
      final manifest = await ytExplode.videos.streams
          .getManifest(
            videoId,
            requireWatchPage: false,
            includeHls: false,
            ytClients: [YoutubeApiClient.visionOs],
          )
          .timeout(const Duration(seconds: 10));
      final videoStreams = manifest.muxed.isNotEmpty
          ? manifest.muxed.sortByVideoQuality()
          : manifest.video.sortByVideoQuality();
      if (videoStreams.isNotEmpty) {
        return videoStreams.last.url.toString();
      }
    } catch (e) {
      dev.log("⚠️ [VideoStream] visionOS client failed: $e", name: "VideoStream");
      checkFatalFailure(e);
    }

    // Attempt 2: Android client fallback (fast, ratebypass=yes, Format 18 video+audio).
    // Format 18 contains both video (360p H.264) and audio (AAC) with ratebypass=yes,
    // avoiding 403 Forbidden errors across all networks.
    try {
      final manifest = await ytExplode.videos.streams
          .getManifest(
            videoId,
            requireWatchPage: false,
            ytClients: [YoutubeApiClient.androidSdkless, YoutubeApiClient.android],
          )
          .timeout(const Duration(seconds: 6));
      final videoStreams = manifest.muxed.isNotEmpty
          ? manifest.muxed.sortByVideoQuality()
          : manifest.video.sortByVideoQuality();
      if (videoStreams.isNotEmpty) {
        final url = videoStreams.last.url.toString();
        dev.log('''

================================================================================
🟢 [VIDEO STREAM EXTRACTOR] SUCCESS (ANDROID CLIENT)!
🆔 Video ID: $videoId
📦 Video Stream URL: $url
================================================================================
''', name: "VideoStream");
        return url;
      }
    } catch (e) {
      dev.log("⚠️ [VideoStream] Android client failed: $e", name: "VideoStream");
      checkFatalFailure(e);
    }

    // Attempt 2: AndroidVR client fallback
    try {
      final manifest = await ytExplode.videos.streams.getManifest(
        videoId,
        requireWatchPage: false,
        ytClients: [YoutubeApiClient.androidSdkless],
      ).timeout(const Duration(seconds: 6));
      final videoStreams = manifest.muxed.isNotEmpty
          ? manifest.muxed.sortByVideoQuality()
          : manifest.video.sortByVideoQuality();
      if (videoStreams.isNotEmpty) {
        final url = videoStreams.last.url.toString();
        dev.log('''

================================================================================
🟢 [VIDEO STREAM EXTRACTOR] SUCCESS (ANDROID VR CLIENT)!
🆔 Video ID: $videoId
📦 Video Stream URL: $url
================================================================================
''', name: "VideoStream");
        return url;
      }
    } catch (e) {
      dev.log("⚠️ [VideoStream] AndroidVR manifest failed: $e", name: "VideoStream");
      checkFatalFailure(e);
    }

    // Attempt 3: iOS client fallback
    try {
      final manifest = await ytExplode.videos.streams.getManifest(
        videoId,
        requireWatchPage: false,
        ytClients: [YoutubeApiClient.ios],
      ).timeout(const Duration(seconds: 6));
      final videoStreams = manifest.muxed.isNotEmpty
          ? manifest.muxed.sortByVideoQuality()
          : manifest.video.sortByVideoQuality();
      if (videoStreams.isNotEmpty) {
        final url = videoStreams.last.url.toString();
        dev.log('''

================================================================================
🟢 [VIDEO STREAM EXTRACTOR] SUCCESS (IOS CLIENT)!
🆔 Video ID: $videoId
📦 Video Stream URL: $url
================================================================================
''', name: "VideoStream");
        return url;
      }
    } catch (e) {
      dev.log("⚠️ [VideoStream] iOS client failed: $e", name: "VideoStream");
      checkFatalFailure(e);
    }

    // Attempt 4: Invidious / Piped video stream fallbacks
    final fallbackUrl = await getFallbackVideoUrl(videoId);
    if (fallbackUrl != null && fallbackUrl.isNotEmpty) {
      return fallbackUrl;
    }

    dev.log('''

================================================================================
⚠️ [VIDEO STREAM EXTRACTOR] NO VIDEO STREAMS FOUND ACROSS ALL ATTEMPTS!
🆔 Video ID: $videoId
================================================================================
''', name: "VideoStream");
  } catch (e, st) {
    dev.log('''

================================================================================
❌ [VIDEO STREAM EXTRACTOR] UNHANDLED EXTRACTION ERROR!
🆔 Video ID: $videoId
⚠️ Exception: $e
📜 StackTrace: $st
================================================================================
''', name: "VideoStream");
  } finally {
    ytExplode.close();
  }
  return null;
}

Future<Map<String, String>?> getInvidiousMuxedStreams(String videoId) async {
  final invidiousInstances = [
    'https://inv.nadeko.net',
    'https://invidious.privacydev.net',
    'https://yewtu.be',
    'https://invidious.drgns.space',
    'https://invidious.protokolla.fi',
  ];

  for (final base in invidiousInstances) {
    try {
      final response = await http.get(
        Uri.parse('$base/api/v1/videos/$videoId'),
        headers: {'User-Agent': 'Mozilla/5.0'},
      ).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final formatStreams = data['formatStreams'] as List?;
        if (formatStreams != null && formatStreams.isNotEmpty) {
          final map = <String, String>{};
          for (final f in formatStreams) {
            final q = (f['qualityLabel'] ?? f['resolution'] ?? '').toString();
            final match = RegExp(r'(\d+)p').firstMatch(q);
            final cleanQ = match != null ? '${match.group(1)}p' : '360p';
            final url = f['url']?.toString();
            if (url != null && url.isNotEmpty) {
              map[cleanQ] = url;
            }
          }
          if (map.isNotEmpty) return map;
        }
      }
    } catch (_) {}
  }
  return null;
}

Future<String?> getFallbackVideoUrl(String videoId) async {
  final invidiousInstances = [
    'https://inv.tux.pizza',
    'https://invidious.nerdvpn.de',
    'https://vid.puffyan.us',
    'https://invidious.jing.rocks',
    'https://yt.drgnz.club',
  ];

  for (final base in invidiousInstances) {
    try {
      final response = await http.get(
        Uri.parse('$base/api/v1/videos/$videoId'),
        headers: {'User-Agent': 'Mozilla/5.0'},
      ).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final formatStreams = data['formatStreams'] as List?;
        if (formatStreams != null && formatStreams.isNotEmpty) {
          final best = formatStreams.lastWhere(
            (s) => s['url'] != null,
            orElse: () => formatStreams.first,
          );
          final url = best['url']?.toString();
          if (url != null && url.isNotEmpty) {
            return url;
          }
        }
      }
    } catch (_) {}
  }
  return null;
}

Future<String?> getFallbackAudioUrl(String videoId) async {
  // 1. Try Invidious endpoints
  final invidiousInstances = [
    'https://inv.tux.pizza',
    'https://invidious.nerdvpn.de',
    'https://vid.puffyan.us',
    'https://invidious.jing.rocks',
    'https://yt.drgnz.club',
  ];

  for (final base in invidiousInstances) {
    try {
      // dev.log("🔄 [AudioStream] Trying Invidious instance: $base", name: "AudioStream");
      final response = await http.get(
        Uri.parse('$base/api/v1/videos/$videoId'),
        headers: {'User-Agent': 'Mozilla/5.0'},
      ).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final adaptive = data['adaptiveFormats'] as List?;
        if (adaptive != null && adaptive.isNotEmpty) {
          final audioStreams = adaptive.where((f) {
            final type = (f['type'] ?? f['mimeType'] ?? '').toString();
            return type.startsWith('audio/');
          }).toList();

          if (audioStreams.isNotEmpty) {
            final best = audioStreams.lastWhere(
              (s) => s['url'] != null,
              orElse: () => audioStreams.first,
            );
            final url = best['url']?.toString();
            if (url != null && url.isNotEmpty) {
              // dev.log("🟢 [AudioStream] SUCCESS (INVIDIOUS): $url", name: "AudioStream");
              return url;
            }
          }
        }
      }
    } catch (e) {
      // dev.log("⚠️ [AudioStream] Invidious instance $base failed: $e", name: "AudioStream");
    }
  }

  // 2. Try Piped endpoints
  return await getPipedAudioUrl(videoId);
}

Future<String?> getPipedAudioUrl(String videoId) async {
  final pipedUrls = [
    'https://api.piped.private.coffee/streams/$videoId',
    'https://pipedapi.drgns.space/streams/$videoId',
    'https://pipedapi.kavin.rocks/streams/$videoId',
  ];

  for (final pipedUrl in pipedUrls) {
    try {
      // dev.log("🔄 [AudioStream] Trying Piped API: $pipedUrl", name: "AudioStream");
      final response = await http.get(
        Uri.parse(pipedUrl),
        headers: {'User-Agent': 'Mozilla/5.0'},
      ).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final audioStreams = data['audioStreams'] as List?;
        if (audioStreams != null && audioStreams.isNotEmpty) {
          final bestStream = audioStreams.lastWhere(
            (s) => s['url'] != null,
            orElse: () => audioStreams.first,
          );
          final url = bestStream['url']?.toString();
          if (url != null && url.isNotEmpty) {
            // dev.log("🟢 [AudioStream] SUCCESS (PIPED API): $url", name: "AudioStream");
            return url;
          }
        }
      }
    } catch (e) {
      // dev.log("⚠️ [AudioStream] Piped endpoint $pipedUrl failed: $e", name: "AudioStream");
    }
  }
  return null;
}


/// Size of one upstream range request. Googlevideo cuts, throttles, or rejects
/// large single range reads (>1 MB on some clients), so the song is fetched in
/// 1 MB pieces.
const int _ytChunkBytes = 1024 * 1024;

/// One continuous byte stream for [start]..[endIncl] that is fetched in
/// [_ytChunkBytes] pieces. If a piece fails (connection closed, timeout, 403 on
/// an expired URL) it is retried from the exact byte it stopped at, with a fresh
/// URL, so the player never sees the break. This is what stops a song from
/// dying mid-way and then restarting from 0.
Stream<List<int>> _resilientRangeStream({
  required String tag,
  required Future<String> Function(bool refresh) urlFor,
  required int start,
  required int endIncl,
  http.StreamedResponse? firstResponse,
}) async* {
  var pos = start;
  var pending = firstResponse;
  var failures = 0;
  var refresh = false;
  final sw = Stopwatch()..start();
  mlog('[$tag] stream open bytes $start-$endIncl');
  while (pos <= endIncl) {
    final chunkEnd = (pos + _ytChunkBytes - 1) < endIncl ? pos + _ytChunkBytes - 1 : endIncl;
    try {
      http.StreamedResponse resp;
      if (pending != null) {
        resp = pending;
        pending = null;
      } else {
        final url = await urlFor(refresh);
        refresh = false;
        final req = http.Request('GET', Uri.parse(url))
          ..headers['Range'] = 'bytes=$pos-$chunkEnd'
          ..headers['User-Agent'] = _ytAndroidUA;
        resp = await _sharedYtHttp.send(req).timeout(const Duration(seconds: 15));
      }
      if (resp.statusCode != 206 && !(resp.statusCode == 200 && pos == 0)) {
        throw http.ClientException('HTTP ${resp.statusCode} for bytes=$pos-$chunkEnd');
      }
      await for (final data in resp.stream.timeout(const Duration(seconds: 15))) {
        pos += data.length;
        yield data;
        if (pos > endIncl) break;
      }
      if (pos <= chunkEnd && pos <= endIncl) {
        throw http.ClientException('chunk ended early at $pos (wanted $chunkEnd)');
      }
      failures = 0;
    } catch (e) {
      failures++;
      mlog('[$tag] chunk failed at byte $pos (try $failures): $e', level: 'WARN');
      if (failures > 4) {
        mlog('[$tag] giving up at byte $pos', level: 'ERROR');
        rethrow;
      }
      refresh = true;
      await Future<void>.delayed(Duration(milliseconds: 250 * failures));
    }
  }
  mlog('[$tag] stream done ${sw.elapsedMilliseconds}ms');
}

class YouTubeAudioSource extends StreamAudioSource {
  final String videoId;
  final String quality;

  YouTubeAudioSource({
    required this.videoId,
    required this.quality,
    super.tag,
  });

  Future<StreamInfo> getStreamInfo() async {
    return await getDeduplicatedStreamInfo(videoId, quality);
  }

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    try {
      // Tier 0: Disk cache hit (0 mobile data, instant seek)
      final cachedResponse = await YouTubeStreamCache.instance.tryServeFromCache(
        videoId: videoId,
        quality: quality,
        start: start,
        end: end,
      );
      if (cachedResponse != null) {
        mlog('[$videoId] disk cache HIT (${start ?? 0}-${end ?? cachedResponse.sourceLength})');
        return cachedResponse;
      }

      // Tier 1: YouTubeExplode with Android client (Primary - ratebypass=yes, continuous stream)
      try {
        final streamInfo = await getStreamInfo();
        start ??= 0;
        final totalSize = streamInfo.size.totalBytes;
        final targetEnd =
            (end != null && (end - 1) < totalSize) ? (end - 1) : totalSize - 1;
        final streamUrl = streamInfo.url.toString();

        final first = start;
        mlog('[$videoId] request $first-$targetEnd of $totalSize');
        // Open the first piece right here so a dead URL still falls through to
        // the next tier below; the rest is streamed piece by piece.
        final firstChunkEnd = (first + _ytChunkBytes - 1) < targetEnd ? first + _ytChunkBytes - 1 : targetEnd;
        final firstReq = http.Request('GET', Uri.parse(streamUrl))
          ..headers['Range'] = 'bytes=$first-$firstChunkEnd'
          ..headers['User-Agent'] = _ytAndroidUA;
        final firstResp = await _sharedYtHttp.send(firstReq).timeout(const Duration(seconds: 15));
        if (firstResp.statusCode != 200 && firstResp.statusCode != 206) {
          await firstResp.stream.drain<void>();
          throw http.ClientException('HTTP ${firstResp.statusCode} on first piece');
        }
        final mime = streamInfo.codec.mimeType;
        final resolvedMime = mime.isNotEmpty
            ? (mime.startsWith('audio/') ? mime : 'audio/mp4')
            : 'audio/mp4';
        final firstUrl = streamUrl;
        final rawStream = _resilientRangeStream(
          tag: videoId,
          start: first,
          endIncl: targetEnd,
          firstResponse: firstResp,
          urlFor: (refresh) async {
            if (!refresh) return firstUrl;
            await invalidateAudioStream(videoId);
            final fresh = await getStreamInfo();
            return fresh.url.toString();
          },
        );
        return StreamAudioResponse(
          sourceLength: totalSize,
          contentLength: targetEnd - first + 1,
          offset: first,
          stream: YouTubeStreamCache.instance.teeToCache(
            videoId: videoId,
            quality: quality,
            totalBytes: totalSize,
            mime: resolvedMime,
            startOffset: first,
            expectedEndIncl: targetEnd,
            source: rawStream,
          ),
          contentType: resolvedMime,
        );
      } catch (e) {
        dev.log("⚠️ [AudioStream] Tier 1 primary StreamInfo attempt failed: $e", name: "AudioStream");
        mlog('[$videoId] tier1 failed, trying tier2: $e', level: 'WARN');
      }

      // Tier 2: InnerTube API fallback
      try {
        final ytStream = await YtStreams.fetch(videoId);
        if (ytStream != null && ytStream.playable && ytStream.audioFormats.isNotEmpty) {
          final audio = quality == 'high'
              ? ytStream.highestQualityAudio
              : ytStream.lowQualityAudio;
          final streamUrl = audio.url;
          if (streamUrl.isNotEmpty) {
            start ??= 0;
            final beginOffset = start;
            final totalSize = audio.size;
            final targetEnd = (end != null && (totalSize <= 0 || (end - 1) < totalSize))
                ? (end - 1)
                : (totalSize > beginOffset
                    ? totalSize - 1
                    : beginOffset + _ytChunkBytes - 1);
            final firstChunkEnd =
                (beginOffset + _ytChunkBytes - 1) < targetEnd
                    ? beginOffset + _ytChunkBytes - 1
                    : targetEnd;

            final req = http.Request('GET', Uri.parse(streamUrl))
              ..headers['Range'] = 'bytes=$beginOffset-$firstChunkEnd'
              ..headers['User-Agent'] = _ytAndroidUA;
            final resp = await _sharedYtHttp.send(req).timeout(const Duration(seconds: 15));
            if (resp.statusCode == 200 || resp.statusCode == 206) {
              final resolvedMime =
                  audio.audioCodec == YtAudioCodec.mp4a ? 'audio/mp4' : 'audio/webm';
              final sourceLen = totalSize > 0
                  ? totalSize
                  : (resp.contentLength ?? (targetEnd - beginOffset + 1));
              final rawStream = _resilientRangeStream(
                tag: '$videoId-t2',
                start: beginOffset,
                endIncl: targetEnd,
                firstResponse: resp,
                urlFor: (refresh) async {
                  if (!refresh) return streamUrl;
                  final fresh = await YtStreams.fetch(videoId);
                  if (fresh != null && fresh.playable && fresh.audioFormats.isNotEmpty) {
                    final freshAudio = quality == 'high'
                        ? fresh.highestQualityAudio
                        : fresh.lowQualityAudio;
                    if (freshAudio.url.isNotEmpty) return freshAudio.url;
                  }
                  return streamUrl;
                },
              );
              return StreamAudioResponse(
                sourceLength: sourceLen,
                contentLength: targetEnd - beginOffset + 1,
                offset: beginOffset,
                stream: rawStream,
                contentType: resolvedMime,
              );
            } else {
              await resp.stream.drain<void>();
              mlog('[$videoId] tier2 HTTP ${resp.statusCode}, trying tier3', level: 'WARN');
            }
          }
        }
      } catch (e) {
        dev.log("⚠️ [AudioStream] Tier 2 InnerTube attempt failed: $e", name: "AudioStream");
        mlog('[$videoId] tier2 failed, trying tier3: $e', level: 'WARN');
      }

      // Tier 3: Invidious / Piped Fallback
      final fallbackUrl = await getFallbackAudioUrl(videoId);
      if (fallbackUrl != null) {
        start ??= 0;
        final client = _sharedYtHttp;
        final req = http.Request('GET', Uri.parse(fallbackUrl));
        if (end != null) {
          req.headers['Range'] = 'bytes=$start-$end';
        } else {
          req.headers['Range'] = 'bytes=$start-';
        }
        final resp = await client.send(req);
        if (resp.statusCode == 200 || resp.statusCode == 206) {
          final len = resp.contentLength ?? 0;
          return StreamAudioResponse(
            sourceLength: len,
            contentLength: len,
            offset: start,
            stream: resp.stream,
            contentType: resp.headers['content-type'] ?? 'audio/mp4',
          );
        }
      }

      throw Exception('No playable YouTube stream found for $videoId');
    } catch (e) {
      rethrow;
    }
  }
}

Future<void> cacheYtStreams({
  required String id,
  required AudioOnlyStreamInfo hURL,
  required AudioOnlyStreamInfo lURL,
}) async {
  final expireAt = RegExp('expire=(.*?)&')
          .firstMatch(lURL.url.toString())!
          .group(1) ??
      (DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600 * 5.5).toString();

  try {
    MusicDBService.putYtLinkCache(
      id,
      jsonEncode(lURL.toJson()),
      jsonEncode(hURL.toJson()),
      int.parse(expireAt),
    );
    dev.log("Cached: $id, ExpireAt: $expireAt", name: "CacheYtStreams");
  } catch (e) {
    dev.log(e.toString(), name: "CacheYtStreams");
  }
}

Future<List<AudioOnlyStreamInfo>?> getStreamFromCache(String id) async {
  final cache = await MusicDBService.getYtLinkCache(id);
  if (cache != null) {
    final expireAt = cache.expireAt;
    if (expireAt > DateTime.now().millisecondsSinceEpoch ~/ 1000) {
      return [
        AudioOnlyStreamInfo.fromJson(jsonDecode(cache.lowQURL!)),
        AudioOnlyStreamInfo.fromJson(jsonDecode(cache.highQURL)),
      ];
    }
  }
  return null;
}
