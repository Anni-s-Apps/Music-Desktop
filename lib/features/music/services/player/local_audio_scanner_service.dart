import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:metadata_god/metadata_god.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';

class LocalAudioTrack {
  final String path;
  final String title;
  final String artist;
  final String extension;
  final int sizeBytes;
  final DateTime modified;
  final Uint8List? artworkBytes;
  final String? artUrl;

  const LocalAudioTrack({
    required this.path,
    required this.title,
    required this.artist,
    required this.extension,
    required this.sizeBytes,
    required this.modified,
    this.artworkBytes,
    this.artUrl,
  });

  MediaItemModel toMediaItemModel() {
    return MediaItemModel(
      id: 'local_${path.hashCode.abs()}',
      title: title,
      artist: artist,
      album: 'On Device',
      artUri: (artUrl != null && artUrl!.isNotEmpty)
          ? Uri.tryParse(artUrl!)
          : (artworkBytes != null
              ? Uri.dataFromBytes(artworkBytes!, mimeType: 'image/jpeg')
              : null),
      extras: {
        'url': path,
        'source': 'local',
        'isLocal': true,
        'ext': extension,
      },
    );
  }
}

class LocalAudioScannerService {
  LocalAudioScannerService._();
  static final LocalAudioScannerService instance = LocalAudioScannerService._();

  static const Set<String> audioExtensions = {
    '.mp3',
    '.m4a',
    '.flac',
    '.wav',
    '.ogg',
    '.aac',
    '.opus',
  };

  static const String _customFoldersKey = 'localAudioCustomFolders';

  Future<bool> ensurePermissions() async {
    return true;
  }

  Future<List<String>> getCustomFolders() async {
    final raw = await MusicDBService.getSettingStr(_customFoldersKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => e.toString()).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> addCustomFolder(String dirPath) async {
    final existing = await getCustomFolders();
    if (!existing.contains(dirPath)) {
      existing.add(dirPath);
      await MusicDBService.putSettingStr(_customFoldersKey, jsonEncode(existing));
    }
  }

  Future<List<Directory>> _defaultDirectories() async {
    final dirs = <Directory>[];
    if (Platform.isAndroid) {
      for (final path in [
        '/storage/emulated/0/Music',
        '/storage/emulated/0/Download',
        '/storage/emulated/0/Downloads',
      ]) {
        final d = Directory(path);
        if (await d.exists()) dirs.add(d);
      }
    } else if (Platform.isWindows) {
      final home = Platform.environment['USERPROFILE'];
      if (home != null && home.isNotEmpty) {
        for (final sub in ['Music', 'Downloads']) {
          final d = Directory(p.join(home, sub));
          if (await d.exists()) dirs.add(d);
        }
      }
    } else {
      final docs = await getApplicationDocumentsDirectory();
      dirs.add(docs);
    }

    for (final custom in await getCustomFolders()) {
      final d = Directory(custom);
      if (await d.exists()) dirs.add(d);
    }
    return dirs;
  }

  Future<Map<String, Map<String, String>>> _buildDbMetaLookup() async {
    final map = <String, Map<String, String>>{};
    try {
      final saved = await MusicDBService.getDownloadedSongs();
      for (final d in saved) {
        final info = {
          'title': d.title,
          'artist': d.artist ?? '',
          'artUrl': d.artUri?.toString() ?? '',
        };
        final urlPath = (d.extras?['url'] as String?) ?? '';
        if (urlPath.isNotEmpty) {
          map[p.basenameWithoutExtension(urlPath).toLowerCase()] = info;
        }
        if (d.id.isNotEmpty) {
          map[d.id.toLowerCase()] = info;
        }
      }
    } catch (_) {}
    return map;
  }

  static bool _looksLikeRawId(String s) {
    final t = s.trim();
    if (t.isEmpty) return true;
    // YouTube video IDs (11 chars, no spaces) or generic hash/IDs without spaces
    return !t.contains(' ') && RegExp(r'^[A-Za-z0-9_-]{8,16}$').hasMatch(t);
  }

  Future<LocalAudioTrack> _fileToTrack(
    File file,
    FileStat stat,
    Map<String, Map<String, String>> dbLookup,
  ) async {
    final ext = p.extension(file.path).toLowerCase();
    final baseName = p.basenameWithoutExtension(file.path).trim();
    String title = baseName;
    String artist = 'On Device';
    String? albumTag;
    Uint8List? artworkBytes;
    String? artUrl;

    final dashIdx = baseName.indexOf(' - ');
    if (dashIdx > 0 && dashIdx + 3 < baseName.length) {
      artist = baseName.substring(0, dashIdx).trim();
      title = baseName.substring(dashIdx + 3).trim();
    }

    // 1. Read embedded ID3 / MP4 tags via MetadataGod
    try {
      final meta = await MetadataGod.readMetadata(file: file.path);
      if (meta.title != null && meta.title!.trim().isNotEmpty) {
        title = meta.title!.trim();
      }
      if (meta.artist != null && meta.artist!.trim().isNotEmpty) {
        artist = meta.artist!.trim();
      }
      if (meta.album != null && meta.album!.trim().isNotEmpty) {
        albumTag = meta.album!.trim();
      }
      if (meta.picture != null && meta.picture!.data.isNotEmpty) {
        artworkBytes = meta.picture!.data;
      }
    } catch (_) {}

    // 2. Enrich from MusicDBService downloaded metadata (matches filename or YouTube ID)
    final dbHit = dbLookup[baseName.toLowerCase()];
    if (dbHit != null) {
      if ((title == baseName || _looksLikeRawId(title)) &&
          (dbHit['title']?.isNotEmpty ?? false) &&
          !_looksLikeRawId(dbHit['title']!)) {
        title = dbHit['title']!;
      }
      if ((artist == 'On Device' || artist.isEmpty) &&
          (dbHit['artist']?.isNotEmpty ?? false)) {
        artist = dbHit['artist']!;
      }
      if ((dbHit['artUrl']?.isNotEmpty ?? false)) {
        artUrl = dbHit['artUrl'];
      }
    }

    // 3. Fallback: if title is still a raw YouTube ID (e.g. "Hx4XFGlMW1Q")
    //    and artist holds "<Song> by <Artist>" (e.g. "khasaara by harmeeet"), split it.
    if (title == baseName || _looksLikeRawId(title)) {
      final byMatch = RegExp(r'^(.+?)\s+by\s+(.+)$', caseSensitive: false).firstMatch(artist);
      if (byMatch != null) {
        final parsedTitle = byMatch.group(1)!.trim();
        final parsedArtist = byMatch.group(2)!.trim();
        if (parsedTitle.isNotEmpty) {
          title = parsedTitle;
          artist = parsedArtist.isNotEmpty ? parsedArtist : artist;
        }
      } else if (albumTag != null &&
          albumTag.isNotEmpty &&
          !_looksLikeRawId(albumTag) &&
          albumTag.toLowerCase() != 'on device' &&
          albumTag.toLowerCase() != 'youtube') {
        title = albumTag;
      } else if (artist != 'On Device' && artist.isNotEmpty && !_looksLikeRawId(artist)) {
        title = artist;
      }
    }

    return LocalAudioTrack(
      path: file.path,
      title: title.isEmpty ? baseName : title,
      artist: artist.isEmpty ? 'On Device' : artist,
      extension: ext.replaceFirst('.', '').toUpperCase(),
      sizeBytes: stat.size,
      modified: stat.modified,
      artworkBytes: artworkBytes,
      artUrl: artUrl,
    );
  }

  Future<List<LocalAudioTrack>> scanDeviceAudio() async {
    final granted = await ensurePermissions();
    if (!granted) return [];

    final dirs = await _defaultDirectories();
    final dbLookup = await _buildDbMetaLookup();
    final seenPaths = <String>{};
    final tracks = <LocalAudioTrack>[];

    for (final dir in dirs) {
      try {
        await for (final entity in dir.list(recursive: true, followLinks: false)) {
          if (entity is! File) continue;
          final ext = p.extension(entity.path).toLowerCase();
          if (!audioExtensions.contains(ext)) continue;
          if (!seenPaths.add(entity.path)) continue;
          try {
            final stat = await entity.stat();
            if (stat.size < 4096) continue;
            tracks.add(await _fileToTrack(entity, stat, dbLookup));
          } catch (_) {}
        }
      } catch (e) {
        debugPrint('[LocalAudioScanner] skip ${dir.path}: $e');
      }
    }

    tracks.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return tracks;
  }

  Future<List<LocalAudioTrack>> tracksFromPaths(List<String> paths) async {
    final dbLookup = await _buildDbMetaLookup();
    final out = <LocalAudioTrack>[];
    for (final path in paths) {
      final f = File(path);
      if (!await f.exists()) continue;
      final ext = p.extension(f.path).toLowerCase();
      if (!audioExtensions.contains(ext)) continue;
      final stat = await f.stat();
      out.add(await _fileToTrack(f, stat, dbLookup));
    }
    return out;
  }
}
