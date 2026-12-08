import 'dart:developer';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/chart_model.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:desktop_music_player/features/music/services/global_db.dart';
import 'package:path/path.dart' as p;
import 'package:isar_community/isar.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class MusicDBService {
  static late Future<Isar> db;
  static late String appSuppDir;
  static late String appDocDir;
  static final MusicDBService _instance = MusicDBService._internal();

  static const downloadPlaylist = '_DOWNLOADS';
  static const recentlyPlayedPlaylist = 'recently_played';
  static const likedPlaylist = 'Liked';

  static final standardPlaylists = [
    downloadPlaylist,
    recentlyPlayedPlaylist,
    likedPlaylist,
  ];

  MusicDBService get instance => _instance;

  factory MusicDBService({String? appSuppPath, String? appDocPath}) {
    if (appSuppPath != null) appSuppDir = appSuppPath;
    if (appDocPath != null) appDocDir = appDocPath;
    return _instance;
  }

  MusicDBService._internal() {
    db = openDB();
    Future.delayed(const Duration(seconds: 30), () async {
      await refreshRecentlyPlayed();
      await purgeUnassociatedMediaItems();
    });
  }

  static Future<Isar> openDB() async {
    final existing = Isar.getInstance();
    if (existing != null && existing.isOpen) {
      return existing;
    }
    if (Isar.instanceNames.isEmpty) {
      final File dbFile = File(p.join(appSuppDir, 'music_default.isar'));
      if (!dbFile.existsSync() &&
          await File(p.join(appDocDir, 'music_default.isar')).exists()) {
        final db = Isar.openSync(
          [
            MediaPlaylistDBSchema,
            MediaItemDBSchema,
            AppSettingsBoolDBSchema,
            AppSettingsStrDBSchema,
            RecentlyPlayedDBSchema,
            ChartsCacheDBSchema,
            YtLinkCacheDBSchema,
            DownloadDBSchema,
            PlaylistsInfoDBSchema,
            SavedCollectionsDBSchema,
            LyricsDBSchema,
            SearchHistoryDBSchema,
          ],
          directory: appDocDir,
        );
        db.copyToFile(dbFile.path);
        db.close();
      }

      try {
        return Isar.openSync(
          [
            MediaPlaylistDBSchema,
            MediaItemDBSchema,
            AppSettingsBoolDBSchema,
            AppSettingsStrDBSchema,
            RecentlyPlayedDBSchema,
            ChartsCacheDBSchema,
            YtLinkCacheDBSchema,
            DownloadDBSchema,
            PlaylistsInfoDBSchema,
            SavedCollectionsDBSchema,
            LyricsDBSchema,
            SearchHistoryDBSchema,
          ],
          directory: appSuppDir,
        );
      } catch (_) {
        final fallback = Isar.getInstance();
        if (fallback != null && fallback.isOpen) return fallback;
        rethrow;
      }
    }
    return Future.value(Isar.getInstance());
  }

  // --- Settings ---
  static Future<void> putSettingStr(String key, String value) async {
    Isar isarDB = await db;
    if (key.isNotEmpty && value.isNotEmpty) {
      isarDB.writeTxnSync(() => isarDB.appSettingsStrDBs
          .putSync(AppSettingsStrDB(settingName: key, settingValue: value)));
    }
  }

  static Future<void> putSettingBool(String key, bool value) async {
    Isar isarDB = await db;
    if (key.isNotEmpty) {
      isarDB.writeTxnSync(() => isarDB.appSettingsBoolDBs
          .putSync(AppSettingsBoolDB(settingName: key, settingValue: value)));
    }
  }

  static Future<String?> getSettingStr(String key,
      {String? defaultValue}) async {
    Isar isarDB = await db;
    final settingValue = isarDB.appSettingsStrDBs
        .filter()
        .settingNameEqualTo(key)
        .findFirstSync()
        ?.settingValue;
    return settingValue ?? defaultValue;
  }

  static Future<bool?> getSettingBool(String key, {bool? defaultValue}) async {
    Isar isarDB = await db;
    final settingValue = isarDB.appSettingsBoolDBs
        .filter()
        .settingNameEqualTo(key)
        .findFirstSync()
        ?.settingValue;
    return settingValue ?? defaultValue;
  }

  // --- API Cache ---
  static Future<void> putAPICache(String key, String value) async {
    Isar isarDB = await db;
    if (key.isNotEmpty && value.isNotEmpty) {
      isarDB.writeTxnSync(
        () => isarDB.appSettingsStrDBs.putSync(
          AppSettingsStrDB(
            settingName: key,
            settingValue: value,
            settingValue2: tr.tCache,
            lastUpdated: DateTime.now(),
          ),
        ),
      );
    }
  }

  static Future<String?> getAPICache(String key) async {
    Isar isarDB = await db;
    final apiCache = isarDB.appSettingsStrDBs
        .filter()
        .settingNameEqualTo(key)
        .findFirstSync();
    return apiCache?.settingValue;
  }

  static Future<void> clearAPICache() async {
    Isar isarDB = await db;
    isarDB.writeTxnSync(
      () => isarDB.appSettingsStrDBs
          .filter()
          .settingValue2Contains("CACHE")
          .deleteAllSync(),
    );
  }

  // --- API Token ---
  static Future<void> putApiTokenDB(
      String apiName, String token, String expireIn) async {
    Isar isarDB = await db;
    isarDB.writeTxnSync(
      () => isarDB.appSettingsStrDBs.putSync(
        AppSettingsStrDB(
          settingName: apiName,
          settingValue: token,
          settingValue2: expireIn,
          lastUpdated: DateTime.now(),
        ),
      ),
    );
  }

  static Future<String?> getApiTokenDB(String apiName) async {
    Isar isarDB = await db;
    final apiToken = isarDB.appSettingsStrDBs
        .filter()
        .settingNameEqualTo(apiName)
        .findFirstSync();
    if (apiToken != null) {
      if ((apiToken.lastUpdated!.difference(DateTime.now()).inSeconds + 30)
                  .abs() <
              int.parse(apiToken.settingValue2!) ||
          apiToken.settingValue2 == "0") {
        return apiToken.settingValue;
      }
    }
    return null;
  }

  // --- Playlists ---
  static Future<int?> addPlaylist(MediaPlaylistDB mediaPlaylistDB) async {
    Isar isarDB = await db;
    int? id;
    if (mediaPlaylistDB.playlistName.isEmpty) return null;

    mediaPlaylistDB.lastUpdated ??= DateTime.now();

    MediaPlaylistDB? mediaPlaylist =
        mediaPlaylistDB.isarId != Isar.autoIncrement
            ? isarDB.mediaPlaylistDBs
                .filter()
                .isarIdEqualTo(mediaPlaylistDB.isarId)
                .findFirstSync()
            : isarDB.mediaPlaylistDBs
                .filter()
                .playlistNameEqualTo(mediaPlaylistDB.playlistName)
                .findFirstSync();

    if (mediaPlaylist == null) {
      id = isarDB
          .writeTxnSync(() => isarDB.mediaPlaylistDBs.putSync(mediaPlaylistDB));
    } else {
      id = mediaPlaylist.isarId;
    }
    return id;
  }

  static Future<int?> createPlaylist(
    String playlistName, {
    String? artURL,
    String? description,
    String? permaURL,
    String? source,
    String? artists,
    bool isAlbum = false,
    List<MediaItemDB> mediaItems = const [],
  }) async {
    if (playlistName.isEmpty) return null;

    int? id;
    MediaPlaylistDB mediaPlaylistDB = MediaPlaylistDB(
      playlistName: playlistName,
      lastUpdated: DateTime.now(),
    );
    id = await addPlaylist(mediaPlaylistDB);
    if (id != null) {
      if (mediaItems.isNotEmpty) {
        for (var element in mediaItems) {
          await addMediaItem(element, playlistName);
        }
      }
      if (artURL != null ||
          description != null ||
          permaURL != null ||
          source != null ||
          artists != null ||
          isAlbum) {
        await createPlaylistInfo(
          playlistName,
          artURL: artURL,
          description: description,
          permaURL: permaURL,
          source: source,
          artists: artists,
          isAlbum: isAlbum,
        );
      }
      log("Playlist Created: $playlistName", name: "MusicDB");
    }
    return id;
  }

  static Future<MediaPlaylistDB?> getPlaylist(String playlistName) async {
    Isar isarDB = await db;
    return isarDB.mediaPlaylistDBs
        .filter()
        .playlistNameEqualTo(playlistName)
        .findFirstSync();
  }

  static Future<void> removePlaylist(MediaPlaylistDB mediaPlaylistDB) async {
    Isar isarDB = await db;
    MediaPlaylistDB? mediaPlaylistDB0 = isarDB.mediaPlaylistDBs
        .filter()
        .isarIdEqualTo(mediaPlaylistDB.isarId)
        .findFirstSync();
    if (mediaPlaylistDB0 != null) {
      final mediaItems = mediaPlaylistDB0.mediaItems.map((e) => e).toList();
      isarDB.writeTxnSync(
          () => isarDB.mediaPlaylistDBs.deleteSync(mediaPlaylistDB.isarId));
      await purgeUnassociatedMediaFromList(mediaItems);
      await removePlaylistByName(mediaPlaylistDB.playlistName);
      log("${mediaPlaylistDB.playlistName} is Deleted!!", name: "MusicDB");
    }
  }

  static Future<void> removePlaylistByName(String playlistName) async {
    Isar isarDB = await db;
    MediaPlaylistDB? mediaPlaylistDB = isarDB.mediaPlaylistDBs
        .filter()
        .playlistNameEqualTo(playlistName)
        .findFirstSync();
    if (mediaPlaylistDB != null) {
      await removePlaylist(mediaPlaylistDB);
    }
  }

  static Future<List<String>> getAllPlaylistNames() async {
    Isar isarDB = await db;
    final playlists = await isarDB.mediaPlaylistDBs.where().findAll();
    return playlists.map((e) => e.playlistName).toList();
  }

  /// Returns only user-created playlists (not downloads, recently played, albums, or
  /// online-saved playlists from external sources).
  static Future<List<MediaPlaylist>> getUserPlaylists() async {
    final all = await getPlaylists4Library();
    return all.where((p) {
      // Skip system playlists
      if (standardPlaylists.contains(p.playlistName)) return false;
      // Skip saved albums from online sources
      if (p.isAlbum) return false;
      // Skip playlists saved from external online sources (JioSaavn, YouTube, Spotify…)
      // These have a non-null non-empty "source" set when they are saved from an
      // online playlist/artist page rather than created by the user.
      if (p.source != null && p.source!.isNotEmpty) return false;
      return true;
    }).toList();
  }

  static Future<List<MediaPlaylist>> getPlaylists4Library() async {
    Isar isarDB = await db;
    final playlists = await isarDB.mediaPlaylistDBs.where().findAll();
    List<MediaPlaylist> mediaPlaylists = [];
    for (var e in playlists) {
      PlaylistsInfoDB? info = await getPlaylistInfo(e.playlistName);
      mediaPlaylists
          .add(fromPlaylistDB2MediaPlaylist(e, playlistsInfoDB: info));
    }
    return mediaPlaylists;
  }

  static Future<List<MediaItemDB>?> getPlaylistItems(
      MediaPlaylistDB mediaPlaylistDB) async {
    Isar isarDB = await db;
    return isarDB.mediaPlaylistDBs
        .getSync(mediaPlaylistDB.isarId)
        ?.mediaItems
        .toList();
  }

  static Future<List<MediaItemDB>?> getPlaylistItemsByName(
      String playlistName) async {
    Isar isarDB = await db;
    MediaPlaylistDB? mediaPlaylistDB = isarDB.mediaPlaylistDBs
        .filter()
        .playlistNameEqualTo(playlistName)
        .findFirstSync();
    return mediaPlaylistDB?.mediaItems.toList();
  }

  static Future<List<int>> getPlaylistItemsRank(
      MediaPlaylistDB mediaPlaylistDB) async {
    Isar isarDB = await db;
    return isarDB.mediaPlaylistDBs
            .getSync(mediaPlaylistDB.isarId)
            ?.mediaRanks
            .toList() ??
        [];
  }

  static Future<void> setPlaylistItemsRank(
      MediaPlaylistDB mediaPlaylistDB, List<int> rankList) async {
    Isar isarDB = await db;
    MediaPlaylistDB? mediaPlaylistDB0 =
        isarDB.mediaPlaylistDBs.getSync(mediaPlaylistDB.isarId);
    if (mediaPlaylistDB0 != null &&
        mediaPlaylistDB0.mediaItems.length >= rankList.length) {
      isarDB.writeTxnSync(() {
        mediaPlaylistDB0.mediaRanks = rankList;
        isarDB.mediaPlaylistDBs.putSync(mediaPlaylistDB0);
      });
    }
  }

  // --- Media Items ---
  static Future<int?> addMediaItem(
      MediaItemDB mediaItemDB, String playlistName) async {
    int? id;
    Isar isarDB = await db;
    MediaPlaylistDB mediaPlaylistDB =
        MediaPlaylistDB(playlistName: playlistName);
    MediaItemDB? mediaitem;
    if (mediaItemDB.mediaID.isNotEmpty) {
      mediaitem = isarDB.mediaItemDBs
          .filter()
          .mediaIDEqualTo(mediaItemDB.mediaID)
          .findFirstSync();
    }
    if (mediaitem == null && mediaItemDB.permaURL.isNotEmpty) {
      mediaitem = isarDB.mediaItemDBs
          .filter()
          .permaURLEqualTo(mediaItemDB.permaURL)
          .findFirstSync();
    }

    MediaPlaylistDB? mediaPlaylistDB0 = isarDB.mediaPlaylistDBs
        .filter()
        .playlistNameEqualTo(playlistName)
        .findFirstSync();

    if (mediaPlaylistDB0 == null) {
      await createPlaylist(playlistName);
      mediaPlaylistDB0 = isarDB.mediaPlaylistDBs
          .filter()
          .playlistNameEqualTo(playlistName)
          .findFirstSync();
    }

    if (mediaitem != null) {
      if (mediaItemDB.artURL.isNotEmpty) mediaitem.artURL = mediaItemDB.artURL;
      if (mediaItemDB.title.isNotEmpty) mediaitem.title = mediaItemDB.title;
      if (mediaItemDB.artist.isNotEmpty) mediaitem.artist = mediaItemDB.artist;
      if (mediaItemDB.mediaID.isNotEmpty) mediaitem.mediaID = mediaItemDB.mediaID;
      mediaitem.mediaInPlaylistsDB.add(mediaPlaylistDB0!);
      id = mediaitem.id;
      isarDB.writeTxnSync(() => isarDB.mediaItemDBs.putSync(mediaitem!));
    } else {
      mediaitem = mediaItemDB;
      mediaitem.mediaInPlaylistsDB.add(mediaPlaylistDB0 ?? mediaPlaylistDB);
      isarDB.writeTxnSync(() => id = isarDB.mediaItemDBs.putSync(mediaitem!));
    }

    if (!(mediaPlaylistDB0?.mediaRanks.contains(mediaitem.id) ?? false)) {
      mediaPlaylistDB = mediaitem.mediaInPlaylistsDB
          .filter()
          .isarIdEqualTo(mediaPlaylistDB.isarId)
          .findFirstSync()!;

      List<int> list = mediaPlaylistDB.mediaRanks.toList(growable: true);
      list.add(mediaitem.id!);
      mediaPlaylistDB.mediaRanks = list;
      isarDB
          .writeTxnSync(() => isarDB.mediaPlaylistDBs.putSync(mediaPlaylistDB));
    }

    return id;
  }

  static Future<void> removeMediaItem(MediaItemDB mediaItemDB) async {
    Isar isarDB = await db;
    isarDB.writeTxnSync(
        () => isarDB.mediaItemDBs.deleteSync(mediaItemDB.id!));
  }

  static Future<void> updateTrackMediaId(String oldMediaId, String newMediaId, {String? newArtUrl}) async {
    Isar isarDB = await db;
    isarDB.writeTxnSync(() {
      final track = isarDB.mediaItemDBs.filter().mediaIDEqualTo(oldMediaId).findFirstSync();
      if (track != null) {
        track.mediaID = newMediaId;
        if (newArtUrl != null && newArtUrl.isNotEmpty) {
          track.artURL = newArtUrl;
        }
        isarDB.mediaItemDBs.putSync(track);
      }
    });
  }

  static Future<void> updateTrackMetadata(String mediaId, {required String title, required String artist, required String artURL}) async {
    Isar isarDB = await db;
    isarDB.writeTxnSync(() {
      final track = isarDB.mediaItemDBs.filter().mediaIDEqualTo(mediaId).findFirstSync();
      if (track != null) {
        track.title = title;
        track.artist = artist;
        track.artURL = artURL;
        isarDB.mediaItemDBs.putSync(track);
      }
    });
  }

  static Future<void> purgeUnassociatedMediaItem(
      MediaItemDB mediaItemDB) async {
    if (mediaItemDB.mediaInPlaylistsDB.isEmpty) {
      await removeMediaItem(mediaItemDB);
    }
  }

  static Future<void> purgeUnassociatedMediaItems() async {
    Isar isarDB = await db;
    List<MediaItemDB> mediaItems = isarDB.mediaItemDBs.where().findAllSync();
    for (var element in mediaItems) {
      await purgeUnassociatedMediaItem(element);
    }
  }

  static Future<void> purgeUnassociatedMediaFromList(
      List<MediaItemDB> mediaItems) async {
    for (var element in mediaItems) {
      await purgeUnassociatedMediaItem(element);
    }
  }

  static Future<void> removeMediaItemFromPlaylist(
      MediaItemDB mediaItemDB, MediaPlaylistDB mediaPlaylistDB) async {
    Isar isarDB = await db;
    MediaItemDB? mediaitem = isarDB.mediaItemDBs
        .filter()
        .permaURLEqualTo(mediaItemDB.permaURL)
        .findFirstSync();

    MediaPlaylistDB? mediaPlaylistDB0 = isarDB.mediaPlaylistDBs
        .filter()
        .isarIdEqualTo(mediaPlaylistDB.isarId)
        .findFirstSync();

    if (mediaitem != null && mediaPlaylistDB0 != null) {
      if (mediaitem.mediaInPlaylistsDB.contains(mediaPlaylistDB)) {
        mediaitem.mediaInPlaylistsDB.remove(mediaPlaylistDB);
        isarDB.writeTxnSync(() => isarDB.mediaItemDBs.putSync(mediaitem));
        if (mediaitem.mediaInPlaylistsDB.isEmpty) {
          await removeMediaItem(mediaitem);
        }
        if (mediaPlaylistDB0.mediaRanks.contains(mediaitem.id)) {
          List<int> list = mediaPlaylistDB0.mediaRanks.toList(growable: true);
          list.remove(mediaitem.id);
          mediaPlaylistDB0.mediaRanks = list;
          isarDB.writeTxnSync(
              () => isarDB.mediaPlaylistDBs.putSync(mediaPlaylistDB0));
        }
      }
    } else {
      if (mediaitem != null) {
        await purgeUnassociatedMediaItem(mediaitem);
      }
    }

    if (mediaPlaylistDB.playlistName == recentlyPlayedPlaylist) {
      await _removeRecentlyPlayedEntry(mediaitem ?? mediaItemDB);
    }
  }

  static Future<void> _removeRecentlyPlayedEntry(MediaItemDB mediaItemDB) async {
    Isar isarDB = await db;
    // Look up by permaURL or mediaID
    RecentlyPlayedDB? entry;
    if (mediaItemDB.permaURL.isNotEmpty) {
      entry = isarDB.recentlyPlayedDBs
          .filter()
          .mediaItem((q) => q.permaURLEqualTo(mediaItemDB.permaURL))
          .findFirstSync();
    }
    if (entry == null && mediaItemDB.mediaID.isNotEmpty) {
      entry = isarDB.recentlyPlayedDBs
          .filter()
          .mediaItem((q) => q.mediaIDEqualTo(mediaItemDB.mediaID))
          .findFirstSync();
    }
    if (entry != null && entry.id != null) {
      isarDB.writeTxnSync(() => isarDB.recentlyPlayedDBs.deleteSync(entry!.id!));
    }
  }

  static Future<void> removeSongFromRecentlyPlayed(String songId) async {
    Isar isarDB = await db;
    final entry = isarDB.recentlyPlayedDBs
        .filter()
        .mediaItem((q) => q.mediaIDEqualTo(songId).or().permaURLEqualTo(songId))
        .findFirstSync();
    final entryId = entry?.id;
    if (entryId != null) {
      await isarDB.writeTxn(() async {
        await isarDB.recentlyPlayedDBs.delete(entryId);
      });
    }
  }

  static Future<void> clearAllRecentlyPlayed() async {
    Isar isarDB = await db;
    await isarDB.writeTxn(() async {
      await isarDB.recentlyPlayedDBs.clear();
      final playlist = isarDB.mediaPlaylistDBs
          .filter()
          .playlistNameEqualTo(recentlyPlayedPlaylist)
          .findFirstSync();
      if (playlist != null) {
        playlist.mediaItems.clear();
        playlist.mediaRanks = [];
        await isarDB.mediaPlaylistDBs.put(playlist);
      }
    });
  }

  // --- Favorites / Liked Playlist Helpers ---
  static final ValueNotifier<int> favoritesChangeNotifier = ValueNotifier<int>(0);

  static Future<bool> isFavorite(String songId) async {
    if (songId.isEmpty) return false;
    final items = await getPlaylistItemsByName(likedPlaylist);
    if (items == null) return false;
    return items.any((s) => s.mediaID == songId || s.permaURL == songId);
  }

  static Future<void> toggleFavorite(MediaItemModel song) async {
    final isFav = await isFavorite(song.id);
    if (isFav) {
      final playlist = await getPlaylist(likedPlaylist);
      if (playlist != null) {
        await removeMediaItemFromPlaylist(MediaItem2MediaItemDB(song), playlist);
      }
    } else {
      await addMediaItem(MediaItem2MediaItemDB(song), likedPlaylist);
    }
    favoritesChangeNotifier.value++;
  }

  static Future<bool> setFavorite(MediaItemModel song, bool favorite) async {
    final isFav = await isFavorite(song.id);
    if (isFav != favorite) {
      if (favorite) {
        await addMediaItem(MediaItem2MediaItemDB(song), likedPlaylist);
      } else {
        final playlist = await getPlaylist(likedPlaylist);
        if (playlist != null) {
          await removeMediaItemFromPlaylist(MediaItem2MediaItemDB(song), playlist);
        }
      }
      favoritesChangeNotifier.value++;
    }
    return favorite;
  }

  // --- Playlist Info ---
  static Future<int?> createPlaylistInfo(
    String playlistName, {
    String? artURL,
    String? description,
    String? permaURL,
    String? source,
    String? artists,
    bool isAlbum = false,
  }) async {
    if (playlistName.isNotEmpty) {
      return await addPlaylistInfo(
        PlaylistsInfoDB(
          playlistName: playlistName,
          lastUpdated: DateTime.now(),
          artURL: artURL,
          description: description,
          permaURL: permaURL,
          source: source,
          artists: artists,
          isAlbum: isAlbum,
        ),
      );
    }
    return null;
  }

  static Future<int> addPlaylistInfo(PlaylistsInfoDB playlistInfoDB) async {
    Isar isarDB = await db;
    return isarDB
        .writeTxnSync(() => isarDB.playlistsInfoDBs.putSync(playlistInfoDB));
  }

  static Future<PlaylistsInfoDB?> getPlaylistInfo(String playlistName) async {
    Isar isarDB = await db;
    return isarDB.playlistsInfoDBs
        .filter()
        .playlistNameEqualTo(playlistName)
        .findFirstSync();
  }

  static Future<void> removePlaylistInfo(
      PlaylistsInfoDB playlistsInfoDB) async {
    Isar isarDB = await db;
    isarDB.writeTxnSync(
        () => isarDB.playlistsInfoDBs.deleteSync(playlistsInfoDB.isarId));
  }

  // --- Liked Songs ---
  static Future<void> likeMediaItem(MediaItemDB mediaItemDB,
      {isLiked = false}) async {
    Isar isarDB = await db;
    addPlaylist(MediaPlaylistDB(playlistName: "Liked"));
    MediaItemDB? mediaItem = isarDB.mediaItemDBs
        .filter()
        .titleEqualTo(mediaItemDB.title)
        .and()
        .permaURLEqualTo(mediaItemDB.permaURL)
        .findFirstSync();
    if (isLiked && mediaItem != null) {
      await addMediaItem(mediaItemDB, "Liked");
    } else if (mediaItem != null) {
      await removeMediaItemFromPlaylist(
          mediaItemDB, MediaPlaylistDB(playlistName: "Liked"));
    }
    favoritesChangeNotifier.value++;
  }

  static Future<bool> isMediaLiked(MediaItemDB mediaItemDB) async {
    Isar isarDB = await db;
    MediaItemDB? mediaItemDB0 = isarDB.mediaItemDBs
        .filter()
        .permaURLEqualTo(mediaItemDB.permaURL)
        .findFirstSync();
    if (mediaItemDB0 != null) {
      return (isarDB.mediaPlaylistDBs
                  .getSync(MediaPlaylistDB(playlistName: "Liked").isarId))
              ?.mediaItems
              .contains(mediaItemDB0) ??
          false;
    } else {
      return false;
    }
  }

  // --- Recently Played ---
  static Future<void> putRecentlyPlayed(MediaItemDB mediaItemDB) async {
    Isar isarDB = await db;
    int? id;
    id = await addMediaItem(mediaItemDB, "recently_played");
    MediaItemDB? mediaItemDB0 =
        isarDB.mediaItemDBs.filter().idEqualTo(id).findFirstSync();

    if (mediaItemDB0 != null) {
      RecentlyPlayedDB? recentlyPlayed = isarDB.recentlyPlayedDBs
          .filter()
          .mediaItem((q) => q.idEqualTo(mediaItemDB0.id!))
          .findFirstSync();
      if (recentlyPlayed != null) {
        isarDB.writeTxnSync(() => isarDB.recentlyPlayedDBs
            .putSync(recentlyPlayed..lastPlayed = DateTime.now()));
      } else {
        isarDB.writeTxnSync(() => isarDB.recentlyPlayedDBs.putSync(
            RecentlyPlayedDB(lastPlayed: DateTime.now())
              ..mediaItem.value = mediaItemDB0));
      }
    } else {
      log("Failed to add in Recently_Played", name: "MusicDB");
    }
  }

  static Future<void> refreshRecentlyPlayed() async {
    Isar isarDB = await db;
    List<int> ids = List.empty(growable: true);
    int days = int.parse((await getSettingStr(MusicStrConsts.historyClearTime,
        defaultValue: "7"))!);

    List<RecentlyPlayedDB> recentlyPlayed =
        isarDB.recentlyPlayedDBs.where().findAllSync();
    for (var element in recentlyPlayed) {
      if (DateTime.now().difference(element.lastPlayed).inDays > days) {
        await element.mediaItem.load();
        if (element.mediaItem.value != null) {
          removeMediaItemFromPlaylist(element.mediaItem.value!,
              MediaPlaylistDB(playlistName: "recently_played"));
          ids.add(element.id!);
        } else {
          ids.add(element.id!);
        }
      }
    }
    isarDB.writeTxn(() => isarDB.recentlyPlayedDBs.deleteAll(ids));
  }

  static Future<MediaPlaylist> getRecentlyPlayed({int limit = 0}) async {
    List<MediaItemModel> mediaItems = [];
    Isar isarDB = await db;
    List<RecentlyPlayedDB> recentlyPlayed;
    if (limit == 0) {
      recentlyPlayed =
          isarDB.recentlyPlayedDBs.where().sortByLastPlayedDesc().findAllSync();
    } else {
      recentlyPlayed = isarDB.recentlyPlayedDBs
          .where()
          .sortByLastPlayedDesc()
          .limit(limit)
          .findAllSync();
    }
    for (var element in recentlyPlayed) {
      if (element.mediaItem.value != null) {
        mediaItems.add(MediaItemDB2MediaItem(element.mediaItem.value!));
      }
    }
    return MediaPlaylist(
        mediaItems: mediaItems, playlistName: tr.tRecentlyPlayed);
  }

  // --- Search History ---
  static Future<void> putSearchHistory(String searchQuery) async {
    Isar isarDB = await db;
    SearchHistoryDB? searchHistoryDB = isarDB.searchHistoryDBs
        .filter()
        .queryEqualTo(searchQuery)
        .findFirstSync();
    if (searchHistoryDB != null) {
      isarDB.writeTxn(() => isarDB.searchHistoryDBs
          .put(searchHistoryDB..lastSearched = DateTime.now()));
    } else {
      isarDB.writeTxnSync(() => isarDB.searchHistoryDBs.putSync(SearchHistoryDB(
            query: searchQuery,
            lastSearched: DateTime.now(),
          )));
    }
  }

  static Future<List<Map<String, String>>> getLastSearches(
      {int limit = 10}) async {
    Isar isarDB = await db;
    List<Map<String, String>> searchHistory = [];
    List<SearchHistoryDB> searchHistoryDB = isarDB.searchHistoryDBs
        .where()
        .sortByLastSearchedDesc()
        .limit(limit)
        .findAllSync();
    for (var element in searchHistoryDB) {
      searchHistory.add({
        "query": element.query,
        "id": element.isarId.toString(),
      });
    }
    return searchHistory;
  }

  static Future<void> removeSearchHistory(String id) async {
    Isar isarDB = await db;
    await isarDB.writeTxn(() async => await isarDB.searchHistoryDBs.delete(int.parse(id)));
  }

  static Future<void> removeSearchHistoryByQuery(String query) async {
    Isar isarDB = await db;
    final item = isarDB.searchHistoryDBs.filter().queryEqualTo(query).findFirstSync();
    final isarId = item?.isarId;
    if (isarId != null) {
      await isarDB.writeTxn(() async => await isarDB.searchHistoryDBs.delete(isarId));
    }
  }

  static Future<void> clearAllSearchHistory() async {
    Isar isarDB = await db;
    await isarDB.writeTxn(() async => await isarDB.searchHistoryDBs.clear());
  }

  // --- Charts ---
  static Future<void> putChart(ChartModel chartModel) async {
    Isar isarDB = await db;
    isarDB.writeTxnSync(() => isarDB.chartsCacheDBs
        .putSync(chartModelToChartCacheDB(chartModel)));
  }

  static Future<ChartModel?> getChart(String chartName) async {
    Isar isarDB = await db;
    final chartCacheDB = isarDB.chartsCacheDBs
        .filter()
        .chartNameEqualTo(chartName)
        .findFirstSync();
    if (chartCacheDB != null) {
      return chartCacheDBToChartModel(chartCacheDB);
    }
    return null;
  }

  // --- YT Link Cache ---
  static Future<void> putYtLinkCache(
      String id, String lowUrl, String highUrl, int expireAt) async {
    Isar isarDB = await db;
    isarDB.writeTxnSync(() => isarDB.ytLinkCacheDBs.putSync(YtLinkCacheDB(
        videoId: id, lowQURL: lowUrl, highQURL: highUrl, expireAt: expireAt)));
  }

  static Future<YtLinkCacheDB?> getYtLinkCache(String id) async {
    Isar isarDB = await db;
    return isarDB.ytLinkCacheDBs.filter().videoIdEqualTo(id).findFirstSync();
  }

  // --- Downloads ---
  static Future<void> putDownloadDB({
    required String fileName,
    required String filePath,
    required DateTime lastDownloaded,
    required MediaItemModel mediaItem,
  }) async {
    Isar isarDB = await db;
    await addMediaItem(
        MediaItem2MediaItemDB(mediaItem), MusicStrConsts.downloadPlaylist);

    DownloadDB downloadDB = DownloadDB(
      fileName: fileName,
      filePath: filePath,
      lastDownloaded: lastDownloaded,
      mediaId: mediaItem.id,
    );
    DownloadDB? downloadDB0 = isarDB.downloadDBs
        .filter()
        .mediaIdEqualTo(mediaItem.id)
        .findFirstSync();
    if (downloadDB0 != null) {
      downloadDB0.fileName = fileName;
      downloadDB0.filePath = filePath;
      downloadDB0.lastDownloaded = lastDownloaded;
      isarDB.writeTxnSync(() => isarDB.downloadDBs.putSync(downloadDB0));
      return;
    }
    isarDB.writeTxnSync(() => isarDB.downloadDBs.putSync(downloadDB));
  }

  static Future<void> removeDownloadDB(MediaItemModel mediaItem) async {
    Isar isarDB = await db;
    DownloadDB? downloadDB = isarDB.downloadDBs
        .filter()
        .mediaIdEqualTo(mediaItem.id)
        .findFirstSync();
    if (downloadDB != null) {
      isarDB.writeTxnSync(() => isarDB.downloadDBs.deleteSync(downloadDB.id!));
      removeMediaItemFromPlaylist(MediaItem2MediaItemDB(mediaItem),
          MediaPlaylistDB(playlistName: MusicStrConsts.downloadPlaylist));
    }
    try {
      if (downloadDB != null) {
        File file = File("${downloadDB.filePath}/${downloadDB.fileName}");
        if (file.existsSync()) file.deleteSync();
      }
    } catch (e) {
      log("Failed to delete file", error: e, name: "MusicDB");
    }
  }

  static Future<DownloadDB?> getDownloadDB(MediaItemModel mediaItem) async {
    Isar isarDB = await db;
    final temp = isarDB.downloadDBs
        .filter()
        .mediaIdEqualTo(mediaItem.id)
        .findFirstSync();
    if (temp != null &&
        File("${temp.filePath}/${temp.fileName}").existsSync()) {
      return temp;
    }
    return null;
  }

  static Future<List<MediaItemModel>> getDownloadedSongs() async {
    Isar isarDB = await db;
    List<DownloadDB> downloadedSongs =
        isarDB.downloadDBs.where(sort: Sort.desc).findAllSync();
    downloadedSongs.sort((a, b) {
      final aDate = a.lastDownloaded;
      final bDate = b.lastDownloaded;
      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });

    List<MediaItemModel> mediaItems = List.empty(growable: true);
    for (var element in downloadedSongs) {
      try {
        final mediaItemDB = isarDB.mediaItemDBs
            .filter()
            .mediaIDEqualTo(element.mediaId)
            .findFirstSync() ??
            isarDB.mediaItemDBs
            .filter()
            .permaURLEqualTo(element.mediaId)
            .findFirstSync();

        if (mediaItemDB != null) {
          final mediaItem = MediaItemDB2MediaItem(mediaItemDB);
          final localFilePath = "${element.filePath}/${element.fileName}";
          final localCoverPath = "${element.filePath}/${element.mediaId}_cover.jpg";
          if (File(localCoverPath).existsSync()) {
            mediaItem.artUri = Uri.file(localCoverPath);
            mediaItem.extras?["local_cover"] = localCoverPath;
          }
          mediaItem.extras?["url"] = localFilePath;
          mediaItems.add(mediaItem);
        } else {
          final localFilePath = "${element.filePath}/${element.fileName}";
          final localCoverPath = "${element.filePath}/${element.mediaId}_cover.jpg";
          final hasLocalCover = File(localCoverPath).existsSync();
          final cleanTitle = element.fileName
              .replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '')
              .replaceAll('_', ' ');
          mediaItems.add(
            MediaItemModel(
              id: element.mediaId,
              title: cleanTitle,
              artist: tr.tDownloadedSong,
              artUri: hasLocalCover ? Uri.file(localCoverPath) : Uri.parse(""),
              extras: {
                "url": localFilePath,
                "perma_url": element.mediaId,
                "source": "Offline",
                if (hasLocalCover) "local_cover": localCoverPath,
              },
            ),
          );
        }
      } catch (e) {
        log("Error parsing downloaded song for mediaId ${element.mediaId}: $e", name: "MusicDB");
      }
    }
    return mediaItems;
  }

  // --- Lyrics ---
  static Future<void> putLyrics(Lyrics lyrics, {int? offset}) async {
    if (lyrics.mediaID != null) {
      Isar isarDB = await db;
      isarDB.writeTxnSync(() => isarDB.lyricsDBs.putSync(LyricsDB(
            mediaID: lyrics.mediaID!,
            sourceId: lyrics.id,
            plainLyrics: lyrics.lyricsPlain,
            syncedLyrics: lyrics.lyricsSynced,
            title: lyrics.title,
            source: "lrcnet",
            artist: lyrics.artist,
            album: lyrics.album,
            duration: double.parse(lyrics.duration ?? "0").toInt(),
            offset: offset,
            url: lyrics.url,
          )));
    }
  }

  static Future<Lyrics?> getLyrics(String mediaID) async {
    Isar isarDB = await db;
    LyricsDB? lyricsDB =
        isarDB.lyricsDBs.filter().mediaIDEqualTo(mediaID).findFirstSync();
    if (lyricsDB != null) {
      return Lyrics(
        id: lyricsDB.sourceId,
        title: lyricsDB.title,
        artist: lyricsDB.artist,
        album: lyricsDB.album,
        duration: lyricsDB.duration.toString(),
        lyricsPlain: lyricsDB.plainLyrics,
        lyricsSynced: lyricsDB.syncedLyrics,
        provider: LyricsProvider.lrcnet,
        url: lyricsDB.url,
        mediaID: lyricsDB.mediaID,
      );
    }
    return null;
  }

  static Future<void> removeLyricsById(String mediaID) async {
    Isar isarDB = await db;
    isarDB.writeTxnSync(() =>
        isarDB.lyricsDBs.filter().mediaIDEqualTo(mediaID).deleteAllSync());
  }

  // --- Reorder ---
  static Future<void> reorderItemPositionInPlaylist(
      MediaPlaylistDB mediaPlaylistDB, int oldIdx, int newIdx) async {
    Isar isarDB = await db;
    MediaPlaylistDB? mediaPlaylistDB0 =
        mediaPlaylistDB.isarId != Isar.autoIncrement
            ? isarDB.mediaPlaylistDBs
                .where()
                .isarIdEqualTo(mediaPlaylistDB.isarId)
                .findFirstSync()
            : null;
    mediaPlaylistDB0 ??= isarDB.mediaPlaylistDBs
        .filter()
        .playlistNameEqualTo(mediaPlaylistDB.playlistName)
        .findFirstSync();

    if (mediaPlaylistDB0 != null) {
      final items = mediaPlaylistDB0.mediaItems.toList();
      List<int> rankList = mediaPlaylistDB0.mediaRanks.toList(growable: true);
      if (rankList.length != items.length) {
        rankList = items.map((e) => e.id ?? 0).toList(growable: true);
      }
      if (oldIdx >= 0 &&
          newIdx >= 0 &&
          rankList.length > oldIdx &&
          rankList.length > newIdx) {
        int element = rankList.removeAt(oldIdx);
        rankList.insert(newIdx, element);
        mediaPlaylistDB0.mediaRanks = rankList;
        mediaPlaylistDB0.lastUpdated = DateTime.now();
        isarDB.writeTxnSync(
            () => isarDB.mediaPlaylistDBs.putSync(mediaPlaylistDB0!));
      }
    }
  }

  static Future<void> renamePlaylist(String oldName, String newName) async {
    if (oldName.isEmpty || newName.isEmpty || oldName == newName) return;
    Isar isarDB = await db;

    // Check if new playlist name already exists
    final exists = isarDB.mediaPlaylistDBs
        .filter()
        .playlistNameEqualTo(newName)
        .findFirstSync();
    if (exists != null) return;

    final oldPlaylist = isarDB.mediaPlaylistDBs
        .filter()
        .playlistNameEqualTo(oldName)
        .findFirstSync();
    if (oldPlaylist == null) return;

    // Get old items & ranks
    final mediaItemsList = oldPlaylist.mediaItems.toList();
    final rankList = oldPlaylist.mediaRanks.toList();

    // Create new playlist
    final newPlaylist = MediaPlaylistDB(
      playlistName: newName,
      lastUpdated: DateTime.now(),
    );
    newPlaylist.mediaRanks = rankList;

    isarDB.writeTxnSync(() {
      isarDB.mediaPlaylistDBs.putSync(newPlaylist);
      newPlaylist.mediaItems.addAll(mediaItemsList);
      newPlaylist.mediaItems.saveSync();
    });

    // Copy PlaylistInfo
    final oldInfo = isarDB.playlistsInfoDBs
        .filter()
        .playlistNameEqualTo(oldName)
        .findFirstSync();
    if (oldInfo != null) {
      final newInfo = PlaylistsInfoDB(
        playlistName: newName,
        lastUpdated: DateTime.now(),
        isAlbum: oldInfo.isAlbum,
        artURL: oldInfo.artURL,
        description: oldInfo.description,
        permaURL: oldInfo.permaURL,
        source: oldInfo.source,
        artists: oldInfo.artists,
      );
      isarDB.writeTxnSync(() {
        isarDB.playlistsInfoDBs.putSync(newInfo);
      });
    }

    // Delete old playlist
    isarDB.writeTxnSync(() {
      isarDB.mediaPlaylistDBs.deleteSync(oldPlaylist.isarId);
      if (oldInfo != null) {
        isarDB.playlistsInfoDBs.deleteSync(oldInfo.isarId);
      }
    });

    // Update settings references
    final pinnedStr = await getSettingStr('pinnedPlaylists', defaultValue: '');
    if (pinnedStr!.isNotEmpty) {
      final pins = pinnedStr.split(',').map((p) => p.trim()).toList();
      if (pins.contains(oldName)) {
        final idx = pins.indexOf(oldName);
        pins[idx] = newName;
        await putSettingStr('pinnedPlaylists', pins.join(','));
      }
    }

    final orderStr = await getSettingStr('playlistOrder', defaultValue: '');
    if (orderStr!.isNotEmpty) {
      final orders = orderStr.split(',').map((o) => o.trim()).toList();
      if (orders.contains(oldName)) {
        final idx = orders.indexOf(oldName);
        orders[idx] = newName;
        await putSettingStr('playlistOrder', orders.join(','));
      }
    }
  }

  static Future<void> updatePlaylistDetails(
    String playlistName, {
    String? newDescription,
    String? newArtURL,
  }) async {
    Isar isarDB = await db;
    final info = isarDB.playlistsInfoDBs
        .filter()
        .playlistNameEqualTo(playlistName)
        .findFirstSync();
    if (info != null) {
      isarDB.writeTxnSync(() {
        if (newDescription != null) info.description = newDescription;
        if (newArtURL != null) info.artURL = newArtURL;
        info.lastUpdated = DateTime.now();
        isarDB.playlistsInfoDBs.putSync(info);
      });
    } else {
      await createPlaylistInfo(
        playlistName,
        description: newDescription,
        artURL: newArtURL,
      );
    }
  }

  static Future<Stream<void>> watchRecentlyPlayed() async {
    Isar isarDB = await db;
    return isarDB.recentlyPlayedDBs.watchLazy();
  }
}
