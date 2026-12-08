import 'dart:developer';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/services/player/ytstream_source.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
enum RingtoneTargetType {
  ringtone(1),     // RingtoneManager.TYPE_RINGTONE
  notification(2), // RingtoneManager.TYPE_NOTIFICATION
  alarm(4);        // RingtoneManager.TYPE_ALARM

  final int rawValue;
  const RingtoneTargetType(this.rawValue);
}

class RingtoneService {
  RingtoneService._internal();
  static final RingtoneService instance = RingtoneService._internal();

  static const MethodChannel _channel =
      MethodChannel('com.devstudio.aniplix/ringtone');
  final Dio _dio = Dio();

  /// Check if the app has permission to write system settings (Android 6.0+)
  Future<bool> canWriteSettings() async {
    try {
      final res = await _channel.invokeMethod<bool>('canWriteSettings');
      return res ?? true;
    } catch (e) {
      log("canWriteSettings error: $e", name: "RingtoneService");
      return true;
    }
  }

  /// Launch Android system settings to allow 'Modify System Settings'
  Future<void> requestWriteSettings() async {
    try {
      await _channel.invokeMethod('requestWriteSettings');
    } catch (e) {
      log("requestWriteSettings error: $e", name: "RingtoneService");
    }
  }

  /// Open device ringtone picker or sound settings
  Future<void> openRingtoneSettings({String? uri}) async {
    try {
      await _channel.invokeMethod('openRingtoneSettings', {'uri': uri});
    } catch (e) {
      log("openRingtoneSettings error: $e", name: "RingtoneService");
    }
  }

  /// Download and cache source audio file if not already stored locally
  Future<File?> prepareAudioFile(
    MediaItemModel song, {
    Function(double progress, String status)? onProgress,
  }) async {
    try {
      final cacheDir = await getTemporaryDirectory();
      final cleanId = song.id.replaceAll('youtube', '');
      final targetFile = File('${cacheDir.path}/ringtone_src_$cleanId.m4a');

      if (targetFile.existsSync() && targetFile.lengthSync() > 50000) {
        onProgress?.call(1.0, tr.tAudioReady);
        return targetFile;
      }

      onProgress?.call(0.1, tr.tFetchingAudioStream);

      String? streamUrl;
      final isYt = song.id.contains('youtube') || !song.id.startsWith('http');
      if (isYt) {
        final streamInfo = await getDeduplicatedStreamInfo(cleanId, 'high');
        streamUrl = streamInfo.url.toString();
      } else {
        streamUrl = song.extras?['url'] as String? ??
            song.extras?['streaming_url'] as String? ??
            (song.id.startsWith('http') ? song.id : null);
      }

      if (streamUrl == null || streamUrl.isEmpty) {
        throw Exception("Could not resolve stream URL for ringtone");
      }

      onProgress?.call(0.3, tr.tDownloadingAudio);

      final tempFile = File('${cacheDir.path}/temp_ringtone_$cleanId.tmp');
      if (tempFile.existsSync()) tempFile.deleteSync();

      await _dio.download(
        streamUrl,
        tempFile.path,
        onReceiveProgress: (rec, total) {
          if (total > 0) {
            final p = 0.3 + (rec / total) * 0.6;
            onProgress?.call(p, tr.tDownloadingbdda('${(p * 100).toInt()}'));
          }
        },
      );

      if (targetFile.existsSync()) targetFile.deleteSync();
      await tempFile.rename(targetFile.path);

      onProgress?.call(1.0, tr.tReadyToTrim);
      return targetFile;
    } catch (e) {
      log("Failed to prepare ringtone audio: $e", name: "RingtoneService");
      return null;
    }
  }

  /// Slices audio losslessly via Android native MediaExtractor/MediaMuxer and applies as system ringtone
  Future<Map<String, dynamic>> trimAndSetRingtone({
    required String inputPath,
    required int startMs,
    required int endMs,
    required String title,
    required String artist,
    RingtoneTargetType type = RingtoneTargetType.ringtone,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'trimAndSetRingtone',
        {
          'inputPath': inputPath,
          'startMs': startMs,
          'endMs': endMs,
          'title': title,
          'artist': artist,
          'ringtoneType': type.rawValue,
        },
      );

      return result ?? {'success': false, 'uri': null, 'canWrite': false};
    } catch (e) {
      log("trimAndSetRingtone channel error: $e", name: "RingtoneService");
      return {'success': false, 'error': e.toString(), 'canWrite': false};
    }
  }
}
