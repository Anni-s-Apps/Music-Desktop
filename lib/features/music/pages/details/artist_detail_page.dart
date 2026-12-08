import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/models/artist_extras.dart';
import 'package:desktop_music_player/features/music/services/artist_resolver.dart';
import 'package:desktop_music_player/features/music/widgets/artist/artist_about_tab.dart';
import 'package:desktop_music_player/features/music/models/album_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/saavn_model.dart';
import 'package:desktop_music_player/features/music/models/yt_music_model.dart';
import 'package:desktop_music_player/features/music/models/youtube_vid_model.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/saavn_api.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/youtube_api.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/providers/downloader_provider.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/artist_info_service.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';
import 'package:desktop_music_player/features/music/widgets/player/play_pause_button.dart';
import './album_detail_page.dart';
import './youtube_playlist_page.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class ArtistDetailPage extends StatefulWidget {
  final ArtistModel artist;

  /// Song the artist was opened from (its source/ids help [ArtistResolver]).
  final MediaItemModel? song;

  /// Extra id hint (e.g. channel id from the artist-info card).
  final String? hintId;

  const ArtistDetailPage({super.key, required this.artist, this.song, this.hintId});

  @override
  State<ArtistDetailPage> createState() => _ArtistDetailPageState();
}

class _ArtistDetailPageState extends State<ArtistDetailPage>
    with SingleTickerProviderStateMixin {
  late ArtistModel _artist;
  bool _isLoading = true;
  String? _error;
  late TabController _tabController;
  int _selectedTabIndex = 0;

  String? _resolvedChannelId;
  bool get _isChannel =>
      _artist.source == 'youtube' ||
      _artist.sourceId.contains('youtube') ||
      _artist.sourceId.replaceAll('youtube', '').trim().startsWith('UC') ||
      (_resolvedChannelId != null && _resolvedChannelId!.startsWith('UC'));

  String? _videosContinuationToken;
  String? _playlistsContinuationToken;
  bool _isLoadingMoreVideos = false;
  bool _isLoadingMorePlaylists = false;
  late final ScrollController _scrollController;
  bool _isAddedToLibrary = false;

  ArtistInfo? _artistInfo;
  ArtistExtras _extras = ArtistExtras.empty;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _artist = widget.artist;
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_handleTabChange);
    // Start the data work after the push animation (cheap skeleton meanwhile).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _checkLibraryStatus();
      _loadArtistDetails();
      _fetchArtistInfo();
    });
  }

  Future<void> _fetchArtistInfo() async {
    try {
      final info = await ArtistInfoService.fetchArtistInfo(_artist.name);
      if (mounted && info != null) {
        setState(() {
          _artistInfo = info;
        });
      }
    } catch (e) {
      debugPrint('[ArtistDetailPage] ⚠️ Error fetching artist info stats: $e');
    }
  }

  Future<void> _checkLibraryStatus() async {
    try {
      final info = await MusicDBService.getPlaylistInfo(_artist.name);
      if (mounted) {
        setState(() => _isAddedToLibrary = info != null);
      }
    } catch (e) {
      debugPrint('[ArtistDetailPage] ⚠️ Error checking library status: $e');
    }
  }

  Future<void> _toggleLibrary() async {
    if (_isLoading || _artist.songs.isEmpty) return;

    if (_isAddedToLibrary) {
      await MusicDBService.removePlaylistByName(_artist.name);
      if (mounted) {
        setState(() => _isAddedToLibrary = false);
        UnifiedNotification.show(
          context,
          message: tr.tRemovedFromLibrary,
          duration: const Duration(seconds: 2),
        );
      }
    } else {
      UnifiedNotification.show(
        context,
        message: tr.tAddingToLibrary,
        duration: const Duration(seconds: 2),
      );
      for (final item in _artist.songs) {
        await MusicDBService.addMediaItem(
          MediaItem2MediaItemDB(item),
          _artist.name,
        );
      }
      await MusicDBService.createPlaylistInfo(
        _artist.name,
        artURL: _artist.imageUrl,
        description: _artist.description,
        permaURL: _artist.sourceURL,
        source: _artist.source,
        artists: _artist.name,
        isAlbum: false,
      );
      if (mounted) {
        setState(() => _isAddedToLibrary = true);
        UnifiedNotification.show(
          context,
          message: tr.tAddedToLibrary,
          duration: const Duration(seconds: 2),
        );
      }
    }
  }

  void _downloadSongs() {
    if (_isLoading || _artist.songs.isEmpty) return;
    final downloader = context.read<DownloaderProvider>();
    int queued = 0;
    for (final song in _artist.songs) {
      downloader.downloadSong(
        song,
        onMessage: (msg) {
          if (queued == 0 && mounted) {
            UnifiedNotification.show(
              context,
              message: msg,
              duration: const Duration(seconds: 2),
            );
          }
        },
      );
      queued++;
    }
    if (mounted) {
      UnifiedNotification.show(
        context,
        message: tr.tQueuedSongsForDownload('$queued'),
        duration: const Duration(seconds: 2),
      );
    }
  }

  void _handleTabChange() {
    if (!mounted || _selectedTabIndex == _tabController.index) return;
    setState(() {
      _selectedTabIndex = _tabController.index;
    });
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  static final Map<String, String> _resolvedIdCache = {};

  Future<void> _loadArtistDetails() async {
    debugPrint('\n=====================================================');
    debugPrint('🚀 [ArtistDetailPage] _loadArtistDetails START');
    debugPrint('   - Artist/Channel Name: "${_artist.name}"');
    debugPrint('   - Source: "${_artist.source}"');
    debugPrint('   - Source ID: "${_artist.sourceId}"');
    debugPrint('   - Source URL: "${_artist.sourceURL}"');
    debugPrint('   - Pre-existing Songs: ${_artist.songs.length}');
    debugPrint('   - Pre-existing Albums: ${_artist.albums.length}');
    debugPrint('   - _isChannel: $_isChannel');
    debugPrint('=====================================================');
    try {
      // Bug #2: every entry point goes through the same resolver, which turns
      // names / mixed ids into a loadable (source, id) pair.
      _artist = await ArtistResolver.resolve(_artist, song: widget.song, hintId: widget.hintId);
      debugPrint('[ArtistDetailPage] 🧭 Resolved -> source="${_artist.source}", id="${_artist.sourceId}"');
      if (_artist.songs.isNotEmpty && _artist.albums.isNotEmpty) {
        debugPrint('[ArtistDetailPage] ⚡ Artist already has ${_artist.songs.length} songs & ${_artist.albums.length} albums preloaded. Skipping network load.');
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      bool loaded = false;
      final isExplicitYouTube = _artist.sourceURL.contains('youtube') ||
          _artist.sourceId.contains('youtube') ||
          _artist.sourceId.startsWith('UC') ||
          _artist.source == 'youtube' ||
          _artist.source == 'ytm';

      debugPrint('[ArtistDetailPage] 🔍 Engine routing: isExplicitYouTube=$isExplicitYouTube (source="${_artist.source}")');

      if (!isExplicitYouTube) {
        try {
          var token = Uri.parse(_artist.sourceURL).pathSegments.isNotEmpty
              ? Uri.parse(_artist.sourceURL).pathSegments.last
              : _artist.sourceId;

          if (token.contains(' ') || !RegExp(r'^\d+$|^[a-zA-Z0-9\-]+$').hasMatch(token)) {
            if (_resolvedIdCache.containsKey(token)) {
              token = _resolvedIdCache[token]!;
              debugPrint('[ArtistDetailPage] ⚡ Resolved Saavn token from cache: $token');
            } else {
              debugPrint('[ArtistDetailPage] 🔍 Saavn token looks like a name, searching Saavn for: "$token"...');
              final searchRes = await SaavnAPI().fetchArtistResults(token);
              if (searchRes.isNotEmpty) {
                final firstResult = searchRes.first;
                final foundToken = firstResult['artistId']?.toString() ?? firstResult['id']?.toString();
                if (foundToken != null && foundToken.isNotEmpty) {
                  _resolvedIdCache[_artist.sourceId] = foundToken; // cache it
                  token = foundToken;
                  debugPrint('[ArtistDetailPage] 🎯 Resolved Saavn artist token to: "$token"');
                }
              }
            }
          }

          debugPrint('[ArtistDetailPage] 🎵 Fetching Saavn artist details for token/id: "$token"...');
          final res = await SaavnAPI().fetchArtistDetails(token);
          final songs = fromSaavnSongMapList2MediaItemList(res['songs'] ?? []);
          final albums = saavnMap2Albums({'Albums': res['albums'] ?? []});
          _extras = ArtistExtras.fromSaavn(res);
          final saavnImg = (res['artistDetails'] is Map ? res['artistDetails']['image'] : null)?.toString() ?? '';
          if ((_artist.imageUrl.isEmpty || _artist.imageUrl == 'null') && saavnImg.isNotEmpty) _artist = _artist.copyWith(imageUrl: saavnImg);
          debugPrint('[ArtistDetailPage] 📦 Saavn Artist loaded -> ${songs.length} songs, ${albums.length} albums');
          if (songs.isNotEmpty || albums.isNotEmpty) {
            _artist = _artist.copyWith(songs: songs, albums: albums);
            loaded = true;
          } else {
            debugPrint('[ArtistDetailPage] ⚠️ Saavn returned 0 songs for "$token". Falling back to YTMusic...');
          }
        } catch (e) {
          debugPrint('[ArtistDetailPage] ⚠️ Saavn artist fetch error: $e. Falling back to YTMusic...');
        }
      }

      if (!loaded) {
        var cleanId = _artist.sourceId.replaceAll("youtube", "").trim();
        debugPrint('[ArtistDetailPage] 🎥 YouTube/YTM Path: cleanId="$cleanId", source="${_artist.source}", isChannel=$_isChannel');

        // If explicitly from YTMusic, attempt YTMusic().getArtistFull directly first
        if (_artist.source == 'ytm') {
          debugPrint('[ArtistDetailPage] 🎵 Source is ytm, fetching YTMusic artist directly for cleanId: "$cleanId"...');
          try {
            final res = await YTMusic().getArtistFull(cleanId);
            if (res != null) {
              _extras = ArtistExtras.fromYtm(res);
              if ((_artist.imageUrl.isEmpty || _artist.imageUrl == 'null') && (res['thumbnail']?.toString() ?? '').isNotEmpty) {
                _artist = _artist.copyWith(imageUrl: res['thumbnail'].toString());
              }
              final songs = ytmMapList2MediaItemList(res['songs'] ?? []);
              final albums = ytmMap2Albums(List<Map>.from(res['albums'] ?? []));
              debugPrint('[ArtistDetailPage] 📦 YTMusic Artist loaded -> ${songs.length} songs, ${albums.length} albums');
              if (songs.isNotEmpty || albums.isNotEmpty) {
                _artist = _artist.copyWith(songs: songs, albums: albums);
                loaded = true;
              }
            }
          } catch (e) {
            debugPrint('[ArtistDetailPage] ⚠️ Error fetching direct YTM artist: $e');
          }
        }

        var isChannel = _artist.source == 'youtube' || cleanId.startsWith('UC');
        if (!loaded && _artist.source == 'youtube' && !cleanId.startsWith('UC')) {
          try {
            debugPrint('[ArtistDetailPage] 🔍 cleanId "$cleanId" is not UC channelId. Resolving via YouTube channel search for "${_artist.name}"...');
            final channels = await YouTubeServices().searchChannels(_artist.name);
            debugPrint('[ArtistDetailPage] 🔍 searchChannels found ${channels.length} matches');
            if (channels.isNotEmpty) {
              cleanId = channels.first['channelId']?.toString() ?? cleanId;
              _resolvedChannelId = cleanId;
              isChannel = true;
              debugPrint('[ArtistDetailPage] 🎯 Resolved channel ID: "$cleanId" (${channels.first['name']})');
            }
          } catch (e) {
            debugPrint('[ArtistDetailPage] ⚠️ Error resolving channel: $e');
          }
        }

        if (cleanId.startsWith('UC')) {
          _resolvedChannelId = cleanId;
          isChannel = true;
        }

        if (!loaded && isChannel && cleanId.startsWith('UC')) {
          try {
            debugPrint('[ArtistDetailPage] 🎥 Fetching uploads & playlists for YouTube channel "$cleanId"...');
            final futures = await Future.wait([
              YouTubeServices().fetchChannelUploadsWithToken(cleanId, limit: 30),
              YouTubeServices().fetchChannelPlaylistsWithToken(cleanId, limit: 30),
            ]);
            final uploadsData = futures[0];
            final playlistsData = futures[1];
            final channelUploads = List<Map>.from(uploadsData['videos'] ?? []);
            final channelPlaylists = List<Map<String, dynamic>>.from(playlistsData['playlists'] ?? []);
            _videosContinuationToken = uploadsData['continuation'];
            _playlistsContinuationToken = playlistsData['continuation'];

            for (var cu in channelUploads) {
              if (cu['artist'] == null || cu['artist'].toString().isEmpty) {
                cu['artist'] = _artist.name;
              }
            }
            final songs = channelUploads.isNotEmpty
                ? fromYtVidSongMapList2MediaItemList(channelUploads)
                : <MediaItemModel>[];
            final albums = channelPlaylists.map((p) => AlbumModel(
              name: p['title']?.toString() ?? 'Playlist',
              imageURL: p['thumbnail']?.toString() ?? '',
              source: 'youtube',
              sourceId: p['id']?.toString() ?? '',
              artists: _artist.name,
              sourceURL: 'https://www.youtube.com/playlist?list=${p['id']}',
            )).toList();

            debugPrint('=====================================================');
            debugPrint('📦 [ArtistDetailPage] CHANNEL DATA LOADED FOR "${_artist.name}":');
            debugPrint('   - Channel ID: "$cleanId"');
            debugPrint('   - Total Videos: ${songs.length} (hasContinuation: ${_videosContinuationToken != null})');
            debugPrint('   - Total Playlists: ${albums.length} (hasContinuation: ${_playlistsContinuationToken != null})');
            debugPrint('=====================================================');

            if (songs.isNotEmpty) {
              _artist = _artist.copyWith(songs: songs, albums: albums);
              loaded = true;
            } else if (albums.isNotEmpty) {
              // Channel has playlists/albums but 0 uploaded videos (e.g. YouTube Topic channel)
              // Query YTMusic getArtistFull to get the actual release songs and high-res albums
              debugPrint('[ArtistDetailPage] ⚠️ Channel has 0 uploads but ${albums.length} playlists. Checking YTMusic for tracks...');
              try {
                final ytmRes = await YTMusic().getArtistFull(cleanId);
                if (ytmRes != null) {
                  _extras = ArtistExtras.fromYtm(ytmRes);
                  final ytmSongs = ytmMapList2MediaItemList(ytmRes['songs'] ?? []);
                  final ytmAlbums = ytmMap2Albums(List<Map>.from(ytmRes['albums'] ?? []));
                  final mergedAlbums = [...albums];
                  for (final ya in ytmAlbums) {
                    if (!mergedAlbums.any((a) => a.sourceId == ya.sourceId || a.name.toLowerCase() == ya.name.toLowerCase())) {
                      mergedAlbums.add(ya);
                    }
                  }
                  _artist = _artist.copyWith(
                    songs: ytmSongs.isNotEmpty ? ytmSongs : songs,
                    albums: mergedAlbums.isNotEmpty ? mergedAlbums : albums,
                  );
                  loaded = true;
                  debugPrint('[ArtistDetailPage] 🎯 Successfully enriched channel with ${ytmSongs.length} YTM songs & ${mergedAlbums.length} albums');
                }
              } catch (e) {
                debugPrint('[ArtistDetailPage] ⚠️ Error in YTMusic enrichment: $e');
              }
              if (!loaded) {
                _artist = _artist.copyWith(songs: songs, albums: albums);
                loaded = true;
              }
            }
          } catch (e) {
            debugPrint('[ArtistDetailPage] ⚠️ Error fetching channel uploads/playlists: $e');
          }
        }

        if (!loaded) {
          debugPrint('[ArtistDetailPage] ⚠️ Channel data not loaded. Falling back to YTMusic for cleanId: "$cleanId"...');
          if (!cleanId.startsWith('UC')) {
            if (_resolvedIdCache.containsKey(cleanId)) {
              cleanId = _resolvedIdCache[cleanId]!;
              debugPrint('[ArtistDetailPage] ⚡ Resolved browseId from cache: $cleanId');
            } else {
              // NOTE: this used to call YTMusic().search(.., filter: 'artists')['artists'],
              // which is always null (search returns {sections, continuation}), so the
              // artist was never resolved. The resolver uses searchYtm(type: 'artists').
              final found = await ArtistResolver.lookupYtm(_artist.name.isNotEmpty ? _artist.name : cleanId);
              if (found != null) {
                _resolvedIdCache[_artist.sourceId.replaceAll("youtube", "").trim()] = found.sourceId;
                cleanId = found.sourceId;
                debugPrint('[ArtistDetailPage] 🎯 Resolved browseId for "${_artist.name}": $cleanId');
              }
            }
          }
          final res = await YTMusic().getArtistFull(cleanId);
          if (res != null) {
            _extras = ArtistExtras.fromYtm(res);
            if ((_artist.imageUrl.isEmpty || _artist.imageUrl == 'null') && (res['thumbnail']?.toString() ?? '').isNotEmpty) {
              _artist = _artist.copyWith(imageUrl: res['thumbnail'].toString());
            }
            final songs = ytmMapList2MediaItemList(res['songs'] ?? []);
            final albums = ytmMap2Albums(List<Map>.from(res['albums'] ?? []));
            debugPrint('[ArtistDetailPage] 📦 YTMusic Artist loaded -> ${songs.length} songs, ${albums.length} albums');
            if (songs.isNotEmpty || albums.isNotEmpty) {
              _artist = _artist.copyWith(songs: songs, albums: albums);
              loaded = true;
            }
          }
        }
      }

      if (!loaded && _artist.songs.isEmpty) {
        debugPrint('[ArtistDetailPage] ⚠️ No songs or albums loaded for artist "${_artist.name}".');
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e, stackTrace) {
      debugPrint('[ArtistDetailPage] ❌ Error loading artist details for "${_artist.name}": $e\n$stackTrace');
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadMoreVideos() async {
    debugPrint('[ArtistDetailPage] ⚡ [LoadMoreVideos] Called! _isLoadingMoreVideos=$_isLoadingMoreVideos, hasToken=${_videosContinuationToken != null}, _isChannel=$_isChannel, _resolvedChannelId=$_resolvedChannelId');
    if (_isLoadingMoreVideos) {
      debugPrint('[ArtistDetailPage] 🛑 [LoadMoreVideos] Skipped: already loading videos.');
      return;
    }
    if (_videosContinuationToken == null) {
      debugPrint('[ArtistDetailPage] 🛑 [LoadMoreVideos] Skipped: _videosContinuationToken is null (no more pages available).');
      return;
    }
    if (!_isChannel) {
      debugPrint('[ArtistDetailPage] 🛑 [LoadMoreVideos] Skipped: not a YouTube channel.');
      return;
    }
    setState(() => _isLoadingMoreVideos = true);
    try {
      final cleanId = _resolvedChannelId ?? _artist.sourceId.replaceAll("youtube", "").trim();
      debugPrint('[ArtistDetailPage] 🔄 [LoadMoreVideos] Fetching next batch with token (${_videosContinuationToken!.substring(0, _videosContinuationToken!.length > 30 ? 30 : _videosContinuationToken!.length)}...) for channel "$cleanId"...');
      final res = await YouTubeServices().fetchChannelUploadsWithToken(
        cleanId,
        continuationToken: _videosContinuationToken,
        limit: 30,
      );
      final newUploads = List<Map>.from(res['videos'] ?? []);
      _videosContinuationToken = res['continuation'];
      debugPrint('[ArtistDetailPage] 📦 [LoadMoreVideos] Result: ${newUploads.length} new videos, nextToken=${_videosContinuationToken != null}');
      if (newUploads.isNotEmpty) {
        for (var cu in newUploads) {
          if (cu['artist'] == null || cu['artist'].toString().isEmpty) {
            cu['artist'] = _artist.name;
          }
        }
        final newSongs = fromYtVidSongMapList2MediaItemList(newUploads);
        _artist = _artist.copyWith(songs: [..._artist.songs, ...newSongs]);
        debugPrint('[ArtistDetailPage] ✅ [LoadMoreVideos] Successfully added ${newSongs.length} videos! Total count: ${_artist.songs.length}');
      } else {
        debugPrint('[ArtistDetailPage] ⚠️ [LoadMoreVideos] Received 0 new videos from continuation.');
      }
    } catch (e, st) {
      debugPrint('[ArtistDetailPage] ❌ [LoadMoreVideos] Error: $e\n$st');
    } finally {
      if (mounted) setState(() => _isLoadingMoreVideos = false);
    }
  }

  Future<void> _loadMorePlaylists() async {
    debugPrint('[ArtistDetailPage] ⚡ [LoadMorePlaylists] Called! _isLoadingMorePlaylists=$_isLoadingMorePlaylists, hasToken=${_playlistsContinuationToken != null}, _isChannel=$_isChannel, _resolvedChannelId=$_resolvedChannelId');
    if (_isLoadingMorePlaylists) {
      debugPrint('[ArtistDetailPage] 🛑 [LoadMorePlaylists] Skipped: already loading playlists.');
      return;
    }
    if (_playlistsContinuationToken == null) {
      debugPrint('[ArtistDetailPage] 🛑 [LoadMorePlaylists] Skipped: _playlistsContinuationToken is null (no more pages available).');
      return;
    }
    if (!_isChannel) {
      debugPrint('[ArtistDetailPage] 🛑 [LoadMorePlaylists] Skipped: not a YouTube channel.');
      return;
    }
    setState(() => _isLoadingMorePlaylists = true);
    try {
      final cleanId = _resolvedChannelId ?? _artist.sourceId.replaceAll("youtube", "").trim();
      debugPrint('[ArtistDetailPage] 🔄 [LoadMorePlaylists] Fetching next batch with token (${_playlistsContinuationToken!.substring(0, _playlistsContinuationToken!.length > 30 ? 30 : _playlistsContinuationToken!.length)}...) for channel "$cleanId"...');
      final res = await YouTubeServices().fetchChannelPlaylistsWithToken(
        cleanId,
        continuationToken: _playlistsContinuationToken,
        limit: 30,
      );
      final newPlaylists = List<Map<String, dynamic>>.from(res['playlists'] ?? []);
      _playlistsContinuationToken = res['continuation'];
      debugPrint('[ArtistDetailPage] 📦 [LoadMorePlaylists] Result: ${newPlaylists.length} new playlists, nextToken=${_playlistsContinuationToken != null}');
      if (newPlaylists.isNotEmpty) {
        final newAlbums = newPlaylists.map((p) => AlbumModel(
          name: (p['title'] ?? 'Playlist').toString(),
          imageURL: (p['thumbnail'] ?? '').toString(),
          source: 'youtube',
          sourceId: (p['id'] ?? '').toString(),
          artists: _artist.name,
          sourceURL: 'https://www.youtube.com/playlist?list=${p['id']}',
        )).toList();
        _artist = _artist.copyWith(albums: [..._artist.albums, ...newAlbums]);
        debugPrint('[ArtistDetailPage] ✅ [LoadMorePlaylists] Successfully added ${newAlbums.length} playlists! Total count: ${_artist.albums.length}');
      } else {
        debugPrint('[ArtistDetailPage] ⚠️ [LoadMorePlaylists] Received 0 new playlists from continuation.');
      }
    } catch (e, st) {
      debugPrint('[ArtistDetailPage] ❌ [LoadMorePlaylists] Error: $e\n$st');
    } finally {
      if (mounted) setState(() => _isLoadingMorePlaylists = false);
    }
  }

  List<MediaItemModel> _dummyItems() => List.generate(
    6,
    (i) => MediaItemModel(
      id: 'dummy_$i',
      title: tr.tLoadingSongTitleHere,
      artist: tr.tLoadingArtistName,
      artUri: Uri.parse(''),
    ),
  );

  List<AlbumModel> _dummyAlbums() => List.generate(
    4,
    (i) => AlbumModel(
      name: tr.tLoadingAlbumTitle,
      imageURL: '',
      source: '',
      sourceId: '',
      artists: tr.tLoadingArtist,
      sourceURL: '',
    ),
  );

  void _retryLoad() {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    _loadArtistDetails();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.of(context).size.height;
    final headerHeight = screenHeight * 0.42;
    final songsToDisplay = _isLoading ? _dummyItems() : _artist.songs;
    final albumsToDisplay = _isLoading ? _dummyAlbums() : _artist.albums;

    // ── Error state ──────────────────────────────────────────────────────
    if (_error != null) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  icon: AppIcon(
                    AppIcons.back,
                    color: theme.appColors.onSurface,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppIcon(
                        AppIcons.error,
                        size: 56,
                        color: theme.appColors.error,
                      ),
                      SizedBox(height: 16),
                      Text(
                        tr.tCouldNotLoadArtist,
                        style: TextStyle(
                          color: theme.appColors.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 40.0),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.appColors.onSurface.withValues(
                              alpha: 0.6,
                            ),
                            fontSize: 13,
                          ),
                        ),
                      ),
                      SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _retryLoad,
                        icon: AppIcon(AppIcons.refresh),
                        label: Text(tr.tRetry),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Skeletonizer(
        enabled: _isLoading,
        child: NestedScrollView(
          controller: _scrollController,
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            // ── Seamless collapsing artist header & moving controls ─────
            SliverPersistentHeader(
              pinned: true,
              delegate: _ArtistHeaderDelegate(
                artist: _artist,
                artistInfo: _artistInfo,
                isLoading: _isLoading,
                isChannel: _isChannel,
                selectedTabIndex: _selectedTabIndex,
                expandedHeight: headerHeight + 54,
                topPadding: MediaQuery.of(context).padding.top,
                theme: theme,
                onBack: () => Navigator.pop(context),
                isAddedToLibrary: _isAddedToLibrary,
                onToggleLibrary: _toggleLibrary,
                onDownloadSongs: _downloadSongs,
              ),
            ),

            // ── Tab Bar ──────────────────────────────────────────────────
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyTabBarDelegate(
                TabBar(
                  controller: _tabController,
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  splashBorderRadius: BorderRadius.circular(25),
                  overlayColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.hovered)) {
                      return theme.appColors.primary.withValues(alpha: 0.08);
                    }
                    return Colors.transparent;
                  }),
                  indicator: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
                    color: theme.appColors.primary,
                    boxShadow: [
                      BoxShadow(
                        color: theme.appColors.primary.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  labelColor: theme.appColors.onPrimary,
                  unselectedLabelColor: theme.appColors.onSurface.withValues(
                    alpha: 0.7,
                  ),
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  tabs: [
                    Tab(
                      text: _isLoading
                          ? (_isChannel ? 'Videos' : 'Songs')
                          : (_isChannel
                              ? tr.tVideos9f4f('${_artist.songs.length}')
                              : 'Songs (${_artist.songs.length})'),
                    ),
                    Tab(
                      text: _isLoading
                          ? (_isChannel ? 'Playlists' : 'Albums')
                          : (_isChannel
                              ? tr.tPlaylists('${_artist.albums.length}')
                              : 'Albums (${_artist.albums.length})'),
                    ),
                    Tab(text: tr.tAbout),
                  ],
                ),
                color: theme.scaffoldBackgroundColor,
              ),
            ),
          ],
          body: TabBarView(
            controller: _tabController,
            children: [
              // ── Songs tab ─────────────────────────────────────────────
              _isLoading
                  ? Skeletonizer(
                      enabled: true,
                      child: ListView.builder(
                        itemCount: _dummyItems().length,
                        itemBuilder: (context, index) {
                          return SongTile(
                            song: _dummyItems()[index],
                            onTap: null,
                          );
                        },
                      ),
                    )
                  : songsToDisplay.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(
                                  AppIcons.musicNote,
                                  size: 48,
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  tr.tNoSongsFound,
                                  style: AppTypography.titleMedium.copyWith(
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _artist.albums.isNotEmpty
                                      ? tr.tCheckThePlaylistsAlbums
                                      : tr.tNoTracksAvailableFor,
                                  textAlign: TextAlign.center,
                                  style: AppTypography.bodySmall.copyWith(
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : NotificationListener<ScrollNotification>(
                      onNotification: (scrollInfo) {
                        final metrics = scrollInfo.metrics;
                        if (metrics.axis == Axis.vertical) {
                          if (metrics.extentAfter < 500 ||
                              (scrollInfo is OverscrollNotification && scrollInfo.overscroll > 0)) {
                            debugPrint('[ArtistDetailPage] 📜 [Videos Scroll Trigger] extentAfter=${metrics.extentAfter.toStringAsFixed(0)}, pixels=${metrics.pixels.toStringAsFixed(0)}, max=${metrics.maxScrollExtent.toStringAsFixed(0)}, notif=${scrollInfo.runtimeType}');
                            _loadMoreVideos();
                          }
                        }
                        return false;
                      },
                      child: ListView.builder(
                        padding: const EdgeInsets.only(bottom: 100),
                        itemCount: songsToDisplay.length +
                            (_isChannel || _isLoadingMoreVideos || _videosContinuationToken != null ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == songsToDisplay.length) {
                            if (_isLoadingMoreVideos) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24.0),
                                child: Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              );
                            }
                            if (_videosContinuationToken != null) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16.0,
                                  horizontal: 32.0,
                                ),
                                child: Center(
                                  child: OutlinedButton.icon(
                                    onPressed: _loadMoreVideos,
                                    icon: AppIcon(AppIcons.chevronDown, size: 18),
                                    label: Text(tr.tLoadMoreVideos),
                                  ),
                                ),
                              );
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20.0),
                              child: Center(
                                child: Text(
                                  tr.tAllVideosLoaded('${songsToDisplay.length}'),
                                  style: TextStyle(
                                    color: theme.appColors.onSurface.withValues(alpha: 0.5),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            );
                          }
                          final song = songsToDisplay[index];
                          return SongTile(
                            song: song,
                            onTap: () {
                              context
                                  .read<PlayerProvider>()
                                  .aniplixPlayer
                                  .loadPlaylist(
                                    _artist.playlist,
                                    idx: index,
                                    doPlay: true,
                                  );
                            },
                          );
                        },
                      ),
                    ),

              // ── Albums tab ────────────────────────────────────────────
              _isLoading || albumsToDisplay.isEmpty
                  ? Skeletonizer(
                      enabled: _isLoading,
                      child: _buildAlbumsGrid(context, theme, _dummyAlbums()),
                    )
                  : NotificationListener<ScrollNotification>(
                      onNotification: (scrollInfo) {
                        final metrics = scrollInfo.metrics;
                        if (metrics.axis == Axis.vertical) {
                          if (metrics.extentAfter < 500 ||
                              (scrollInfo is OverscrollNotification && scrollInfo.overscroll > 0)) {
                            debugPrint('[ArtistDetailPage] 📜 [Playlists Scroll Trigger] extentAfter=${metrics.extentAfter.toStringAsFixed(0)}, pixels=${metrics.pixels.toStringAsFixed(0)}, max=${metrics.maxScrollExtent.toStringAsFixed(0)}, notif=${scrollInfo.runtimeType}');
                            _loadMorePlaylists();
                          }
                        }
                        return false;
                      },
                      child: _buildAlbumsGrid(context, theme, albumsToDisplay),
                    ),

              // ── About tab (bio, stats, videos, similar artists, links) ──
              ArtistAboutTab(
                artist: _artist,
                extras: _extras,
                isLoading: _isLoading,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAlbumsGrid(
    BuildContext context,
    ThemeData theme,
    List<AlbumModel> albums,
  ) {
    final bool isWidescreen = _isChannel ||
        albums.any((a) =>
            a.source == 'youtube' ||
            a.imageURL.contains('hqdefault') ||
            a.imageURL.contains('/vi/'));
    final double gridAspectRatio = isWidescreen ? 1.22 : 0.78;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: gridAspectRatio,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final album = albums[index];
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: _isLoading
                        ? null
                        : () {
                            final isAlbumId = album.sourceId.startsWith('MPRE') ||
                                album.sourceId.startsWith('MPED');
                            final isPlaylistId = album.sourceId.startsWith('PL') ||
                                album.sourceId.startsWith('OLAK') ||
                                album.sourceId.startsWith('RD') ||
                                album.sourceId.startsWith('UU') ||
                                album.sourceId.startsWith('VL');

                            if (album.source == 'youtube' ||
                                isPlaylistId ||
                                isAlbumId ||
                                _isChannel) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => YoutubePlaylistPage(
                                    id: album.sourceId,
                                    title: album.name,
                                    subtitle: _artist.name,
                                    type: isAlbumId ? 'album' : 'playlist',
                                    imgPath: album.imageURL,
                                  ),
                                ),
                              );
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AlbumDetailPage(album: album),
                                ),
                              );
                            }
                          },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Cover art with precise aspect ratio (16:9 for YouTube playlists, 1:1 for music albums)
                        AspectRatio(
                          aspectRatio: isWidescreen ? (16 / 9) : 1.0,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(
                                  color: theme.appColors.surfaceContainerHigh,
                                  child: _isLoading || album.imageURL.isEmpty
                                      ? AppIcon(
                                          _isChannel
                                              ? AppIcons.queue
                                              : AppIcons.album,
                                          size: 44,
                                          color: theme.appColors.onSurface
                                              .withValues(alpha: 0.25),
                                        )
                                      : CachedNetworkImage(
                                          imageUrl: formatImgURL(
                                            album.imageURL,
                                            ImageQuality.medium,
                                          ),
                                          fit: BoxFit.cover,
                                          placeholder: (_, _) => Container(
                                            color: theme
                                                .appColors.surfaceContainerHigh,
                                          ),
                                          errorWidget: (_, _, _) => AppIcon(
                                            _isChannel
                                                ? AppIcons.queue
                                                : AppIcons.album,
                                            size: 44,
                                            color: theme.appColors.onSurface
                                                .withValues(alpha: 0.25),
                                          ),
                                        ),
                                ),
                                if (isWidescreen)
                                  Positioned(
                                    right: 6,
                                    bottom: 6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.72),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AppIcon(
                                            AppIcons.queue,
                                            size: 10,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(width: 3),
                                          const Text(
                                            'PLAYLIST',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 9,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          album.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                        if (album.year != null && album.year!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            album.year!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.appColors.onSurface
                                  .withValues(alpha: 0.5),
                            ),
                          ),
                        ] else if (isWidescreen) ...[
                          const SizedBox(height: 2),
                          Text(
                            _artist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.appColors.onSurface
                                  .withValues(alpha: 0.5),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
              childCount: albums.length,
            ),
          ),
        ),
        if (_isLoadingMorePlaylists)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24.0),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          )
        else if (_playlistsContinuationToken != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 16.0,
                horizontal: 32.0,
              ),
              child: Center(
                child: OutlinedButton.icon(
                  onPressed: _loadMorePlaylists,
                  icon: AppIcon(AppIcons.chevronDown, size: 18),
                  label: Text(tr.tLoadMorePlaylists),
                ),
              ),
            ),
          )
        else if (_isChannel)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20.0),
              child: Center(
                child: Text(
                  tr.tAllPlaylistsLoaded('${albums.length}'),
                  style: TextStyle(
                    color: theme.appColors.onSurface.withValues(alpha: 0.5),
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        const SliverToBoxAdapter(
          child: SizedBox(height: 100),
        ),
      ],
    );
  }

  // _buildHeader removed - logic handled in _ArtistHeaderDelegate
}

// ── Seamless collapsing artist header & moving controls delegate ───────────
class _ArtistHeaderDelegate extends SliverPersistentHeaderDelegate {
  final ArtistModel artist;
  final ArtistInfo? artistInfo;
  final bool isLoading;
  final bool isChannel;
  final int selectedTabIndex;
  final double expandedHeight;
  final double topPadding;
  final ThemeData theme;
  final VoidCallback onBack;
  final bool isAddedToLibrary;
  final VoidCallback onToggleLibrary;
  final VoidCallback onDownloadSongs;

  _ArtistHeaderDelegate({
    required this.artist,
    this.artistInfo,
    required this.isLoading,
    required this.isChannel,
    required this.selectedTabIndex,
    required this.expandedHeight,
    required this.topPadding,
    required this.theme,
    required this.onBack,
    required this.isAddedToLibrary,
    required this.onToggleLibrary,
    required this.onDownloadSongs,
  });

  @override
  double get minExtent => kToolbarHeight + topPadding;

  @override
  double get maxExtent => expandedHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
    final progress =
        (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final isDark = theme.brightness == Brightness.dark;
    final coverUrl = formatImgURL(artist.imageUrl, ImageQuality.high);
    final fallbackUrl = (artist.imageUrl.isNotEmpty && artist.imageUrl != 'null' && !artist.imageUrl.startsWith('data:'))
        ? artist.imageUrl
        : '';
    final isSaavn = artist.source == 'saavn';

    // ── Coordinate interpolations ─────────────────────────────────────
    // 1. Back button (top-left)
    final backTop = topPadding + (kToolbarHeight - 38) / 2;
    const backLeft = 8.0;

    // 2. Avatar: starts at (left: 16, top: maxExtent - 134, size: 72)
    //            ends at   (left: 52, top: topPadding + (kToolbarHeight - 34) / 2, size: 34)
    final avatarStartTop = maxExtent - 134.0;
    final avatarEndTop = topPadding + (kToolbarHeight - 34) / 2;
    final avatarTop = lerpDouble(avatarStartTop, avatarEndTop, progress)!;
    final avatarLeft = lerpDouble(16.0, 52.0, progress)!;
    final avatarSize = lerpDouble(72.0, 34.0, progress)!;

    // 3. Artist Name:
    //    starts at (left: 100, top: maxExtent - 132, fontSize: 20)
    //    ends at   (left: 94,  top: topPadding + 10, fontSize: 14.5)
    final titleStartTop = maxExtent - 132.0;
    final titleEndTop = topPadding + 10.0;
    final titleTop = lerpDouble(titleStartTop, titleEndTop, progress)!;
    final titleLeft = lerpDouble(100.0, 94.0, progress)!;
    final titleFontSize = lerpDouble(20.0, 14.5, progress)!;

    // 4. Description / Source (expanded only, fades out)
    final descOpacity = (1.0 - progress * 2.5).clamp(0.0, 1.0);

    // 5. Count Subtitle in collapsed bar (fades in under title)
    final countSubtitleOpacity =
        ((progress - 0.45) / 0.55).clamp(0.0, 1.0);

    // 6. Right edge limit for title (so it doesn't overlap moving buttons)
    final showDownloadBtn = selectedTabIndex == 0;
    final collapsedTitleRight = showDownloadBtn ? 156.0 : 120.0;
    final titleRight = lerpDouble(16.0, collapsedTitleRight, progress)!;

    // 7. Buttons motion (All 4 controls: Shuffle, PlayPause, Library, Download):
    //    In expanded controls row: top = maxExtent - 48.0
    //    In collapsed app bar:     top = topPadding + (kToolbarHeight - 36) / 2
    final btnTopStart = maxExtent - 48.0;
    final btnTopEnd = topPadding + (kToolbarHeight - 36) / 2;
    final btnTop = lerpDouble(btnTopStart, btnTopEnd, progress)!;

    // 1) Shuffle
    final shuffleLeftStart = 16.0;
    final shuffleLeftEnd = screenWidth - 78.0;
    final shuffleLeft =
        lerpDouble(shuffleLeftStart, shuffleLeftEnd, progress)!;

    // 2) PlayPause
    final playPauseLeftStart = 58.0;
    final playPauseLeftEnd = screenWidth - 42.0;
    final playPauseLeft =
        lerpDouble(playPauseLeftStart, playPauseLeftEnd, progress)!;

    // 3) Library (Add to List / In Library)
    final libraryLeftStart = 100.0;
    final libraryLeftEnd = screenWidth - 114.0;
    final libraryLeft =
        lerpDouble(libraryLeftStart, libraryLeftEnd, progress)!;

    // 4) Download (for songs/videos tab)
    final downloadLeftStart = 142.0;
    final downloadLeftEnd = screenWidth - 150.0;
    final downloadLeft =
        lerpDouble(downloadLeftStart, downloadLeftEnd, progress)!;

    // 8. Secondary elements (Expanded Count on right fades out):
    final secondaryBtnsOpacity = (1.0 - progress * 2.2).clamp(0.0, 1.0);

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Cover Image & Gradient Overlay ──
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: maxExtent - 54,
            child: Opacity(
              opacity: (1.0 - progress * 1.5).clamp(0.0, 1.0),
              child: coverUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: coverUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(
                        color: theme.appColors.surfaceContainerHighest,
                      ),
                      errorWidget: (context, url, error) {
                        debugPrint('[ArtistDetailPage] ❌ Error loading hero cover image "$url": $error');
                        if (url.contains('maxresdefault')) {
                          final fallbackHq = url.replaceAll('maxresdefault', 'hqdefault');
                          return CachedNetworkImage(
                            imageUrl: fallbackHq,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) => Container(
                              color: theme.appColors.surfaceContainerHighest,
                              child: AppIcon(AppIcons.person, size: 80),
                            ),
                          );
                        }
                        if (fallbackUrl.isNotEmpty && fallbackUrl != url) {
                          return CachedNetworkImage(
                            imageUrl: fallbackUrl,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) => Container(
                              color: theme.appColors.surfaceContainerHighest,
                              child: AppIcon(AppIcons.person, size: 80),
                            ),
                          );
                        }
                        return Container(
                          color: theme.appColors.surfaceContainerHighest,
                          child: AppIcon(AppIcons.person, size: 80),
                        );
                      },
                    )
                  : Container(
                      color: theme.appColors.surfaceContainerHighest,
                      child: AppIcon(AppIcons.person, size: 80),
                    ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: maxExtent - 54,
            child: Opacity(
              opacity: (1.0 - progress * 1.5).clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.35, 0.70, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: isDark ? 0.30 : 0.15),
                      Colors.black.withValues(alpha: 0.05),
                      theme.scaffoldBackgroundColor
                          .withValues(alpha: 0.65),
                      theme.scaffoldBackgroundColor,
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── App Bar Solid Background & Divider (when collapsed) ──
          if (progress > 0.6)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: minExtent,
              child: Container(
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  border: Border(
                    bottom: BorderSide(
                      color: theme.appColors.outlineVariant
                          .withValues(alpha: (progress - 0.6) / 0.4),
                      width: 1,
                    ),
                  ),
                ),
              ),
            ),

          // ── Pinned Back Button ──
          Positioned(
            top: backTop,
            left: backLeft,
            width: 38,
            height: 38,
            child: Center(
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor:
                      context.appColors.circularButtonBgColor,
                  foregroundColor:
                      context.appColors.iconPrimaryColor,
                  padding: EdgeInsets.zero,
                ),
                icon: AppIcon(AppIcons.back, size: 20),
                onPressed: onBack,
              ),
            ),
          ),

          // ── Moving Avatar ──
          Positioned(
            left: avatarLeft,
            top: avatarTop,
            width: avatarSize,
            height: avatarSize,
            child: ClipOval(
              child: coverUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: coverUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(
                        color: theme.appColors.surfaceContainerHighest,
                      ),
                      errorWidget: (context, url, error) {
                        debugPrint('[ArtistDetailPage] ❌ Error loading avatar image "$url": $error');
                        if (url.contains('maxresdefault')) {
                          final fallbackHq = url.replaceAll('maxresdefault', 'hqdefault');
                          return CachedNetworkImage(
                            imageUrl: fallbackHq,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) => Container(
                              color: theme.appColors.surfaceContainerHighest,
                              child: AppIcon(AppIcons.person, size: 20),
                            ),
                          );
                        }
                        if (fallbackUrl.isNotEmpty && fallbackUrl != url) {
                          return CachedNetworkImage(
                            imageUrl: fallbackUrl,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) => Container(
                              color: theme.appColors.surfaceContainerHighest,
                              child: AppIcon(AppIcons.person, size: 20),
                            ),
                          );
                        }
                        return Container(
                          color: theme.appColors.surfaceContainerHighest,
                          child: AppIcon(AppIcons.person, size: 20),
                        );
                      },
                    )
                  : Container(
                      color: theme.appColors.surfaceContainerHighest,
                      child: AppIcon(AppIcons.person, size: 20),
                    ),
            ),
          ),

          // ── Moving Title ──
          Positioned(
            left: titleLeft,
            top: titleTop,
            right: titleRight,
            child: Text(
              artist.name,
              maxLines: progress > 0.5 ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: titleFontSize,
                fontWeight: FontWeight.bold,
                color: theme.appColors.onSurface,
                shadows: progress < 0.4
                    ? [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.6),
                          blurRadius: 8,
                        ),
                      ]
                    : null,
              ),
            ),
          ),

          // ── Description / Source (Expanded only) ──
          if (descOpacity > 0.01)
            Positioned(
              left: 100,
              top: maxExtent - 106.0,
              right: 16,
              child: Opacity(
                opacity: descOpacity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (artist.description != null &&
                        artist.description!.isNotEmpty) ...[
                      Text(
                        artist.description!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.appColors.onSurface
                              .withValues(alpha: 0.75),
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      artistInfo != null && artistInfo!.subscriberCount.isNotEmpty
                          ? artistInfo!.subscriberCount
                          : (isSaavn ? tr.tSaavnArtist : 'YouTube • Artist'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.appColors.onSurface
                            .withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // ── Live Count Subtitle in Collapsed Bar ──
          if (countSubtitleOpacity > 0.01 && !isLoading)
            Positioned(
              left: titleLeft,
              top: titleTop + titleFontSize + 2,
              right: titleRight,
              child: Opacity(
                opacity: countSubtitleOpacity,
                child: Text(
                  selectedTabIndex == 0
                      ? "${artist.songs.length} ${isChannel ? 'videos' : 'songs'}"
                      : selectedTabIndex == 1
                          ? "${artist.albums.length} ${isChannel ? 'playlists' : 'albums'}"
                          : tr.tAbout,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.appColors.onSurface
                        .withValues(alpha: 0.65),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),

          // ── MOVING DOWNLOAD BUTTON (EXACT SAME BUTTON) ──
          if (showDownloadBtn)
            Positioned(
              left: downloadLeft,
              top: btnTop,
              width: 36,
              height: 36,
              child: Center(
                child: Tooltip(
                  message: tr.tDownloadSongs,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    onPressed: isLoading || artist.songs.isEmpty
                        ? null
                        : onDownloadSongs,
                    icon: AppIcon(
                      AppIcons.download,
                      color: theme.appColors.onSurface,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),

          // ── MOVING LIBRARY BUTTON (EXACT SAME BUTTON WITH DISTINCT ICONS) ──
          Positioned(
            left: libraryLeft,
            top: btnTop,
            width: 36,
            height: 36,
            child: Center(
              child: Tooltip(
                message: isAddedToLibrary
                    ? tr.tInLibraryTapTo
                    : tr.tAddToLibrary,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  onPressed: isLoading || artist.songs.isEmpty
                      ? null
                      : onToggleLibrary,
                  icon: isAddedToLibrary
                      ? AppIcon(
                          AppIcons.checklist,
                          color: theme.appColors.primary,
                          size: 24,
                        )
                      : AppIcon(
                          AppIcons.playlist,
                          color: theme.appColors.onSurface,
                          size: 24,
                        ),
                ),
              ),
            ),
          ),

          // ── Expanded Count on Far Right ──
          if (secondaryBtnsOpacity > 0.01 && !isLoading)
            Positioned(
              right: 16.0,
              top: btnTopStart + 8,
              child: Opacity(
                opacity: secondaryBtnsOpacity,
                child: Text(
                  selectedTabIndex == 0
                      ? "${artist.songs.length} ${isChannel ? 'videos' : 'songs'}"
                      : selectedTabIndex == 1
                          ? "${artist.albums.length} ${isChannel ? 'playlists' : 'albums'}"
                          : tr.tAbout,
                  style: TextStyle(
                    color:
                        theme.appColors.onSurface.withValues(alpha: 0.6),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),

          // ── MOVING SHUFFLE BUTTON (EXACT SAME BUTTON) ──
          Positioned(
            left: shuffleLeft,
            top: btnTop,
            width: 36,
            height: 36,
            child: Center(
              child: Tooltip(
                message: tr.tShufflePlayAll,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  onPressed: isLoading || artist.songs.isEmpty
                      ? null
                      : () {
                          final songsCopy = List<MediaItemModel>.from(
                            artist.songs,
                          )..shuffle();
                          context
                              .read<PlayerProvider>()
                              .aniplixPlayer
                              .loadPlaylist(
                                artist.playlist
                                    .copyWith(mediaItems: songsCopy),
                                doPlay: true,
                              );
                        },
                  icon: AppIcon(
                    AppIcons.shuffle,
                    color: theme.appColors.onSurface,
                    size: 24,
                  ),
                ),
              ),
            ),
          ),

          // ── MOVING PLAY / PAUSE BUTTON (EXACT SAME BUTTON) ──
          Positioned(
            left: playPauseLeft,
            top: btnTop,
            width: 36,
            height: 36,
            child: Center(
              child: StreamBuilder<String>(
                stream:
                    context.read<PlayerProvider>().aniplixPlayer.queueTitle,
                builder: (context, snapshot) {
                  final isCurrent =
                      snapshot.hasData && snapshot.data == artist.name;
                  return StreamBuilder<bool>(
                    stream: context
                        .read<PlayerProvider>()
                        .aniplixPlayer
                        .audioPlayer
                        .playingStream,
                    builder: (context, playSnap) {
                      final showPause =
                          isCurrent && (playSnap.data ?? false);
                      return StreamBuilder<String?>(
                        stream: context
                            .read<PlayerProvider>()
                            .aniplixPlayer
                            .loadingMediaId,
                        builder: (context, loadingSnap) {
                          final isSongLoading = loadingSnap.data != null;
                          return PlayPauseButton(
                            size: 28,
                            isPlaying: showPause,
                            isLoading: isSongLoading && isCurrent,
                            onPlay: isLoading || artist.songs.isEmpty
                                ? null
                                : () {
                                    if (isCurrent) {
                                      context
                                          .read<PlayerProvider>()
                                          .aniplixPlayer
                                          .play();
                                    } else {
                                      context
                                          .read<PlayerProvider>()
                                          .aniplixPlayer
                                          .loadPlaylist(
                                            artist.playlist,
                                            doPlay: true,
                                          );
                                    }
                                  },
                            onPause: isLoading || artist.songs.isEmpty
                                ? null
                                : () {
                                    context
                                        .read<PlayerProvider>()
                                        .aniplixPlayer
                                        .pause();
                                  },
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
      },
    );
  }

  @override
  bool shouldRebuild(covariant _ArtistHeaderDelegate oldDelegate) {
    return oldDelegate.artist != artist ||
        oldDelegate.isLoading != isLoading ||
        oldDelegate.isChannel != isChannel ||
        oldDelegate.selectedTabIndex != selectedTabIndex ||
        oldDelegate.expandedHeight != expandedHeight ||
        oldDelegate.topPadding != topPadding ||
        oldDelegate.theme != theme ||
        oldDelegate.isAddedToLibrary != isAddedToLibrary;
  }
}

// ── Sticky TabBar delegate ─────────────────────────────────────────────────
class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color color;

  const _StickyTabBarDelegate(this.tabBar, {required this.color});

  @override
  double get minExtent => tabBar.preferredSize.height + 8;
  @override
  double get maxExtent => tabBar.preferredSize.height + 8;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: color,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          color: context.appColors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(25),
          border: Border.all(
            color: context.appColors.outlineVariant,
            width: 1,
          ),
        ),
        child: tabBar,
      ),
    );
  }

  @override
  bool shouldRebuild(_StickyTabBarDelegate oldDelegate) =>
      oldDelegate.tabBar != tabBar || oldDelegate.color != color;
}
