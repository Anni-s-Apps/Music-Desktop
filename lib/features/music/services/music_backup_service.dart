import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/global_db.dart';
import 'package:share_plus/share_plus.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class MusicBackupService {
  MusicBackupService._();

  static const String _backupType = 'aniplix_music_backup';
  static const int _backupVersion = 1;

  /// Exports and shares a single local playlist as an importable JSON file.
  static Future<bool> shareSinglePlaylistJson(String playlistName) async {
    try {
      final info = await MusicDBService.getPlaylistInfo(playlistName);
      final items =
          await MusicDBService.getPlaylistItemsByName(playlistName) ?? [];

      final payload = {
        'version': _backupVersion,
        'type': _backupType,
        'exportedAt': DateTime.now().toIso8601String(),
        'playlists': [
          {
            'playlistName': playlistName,
            'description': info?.description ?? '',
            'artURL': info?.artURL ?? '',
            'songs': items.map((song) => song.toMap()).toList(),
          }
        ],
      };

      final safeName = playlistName
          .replaceAll(RegExp(r'[^\w\s-]+'), '')
          .trim()
          .replaceAll(RegExp(r'\s+'), '_');
      final fileName =
          '${safeName.isEmpty ? 'playlist' : safeName}_anrit_playlist.json';
      final encoded = const JsonEncoder.withIndent('  ').convert(payload);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsString(encoded, flush: true);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/json')],
        subject: playlistName,
      );
      return true;
    } catch (e) {
      debugPrint('[MusicBackupService] Failed to share single playlist: $e');
      return false;
    }
  }

  /// Exports all user-created playlists to a single JSON string/file.
  /// Skips: downloads, recently played, Liked, saved albums, and any playlist
  /// saved from an external online source (JioSaavn, YouTube, Spotify…).
  static Future<String?> exportPlaylistsToJson() async {
    try {
      final userPlaylists = await MusicDBService.getUserPlaylists();
      final List<Map<String, dynamic>> exportedPlaylists = [];

      for (final playlist in userPlaylists) {
        final items = await MusicDBService.getPlaylistItemsByName(playlist.playlistName) ?? [];

        exportedPlaylists.add({
          'playlistName': playlist.playlistName,
          'description': playlist.description ?? '',
          'artURL': playlist.imgUrl ?? '',
          'songs': items.map((song) => song.toMap()).toList(),
        });
      }

      final payload = {
        'version': _backupVersion,
        'type': _backupType,
        'exportedAt': DateTime.now().toIso8601String(),
        'playlists': exportedPlaylists,
      };

      final fileName = 'aniplix_playlists_backup_${DateTime.now().millisecondsSinceEpoch}.json';
      final encoded = const JsonEncoder.withIndent('  ').convert(payload);
      final bytes = Uint8List.fromList(utf8.encode(encoded));

      if (Platform.isAndroid || Platform.isIOS) {
        final savedPath = await FilePicker.platform.saveFile(
          dialogTitle: tr.tExportAniplixPlaylists,
          fileName: fileName,
          type: FileType.custom,
          allowedExtensions: const ['json'],
          bytes: bytes,
        );
        if (savedPath != null) return savedPath;
        // Fallback
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/$fileName');
        await file.writeAsBytes(bytes, flush: true);
        return file.path;
      }

      final selectedPath = await FilePicker.platform.saveFile(
        dialogTitle: tr.tExportAniplixPlaylists,
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      final path = selectedPath ?? '${(await getApplicationDocumentsDirectory()).path}/$fileName';
      await File(path).writeAsBytes(bytes, flush: true);
      return path;
    } catch (e) {
      debugPrint('Error exporting playlists: $e');
      return null;
    }
  }

  /// Exports a single playlist as M3U string/file.
  static Future<String?> exportPlaylistToM3u(String playlistName) async {
    try {
      final items = await MusicDBService.getPlaylistItemsByName(playlistName) ?? [];
      final info = await MusicDBService.getPlaylistInfo(playlistName);

      final buffer = StringBuffer();
      buffer.writeln("#EXTM3U");
      buffer.writeln("#PLAYLIST: $playlistName");
      if (info?.description != null && info!.description!.isNotEmpty) {
        buffer.writeln("#DESCRIPTION: ${info.description}");
      }
      buffer.writeln();

      for (final song in items) {
        final durationSec = song.duration ?? 0;
        final artist = song.artist;
        final title = song.title;
        final album = song.album;
        final genre = song.genre;
        final artURL = song.artURL;
        final urlLine = song.permaURL.isNotEmpty ? song.permaURL : song.streamingURL;

        if (urlLine.isEmpty) continue;

        buffer.writeln("#EXTINF:$durationSec, $artist - $title");
        buffer.writeln("#EXTALB: $album");
        buffer.writeln("#EXTART: $artist");
        buffer.writeln("#EXTGENRE: $genre");
        if (artURL.isNotEmpty) {
          buffer.writeln("#EXTALBUMARTURL: $artURL");
        }
        buffer.writeln(urlLine);
      }

      final fileName = '${playlistName.replaceAll(RegExp(r'[^\w\s-]'), '')}_playlist.m3u';
      final bytes = Uint8List.fromList(utf8.encode(buffer.toString()));

      if (Platform.isAndroid || Platform.isIOS) {
        final savedPath = await FilePicker.platform.saveFile(
          dialogTitle: tr.tExportPlaylistM3udbe0,
          fileName: fileName,
          type: FileType.custom,
          allowedExtensions: const ['m3u', 'm3u8'],
          bytes: bytes,
        );
        if (savedPath != null) return savedPath;
        // Fallback
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/$fileName');
        await file.writeAsBytes(bytes, flush: true);
        return file.path;
      }

      final selectedPath = await FilePicker.platform.saveFile(
        dialogTitle: tr.tExportPlaylistM3udbe0,
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: const ['m3u', 'm3u8'],
      );
      final path = selectedPath ?? '${(await getApplicationDocumentsDirectory()).path}/$fileName';
      await File(path).writeAsBytes(bytes, flush: true);
      return path;
    } catch (e) {
      debugPrint('Error exporting playlist to M3U: $e');
      return null;
    }
  }

  /// Imports from a JSON string directly (for file intent / deep link).
  ///
  /// Supports two formats:
  ///   1. **AniPlix backup** — `type == "aniplix_music_backup"`, `playlists[]`
  ///   2. **Bloomee playlist** — `_meta.generated_by` contains "Bloomee",
  ///      single playlist with `playlistName` + `mediaItems[]`
  static Future<Map<String, dynamic>> importFromJsonString(String content) async {
    debugPrint('📦 [BackupService] importFromJsonString called (${content.length} chars)');
    try {
      final decoded = jsonDecode(content);
      if (decoded is! Map) {
        debugPrint('❌ [BackupService] JSON root is not a Map — cannot import');
        return {'success': false, 'error': 'Invalid JSON format'};
      }

      debugPrint('📦 [BackupService] JSON decoded OK — type: ${decoded['type']}, has _meta: ${decoded.containsKey('_meta')}');

      // ── AniPlix backup format ────────────────────────────────────────────
      if (decoded['type'] == _backupType) {
        debugPrint('📦 [BackupService] Detected: AniPlix backup format');
        return await _importAniPlixFormat(decoded);
      }

      // ── Bloomee playlist format ──────────────────────────────────────────
      final meta = decoded['_meta'];
      final generatedBy = (meta is Map ? meta['generated_by'] : null) as String? ?? '';
      if (generatedBy.contains('Bloomee') ||
          (decoded.containsKey('playlistName') &&
              (decoded.containsKey('mediaItems') || decoded.containsKey('tracks')))) {
        debugPrint('📦 [BackupService] Detected: Bloomee playlist format');
        return await _importBloomeeFormat(decoded);
      }

      debugPrint('❌ [BackupService] Unknown format — no recognized signature found');
      return {'success': false, 'error': 'Unsupported file format. Supported: AniPlix backup, Bloomee playlist'};
    } catch (e, stack) {
      debugPrint('❌ [BackupService] importFromJsonString EXCEPTION: $e');
      debugPrint('❌ [BackupService] Stack: $stack');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Import an AniPlix-format backup (`type == "aniplix_music_backup"`).
  static Future<Map<String, dynamic>> _importAniPlixFormat(Map decoded) async {
    final playlists = decoded['playlists'] as List? ?? [];
    debugPrint('📋 [BackupService] AniPlix: ${playlists.length} playlist(s) to import');
    int importedCount = 0;

    for (final entry in playlists) {
      final entryMap = entry as Map<String, dynamic>;
      final baseName = entryMap['playlistName'] as String? ?? tr.tImportedPlaylist;
      final songsData = entryMap['songs'] as List? ?? [];
      debugPrint('  🎵 Processing playlist "$baseName" with ${songsData.length} songs');

      importedCount += await _mergeOrCreatePlaylist(
        name: baseName,
        desc: entryMap['description'] as String? ?? '',
        artURL: entryMap['artURL'] as String? ?? '',
        songsData: songsData,
      );
    }

    debugPrint('✅ [BackupService] AniPlix import complete — $importedCount playlist(s)');
    return {'success': true, 'count': importedCount, 'type': 'AniPlix'};
  }

  /// Import a Bloomee single-playlist export (supports v1/mediaItems and v2/tracks).
  static Future<Map<String, dynamic>> _importBloomeeFormat(Map decoded) async {
    final name = decoded['playlistName'] as String? ?? tr.tImportedPlaylist;
    List songsData = [];

    if (decoded.containsKey('mediaItems')) {
      // Bloomee v1 format (already matches MediaItemDB)
      songsData = decoded['mediaItems'] as List? ?? [];
      debugPrint('📋 [BackupService] Bloomee v1: playlist "$name" with ${songsData.length} song(s)');
    } else if (decoded.containsKey('tracks')) {
      // Bloomee v2 format (need to map fields)
      final tracks = decoded['tracks'] as List? ?? [];
      debugPrint('📋 [BackupService] Bloomee v2: playlist "$name" with ${tracks.length} track(s)');

      for (final track in tracks) {
        if (track is! Map) continue;

        final mediaIdStr = track['mediaId'] as String? ?? '';
        String source = 'youtube';
        String mediaID = mediaIdStr;

        if (mediaIdStr.contains('::')) {
          final parts = mediaIdStr.split('::');
          if (parts[0].contains('jisaavn')) {
            source = 'saavn';
          } else {
            source = 'youtube';
          }
          mediaID = parts[1];
        } else if (mediaIdStr.contains('jisaavn')) {
          source = 'saavn';
        }

        final artistsList = track['artists'] as List? ?? [];
        final artist = artistsList
            .map((a) => (a is Map ? a['name'] : ''))
            .where((name) => name.isNotEmpty)
            .join(', ');

        final albumMap = track['album'];
        final album = (albumMap is Map ? albumMap['title'] : null) as String? ?? 'Unknown';

        final thumbnailMap = track['thumbnail'];
        String artURL = '';
        if (thumbnailMap is Map) {
          artURL = (thumbnailMap['urlHigh'] ?? thumbnailMap['url'] ?? '') as String;
        }

        final durationMs = track['durationMs'] as int? ?? 0;
        final durationSecs = durationMs ~/ 1000;

        final title = track['title'] as String? ?? 'Unknown';

        songsData.add({
          'title': title,
          'album': album,
          'artist': artist.isNotEmpty ? artist : 'Unknown',
          'artURL': artURL,
          'genre': (track['genre'] as String?) ?? 'Unknown',
          'duration': durationSecs > 0 ? durationSecs : null,
          'mediaID': mediaID,
          'streamingURL': '',
          'source': source,
          'permaURL': source == 'saavn'
              ? 'https://www.jiosaavn.com/song/imported/$mediaID'
              : 'https://www.youtube.com/watch?v=$mediaID',
          'language': (track['language'] as String?) ?? 'Unknown',
          'isLiked': false,
        });
      }
    }

    final importedCount = await _mergeOrCreatePlaylist(
      name: name,
      desc: '',
      artURL: '',
      songsData: songsData,
    );

    debugPrint('✅ [BackupService] Bloomee import complete — $importedCount playlist(s)');
    return {'success': true, 'count': importedCount, 'type': 'Bloomee'};
  }

  /// Creates or merges a playlist, returns 1 on success, 0 on skip.
  static Future<int> _mergeOrCreatePlaylist({
    required String name,
    required String desc,
    required String artURL,
    required List songsData,
  }) async {
    try {
      final existing = await MusicDBService.getPlaylist(name);
      if (existing != null) {
        debugPrint('  ♻️  Playlist "$name" exists — merging songs');
        final existingItems = await MusicDBService.getPlaylistItemsByName(name) ?? [];
        final existingUrls = existingItems.map((s) => s.permaURL).toSet();

        int added = 0;
        for (final songData in songsData) {
          try {
            final item = MediaItemDB.fromMap(Map<String, dynamic>.from(songData as Map));
            if (!existingUrls.contains(item.permaURL)) {
              await MusicDBService.addMediaItem(item, name);
              added++;
            }
          } catch (e) {
            debugPrint('  ⚠️  Skipping malformed song entry: $e');
          }
        }
        debugPrint('  ✅ Merged $added new song(s) into "$name"');
        return 1;
      }

      // Create new playlist
      debugPrint('  ➕ Creating new playlist "$name"');
      await MusicDBService.createPlaylist(name);
      if (desc.isNotEmpty || artURL.isNotEmpty) {
        await MusicDBService.updatePlaylistDetails(name, newDescription: desc, newArtURL: artURL);
      }

      int added = 0;
      for (final songData in songsData) {
        try {
          final item = MediaItemDB.fromMap(Map<String, dynamic>.from(songData as Map));
          await MusicDBService.addMediaItem(item, name);
          added++;
        } catch (e) {
          debugPrint('  ⚠️  Skipping malformed song entry: $e');
        }
      }
      debugPrint('  ✅ Created "$name" with $added song(s)');
      return 1;
    } catch (e) {
      debugPrint('  ❌ Failed to import playlist "$name": $e');
      return 0;
    }
  }


  /// Imports from JSON or M3U file chosen via FilePicker.
  static Future<Map<String, dynamic>> importLibraryFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json', 'm3u', 'm3u8'],
        withData: false,
      );
      final path = result?.files.single.path;
      if (path == null) {
        return {'success': false, 'error': 'No file selected'};
      }

      final file = File(path);
      final normalizedPath = path.toLowerCase();

      if (normalizedPath.endsWith('.json')) {
        final raw = await file.readAsString();
        return await importFromJsonString(raw);
      } else if (normalizedPath.endsWith('.m3u') || normalizedPath.endsWith('.m3u8')) {
        final content = await file.readAsString();
        final parsed = _parseM3u(content);
        final baseName = parsed['playlistName'] as String? ?? tr.tImportedM3u;
        final desc = parsed['description'] as String? ?? '';
        final mediaItems = parsed['mediaItems'] as List<MediaItemDB>? ?? [];

        // Check if playlist already exists
        final existing = await MusicDBService.getPlaylist(baseName);
        if (existing != null) {
          // Merge songs into existing
          final existingItems = await MusicDBService.getPlaylistItemsByName(baseName) ?? [];
          final existingUrls = existingItems.map((s) => s.permaURL).toSet();

          for (final song in mediaItems) {
            if (!existingUrls.contains(song.permaURL)) {
              await MusicDBService.addMediaItem(song, baseName);
            }
          }
          return {'success': true, 'count': 1, 'type': 'M3U', 'playlistName': baseName, 'merged': true};
        }

        await MusicDBService.createPlaylist(baseName);
        if (desc.isNotEmpty) {
          await MusicDBService.updatePlaylistDetails(baseName, newDescription: desc);
        }

        for (final song in mediaItems) {
          await MusicDBService.addMediaItem(song, baseName);
        }

        return {'success': true, 'count': 1, 'type': 'M3U', 'playlistName': baseName};
      }

      return {'success': false, 'error': 'Unsupported file format'};
    } catch (e) {
      debugPrint('Error importing file: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  static Map<String, dynamic> _parseM3u(String content) {
    final lines = content.split('\n').map((e) => e.trim()).toList();
    if (lines.isEmpty || lines.first != '#EXTM3U') {
      throw const FormatException("Invalid M3U file: Missing #EXTM3U header.");
    }

    String? playlistName;
    String? description;
    final List<MediaItemDB> mediaItems = [];

    String currentTitle = 'Unknown Title';
    String currentArtist = 'Unknown Artist';
    String currentAlbum = 'Unknown Album';
    String currentGenre = 'Unknown Genre';
    String currentArtURL = '';
    int currentDuration = 120;

    for (final line in lines) {
      if (line.isEmpty) continue;

      if (line.startsWith('#PLAYLIST:')) {
        playlistName = line.substring(10).trim();
      } else if (line.startsWith('#DESCRIPTION:')) {
        description = line.substring(13).trim();
      } else if (line.startsWith('#EXTINF:')) {
        final infoPart = line.substring(8);
        final parts = infoPart.split(',');
        if (parts.isNotEmpty) {
          final durPart = parts[0].trim();
          currentDuration = int.tryParse(durPart) ?? 120;
          if (parts.length > 1) {
            final titleArtistPart = parts[1].trim();
            final artistTitleSplit = titleArtistPart.split(' - ');
            if (artistTitleSplit.length > 1) {
              currentArtist = artistTitleSplit[0];
              currentTitle = artistTitleSplit[1];
            } else {
              currentTitle = titleArtistPart;
            }
          }
        }
      } else if (line.startsWith('#EXTALB:')) {
        currentAlbum = line.substring(8).trim();
      } else if (line.startsWith('#EXTART:')) {
        currentArtist = line.substring(8).trim();
      } else if (line.startsWith('#EXTGENRE:')) {
        currentGenre = line.substring(10).trim();
      } else if (line.startsWith('#EXTALBUMARTURL:')) {
        currentArtURL = line.substring(16).trim();
      } else if (!line.startsWith('#')) {
        final urlLine = line;
        // Construct MediaItemDB
        // Construct stable mediaID
        final mediaID = 'imported_${DateTime.now().microsecondsSinceEpoch}_${urlLine.hashCode}';
        final song = MediaItemDB(
          title: currentTitle,
          album: currentAlbum,
          artist: currentArtist,
          artURL: currentArtURL,
          genre: currentGenre,
          mediaID: mediaID,
          streamingURL: urlLine,
          permaURL: urlLine,
          duration: currentDuration,
          language: 'Unknown',
          isLiked: false,
          source: urlLine.contains('youtube') ? 'Youtube' : 'Saavn',
        );
        mediaItems.add(song);

        // Reset fields
        currentTitle = 'Unknown Title';
        currentArtist = 'Unknown Artist';
        currentAlbum = 'Unknown Album';
        currentGenre = 'Unknown Genre';
        currentArtURL = '';
        currentDuration = 120;
      }
    }

    return {
      'playlistName': playlistName,
      'description': description,
      'mediaItems': mediaItems,
    };
  }
}
