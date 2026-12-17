import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rxdart/rxdart.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
/// Service for downloading YouTube music videos directly to device storage & gallery
class VideoDownloadService {
  VideoDownloadService._internal();
  static final VideoDownloadService instance = VideoDownloadService._internal();

  final Dio _dio = Dio(
    BaseOptions(
      headers: {
        'User-Agent':
            'com.google.android.youtube/19.09.37 (Linux; U; Android 11) gzip',
        'Origin': 'https://www.youtube.com',
        'Referer': 'https://www.youtube.com/',
      },
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(minutes: 30),
    ),
  );
  final Map<String, double> _activeProgress = {};
  final Map<String, CancelToken> _cancelTokens = {};
  final Map<String, MediaItemModel> _activeSongs = {};
  final Set<String> _pausedVideoIds = {};

  final BehaviorSubject<Map<String, double>> _progressSubject =
      BehaviorSubject<Map<String, double>>.seeded({});
  final BehaviorSubject<int> _videosUpdatedSubject =
      BehaviorSubject<int>.seeded(0);

  Stream<Map<String, double>> get allProgressStream => _progressSubject.stream;
  Stream<int> get videosUpdatedStream => _videosUpdatedSubject.stream;
  Map<String, MediaItemModel> get activeSongs => _activeSongs;

  bool isPaused(String songId) {
    final cleanId = songId.replaceAll('youtube', '');
    return _pausedVideoIds.contains(cleanId);
  }

  Stream<double?> progressFor(String songId) {
    final cleanId = songId.replaceAll('youtube', '');
    return _progressSubject.stream.map((map) => map[cleanId]);
  }

  double? getProgress(String songId) {
    final cleanId = songId.replaceAll('youtube', '');
    return _activeProgress[cleanId];
  }

  bool isDownloading(String songId) {
    final cleanId = songId.replaceAll('youtube', '');
    return _activeProgress.containsKey(cleanId);
  }

  Future<Directory> _getVideoDirectory() async {
    final docDir = await getApplicationDocumentsDirectory();
    final videoDir = Directory('${docDir.path}/music_videos');
    if (!videoDir.existsSync()) {
      videoDir.createSync(recursive: true);
    }
    return videoDir;
  }

  Future<File?> getLocalVideoFile(String songId) async {
    final cleanId = songId.replaceAll('youtube', '');
    final dir = await _getVideoDirectory();
    final file = File('${dir.path}/video_$cleanId.mp4');
    if (file.existsSync() && file.lengthSync() > 1024) {
      return file;
    }
    return null;
  }

  Future<bool> isVideoDownloaded(String songId) async {
    final file = await getLocalVideoFile(songId);
    return file != null;
  }

  String _formatSpeed(double bytesPerSecond) {
    if (bytesPerSecond <= 0) return '';
    if (bytesPerSecond < 1024) {
      return '${bytesPerSecond.toStringAsFixed(0)} B/s';
    } else if (bytesPerSecond < 1024 * 1024) {
      return '${(bytesPerSecond / 1024).toStringAsFixed(1)} KB/s';
    } else {
      return '${(bytesPerSecond / (1024 * 1024)).toStringAsFixed(1)} MB/s';
    }
  }

  void pauseDownload(String songId) {
    final cleanId = songId.replaceAll('youtube', '');
    debugPrint("📥 [VideoDownload] ⏸️ pauseDownload requested for: $cleanId");
    _pausedVideoIds.add(cleanId);
    _cancelTokens[cleanId]?.cancel(tr.tPausedByUser);
    _progressSubject.add(Map.from(_activeProgress));
  }

  void resumeDownload(String songId) {
    final cleanId = songId.replaceAll('youtube', '');
    debugPrint("📥 [VideoDownload] ▶️ resumeDownload requested for: $cleanId");
    _pausedVideoIds.remove(cleanId);
    final song = _activeSongs[cleanId];
    if (song != null) {
      downloadVideo(song);
    }
  }

  void cancelDownload(String songId) {
    final cleanId = songId.replaceAll('youtube', '');
    debugPrint("📥 [VideoDownload] 🛑 cancelDownload requested for: $cleanId");
    _pausedVideoIds.remove(cleanId);
    _cancelTokens[cleanId]?.cancel(tr.tCancelledByUser);
    _cancelTokens.remove(cleanId);
    _activeProgress.remove(cleanId);
    _activeSongs.remove(cleanId);
    _progressSubject.add(Map.from(_activeProgress));
    _getVideoDirectory().then((dir) {
      final tempFile = File('${dir.path}/temp_$cleanId.mp4');
      if (tempFile.existsSync()) {
        try {
          tempFile.deleteSync();
        } catch (_) {}
      }
    });
    if (_activeProgress.isEmpty) {
    }
  }

  Future<bool> downloadVideo(
    MediaItemModel song, {
    String quality = '720p',
    Function(double progress, String status)? onProgress,
  }) async {
    final cleanId = song.id.replaceAll('youtube', '');

    debugPrint("\n=======================================================");
    debugPrint("📥 [VideoDownload] 🚀 INITIATING VIDEO DOWNLOAD");
    debugPrint("   - Track: '${song.title}'");
    debugPrint("   - Clean ID: $cleanId");
    debugPrint("   - Requested Quality: $quality");
    debugPrint("=======================================================");

    if (_activeProgress.containsKey(cleanId) &&
        !_pausedVideoIds.contains(cleanId) &&
        _cancelTokens[cleanId] != null &&
        !_cancelTokens[cleanId]!.isCancelled) {
      debugPrint(
        "⚠️ [VideoDownload] Download already active for ID: $cleanId. Aborting duplicate.",
      );
      return false;
    }

    _pausedVideoIds.remove(cleanId);
    final cancelToken = CancelToken();
    _cancelTokens[cleanId] = cancelToken;
    final initialP = _activeProgress[cleanId] ?? 0.05;
    _activeProgress[cleanId] = initialP;
    _activeSongs[cleanId] = song;
    _progressSubject.add(Map.from(_activeProgress));
    onProgress?.call(initialP, tr.tResolvingVideoStream);

    // Start native Android foreground notification

    final ytExplode = YoutubeExplode();
    try {
      // 1. Resolve video stream using YoutubeExplode manifest
      debugPrint(
        "📥 [VideoDownload] 🔍 Step 1: Resolving YouTube stream for '$cleanId' (targetQuality: $quality)...",
      );
      onProgress?.call(0.10, tr.tFetchingVideoStreams);

      final manifest = await ytExplode.videos.streams.getManifest(
        cleanId,
        requireWatchPage: false,
        includeHls: false,
        ytClients: [
          YoutubeApiClient.visionOs,
          YoutubeApiClient.androidSdkless,
          YoutubeApiClient.android,
          YoutubeApiClient.ios,
        ],
      ).timeout(const Duration(seconds: 12));

      // YouTube provides MUXED streams (Format 22 = 720p, Format 18 = 360p) with both video & audio
      final muxed = manifest.muxed.toList();
      VideoStreamInfo? targetStream;

      if (muxed.isNotEmpty) {
        muxed.sort((a, b) => b.videoResolution.height.compareTo(a.videoResolution.height));
        final reqH = int.tryParse(quality.replaceAll(RegExp(r'[^0-9]'), '')) ?? 720;
        targetStream = muxed.firstWhere(
          (s) => s.videoResolution.height <= reqH,
          orElse: () => muxed.first,
        );
      } else if (manifest.video.isNotEmpty) {
        final vList = manifest.video.toList()
          ..sort((a, b) => b.videoResolution.height.compareTo(a.videoResolution.height));
        targetStream = vList.first;
      }

      if (targetStream == null) {
        debugPrint(
          "❌ [VideoDownload] No downloadable video stream found for cleanId: $cleanId",
        );
        throw Exception("Could not resolve video stream for: ${song.title}");
      }

      debugPrint("📥 [VideoDownload] ✅ Stream resolved successfully!");
      debugPrint(
        "   - Target: ${targetStream.qualityLabel} (${targetStream.videoResolution})",
      );
      debugPrint("   - Size: ${(targetStream.size.totalBytes / (1024 * 1024)).toStringAsFixed(1)} MB");
      debugPrint("   - Container: ${targetStream.container.name}");

      onProgress?.call(0.15, tr.tConnectingToStream(targetStream.qualityLabel));

      final videoDir = await _getVideoDirectory();
      final tempFile = File('${videoDir.path}/temp_$cleanId.mp4');
      final targetFile = File('${videoDir.path}/video_$cleanId.mp4');

      int existingBytes = 0;
      if (tempFile.existsSync()) {
        if (initialP > 0.05) {
          existingBytes = tempFile.lengthSync();
          debugPrint(
            "📥 [VideoDownload] 🔄 Resuming existing temp file: ${tempFile.path} ($existingBytes bytes)",
          );
        } else {
          tempFile.deleteSync();
        }
      }

      // 2. Stream video chunks directly with Range-resuming support
      debugPrint(
        "📥 [VideoDownload] ⏳ Step 2: Downloading video data to '${tempFile.path}' (resuming from $existingBytes bytes)...",
      );

      final response = await _dio.get<ResponseBody>(
        targetStream.url.toString(),
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            'User-Agent':
                'com.google.android.youtube/19.09.37 (Linux; U; Android 11) gzip',
            'Origin': 'https://www.youtube.com',
            'Referer': 'https://www.youtube.com/',
            if (existingBytes > 0) 'Range': 'bytes=$existingBytes-',
          },
          receiveTimeout: const Duration(minutes: 30),
        ),
      );

      final isPartial = response.statusCode == 206;
      final contentLength =
          int.tryParse(response.headers.value('content-length') ?? '') ?? 0;
      final totalStreamBytes = isPartial
          ? (existingBytes + contentLength)
          : targetStream.size.totalBytes;

      if (!isPartial && existingBytes > 0) {
        existingBytes = 0;
        if (tempFile.existsSync()) tempFile.deleteSync();
      }

      final outputSink = tempFile.openWrite(
        mode: isPartial ? FileMode.append : FileMode.write,
      );
      int receivedBytes = existingBytes;
      int lastReportedStep = -1;
      DateTime lastSpeedTime = DateTime.now();
      int lastSpeedBytes = existingBytes;
      double currentSpeed = 0.0;

      await for (final chunk in response.data!.stream) {
        if (cancelToken.isCancelled) {
          await outputSink.flush();
          await outputSink.close();
          if (!_pausedVideoIds.contains(cleanId) && tempFile.existsSync()) {
            tempFile.deleteSync();
          }
          throw DioException(
            requestOptions: RequestOptions(path: targetStream.url.toString()),
            type: DioExceptionType.cancel,
            message: _pausedVideoIds.contains(cleanId)
                ? tr.tPausedByUser
                : tr.tCancelledByUser,
          );
        }
        outputSink.add(chunk);
        receivedBytes += chunk.length;

        final now = DateTime.now();
        final ms = now.difference(lastSpeedTime).inMilliseconds;
        if (ms >= 750) {
          currentSpeed = (receivedBytes - lastSpeedBytes) / (ms / 1000.0);
          lastSpeedTime = now;
          lastSpeedBytes = receivedBytes;
        }

        if (totalStreamBytes > 0) {
          final p = 0.15 + (receivedBytes / totalStreamBytes) * 0.75;
          _activeProgress[cleanId] = p;
          _progressSubject.add(Map.from(_activeProgress));
          final pct = (p * 100).toInt();
          final speedStr = _formatSpeed(currentSpeed);
          onProgress?.call(p, speedStr.isNotEmpty ? tr.tDownloadinga87f('$pct', speedStr) : "Downloading $pct%");

          final step = pct ~/ 15;
          if (step != lastReportedStep) {
            lastReportedStep = step;
            final recMB = (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
            final totMB = (totalStreamBytes / (1024 * 1024)).toStringAsFixed(1);
            debugPrint(
              "📥 [VideoDownload] 📊 Progress: $pct% ($recMB MB / $totMB MB • $speedStr)",
            );
          }
        }
      }

      await outputSink.flush();
      await outputSink.close();

      final tempBytes = tempFile.existsSync() ? tempFile.lengthSync() : 0;
      debugPrint(
        "📥 [VideoDownload] 📦 Download complete! Size: ${(tempBytes / (1024 * 1024)).toStringAsFixed(2)} MB",
      );

      // 3. Rename to persistent in-app offline file
      if (targetFile.existsSync()) targetFile.deleteSync();
      await tempFile.rename(targetFile.path);
      debugPrint(
        "📥 [VideoDownload] 📁 Step 3: Saved persistent offline file at '${targetFile.path}'",
      );

      onProgress?.call(0.95, tr.tSavingToGallery);

      // 4. Desktop keeps video in Downloads folder directly (no Gal export).

      // 5. Store metadata so it appears in the Downloads -> Videos tab
      debugPrint(
        "📥 [VideoDownload] 📝 Step 5: Storing offline metadata in local DB...",
      );
      final savedBytes = targetFile.existsSync() ? targetFile.lengthSync() : 0;
      final savedMb = (savedBytes / (1024 * 1024)).toStringAsFixed(1);
      final savedFormatted = savedBytes < 1024 * 1024 * 1024
          ? '$savedMb MB'
          : '${(savedBytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
      song.extras = {
        ...?song.extras,
        'fileSizeBytes': savedBytes,
        'fileSize': savedFormatted,
      };
      await saveDownloadedVideoMeta(song);

      _activeProgress.remove(cleanId);
      _cancelTokens.remove(cleanId);
      _activeSongs.remove(cleanId);
      _progressSubject.add(Map.from(_activeProgress));
      _videosUpdatedSubject.add(_videosUpdatedSubject.value + 1);

      if (_activeProgress.isEmpty) {
      }
      onProgress?.call(1.0, tr.tSavedToGalleryOffline);

      debugPrint("=======================================================");
      debugPrint(
        "📥 [VideoDownload] 🎉 SUCCESS: Video '${song.title}' ($quality) downloaded and saved!",
      );
      debugPrint("=======================================================\n");
      return true;
    } catch (e, stackTrace) {
      if (_pausedVideoIds.contains(cleanId)) {
        debugPrint(
          "📥 [VideoDownload] ⏸️ Download paused at ${((_activeProgress[cleanId] ?? 0) * 100).toInt()}% for ID: $cleanId",
        );
        _cancelTokens.remove(cleanId);
        _progressSubject.add(Map.from(_activeProgress));
        return false;
      }
      if (CancelToken.isCancel(e as dynamic)) {
        debugPrint(
          "📥 [VideoDownload] 🛑 Download cancelled by user for ID: $cleanId",
        );
      } else {
        debugPrint(
          "\n❌ =======================================================",
        );
        debugPrint(
          "❌ [VideoDownload] ERROR: Failed downloading video '${song.title}' ($quality)",
        );
        debugPrint("❌ Error details: $e");
        debugPrint("❌ Stack trace: $stackTrace");
        debugPrint(
          "❌ =======================================================\n",
        );
      }
      _activeProgress.remove(cleanId);
      _cancelTokens.remove(cleanId);
      _activeSongs.remove(cleanId);
      _progressSubject.add(Map.from(_activeProgress));
      if (_activeProgress.isEmpty) {
      }
      if (!cancelToken.isCancelled) {
      }
      onProgress?.call(0.0, tr.tDownloadFailedc856('$e'));
      return false;
    } finally {
      if (_activeProgress.isEmpty) {
      }
      ytExplode.close();
    }
  }

  Future<bool> deleteDownloadedVideo(String songId) async {
    try {
      final file = await getLocalVideoFile(songId);
      if (file != null && file.existsSync()) {
        await file.delete();
      }
      await removeDownloadedVideoMeta(songId);
      _videosUpdatedSubject.add(_videosUpdatedSubject.value + 1);
      return true;
    } catch (e) {
      log("Failed to delete local video: $e", name: "VideoDownloadService");
    }
    return false;
  }

  Future<List<MediaItemModel>> getDownloadedVideos() async {
    final raw = await MusicDBService.getSettingStr(
      'downloaded_music_videos_meta',
    );
    if (raw == null || raw.isEmpty) return [];
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final List<MediaItemModel> result = [];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final model = MediaItemModel.fromMap(item);
          final file = await getLocalVideoFile(model.id);
          if (file != null && file.existsSync()) {
            final bytes = file.lengthSync();
            final sizeMb = (bytes / (1024 * 1024)).toStringAsFixed(1);
            final formatted = bytes < 1024 * 1024 * 1024
                ? '$sizeMb MB'
                : '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
            model.extras = {
              ...?model.extras,
              'fileSizeBytes': bytes,
              'fileSize': formatted,
            };
            result.add(model);
          }
        }
      }
      return result;
    } catch (e) {
      log(
        tr.tErrorReadingDownloadedVideo('$e'),
        name: "VideoDownloadService",
      );
      return [];
    }
  }

  Future<void> saveDownloadedVideoMeta(MediaItemModel song) async {
    try {
      final current = await getDownloadedVideos();
      current.removeWhere((s) => s.id == song.id);
      current.insert(0, song);
      final encoded = jsonEncode(current.map((s) => s.toMap()).toList());
      await MusicDBService.putSettingStr(
        'downloaded_music_videos_meta',
        encoded,
      );
    } catch (e) {
      log(
        tr.tErrorSavingDownloadedVideo('$e'),
        name: "VideoDownloadService",
      );
    }
  }

  Future<void> removeDownloadedVideoMeta(String songId) async {
    try {
      final current = await getDownloadedVideos();
      current.removeWhere((s) => s.id == songId);
      final encoded = jsonEncode(current.map((s) => s.toMap()).toList());
      await MusicDBService.putSettingStr(
        'downloaded_music_videos_meta',
        encoded,
      );
    } catch (e) {
      log(
        tr.tErrorRemovingDownloadedVide('$e'),
        name: "VideoDownloadService",
      );
    }
  }
}
