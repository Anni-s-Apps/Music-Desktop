import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/services/player/ytstream_source.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import './audio_tagger.dart';
import 'package:flutter/foundation.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class _PauseException implements Exception {
  const _PauseException();
}

class _CancelException implements Exception {
  const _CancelException();
}

enum DownloadState {
  queued,
  resolving,
  fetchingMetadata,
  downloading,
  completed,
  failed,
  retrying,
  cancelled,
  paused,
}

class DownloadStatus {
  final DownloadState state;
  final double progress;
  final String? message;
  final int retryAttempt;
  final String? filePath;

  const DownloadStatus({
    required this.state,
    this.progress = 0.0,
    this.message,
    this.retryAttempt = 0,
    this.filePath,
  });
}

class DownloadTask {
  final String url;
  final String originalUrl;
  final String fileName;
  final String targetPath;
  final int maxRetries;
  final MediaItemModel song;
  final AudioMetadata? audioMetadata;
  final DownloadStatus initialStatus;
  final StreamController<DownloadStatus> statusController =
      StreamController<DownloadStatus>.broadcast();

  final List<Isolate> activeIsolates = [];
  final List<ReceivePort> activePorts = [];
  final List<Completer<void>> activeCompleters = [];
  CancelToken? cancelToken;
  bool isPaused = false;
  bool isCancelled = false;
  bool isRunning = false; // true while actively downloading (for concurrency tracking)
  double lastProgress = 0.0;

  DownloadTask({
    required this.url,
    required this.originalUrl,
    required this.fileName,
    required this.targetPath,
    required this.maxRetries,
    required this.song,
    this.audioMetadata,
    this.initialStatus = const DownloadStatus(
      state: DownloadState.queued,
      message: "In Queue",
    ),
  }) {
    statusController.add(initialStatus);
  }

  Stream<DownloadStatus> get statusStream => statusController.stream;
}

class DownloadEngine {
  static final DownloadEngine _instance = DownloadEngine._internal();
  factory DownloadEngine() => _instance;
  DownloadEngine._internal();

  final List<DownloadTask> _queue = [];
  int _activeCount = 0;
  final int maxConcurrent = 2;

  Function(DownloadTask)? onTaskAdded;

  void addDownload({
    required String url,
    required String originalUrl,
    required String directory,
    required String fileName,
    required MediaItemModel song,
    int maxRetries = 3,
    AudioMetadata? audioMetadata,
    DownloadStatus initialStatus = const DownloadStatus(
      state: DownloadState.queued,
      message: "In Queue",
    ),
  }) {
    final task = DownloadTask(
      url: url,
      originalUrl: originalUrl,
      fileName: fileName,
      targetPath: p.join(directory, fileName),
      maxRetries: maxRetries,
      audioMetadata: audioMetadata,
      song: song,
      initialStatus: initialStatus,
    );
    _queue.add(task);
    onTaskAdded?.call(task);
    _tryStartNext();
  }

  void pauseTask(DownloadTask task) {
    task.isPaused = true;
    task.statusController.add(
      DownloadStatus(
        state: DownloadState.paused,
        progress: task.lastProgress,
        message: tr.tPaused,
      ),
    );
    try {
      task.cancelToken?.cancel("Paused");
    } catch (_) {}
    for (final isolate in List.from(task.activeIsolates)) {
      isolate.kill(priority: Isolate.immediate);
    }
    task.activeIsolates.clear();
    for (final port in List.from(task.activePorts)) {
      port.close();
    }
    task.activePorts.clear();
    for (final completer in List.from(task.activeCompleters)) {
      if (!completer.isCompleted) {
        completer.completeError(const _PauseException());
      }
    }
    task.activeCompleters.clear();
  }

  void cancelTask(DownloadTask task) {
    task.isCancelled = true;
    try {
      task.cancelToken?.cancel("Cancelled");
    } catch (_) {}
    for (final isolate in List.from(task.activeIsolates)) {
      isolate.kill(priority: Isolate.immediate);
    }
    task.activeIsolates.clear();
    for (final port in List.from(task.activePorts)) {
      port.close();
    }
    task.activePorts.clear();
    for (final completer in List.from(task.activeCompleters)) {
      if (!completer.isCompleted) {
        completer.completeError(const _CancelException());
      }
    }
    task.activeCompleters.clear();
    // If the task is not currently running, remove it from queue immediately
    // If it IS running, _processTask's CancelException handler will remove it
    if (!task.isRunning) {
      _queue.remove(task);
    }
  }

  void resumeTask(DownloadTask task) {
    if (!task.isPaused) return;
    task.isPaused = false;
    task.statusController.add(
      DownloadStatus(
        state: DownloadState.queued,
        progress: task.lastProgress,
        message: "Resuming...",
      ),
    );
    _queue.add(task);
    _tryStartNext();
  }

  /// Attempt to fill any free concurrent slots from the waiting queue.
  void _tryStartNext() {
    while (_activeCount < maxConcurrent && _queue.isNotEmpty) {
      // Find the first task in queue that is not currently being processed
      // (active tasks stay in _queue while running so we track by activeCount)
      final pending = _queue.where((t) => !t.isRunning).toList();
      if (pending.isEmpty) break;
      final task = pending.first;
      task.isRunning = true;
      _activeCount++;
      _processTask(task);
    }
  }

  Future<void> _processTask(DownloadTask task) async {
    try {
      await _downloadWithRetries(task);
      if (task.audioMetadata != null) {
        task.statusController.add(
          DownloadStatus(
            state: DownloadState.fetchingMetadata,
            progress: 1.0,
            message: tr.tWritingMetadata,
            filePath: task.targetPath,
          ),
        );
        try {
          await AudioTagger.writeTags(task.targetPath, task.audioMetadata!)
              .timeout(const Duration(seconds: 6));
        } catch (e) {
          debugPrint("⚠️ [DownloadEngine] Audio tagging skipped: $e");
        }
      }
      task.statusController.add(
        DownloadStatus(
          state: DownloadState.completed,
          progress: 1.0,
          message: tr.tDownloadComplete,
          filePath: task.targetPath,
        ),
      );
      _queue.remove(task);
      if (!task.statusController.isClosed) task.statusController.close();
    } on _PauseException {
      task.isRunning = false;
      task.statusController.add(
        DownloadStatus(
          state: DownloadState.paused,
          progress: task.lastProgress,
          message: tr.tPaused,
        ),
      );
      // Remove from active queue — user's resumeTask() will re-add it
      _queue.remove(task);
      // Don't close the controller — user can resume later
    } on _CancelException {
      _queue.remove(task);
      task.statusController.add(
        DownloadStatus(
          state: DownloadState.cancelled,
          message: tr.tCancelled,
        ),
      );
      // Clean up temporary part files
      try {
        final tempDir = await getTemporaryDirectory();
        final fileName = p.basename(task.targetPath);
        for (int i = 0; i < 1000; i++) {
          final f = File('${tempDir.path}/$fileName.part$i');
          if (await f.exists()) {
            await f.delete();
          } else {
            break;
          }
        }
      } catch (_) {}
      if (!task.statusController.isClosed) task.statusController.close();
    } catch (e, stack) {
      debugPrint("❌ [DownloadEngine] Error processing '${task.fileName}': $e");
      debugPrint("   Stacktrace: $stack");
      task.statusController.add(
        DownloadStatus(state: DownloadState.failed, message: e.toString()),
      );
      _queue.remove(task);
      if (!task.statusController.isClosed) task.statusController.close();
    } finally {
      _activeCount--;
      _tryStartNext(); // fill the freed slot immediately
    }
  }

  Future<void> _downloadWithRetries(DownloadTask task) async {
    for (int attempt = 0; attempt <= task.maxRetries; attempt++) {
      try {
        if (task.isPaused) throw const _PauseException();
        if (task.isCancelled) throw const _CancelException();
        await _downloadFile(task, (progress) {
          task.lastProgress = progress;
          if (!task.statusController.isClosed) {
            task.statusController.add(
              DownloadStatus(
                state: DownloadState.downloading,
                progress: progress,
              ),
            );
          }
        });
        return;
      } catch (e) {
        if (e is _PauseException || e is _CancelException) {
          rethrow;
        }
        debugPrint("⚠️ [DownloadEngine] Attempt ${attempt + 1}/${task.maxRetries + 1} failed for '${task.fileName}': $e");
        if (attempt < task.maxRetries) {
          if (!task.statusController.isClosed) {
            task.statusController.add(
              DownloadStatus(
                state: DownloadState.retrying,
                progress: task.lastProgress,
                retryAttempt: attempt + 1,
                message: e.toString(),
              ),
            );
          }
          final delay = Duration(seconds: pow(2, attempt + 1).toInt());
          await Future.delayed(delay);
        } else {
          throw Exception(
            tr.tDownloadFailedAfterRetries('${task.maxRetries}', '$e'),
          );
        }
      }
    }
  }

  Future<void> _downloadFile(
    DownloadTask task,
    Function(double) onProgress,
  ) async {
    if (task.url.startsWith('youtube:') || task.song.isYouTubeTrack) {
      await _downloadYouTubeFile(task, onProgress);
      return;
    }

    await _downloadDirectHttpFile(task, onProgress);
  }

  Future<void> _moveFile(File source, File destination) async {
    final parent = destination.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }
    if (await destination.exists()) {
      await destination.delete();
    }
    try {
      await source.rename(destination.path);
    } catch (_) {
      // Fallback for cross-device filesystem links on Android
      await source.copy(destination.path);
      try {
        await source.delete();
      } catch (_) {}
    }
  }

  Future<void> _downloadDirectHttpFile(
    DownloadTask task,
    Function(double) onProgress,
  ) async {
    final targetFile = File(task.targetPath);
    final tempFile = File('${task.targetPath}.temp');

    // Clean legacy temp file in cache directory if any
    try {
      final tempDir = await getTemporaryDirectory();
      final oldTemp = File('${tempDir.path}/${p.basename(task.targetPath)}.temp');
      if (await oldTemp.exists()) await oldTemp.delete();
    } catch (_) {}

    int existingBytes = 0;
    if (await tempFile.exists()) {
      existingBytes = await tempFile.length();
      if (task.lastProgress <= 0 && existingBytes > 0) {
        await tempFile.delete();
        existingBytes = 0;
      }
    }

    final dio = Dio();
    final cancelToken = CancelToken();
    task.cancelToken = cancelToken;

    IOSink? sink;
    try {
      final response = await dio.get<ResponseBody>(
        task.url,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            if (existingBytes > 0) 'Range': 'bytes=$existingBytes-',
          },
          receiveTimeout: const Duration(seconds: 60),
        ),
      );

      final isPartial = response.statusCode == 206;
      final contentLength =
          int.tryParse(response.headers.value('content-length') ?? '') ?? 0;
      final totalBytes =
          isPartial ? (existingBytes + contentLength) : contentLength;

      if (totalBytes > 0 && existingBytes >= totalBytes) {
        debugPrint("📥 [DownloadEngine] ⚡ File already fully downloaded ($existingBytes / $totalBytes bytes).");
        onProgress(1.0);
        await _moveFile(tempFile, targetFile);
        return;
      }

      if (!isPartial && existingBytes > 0) {
        existingBytes = 0;
        if (await tempFile.exists()) await tempFile.delete();
      }

      sink = tempFile.openWrite(
        mode: isPartial ? FileMode.append : FileMode.write,
      );
      int receivedBytes = existingBytes;

      if (totalBytes > 0) {
        onProgress(min(receivedBytes / totalBytes, 1.0));
      }

      await for (final chunk in response.data!.stream) {
        if (task.isCancelled) {
          cancelToken.cancel("Cancelled");
          break;
        }
        if (task.isPaused) {
          cancelToken.cancel("Paused");
          break;
        }
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          onProgress(min(receivedBytes / totalBytes, 1.0));
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (task.isCancelled) {
        if (await tempFile.exists()) await tempFile.delete();
        throw const _CancelException();
      }
      if (task.isPaused) {
        throw const _PauseException();
      }
    } on DioException catch (dioErr) {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {}
      }
      if (dioErr.response?.statusCode == 416) {
        debugPrint("⚠️ [DownloadEngine] HTTP 416 Range Not Satisfiable ($existingBytes bytes). Clearing corrupt/complete temp file.");
        if (await tempFile.exists()) await tempFile.delete();
        task.lastProgress = 0.0;
      }
      if (CancelToken.isCancel(dioErr)) {
        if (task.isCancelled) {
          if (await tempFile.exists()) await tempFile.delete();
          throw const _CancelException();
        }
        if (task.isPaused) {
          throw const _PauseException();
        }
      }
      rethrow;
    } catch (e) {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {}
      }
      rethrow;
    }

    await _moveFile(tempFile, targetFile);
    debugPrint("📥 [DownloadEngine] ✅ Audio downloaded and saved to: ${targetFile.path}");
  }

  Future<void> _downloadYouTubeFile(
    DownloadTask task,
    Function(double) onProgress,
  ) async {
    final cleanId = task.url.startsWith('youtube:')
        ? task.url.replaceFirst('youtube:', '')
        : task.song.id.replaceAll('youtube', '');

    debugPrint("📥 [DownloadEngine] ⚡ Resolving YouTube audio stream for '$cleanId' (${task.song.title})...");

    const ytAndroidUA = 'com.google.android.youtube/19.29.1 (Linux; U; Android 11) gzip';
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        followRedirects: true,
        headers: const {
          'User-Agent': ytAndroidUA,
          'Accept-Encoding': 'identity',
        },
        validateStatus: (status) => status != null && status < 400,
      ),
    );
    final cancelToken = CancelToken();
    task.cancelToken = cancelToken;

    String? streamUrl;
    int totalBytes = 0;

    Future<bool> probeStreamUrl(String candidateUrl, String label) async {
      try {
        final probe = await dio.get<List<int>>(
          candidateUrl,
          cancelToken: cancelToken,
          options: Options(
            responseType: ResponseType.bytes,
            headers: const {
              'User-Agent': ytAndroidUA,
              'Range': 'bytes=0-16383',
              'Accept-Encoding': 'identity',
            },
            receiveTimeout: const Duration(seconds: 8),
            validateStatus: (s) => s == 200 || s == 206,
          ),
        );
        if (probe.statusCode == 200 || probe.statusCode == 206) {
          return true;
        }
      } catch (probeErr) {
        if (probeErr is DioException && CancelToken.isCancel(probeErr)) {
          rethrow;
        }
        debugPrint("⚠️ [DownloadEngine] Stream probe failed for $label: $probeErr");
      }
      return false;
    }

    // 1. Instant check via getDeduplicatedStreamInfo (uses player's in-memory cache, 0ms if played!)
    //    Still probe bytes=0-16383 so an expired/403 cached URL falls back cleanly.
    try {
      final cachedInfo = await getDeduplicatedStreamInfo(cleanId, 'high');
      final candidateUrl = cachedInfo.url.toString();
      if (candidateUrl.isNotEmpty && await probeStreamUrl(candidateUrl, 'cache')) {
        streamUrl = candidateUrl;
        totalBytes = cachedInfo.size.totalBytes;
        debugPrint("📥 [DownloadEngine] 🚀 Instant verified stream cache hit (${(totalBytes / 1024 / 1024).toStringAsFixed(1)} MB)");
      }
    } catch (e) {
      debugPrint("⚠️ [DownloadEngine] getDeduplicatedStreamInfo cache miss ($e), trying multi-client manifest fallback...");
    }

    // 2. Fallback via patched multi-client YoutubeExplode manifest with 16 KB 403 probe
    //    so any blocked client URL is skipped immediately (matching AniPlix commit 88273661).
    if (streamUrl == null || streamUrl.isEmpty) {
      final yt = YoutubeExplode();
      try {
        final clientGroups = <List<YoutubeApiClient>?>[
          [YoutubeApiClient.visionOs],
          [YoutubeApiClient.androidSdkless, YoutubeApiClient.android],
          [YoutubeApiClient.ios],
          null, // final fallback: requireWatchPage: true
        ];

        for (final clients in clientGroups) {
          final label = clients?.map((c) => c.toString()).join(',') ?? 'watchPage';
          try {
            final manifest = await yt.videos.streams
                .getManifest(
                  cleanId,
                  requireWatchPage: clients == null,
                  includeHls: false,
                  ytClients: clients,
                )
                .timeout(const Duration(seconds: 12));

            final mp4Audio = manifest.audioOnly
                .where((stream) => stream.container == StreamContainer.mp4)
                .toList();
            StreamInfo? targetStream;
            if (mp4Audio.isNotEmpty) {
              mp4Audio.sort((a, b) => b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond));
              targetStream = mp4Audio.first;
            } else if (manifest.audioOnly.isNotEmpty) {
              targetStream = manifest.audioOnly.withHighestBitrate();
            } else if (manifest.muxed.isNotEmpty) {
              targetStream = manifest.muxed.first;
            }

            if (targetStream == null) continue;
            final candidateUrl = targetStream.url.toString();

            if (await probeStreamUrl(candidateUrl, label)) {
              streamUrl = candidateUrl;
              totalBytes = targetStream.size.totalBytes;
              debugPrint("📥 [DownloadEngine] ✅ Verified stream URL ($label, ${(totalBytes / 1024 / 1024).toStringAsFixed(1)} MB)");
              break;
            }
          } catch (e) {
            debugPrint("⚠️ [DownloadEngine] Manifest failed for $label: $e");
          }
        }
      } finally {
        yt.close();
      }
    }

    if (streamUrl == null || streamUrl.isEmpty) {
      throw Exception("Could not resolve playable/downloadable stream URL for YouTube track $cleanId");
    }

    // 3. Fast direct Dio download with Range-resuming & 2 MB chunked slices
    final targetFile = File(task.targetPath);
    final tempFile = File('${task.targetPath}.temp');

    // Clean legacy temp file in cache directory if any
    try {
      final tempDir = await getTemporaryDirectory();
      final oldTemp = File('${tempDir.path}/${p.basename(task.targetPath)}.temp');
      if (await oldTemp.exists()) await oldTemp.delete();
    } catch (_) {}

    int existingBytes = 0;
    if (await tempFile.exists()) {
      existingBytes = await tempFile.length();
      if (task.lastProgress <= 0 && existingBytes > 0) {
        await tempFile.delete();
        existingBytes = 0;
      }
    }

    if (totalBytes > 0 && existingBytes >= totalBytes) {
      debugPrint("📥 [DownloadEngine] ⚡ YouTube Audio already fully downloaded in temp ($existingBytes / $totalBytes bytes). Finalizing...");
      onProgress(1.0);
      await _moveFile(tempFile, targetFile);
      return;
    }

    int lastProgressMs = 0;
    void emitProgress(int received, int total, {bool force = false}) {
      if (total <= 0) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (!force && now - lastProgressMs < 90) return;
      lastProgressMs = now;
      onProgress(min(received / total, 1.0));
    }

    // Use fast chunked Range requests (2 MB slices) to bypass YouTube single-stream throttling.
    if (totalBytes > 0) {
      const chunkSize = 2 * 1024 * 1024;
      final ranges = <(int, int)>[];
      for (int start = existingBytes; start < totalBytes; start += chunkSize) {
        final end = min(start + chunkSize - 1, totalBytes - 1);
        ranges.add((start, end));
      }

      RandomAccessFile? raf = await tempFile.open(
        mode: existingBytes > 0 ? FileMode.append : FileMode.write,
      );
      int receivedBytes = existingBytes;
      emitProgress(receivedBytes, totalBytes, force: true);

      try {
        for (final (start, end) in ranges) {
          if (task.isCancelled) {
            cancelToken.cancel("Cancelled");
            break;
          }
          if (task.isPaused) {
            cancelToken.cancel("Paused");
            break;
          }

          final resp = await dio.get<List<int>>(
            streamUrl,
            cancelToken: cancelToken,
            options: Options(
              responseType: ResponseType.bytes,
              headers: {
                'Range': 'bytes=$start-$end',
                'Accept-Encoding': 'identity',
              },
              receiveTimeout: const Duration(seconds: 30),
            ),
            onReceiveProgress: (count, _) {
              emitProgress(receivedBytes + count, totalBytes);
            },
          );

          final bytes = resp.data;
          if (bytes == null || bytes.isEmpty) {
            throw Exception('Empty chunk received for range $start-$end');
          }
          if (resp.statusCode == 200 && existingBytes > 0) {
            // Server ignored Range and returned the full body: rewrite cleanly once.
            await raf.setPosition(0);
            await raf.truncate(0);
            await raf.writeFrom(bytes);
            receivedBytes = bytes.length;
            emitProgress(receivedBytes, totalBytes, force: true);
            break;
          }
          await raf.writeFrom(bytes);
          receivedBytes += bytes.length;
          emitProgress(receivedBytes, totalBytes, force: true);
          if (resp.statusCode == 200 && receivedBytes >= totalBytes) {
            break;
          }
        }
        await raf.flush();
      } on DioException catch (dioErr) {
        if (dioErr.response?.statusCode == 416) {
          debugPrint("⚠️ [DownloadEngine] HTTP 416 Range Not Satisfiable ($existingBytes bytes). Clearing corrupt/complete temp file.");
          await raf.close();
          raf = null;
          if (await tempFile.exists()) await tempFile.delete();
          task.lastProgress = 0.0;
          rethrow;
        }
        if (CancelToken.isCancel(dioErr)) {
          if (task.isCancelled) {
            await raf.close();
            raf = null;
            if (await tempFile.exists()) await tempFile.delete();
            throw const _CancelException();
          }
          if (task.isPaused) {
            throw const _PauseException();
          }
        }
        rethrow;
      } finally {
        if (raf != null) {
          await raf.close();
        }
      }

      if (task.isCancelled) {
        if (await tempFile.exists()) await tempFile.delete();
        throw const _CancelException();
      }
      if (task.isPaused) {
        throw const _PauseException();
      }

      emitProgress(totalBytes, totalBytes, force: true);
      await _moveFile(tempFile, targetFile);
      debugPrint("📥 [DownloadEngine] ✅ YouTube audio downloaded fast (chunked) to: ${targetFile.path}");
      return;
    }

    IOSink? sink;
    try {
      final response = await dio.get<ResponseBody>(
        streamUrl,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            'Accept-Encoding': 'identity',
            if (existingBytes > 0) 'Range': 'bytes=$existingBytes-',
          },
          receiveTimeout: const Duration(seconds: 60),
        ),
      );

      final isPartial = response.statusCode == 206;
      final contentLength =
          int.tryParse(response.headers.value('content-length') ?? '') ?? 0;
      final effectiveTotal = isPartial
          ? (existingBytes + contentLength)
          : (totalBytes > 0 ? totalBytes : contentLength);

      if (!isPartial && existingBytes > 0) {
        existingBytes = 0;
        if (await tempFile.exists()) await tempFile.delete();
      }

      sink = tempFile.openWrite(
        mode: isPartial ? FileMode.append : FileMode.write,
      );
      int receivedBytes = existingBytes;

      emitProgress(receivedBytes, effectiveTotal, force: true);

      await for (final chunk in response.data!.stream) {
        if (task.isCancelled) {
          cancelToken.cancel("Cancelled");
          break;
        }
        if (task.isPaused) {
          cancelToken.cancel("Paused");
          break;
        }
        sink.add(chunk);
        receivedBytes += chunk.length;
        emitProgress(receivedBytes, effectiveTotal);
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (task.isCancelled) {
        if (await tempFile.exists()) await tempFile.delete();
        throw const _CancelException();
      }
      if (task.isPaused) {
        throw const _PauseException();
      }
    } on DioException catch (dioErr) {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {}
      }
      if (dioErr.response?.statusCode == 416) {
        debugPrint("⚠️ [DownloadEngine] HTTP 416 Range Not Satisfiable ($existingBytes bytes). Clearing corrupt/complete temp file.");
        if (await tempFile.exists()) await tempFile.delete();
        task.lastProgress = 0.0;
      }
      if (CancelToken.isCancel(dioErr)) {
        if (task.isCancelled) {
          if (await tempFile.exists()) await tempFile.delete();
          throw const _CancelException();
        }
        if (task.isPaused) {
          throw const _PauseException();
        }
      }
      rethrow;
    } catch (e) {
      if (sink != null) {
        try {
          await sink.close();
        } catch (_) {}
      }
      rethrow;
    }

    await _moveFile(tempFile, targetFile);
    debugPrint("📥 [DownloadEngine] 🚀 YouTube Audio downloaded and saved instantly to: ${targetFile.path}");
  }
}
