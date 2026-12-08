import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

class YouTubeStreamCache {
  YouTubeStreamCache._();
  static final YouTubeStreamCache instance = YouTubeStreamCache._();

  static const int maxCacheBytes = 500 * 1024 * 1024; // 500 MB LRU cap
  Directory? _cacheDir;

  Future<Directory> _getDir() async {
    if (_cacheDir != null && await _cacheDir!.exists()) {
      return _cacheDir!;
    }
    final base = await getApplicationCacheDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}yt_audio_cache');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cacheDir = dir;
    return dir;
  }

  String _safeKey(String videoId, String quality) {
    final cleanId = videoId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    final cleanQ = quality.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    return '${cleanId}_$cleanQ';
  }

  Future<StreamAudioResponse?> tryServeFromCache({
    required String videoId,
    required String quality,
    int? start,
    int? end,
  }) async {
    try {
      final dir = await _getDir();
      final key = _safeKey(videoId, quality);
      final audioFile = File('${dir.path}${Platform.pathSeparator}$key.audio');
      final metaFile = File('${dir.path}${Platform.pathSeparator}$key.meta.json');
      if (!await audioFile.exists() || !await metaFile.exists()) return null;

      final meta = jsonDecode(await metaFile.readAsString()) as Map<String, dynamic>;
      final totalBytes = (meta['totalBytes'] as num?)?.toInt() ?? 0;
      final mime = (meta['mime'] as String?) ?? 'audio/mp4';
      final fileLen = await audioFile.length();
      if (totalBytes <= 0 || fileLen != totalBytes) return null;

      // Touch modified time for LRU
      unawaited(audioFile.setLastModified(DateTime.now()).catchError((_) => audioFile));

      final first = start ?? 0;
      final targetEnd = (end != null && end < totalBytes) ? end : totalBytes - 1;
      if (first > targetEnd || first < 0) return null;

      return StreamAudioResponse(
        sourceLength: totalBytes,
        contentLength: targetEnd - first + 1,
        offset: first,
        stream: audioFile.openRead(first, targetEnd + 1),
        contentType: mime,
      );
    } catch (e) {
      debugPrint('[YouTubeStreamCache] tryServeFromCache error: $e');
      return null;
    }
  }

  /// Tees a full-length (start == 0) stream to a .part file and promotes it
  /// to .audio once all [totalBytes] have been written.
  Stream<List<int>> teeToCache({
    required String videoId,
    required String quality,
    required int totalBytes,
    required String mime,
    required int startOffset,
    required int expectedEndIncl,
    required Stream<List<int>> source,
  }) {
    // Only cache when streaming from byte 0 through the end of the track.
    if (startOffset != 0 || expectedEndIncl < totalBytes - 1 || totalBytes <= 0) {
      return source;
    }

    final controller = StreamController<List<int>>();
    IOSink? sink;
    File? partFile;
    File? finalFile;
    File? metaFile;
    int written = 0;
    bool aborted = false;

    () async {
      try {
        final dir = await _getDir();
        final key = _safeKey(videoId, quality);
        partFile = File('${dir.path}${Platform.pathSeparator}$key.part');
        finalFile = File('${dir.path}${Platform.pathSeparator}$key.audio');
        metaFile = File('${dir.path}${Platform.pathSeparator}$key.meta.json');
        if (await finalFile!.exists() && await finalFile!.length() == totalBytes) {
          // Already cached; just pass through
          await controller.addStream(source);
          await controller.close();
          return;
        }
        sink = partFile!.openWrite();

        await for (final chunk in source) {
          if (!aborted && sink != null) {
            sink!.add(chunk);
            written += chunk.length;
          }
          controller.add(chunk);
        }

        if (!aborted && sink != null) {
          await sink!.flush();
          await sink!.close();
          sink = null;
          if (written == totalBytes) {
            if (await finalFile!.exists()) await finalFile!.delete();
            await partFile!.rename(finalFile!.path);
            await metaFile!.writeAsString(jsonEncode({
              'totalBytes': totalBytes,
              'mime': mime,
              'cachedAt': DateTime.now().toIso8601String(),
            }));
            unawaited(_enforceCacheLimit(dir));
          } else {
            await partFile!.delete().catchError((_) => partFile!);
          }
        }
        await controller.close();
      } catch (e) {
        aborted = true;
        try {
          await sink?.close();
        } catch (_) {}
        try {
          if (partFile != null && await partFile!.exists()) {
            await partFile!.delete();
          }
        } catch (_) {}
        if (!controller.isClosed) {
          controller.addError(e);
          await controller.close();
        }
      }
    }();

    controller.onCancel = () {
      aborted = true;
      sink?.close().catchError((_) {});
      if (written < totalBytes) {
        partFile?.delete().catchError((_) => partFile!);
      }
    };

    return controller.stream;
  }

  Future<void> _enforceCacheLimit(Directory dir) async {
    try {
      final entries = <FileSystemEntity>[];
      await for (final e in dir.list()) {
        if (e is File && e.path.endsWith('.audio')) {
          entries.add(e);
        }
      }
      final files = entries.cast<File>();
      final stats = <File, FileStat>{};
      int total = 0;
      for (final f in files) {
        final st = await f.stat();
        stats[f] = st;
        total += st.size;
      }
      if (total <= maxCacheBytes) return;

      files.sort((a, b) => stats[a]!.modified.compareTo(stats[b]!.modified));
      for (final f in files) {
        if (total <= maxCacheBytes) break;
        final sz = stats[f]!.size;
        await f.delete().catchError((_) => f);
        final meta = File(f.path.replaceAll('.audio', '.meta.json'));
        if (await meta.exists()) {
          await meta.delete().catchError((_) => meta);
        }
        total -= sz;
      }
    } catch (_) {}
  }

  Future<int> getCacheSizeBytes() async {
    try {
      final dir = await _getDir();
      int total = 0;
      await for (final e in dir.list()) {
        if (e is File) {
          total += await e.length();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<void> clearCache() async {
    try {
      final dir = await _getDir();
      if (await dir.exists()) {
        await for (final e in dir.list()) {
          await e.delete(recursive: true).catchError((_) => e);
        }
      }
    } catch (_) {}
  }
}
