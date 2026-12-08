import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/repositories/lyrics/lyrics_repository.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/utils/audio_tagger.dart';
import 'package:desktop_music_player/features/music/utils/dload.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/models/saavn_model.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/saavn_api.dart';
import 'package:desktop_music_player/features/music/services/player/player_initializer.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:audio_service/audio_service.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class DownloadProgress {
  final DownloadTask task;
  final DownloadStatus status;

  DownloadProgress({required this.task, required this.status});
}

class _ResolvedDownload {
  final String url;
  final String fileName;
  final String directoryPath;
  final AudioMetadata? metadata;

  const _ResolvedDownload({
    required this.url,
    required this.fileName,
    required this.directoryPath,
    required this.metadata,
  });
}

class DownloaderProvider extends ChangeNotifier {
  final DownloadEngine _downloadEngine = DownloadEngine();
  final List<DownloadProgress> _activeDownloads = [];
  List<MediaItemModel> _downloadedSongs = [];
  final YoutubeExplode _yt = YoutubeExplode();

  final List<MediaItemModel> _preparationQueue = [];
  bool _isPreparing = false;

  Directory? _cachedDownloadDirectory;
  String? _cachedDownloadPath;
  Timer? _initTimer;
  StreamSubscription? _mediaItemSubscription;

  List<DownloadProgress> get downloads => _activeDownloads;
  List<MediaItemModel> get downloaded => _downloadedSongs;

  DownloaderProvider() {
    _downloadEngine.onTaskAdded = _handleNewTask;
    unawaited(_loadDownloadedSongs());

    unawaited(
      _getDownloadDirectory()
          .then((dir) {
            log(
              '📂 [INIT] Pre-fetched download directory: ${dir.path}',
              name: 'DownloaderProvider',
            );
          })
          .catchError((e) {
            log(
              tr.tCouldNotPreFetch('$e'),
              name: 'DownloaderProvider',
            );
          }),
    );
    _setupAutoDownloadListener();
  }

  void _setupAutoDownloadListener() {
    _initTimer?.cancel();
    _initTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (PlayerInitializer.aniplixMusicPlayer != null) {
        timer.cancel();
        _mediaItemSubscription?.cancel();
        _mediaItemSubscription = PlayerInitializer.aniplixMusicPlayer!.mediaItem.listen((item) {
          if (item != null) {
            _checkAndAutoDownload(item);
          }
        });
      }
    });
  }

  String _cleanPermaUrl(MediaItemModel song) {
    final raw = song.extras?['perma_url'];
    if (raw == null) return song.id;
    final str = raw.toString().trim();
    return str.isNotEmpty ? str : song.id;
  }

  Future<void> _checkAndAutoDownload(MediaItem item) async {
    try {
      final enabled = await MusicDBService.getSettingBool(
        MusicStrConsts.autoDownloadPlaying,
        defaultValue: false,
      );
      if (enabled != true) return;

      final song = mediaItem2MediaItemModel(item);

      // Check if already downloaded
      if (await isAlreadyDownloaded(song)) {
        return;
      }

      // Check if already in active downloads or preparation queue
      final permaUrl = _cleanPermaUrl(song);
      if (_activeDownloads.any((x) => x.task.originalUrl == permaUrl) ||
          _preparationQueue.any((x) => _cleanPermaUrl(x) == permaUrl)) {
        return;
      }

      // Trigger silent background download!
      await downloadSong(song);
      debugPrint("📥 [AutoDownload] Automatically queued currently playing song: ${song.title}");
    } catch (e) {
      debugPrint("📥 [AutoDownload] Failed to auto-download song: $e");
    }
  }

  Future<Directory> _getDownloadDirectory({bool forceRefresh = false}) async {
    final customPath = await MusicDBService.getSettingStr("downloadPath");

    if (!forceRefresh &&
        _cachedDownloadDirectory != null &&
        _cachedDownloadPath == customPath) {
      return _cachedDownloadDirectory!;
    }

    if (_cachedDownloadPath != customPath) {
      _cachedDownloadDirectory = null;
      _cachedDownloadPath = null;
    }

    if (customPath != null && customPath.isNotEmpty) {
      final customDir = Directory(customPath);
      try {
        if (!await customDir.exists()) {
          await customDir.create(recursive: true);
        }
        final isWritable = await _isDirectoryWritable(customDir);
        if (isWritable) {
          _cachedDownloadDirectory = customDir;
          _cachedDownloadPath = customPath;
          return customDir;
        }
      } catch (e) {
        log(
          '❌ Error accessing custom path: $customPath, Error: $e',
          name: 'DownloaderProvider',
        );
      }
    }

    final defaultDir =
        (await getDownloadsDirectory()) ??
        await getApplicationDocumentsDirectory();
    _cachedDownloadDirectory = defaultDir;
    _cachedDownloadPath = null;
    return defaultDir;
  }

  void refreshDownloadDirectory() {
    _cachedDownloadDirectory = null;
    _cachedDownloadPath = null;
    notifyListeners();
  }

  Future<bool> _isDirectoryWritable(Directory dir) async {
    try {
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final testFile = File(
        '${dir.path}/.test_write_${DateTime.now().millisecondsSinceEpoch}',
      );
      await testFile.writeAsString('test');
      await testFile.delete();
      return true;
    } catch (e) {
      return false;
    }
  }



  Future<void> _loadDownloadedSongs() async {
    try {
      final list = await MusicDBService.getDownloadedSongs();
      _downloadedSongs = List<MediaItemModel>.from(list);
      log("📂 [DownloaderProvider] Loaded ${_downloadedSongs.length} downloaded songs into memory.", name: "DownloaderProvider");
      notifyListeners();
    } catch (e) {
      log("Error loading downloaded songs: $e", name: "DownloaderProvider");
    }
  }

  void _handleNewTask(DownloadTask task) {
    final newItem = DownloadProgress(task: task, status: task.initialStatus);
    _activeDownloads.insert(0, newItem);
    notifyListeners();

    task.statusStream.listen((status) {
      final index = _activeDownloads.indexWhere(
        (item) => item.task.originalUrl == task.originalUrl,
      );
      if (index != -1) {
        _activeDownloads[index] = DownloadProgress(task: task, status: status);

        if (status.state == DownloadState.completed) {
          _onDownloadComplete(task);
        } else if (status.state == DownloadState.failed) {
          _onDownloadFailed(task, errorReason: status.message);
        } else if (status.state == DownloadState.cancelled) {
          _activeDownloads.removeWhere(
            (item) => item.task.originalUrl == task.originalUrl,
          );
        }
        // paused stays in list to show UI; resume will re-add to engine queue
        notifyListeners();
      }
    });
  }

  void _onDownloadComplete(DownloadTask task) async {
    log("✅ Downloaded ${task.fileName}", name: "DownloaderProvider");

    final downloadDirectory = path.dirname(task.targetPath);
    await MusicDBService.putDownloadDB(
      fileName: task.fileName,
      filePath: downloadDirectory,
      lastDownloaded: DateTime.now(),
      mediaItem: task.song,
    );
    unawaited(_cacheLyricsForDownloadedSong(task.song));

    _activeDownloads.removeWhere(
      (item) => item.task.originalUrl == task.originalUrl,
    );
    await _loadDownloadedSongs();
  }

  Future<void> _cacheLyricsForDownloadedSong(MediaItemModel song) async {
    try {
      final cached = await MusicDBService.getLyrics(song.id);
      if (cached != null) {
        log(
          tr.tLyricsAlreadyCachedFor(song.title),
          name: "DownloaderProvider",
        );
        return;
      }

      final lyrics = await LyricsRepository.getLyrics(
        song.title,
        song.artist ?? "",
        album: song.album,
        duration: song.duration,
        videoId: song.id,
      );

      await MusicDBService.putLyrics(lyrics.copyWith(mediaID: song.id));
      log(
        tr.tCachedLyricsForDownloaded(song.title),
        name: "DownloaderProvider",
      );
    } catch (e) {
      log(
        tr.tCouldNotCacheLyrics(song.title, '$e'),
        name: "DownloaderProvider",
      );
    }
  }

  void _onDownloadFailed(DownloadTask task, {String? errorReason}) {
    debugPrint("❌ Failed to download '${task.song.title}'");
    if (errorReason != null) {
      debugPrint("   Reason: $errorReason");
    }
    log("❌ Failed to download ${task.fileName}", name: "DownloaderProvider", error: errorReason);
    _activeDownloads.removeWhere(
      (item) => item.task.originalUrl == task.originalUrl,
    );
    notifyListeners();
  }

  void pauseDownload(DownloadTask task) {
    _downloadEngine.pauseTask(task);
    notifyListeners();
  }

  void resumeDownload(DownloadTask task) {
    _downloadEngine.resumeTask(task);
    notifyListeners();
  }

  void cancelDownload(DownloadTask task) {
    _downloadEngine.cancelTask(task);
    _activeDownloads.removeWhere(
      (item) => item.task.originalUrl == task.originalUrl,
    );
    notifyListeners();
  }

  bool isSongDownloaded(MediaItemModel song) {
    final songId = song.id;
    final cleanSongId = song.id.replaceAll('youtube', '');
    final permaUrl = _cleanPermaUrl(song);
    return _downloadedSongs.any((s) {
      final sId = s.id;
      final cleanSId = s.id.replaceAll('youtube', '');
      final sPerma = _cleanPermaUrl(s);
      return (songId.isNotEmpty && (sId == songId || sPerma == songId || (cleanSongId.isNotEmpty && cleanSId == cleanSongId))) ||
             (permaUrl.isNotEmpty && (sId == permaUrl || sPerma == permaUrl));
    });
  }

  Future<bool> isAlreadyDownloaded(MediaItemModel song) async {
    final dbRecord = await MusicDBService.getDownloadDB(song);
    if (dbRecord != null) {
      final file = File(path.join(dbRecord.filePath, dbRecord.fileName));
      if (await file.exists()) {
        return true;
      } else {
        await MusicDBService.removeDownloadDB(song);
        await _loadDownloadedSongs();
        return false;
      }
    }
    return isSongDownloaded(song);
  }

  Future<void> deleteDownload(MediaItemModel song) async {
    await _deleteDownloadedFile(song);
    await MusicDBService.removeDownloadDB(song);
    final songId = song.id;
    final cleanSongId = song.id.replaceAll('youtube', '');
    final permaUrl = _cleanPermaUrl(song);
    _downloadedSongs.removeWhere((s) {
      final sId = s.id;
      final cleanSId = s.id.replaceAll('youtube', '');
      final sPerma = _cleanPermaUrl(s);
      return (songId.isNotEmpty && (sId == songId || sPerma == songId || (cleanSongId.isNotEmpty && cleanSId == cleanSongId))) ||
             (permaUrl.isNotEmpty && (sId == permaUrl || sPerma == permaUrl));
    });
    await _loadDownloadedSongs();
    notifyListeners();
  }

  Future<void> deleteDownloads(Iterable<MediaItemModel> songs) async {
    for (final song in songs) {
      await _deleteDownloadedFile(song);
      await MusicDBService.removeDownloadDB(song);
    }
    await _loadDownloadedSongs();
    notifyListeners();
  }

  Future<void> _deleteDownloadedFile(MediaItemModel song) async {
    try {
      final dbRecord = await MusicDBService.getDownloadDB(song);
      if (dbRecord == null) return;

      final file = File(path.join(dbRecord.filePath, dbRecord.fileName));
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      log(
        tr.tErrorDeletingDownloadedFile(song.title, '$e'),
        name: "DownloaderProvider",
      );
    }
  }

  Future<void> downloadSong(
    MediaItemModel song, {
    Function(String)? onMessage,
  }) async {
    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
      onMessage?.call(tr.tNoInternetConnection3474);
      return;
    }

    try {
      const double? freeSpaceMB = null;
      if (freeSpaceMB != null) {
        if (freeSpaceMB < 100) {
          onMessage?.call(tr.tDownloadFailedCriticallyLow);
          return;
        } else if (freeSpaceMB < 500) {
          onMessage?.call(tr.tWarningLowStorageSpace(freeSpaceMB.toStringAsFixed(0)));
        }
      }
    } catch (e) {
      debugPrint("Could not check disk space: $e");
    }

    final permaUrl = _cleanPermaUrl(song);
    if (_activeDownloads.any((item) => item.task.originalUrl == permaUrl) ||
        _preparationQueue.any(
          (item) => _cleanPermaUrl(item) == permaUrl,
        )) {
      onMessage?.call("${song.title} is already in the queue.");
      return;
    }

    if (await isAlreadyDownloaded(song)) {
      onMessage?.call("${song.title} is already downloaded.");
      return;
    }

    final directory = await _getDownloadDirectory();
    final sanitizedTitle = song.title
        .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
        .trim();
    final tempFileName = "$sanitizedTitle.temp";

    final placeholderTask = DownloadTask(
      url: "placeholder",
      originalUrl: permaUrl,
      fileName: tempFileName,
      targetPath: path.join(directory.path, tempFileName),
      maxRetries: 3,
      audioMetadata: null,
      song: song,
    );

    final placeholderProgress = DownloadProgress(
      task: placeholderTask,
      status: DownloadStatus(
        state: DownloadState.queued,
        message: tr.tInQueue,
      ),
    );

    _activeDownloads.insert(0, placeholderProgress);
    notifyListeners();
    onMessage?.call(tr.tQueued(song.title));

    _preparationQueue.add(song);
    if (!_isPreparing) {
      unawaited(_processPreparationQueue(onMessage));
    }
  }

  Future<void> _processPreparationQueue(Function(String)? onMessage) async {
    _isPreparing = true;

    while (_preparationQueue.isNotEmpty) {
      final song = _preparationQueue.first;
      final permaUrl = _cleanPermaUrl(song);

      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult.contains(ConnectivityResult.none)) {
        onMessage?.call(tr.tNoInternetConnectionPausing);
        _isPreparing = false;
        return;
      }

      try {
        _updateDownloadStatus(
          permaUrl,
          DownloadStatus(
            state: DownloadState.resolving,
            message: tr.tResolvingDownloadUrl,
          ),
        );

        final resolved = await _resolveDownload(song);

        _activeDownloads.removeWhere(
          (item) => item.task.originalUrl == permaUrl,
        );
        notifyListeners();

        _downloadEngine.addDownload(
          url: resolved.url,
          originalUrl: permaUrl,
          directory: resolved.directoryPath,
          fileName: resolved.fileName,
          maxRetries: 3,
          audioMetadata: resolved.metadata,
          song: song,
          initialStatus: DownloadStatus(
            state: DownloadState.fetchingMetadata,
            message: tr.tReadyToDownload,
          ),
        );
      } catch (e, stack) {
        debugPrint("❌ Failed to resolve '${song.title}' download URL!");
        debugPrint("   Error details: $e");
        debugPrint("   Stacktrace: $stack");
        log(
          tr.tFailedToResolve(song.title),
          error: e,
          stackTrace: stack,
          name: "DownloaderProvider",
        );
        _activeDownloads.removeWhere(
          (item) => item.task.originalUrl == permaUrl,
        );
        notifyListeners();
        onMessage?.call(tr.tFailedToPrepare(song.title, '$e'));
      } finally {
        if (_preparationQueue.isNotEmpty &&
            _cleanPermaUrl(_preparationQueue.first) == permaUrl) {
          _preparationQueue.removeAt(0);
        } else {
          _preparationQueue.removeWhere(
            (item) => _cleanPermaUrl(item) == permaUrl,
          );
        }
      }
    }

    _isPreparing = false;
  }

  Future<_ResolvedDownload> _resolveDownload(MediaItemModel song) async {
    final directory = await _getDownloadDirectory();
    final sanitizedTitle = song.title
        .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
        .trim();
    final fileName = '$sanitizedTitle by ${song.artist ?? "Unknown"} - ${song.id}.m4a';

    if (song.isYouTubeTrack) {
      final cleanId = song.id.replaceAll('youtube', '');
      return _ResolvedDownload(
        url: 'youtube:$cleanId',
        fileName: fileName,
        directoryPath: directory.path,
        metadata: AudioMetadata(
          title: song.title,
          artist: song.artist ?? "Unknown Artist",
          album: song.album ?? tr.tUnknownAlbum,
          artworkUrl: formatImgURL(song.artUri.toString(), ImageQuality.high),
          duration: song.duration,
        ),
      );
    }

    var downloadUrl = (song.extras != null ? song.extras!['url'] : null) as String? ?? '';
    final source = (song.extras != null ? song.extras!['source'] : null) as String? ?? '';

    if (downloadUrl.isEmpty && (source == 'saavn' || source.isEmpty || source == 'None')) {
      debugPrint("📥 [Downloader] Dynamic fetch for Saavn song: ${song.title} (${song.id})");
      try {
        final songData = await SaavnAPI().fetchSongDetails(song.id);
        if (songData != null && songData['url'] != null) {
          downloadUrl = songData['url'].toString();
        }
      } catch (e) {
        debugPrint("📥 [Downloader] Failed to dynamically fetch Saavn URL: $e");
      }
    }

    if (downloadUrl.isEmpty) {
      throw Exception("No download URL available for ${song.title}");
    }

    final resolvedUrl = await getJsQualityURL(downloadUrl, isStreaming: false);
    if (resolvedUrl != null) {
      downloadUrl = resolvedUrl;
    }

    return _ResolvedDownload(
      url: downloadUrl,
      fileName: fileName,
      directoryPath: directory.path,
      metadata: AudioMetadata(
        title: song.title,
        artist: song.artist ?? "Unknown Artist",
        album: song.album ?? tr.tUnknownAlbum,
        artworkUrl: formatImgURL(song.artUri.toString(), ImageQuality.high),
      ),
    );
  }

  void _updateDownloadStatus(String originalUrl, DownloadStatus status) {
    final index = _activeDownloads.indexWhere(
      (item) => item.task.originalUrl == originalUrl,
    );
    if (index == -1) return;
    _activeDownloads[index] = DownloadProgress(
      task: _activeDownloads[index].task,
      status: status,
    );
    notifyListeners();
  }

  Stream<Map<String, dynamic>> syncDownloadsToTargetDirectory() async* {
    yield {'status': 'Getting target directory...', 'progress': 0.0};

    final targetDir = await _getDownloadDirectory();
    final allSongs = List<MediaItemModel>.from(_downloadedSongs);
    if (allSongs.isEmpty) {
      yield {
        'status': 'No downloaded songs found.',
        'progress': 1.0,
        'completed': true,
      };
      return;
    }

    int successCount = 0;
    int failCount = 0;
    int skipCount = 0;

    for (int i = 0; i < allSongs.length; i++) {
      final song = allSongs[i];
      yield {
        'status': 'Syncing ${song.title}...',
        'progress': i / allSongs.length,
        'completed': false,
      };

      try {
        final dbRecord = await MusicDBService.getDownloadDB(song);
        if (dbRecord != null) {
          final currentFile = File(
            path.join(dbRecord.filePath, dbRecord.fileName),
          );
          if (dbRecord.filePath == targetDir.path) {
            if (await currentFile.exists()) {
              skipCount++;
              continue;
            }
          }

          if (await currentFile.exists()) {
            final targetPath = path.join(targetDir.path, dbRecord.fileName);
            await currentFile.copy(targetPath);
            await MusicDBService.putDownloadDB(
              fileName: dbRecord.fileName,
              filePath: targetDir.path,
              lastDownloaded: dbRecord.lastDownloaded ?? DateTime.now(),
              mediaItem: song,
            );
            successCount++;
          } else {
            await MusicDBService.removeDownloadDB(song);
            failCount++;
          }
        } else {
          failCount++;
        }
      } catch (e) {
        log(
          tr.tErrorSyncingSong(song.title),
          error: e,
          name: 'DownloaderProvider',
        );
        failCount++;
      }
    }

    await _loadDownloadedSongs();
    yield {
      'status':
          'Sync Complete! Copied: $successCount, Skipped: $skipCount, Missing/Failed: $failCount.',
      'progress': 1.0,
      'completed': true,
    };
  }

  @override
  void dispose() {
    _initTimer?.cancel();
    _mediaItemSubscription?.cancel();
    _yt.close();
    super.dispose();
  }
}
