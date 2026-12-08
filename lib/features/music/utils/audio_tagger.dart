import 'dart:io';
import 'dart:developer';
import 'package:http/http.dart' as http;
import 'package:metadata_god/metadata_god.dart';
import 'package:mime/mime.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

class AudioMetadata {
  final String title;
  final String artist;
  final String album;
  final String artworkUrl;
  Duration? duration;

  AudioMetadata({
    required this.title,
    required this.artist,
    required this.album,
    required this.artworkUrl,
    this.duration,
  });
}

class AudioTagger {
  static Future<void>? _metadataInitFuture;
  static bool _metadataReady = false;

  static Future<bool> _ensureMetadataReady() async {
    if (_metadataReady) return true;
    _metadataInitFuture ??= MetadataGod.initialize();

    try {
      await _metadataInitFuture;
      _metadataReady = true;
      return true;
    } catch (e) {
      log('Metadata tagging unavailable: $e', name: 'AudioTagger');
      _metadataInitFuture = null;
      return false;
    }
  }

  static Future<void> writeTags(String filePath, AudioMetadata metadata) async {
    File? tempArtworkFile;
    try {
      if (!await _ensureMetadataReady()) return;

      final response = await http
          .get(Uri.parse(metadata.artworkUrl))
          .timeout(const Duration(seconds: 4));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception("Failed to download artwork: ${response.statusCode}");
      }
      final tempDir = await getTemporaryDirectory();
      final artworkName =
          'artwork_${DateTime.now().millisecondsSinceEpoch}.jpg';
      tempArtworkFile = File(path.join(tempDir.path, artworkName));
      await tempArtworkFile.writeAsBytes(response.bodyBytes);

      final coverArt = Picture(
        data: await tempArtworkFile.readAsBytes(),
        mimeType: lookupMimeType(tempArtworkFile.path) ?? 'image/jpeg',
      );

      await MetadataGod.writeMetadata(
        file: filePath,
        metadata: Metadata(
          title: metadata.title,
          artist: metadata.artist,
          album: metadata.album,
          albumArtist: metadata.artist,
          picture: coverArt,
          durationMs: metadata.duration?.inMilliseconds.toDouble(),
        ),
      );
    } catch (e) {
      // Tagging is optional - don't throw
    } finally {
      try {
        if (tempArtworkFile != null && await tempArtworkFile.exists()) {
          await tempArtworkFile.delete();
        }
      } catch (e) {
        // Temporary artwork cleanup is best-effort.
      }
    }
  }
}
