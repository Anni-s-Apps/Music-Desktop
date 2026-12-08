import 'package:flutter/foundation.dart';
import 'package:desktop_music_player/features/music/models/album_model.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/models/playlist_model.dart';
import 'package:desktop_music_player/features/music/models/saavn_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/source_engines.dart';
import 'package:desktop_music_player/features/music/models/youtube_vid_model.dart';
import 'package:desktop_music_player/features/music/models/yt_music_model.dart';
import 'package:desktop_music_player/features/music/models/search_suggestion_model.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/saavn_api.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/youtube_api.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';

enum LoadingState { initial, loading, loaded, noInternet }

enum ResultTypes {
  all(val: 'All'),
  songs(val: 'Songs'),
  videos(val: 'Videos'),
  albums(val: 'Albums'),
  artists(val: 'Artists'),
  playlists(val: 'Playlists'),
  featuredPlaylists(val: 'Featured Playlists'),
  podcasts(val: 'Podcasts');

  final String val;
  const ResultTypes({required this.val});
}

class SearchProvider extends ChangeNotifier {
  LoadingState _loadingState = LoadingState.initial;
  List<MediaItemModel> _mediaItems = [];
  List<MediaItemModel> _videoItems = [];
  List<AlbumModel> _albumItems = [];
  List<PlaylistOnlModel> _playlistItems = [];
  List<PlaylistOnlModel> _featuredPlaylistItems = [];
  List<PlaylistOnlModel> _podcastItems = [];
  List<ArtistModel> _artistItems = [];
  List<SearchSuggestion> _suggestions = [];
  bool _isLoadingSuggestions = false;
  SourceEngine? _sourceEngine;
  ResultTypes _resultType = ResultTypes.all;
  bool _hasReachedMax = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _continuationToken;
  int _currentPage = 1;
  String _currentQuery = '';

  LoadingState get loadingState => _loadingState;
  List<MediaItemModel> get mediaItems => _mediaItems;
  List<MediaItemModel> get videoItems => _videoItems;
  List<AlbumModel> get albumItems => _albumItems;
  List<PlaylistOnlModel> get playlistItems => _playlistItems;
  List<PlaylistOnlModel> get featuredPlaylistItems => _featuredPlaylistItems;
  List<PlaylistOnlModel> get podcastItems => _podcastItems;
  List<ArtistModel> get artistItems => _artistItems;
  List<SearchSuggestion> get suggestions => _suggestions;
  bool get isLoadingSuggestions => _isLoadingSuggestions;
  SourceEngine? get sourceEngine => _sourceEngine;
  ResultTypes get resultType => _resultType;
  bool get hasReachedMax => _hasReachedMax;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;

  void clearSearch() {
    _loadingState = LoadingState.initial;
    _mediaItems = [];
    _videoItems = [];
    _albumItems = [];
    _playlistItems = [];
    _featuredPlaylistItems = [];
    _podcastItems = [];
    _artistItems = [];
    _suggestions = [];
    _isLoadingSuggestions = false;
    _sourceEngine = null;
    _resultType = ResultTypes.all;
    _hasReachedMax = false;
    _isLoadingMore = false;
    _hasMore = true;
    _continuationToken = null;
    _currentPage = 1;
    _currentQuery = "";
    notifyListeners();
  }

  void clearSuggestions() {
    _suggestions = [];
    _isLoadingSuggestions = false;
    notifyListeners();
  }

  Future<void> fetchSuggestions(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      clearSuggestions();
      return;
    }

    _isLoadingSuggestions = true;
    notifyListeners();

    try {
      final rawList = await YTMusic().getSearchSuggestions(trimmed);
      _suggestions = parseSearchSuggestions(rawList);
    } catch (e, st) {
      debugPrint('[SearchProvider] ❌ Error fetching suggestions: $e\n$st');
      _suggestions = [];
    } finally {
      _isLoadingSuggestions = false;
      notifyListeners();
    }
  }

  Future<void> search(
    String query, {
    SourceEngine sourceEngine = SourceEngine.eng_YTM,
    ResultTypes resultType = ResultTypes.all,
  }) async {
    _resultType = resultType;
    _sourceEngine = sourceEngine;
    _currentQuery = query;
    _currentPage = 1;
    _continuationToken = null;
    _hasMore = true;
    _isLoadingMore = false;
    _mediaItems = [];
    _videoItems = [];
    _albumItems = [];
    _playlistItems = [];
    _featuredPlaylistItems = [];
    _podcastItems = [];
    _artistItems = [];
    notifyListeners();

    switch (sourceEngine) {
      case SourceEngine.eng_YTM:
        await _searchYTM(query, resultType);
        break;
      case SourceEngine.eng_YTV:
        await _searchYTV(query, resultType);
        break;
      case SourceEngine.eng_JIS:
        await _searchJIS(query, resultType);
        break;
    }
  }

  Future<void> _searchYTM(String query, ResultTypes resultType) async {
    _loadingState = LoadingState.loading;
    notifyListeners();

    if (resultType == ResultTypes.all) {
      final results = await Future.wait([
        YTMusic().searchYtm(query, type: 'songs'),
        YTMusic().searchYtm(query, type: 'artists'),
        YTMusic().searchYtm(query, type: 'albums'),
        YTMusic().searchYtm(query, type: 'playlists'),
        YTMusic().searchYtm(query, type: 'videos'),
        YTMusic().searchYtm(query, type: 'featured_playlists'),
        YTMusic().searchYtm(query, type: 'podcasts'),
      ]);

      if (results[0] != null && (results[0] as Map)['songs'] != null) {
        _mediaItems = ytmMapList2MediaItemList((results[0] as Map)['songs']);
      }

      if (results[1] != null && (results[1] as Map)['artists'] != null) {
        _artistItems = ytmMap2Artists((results[1] as Map)['artists']);
      }

      if (results[2] != null && (results[2] as Map)['albums'] != null) {
        _albumItems = saavnMap2Albums({'Albums': (results[2] as Map)['albums']});
      }
      if (results[3] != null && (results[3] as Map)['playlists'] != null) {
        _playlistItems = ytmMap2Playlists((results[3] as Map)['playlists']);
      }
      if (results[4] != null && ((results[4] as Map)['videos'] != null || (results[4] as Map)['songs'] != null)) {
        final rawVid = List.from((results[4] as Map)['videos'] ?? (results[4] as Map)['songs'] ?? []);
        for (var item in rawVid) {
          if (item is Map) {
            item['type'] = 'video';
          }
        }
        _videoItems = ytmMapList2MediaItemList(rawVid);
      }
      if (results[5] != null && (results[5] as Map)['playlists'] != null) {
        _featuredPlaylistItems = ytmMap2Playlists((results[5] as Map)['playlists']);
      }
      if (results[6] != null && ((results[6] as Map)['podcasts'] != null || (results[6] as Map)['playlists'] != null)) {
        final rawPod = (results[6] as Map)['podcasts'] ?? (results[6] as Map)['playlists'] ?? [];
        _podcastItems = ytmMap2Playlists(rawPod);
      }
    } else {
      String? filter;
      switch (resultType) {
        case ResultTypes.songs:
          filter = 'songs';
          break;
        case ResultTypes.videos:
          filter = 'videos';
          break;
        case ResultTypes.albums:
          filter = 'albums';
          break;
        case ResultTypes.artists:
          filter = 'artists';
          break;
        case ResultTypes.playlists:
          filter = 'playlists';
          break;
        case ResultTypes.featuredPlaylists:
          filter = 'featured_playlists';
          break;
        case ResultTypes.podcasts:
          filter = 'podcasts';
          break;
        case ResultTypes.all:
          filter = null;
          break;
      }

      if (resultType == ResultTypes.artists) {
        final res = await YTMusic().searchYtm(query, type: 'artists');
        if (res != null && res['artists'] != null) {
          _artistItems = ytmMap2Artists(res['artists']);
          _continuationToken = res['continuation'];
          _hasMore = _continuationToken != null;
        } else {
          _hasMore = false;
        }
      } else {
        final res = await YTMusic().searchYtm(query, type: filter);
        if (res != null) {
          _continuationToken = res['continuation'];
          _hasMore = _continuationToken != null;
          if (resultType == ResultTypes.songs || resultType == ResultTypes.videos) {
            final rawList = List.from(res['songs'] ?? res['videos'] ?? []);
            if (resultType == ResultTypes.videos) {
              for (var item in rawList) {
                if (item is Map) {
                  item['type'] = 'video';
                }
              }
            }
            _mediaItems = ytmMapList2MediaItemList(rawList);
          } else if (resultType == ResultTypes.albums) {
            _albumItems = saavnMap2Albums({'Albums': res['albums'] ?? []});
          } else {
            final rawList = res['podcasts'] ?? res['playlists'] ?? [];
            _playlistItems = ytmMap2Playlists(rawList);
          }
        } else {
          _hasMore = false;
        }
      }
    }

    _loadingState = LoadingState.loaded;
    notifyListeners();
  }

  Future<void> _searchYTV(String query, ResultTypes resultType) async {
    _loadingState = LoadingState.loading;
    notifyListeners();

    if (resultType == ResultTypes.all) {
      final futures = await Future.wait([
        YouTubeServices().fetchSearchResults(query),
        YouTubeServices().searchChannels(query),
        YouTubeServices().fetchSearchResults(query, playlist: true),
      ]);

      // 1. Videos
      final vidRes = futures[0] as List<dynamic>;
      if (vidRes.isNotEmpty && vidRes[0] is Map && vidRes[0]['items'] != null) {
        _mediaItems = fromYtVidSongMapList2MediaItemList(vidRes[0]['items']);
      }

      // 2. Channels
      final channelResults = futures[1] as List<Map<String, dynamic>>? ?? [];
      final List<ArtistModel> channelArtists = [];
      for (var ch in channelResults) {
        final chId = ch['channelId']?.toString() ?? '';
        final chName = ch['name']?.toString() ?? '';
        channelArtists.add(ArtistModel(
          name: chName,
          imageUrl: ch['thumbnail']?.toString() ?? '',
          source: 'youtube',
          sourceId: chId,
          sourceURL: 'https://www.youtube.com/channel/$chId',
          description: ch['description']?.toString() ?? '',
          subscribers: ch['subscribers']?.toString() ?? 'Channel',
        ));
      }
      _artistItems = channelArtists;

      // 3. Playlists
      final plRes = futures[2] as List<dynamic>;
      if (plRes.isNotEmpty && plRes[0] is Map && plRes[0]['items'] != null) {
        _playlistItems = ytvMap2Playlists({'playlists': plRes[0]['items']});
      }
      _hasMore = false;
    } else if (resultType == ResultTypes.artists) {
      final channelResults = await YouTubeServices().searchChannels(query);
      final List<ArtistModel> channelArtists = [];
      for (var ch in channelResults) {
        final chId = ch['channelId']?.toString() ?? '';
        final chName = ch['name']?.toString() ?? '';
        channelArtists.add(ArtistModel(
          name: chName,
          imageUrl: ch['thumbnail']?.toString() ?? '',
          source: 'youtube',
          sourceId: chId,
          sourceURL: 'https://www.youtube.com/channel/$chId',
          description: ch['description']?.toString() ?? '',
          subscribers: ch['subscribers']?.toString() ?? 'Channel',
        ));
      }
      _artistItems = channelArtists;
      _hasMore = false;
    } else if (resultType == ResultTypes.playlists ||
        resultType == ResultTypes.featuredPlaylists ||
        resultType == ResultTypes.podcasts) {
      final res = await YouTubeServices().fetchSearchResults(
        query,
        playlist: true,
      );
      if (res.isNotEmpty && res[0]['items'] != null) {
        _playlistItems = ytvMap2Playlists({'playlists': res[0]['items']});
      }
      _hasMore = _playlistItems.isNotEmpty;
    } else {
      final res = await YouTubeServices().fetchSearchResults(query);
      _mediaItems = fromYtVidSongMapList2MediaItemList(res[0]['items']);
      _hasMore = _mediaItems.isNotEmpty;
    }
    _loadingState = LoadingState.loaded;
    notifyListeners();
  }

  Future<void> _searchJIS(String query, ResultTypes resultType) async {
    _loadingState = LoadingState.loading;
    _currentQuery = query;
    _currentPage = 1;
    notifyListeners();

    if (resultType == ResultTypes.all) {
      final results = await Future.wait([
        SaavnAPI().fetchSongSearchResults(searchQuery: query, page: 1),
        SaavnAPI().fetchAlbumResults(query, page: 1),
        SaavnAPI().fetchPlaylistResults(query, page: 1),
        SaavnAPI().fetchArtistResults(query, page: 1),
      ]);

      final songRes = results[0] as Map<String, dynamic>;
      _mediaItems = fromSaavnSongMapList2MediaItemList(songRes['songs'] ?? []);

      final albumRes = results[1] as List;
      _albumItems = saavnMap2Albums({'Albums': albumRes});

      final playlistRes = results[2] as List;
      _playlistItems = saavnMap2Playlists({'Playlists': playlistRes});

      final artistRes = results[3] as List;
      _artistItems = saavnMap2Artists({'Artists': artistRes});

      _hasMore = false;
    } else {
      switch (resultType) {
        case ResultTypes.songs:
        case ResultTypes.videos:
          final res = await SaavnAPI().fetchSongSearchResults(
            searchQuery: query,
            page: _currentPage,
          );
          _mediaItems = fromSaavnSongMapList2MediaItemList(res['songs'] ?? []);
          _hasMore = _mediaItems.length >= 20;
          break;
        case ResultTypes.albums:
          final res = await SaavnAPI().fetchAlbumResults(query, page: _currentPage);
          _albumItems = saavnMap2Albums({'Albums': res});
          _hasMore = _albumItems.length >= 20;
          break;
        case ResultTypes.playlists:
        case ResultTypes.featuredPlaylists:
        case ResultTypes.podcasts:
          final res = await SaavnAPI().fetchPlaylistResults(query, page: _currentPage);
          _playlistItems = saavnMap2Playlists({'Playlists': res});
          _hasMore = _playlistItems.length >= 20;
          break;
        case ResultTypes.artists:
          final res = await SaavnAPI().fetchArtistResults(query, page: _currentPage);
          _artistItems = saavnMap2Artists({'Artists': res});
          _hasMore = _artistItems.length >= 20;
          break;
        default:
          break;
      }
    }

    _loadingState = LoadingState.loaded;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasMore || _loadingState != LoadingState.loaded) return;
    if (_resultType == ResultTypes.all) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      switch (_sourceEngine) {
        case SourceEngine.eng_YTM:
          await _loadMoreYTM();
          break;
        case SourceEngine.eng_YTV:
          await _loadMoreYTV();
          break;
        case SourceEngine.eng_JIS:
          await _loadMoreJIS();
          break;
        default:
          _hasMore = false;
      }
    } catch (e, st) {
      debugPrint('[SearchProvider] ❌ Error in loadMore: $e\n$st');
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> _loadMoreYTM() async {
    if (_continuationToken == null || _continuationToken!.isEmpty) {
      _hasMore = false;
      return;
    }
    String? filter;
    switch (_resultType) {
      case ResultTypes.songs: filter = 'songs'; break;
      case ResultTypes.videos: filter = 'videos'; break;
      case ResultTypes.albums: filter = 'albums'; break;
      case ResultTypes.artists: filter = 'artists'; break;
      case ResultTypes.playlists: filter = 'playlists'; break;
      case ResultTypes.featuredPlaylists: filter = 'featured_playlists'; break;
      case ResultTypes.podcasts: filter = 'podcasts'; break;
      case ResultTypes.all: return;
    }

    final res = await YTMusic().searchYtm(
      _currentQuery,
      type: filter,
      continuation: _continuationToken,
    );

    if (res == null) {
      _hasMore = false;
      return;
    }

    _continuationToken = res['continuation'];
    if (_continuationToken == null || _continuationToken!.isEmpty) {
      _hasMore = false;
    }

    if (_resultType == ResultTypes.songs || _resultType == ResultTypes.videos) {
      final rawList = List.from(res['songs'] ?? res['videos'] ?? []);
      if (_resultType == ResultTypes.videos) {
        for (var item in rawList) {
          if (item is Map) item['type'] = 'video';
        }
      }
      final newItems = ytmMapList2MediaItemList(rawList);
      if (newItems.isEmpty) _hasMore = false;
      _mediaItems.addAll(newItems);
    } else if (_resultType == ResultTypes.artists) {
      final rawList = res['artists'] ?? [];
      final newItems = ytmMap2Artists(rawList);
      if (newItems.isEmpty) _hasMore = false;
      _artistItems.addAll(newItems);
    } else if (_resultType == ResultTypes.albums) {
      final rawList = res['albums'] ?? [];
      final newItems = saavnMap2Albums({'Albums': rawList});
      if (newItems.isEmpty) _hasMore = false;
      _albumItems.addAll(newItems);
    } else {
      final rawList = res['podcasts'] ?? res['playlists'] ?? [];
      final newItems = ytmMap2Playlists(rawList);
      if (newItems.isEmpty) _hasMore = false;
      _playlistItems.addAll(newItems);
    }
  }

  Future<void> _loadMoreYTV() async {
    if (_resultType == ResultTypes.songs || _resultType == ResultTypes.videos) {
      final newMaps = await YouTubeServices().fetchNextVideoSearchResults();
      if (newMaps.isEmpty) {
        _hasMore = false;
        return;
      }
      final newItems = fromYtVidSongMapList2MediaItemList(newMaps);
      _mediaItems.addAll(newItems);
    } else if (_resultType == ResultTypes.playlists ||
        _resultType == ResultTypes.featuredPlaylists ||
        _resultType == ResultTypes.podcasts) {
      final newMaps = await YouTubeServices().fetchNextPlaylistSearchResults();
      if (newMaps.isEmpty) {
        _hasMore = false;
        return;
      }
      final newItems = ytvMap2Playlists({'playlists': newMaps});
      _playlistItems.addAll(newItems);
    } else {
      _hasMore = false;
    }
  }

  Future<void> _loadMoreJIS() async {
    _currentPage++;
    switch (_resultType) {
      case ResultTypes.songs:
      case ResultTypes.videos:
        final res = await SaavnAPI().fetchSongSearchResults(
          searchQuery: _currentQuery,
          page: _currentPage,
        );
        final newItems = fromSaavnSongMapList2MediaItemList(res['songs'] ?? []);
        if (newItems.isEmpty) {
          _hasMore = false;
        } else {
          _mediaItems.addAll(newItems);
        }
        break;
      case ResultTypes.albums:
        final res = await SaavnAPI().fetchAlbumResults(
          _currentQuery,
          page: _currentPage,
        );
        final newItems = saavnMap2Albums({'Albums': res});
        if (newItems.isEmpty) {
          _hasMore = false;
        } else {
          _albumItems.addAll(newItems);
        }
        break;
      case ResultTypes.playlists:
      case ResultTypes.featuredPlaylists:
      case ResultTypes.podcasts:
        final res = await SaavnAPI().fetchPlaylistResults(
          _currentQuery,
          page: _currentPage,
        );
        final newItems = saavnMap2Playlists({'Playlists': res});
        if (newItems.isEmpty) {
          _hasMore = false;
        } else {
          _playlistItems.addAll(newItems);
        }
        break;
      case ResultTypes.artists:
        final res = await SaavnAPI().fetchArtistResults(
          _currentQuery,
          page: _currentPage,
        );
        final newItems = saavnMap2Artists({'Artists': res});
        if (newItems.isEmpty) {
          _hasMore = false;
        } else {
          _artistItems.addAll(newItems);
        }
        break;
      case ResultTypes.all:
        _hasMore = false;
        break;
    }
  }
}
