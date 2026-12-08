import 'dart:io';
import 'dart:developer';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';

class EmbeddedLyricsService {
  static final EmbeddedLyricsService instance = EmbeddedLyricsService._();
  EmbeddedLyricsService._();

  /// Attempts to find local lyrics (sidecar .lrc or embedded tags) for [filePath].
  /// Returns a [Lyrics] object if found, or `null` to trigger online fallback.
  Future<Lyrics?> getLocalLyrics({
    required String filePath,
    required String title,
    required String artist,
    String? mediaId,
  }) async {
    if (filePath.isEmpty) return null;

    try {
      final file = File(filePath);
      if (!await file.exists()) return null;

      // 1. Check for sidecar .lrc file in the same directory
      final String parentDir = file.parent.path;
      final String baseName = file.path.substring(0, file.path.lastIndexOf('.'));
      final File directSidecar = File('$baseName.lrc');
      final File folderSidecar = File('$parentDir/lyrics.lrc');

      File? targetLrcFile;
      if (await directSidecar.exists()) {
        targetLrcFile = directSidecar;
      } else if (await folderSidecar.exists()) {
        targetLrcFile = folderSidecar;
      }

      if (targetLrcFile != null) {
        final lrcContent = await targetLrcFile.readAsString();
        if (lrcContent.trim().isNotEmpty) {
          log("Found local sidecar .lrc lyrics: ${targetLrcFile.path}", name: "EmbeddedLyricsService");
          return Lyrics(
            id: mediaId ?? filePath,
            artist: artist,
            title: title,
            lyricsPlain: _extractPlainFromLrc(lrcContent),
            lyricsSynced: lrcContent,
            provider: LyricsProvider.sidecar,
            mediaID: mediaId,
          );
        }
      }
    } catch (e) {
      log("Error checking local lyrics: $e", name: "EmbeddedLyricsService");
    }

    return null;
  }

  String _extractPlainFromLrc(String lrcContent) {
    return lrcContent
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'\[\d{2}:\d{2}\.\d{2,3}\]'), '').trim())
        .where((text) => text.isNotEmpty)
        .join('\n');
  }
}
