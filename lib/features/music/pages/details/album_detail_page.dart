import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:share_plus/share_plus.dart';
import 'package:desktop_music_player/features/music/models/album_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/saavn_model.dart';
import 'package:desktop_music_player/features/music/models/yt_music_model.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/saavn_api.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';
import 'package:desktop_music_player/features/music/widgets/player/play_pause_button.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/providers/downloader_provider.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class AlbumDetailPage extends StatefulWidget {
  final AlbumModel album;

  const AlbumDetailPage({super.key, required this.album});

  @override
  State<AlbumDetailPage> createState() => _AlbumDetailPageState();
}

class _AlbumDetailPageState extends State<AlbumDetailPage> {
  late AlbumModel _album;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _album = widget.album;
    _loadAlbumDetails();
  }

  Future<void> _loadAlbumDetails() async {
    debugPrint('[AlbumDetailPage] 💿 Loading Album -> name: "${_album.name}", source: "${_album.source}", sourceId: "${_album.sourceId}", sourceURL: "${_album.sourceURL}"');
    try {
      bool loaded = false;
      if (_album.songs.isNotEmpty) {
        debugPrint('[AlbumDetailPage] ⚡ Album already contains ${_album.songs.length} preloaded songs!');
        loaded = true;
      } else {
        final isYouTube = _album.sourceId.contains('MPREb_') ||
            _album.sourceId.contains('OLAK5uy_') ||
            _album.sourceId.contains('youtube') ||
            (_album.source != 'saavn' && _album.source != 'jiosaavn');

        if (!isYouTube) {
          final saavnToken = (_album.extra['token']?.toString().isNotEmpty == true)
              ? _album.extra['token'].toString()
              : _album.sourceId;
          debugPrint('[AlbumDetailPage] 🎵 Fetching Saavn album for token/id: "$saavnToken"...');
          if (saavnToken.isNotEmpty) {
            final res = await SaavnAPI().fetchAlbumDetails(saavnToken);
            debugPrint('[AlbumDetailPage] 📦 Saavn Album response: songs=${(res['songs'] as List?)?.length}');
            if (res['songs'] != null && (res['songs'] as List).isNotEmpty) {
              _album.songs = fromSaavnSongMapList2MediaItemList(res['songs']);
              loaded = true;
            }
          }
        }

        if (!loaded) {
          String cleanId = _album.sourceId.replaceAll("youtube", "").trim();
          debugPrint('[AlbumDetailPage] 🎥 Fetching YTMusic album for cleanId: "$cleanId"...');

          var res = await YTMusic().getAlbumFull(cleanId);
          debugPrint('[AlbumDetailPage] 📦 YTMusic getAlbumFull response: res != null: ${res != null}, songs: ${(res?['songs'] as List?)?.length}');

          if (res == null || res['songs'] == null || (res['songs'] as List).isEmpty) {
            debugPrint('[AlbumDetailPage] ⚠️ getAlbumFull empty/null for "$cleanId". Attempting YTMusic getPlaylistFull fallback...');
            try {
              final playlistRes = await YTMusic().getPlaylistFull(cleanId);
              debugPrint('[AlbumDetailPage] 📦 YTMusic getPlaylistFull fallback response: playlistRes != null: ${playlistRes != null}');
              if (playlistRes != null && playlistRes['songs'] != null && (playlistRes['songs'] as List).isNotEmpty) {
                _album.songs = ytmMapList2MediaItemList(playlistRes['songs']);
                loaded = true;
              }
            } catch (e) {
              debugPrint('[AlbumDetailPage] ⚠️ YTMusic getPlaylistFull fallback error: $e');
            }
          } else {
            _album.songs = ytmMapList2MediaItemList(res['songs']);
            if (res['artists'] != null) {
              _album.artists = res['artists'];
            }
            if (res['subtitle'] != null) {
              _album.description = res['subtitle'];
            }
            loaded = true;
          }

          // Search Fallback if direct ID calls failed (e.g. sourceId was "Unknown" or album name)
          if (!loaded) {
            final albumQuery = "${_album.artists} ${_album.name == 'Unknown' || _album.name == 'Single' ? '' : _album.name}".trim();
            final searchQuery = albumQuery.isNotEmpty ? albumQuery : _album.name;
            if (searchQuery.isNotEmpty && searchQuery != 'Unknown') {
              debugPrint('[AlbumDetailPage] 🔍 Attempting YTMusic search fallback for query: "$searchQuery"...');
              try {
                final searchRes = await YTMusic().searchYtm(searchQuery, type: 'albums');
                final albums = searchRes?['albums'] as List?;
                if (albums != null && albums.isNotEmpty) {
                  final firstAlbum = Map<String, dynamic>.from(albums.first as Map);
                  final foundId = (firstAlbum['browseId'] ?? firstAlbum['id'] ?? firstAlbum['playlistId'])?.toString();
                  final foundTitle = firstAlbum['title']?.toString() ?? firstAlbum['name']?.toString();
                  if (foundId != null && foundId.isNotEmpty) {
                    final cleanFoundId = foundId.replaceAll("youtube", "").trim();
                    debugPrint('[AlbumDetailPage] 🎯 Found album via search! ID="$cleanFoundId", Title="$foundTitle"');
                    final searchAlbumRes = await YTMusic().getAlbumFull(cleanFoundId);
                    if (searchAlbumRes != null && searchAlbumRes['songs'] != null && (searchAlbumRes['songs'] as List).isNotEmpty) {
                      _album.songs = ytmMapList2MediaItemList(searchAlbumRes['songs']);
                      if (foundTitle != null && foundTitle.isNotEmpty) {
                        _album.name = foundTitle;
                      }
                      loaded = true;
                    }
                  }
                }
              } catch (e) {
                debugPrint('[AlbumDetailPage] ⚠️ Search fallback error: $e');
              }
            }
          }
        }
      }

      if (!loaded) {
        throw Exception(
          tr.tFailedToLoadAlbum,
        );
      }
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e, stackTrace) {
      debugPrint('[AlbumDetailPage] ❌ Error loading album details: $e\n$stackTrace');
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _retryLoad() {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    _loadAlbumDetails();
  }

  String get _coverImageUrl {
    // Prefer first song's thumbnail after loading
    if (!_isLoading && _album.songs.isNotEmpty) {
      final firstArt = _album.songs.first.artUri.toString();
      if (firstArt.isNotEmpty &&
          firstArt != 'null' &&
          !firstArt.startsWith('data:')) {
        final url = formatImgURL(firstArt, ImageQuality.high);
        if (url.isNotEmpty) return url;
      }
    }
    // Fall back to album imageURL
    if (_album.imageURL.isNotEmpty && _album.imageURL != 'null') {
      final url = formatImgURL(_album.imageURL, ImageQuality.high);
      if (url.isNotEmpty) return url;
    }
    return '';
  }

  String get _fallbackCoverImageUrl {
    if (_album.imageURL.isNotEmpty && _album.imageURL != 'null') {
      return _album.imageURL;
    }
    if (_album.songs.isNotEmpty) {
      final firstArt = _album.songs.first.artUri.toString();
      if (firstArt.isNotEmpty && firstArt != 'null') {
        return firstArt;
      }
    }
    return '';
  }

  List<MediaItemModel> _dummyItems() => List.generate(
    8,
    (index) => MediaItemModel(
      id: 'dummy_$index',
      title: tr.tLoadingSongTitle,
      artist: tr.tLoadingArtistName,
      artUri: Uri.parse(''),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.of(context).size.height;
    final headerHeight = screenHeight * 0.42;
    final songsToDisplay = _isLoading ? _dummyItems() : _album.songs;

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
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: theme.appColors.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: AppIcon(
                            AppIcons.album,
                            size: 48,
                            color: theme.appColors.primary,
                          ),
                        ),
                        SizedBox(height: 20),
                        Text(
                          tr.tNoAlbumInfoAvailable,
                          style: TextStyle(
                            color: theme.appColors.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          tr.tThisTrackAppearsTo,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: theme.appColors.onSurface.withValues(
                              alpha: 0.6,
                            ),
                            fontSize: 13,
                          ),
                        ),
                        SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => Navigator.pop(context),
                              icon: AppIcon(AppIcons.back, size: 18),
                              label: Text(tr.tGoBack4f2f),
                            ),
                            SizedBox(width: 12),
                            FilledButton.icon(
                              onPressed: _retryLoad,
                              icon: AppIcon(AppIcons.refresh, size: 18),
                              label: Text(tr.tRetry),
                            ),
                          ],
                        ),
                      ],
                    ),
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
        child: CustomScrollView(
          slivers: [
            // ── Immersive collapsing header ──────────────────────────────
            SliverAppBar(
              expandedHeight: headerHeight,
              pinned: true,
              floating: false,
              backgroundColor: theme.scaffoldBackgroundColor,
              elevation: 0,
              leading: Padding(
                padding: const EdgeInsets.only(left: 8.0),
                child: Center(
                  child: IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: context.appColors.circularButtonBgColor,
                      foregroundColor: context.appColors.iconPrimaryColor,
                    ),
                    icon: AppIcon(AppIcons.back, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ),
              actions: [
                Center(
                  child: IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: context.appColors.circularButtonBgColor,
                      foregroundColor: context.appColors.iconPrimaryColor,
                    ),
                    onPressed: _isLoading
                        ? null
                        : () {
                            Share.share(
                              "${_album.name} - ${_album.artists} \n${_album.sourceURL}",
                              subject: "Album",
                            );
                          },
                    icon: AppIcon(AppIcons.share, size: 20),
                  ),
                ),
                SizedBox(width: 12),
              ],
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                background: _buildHeader(context, theme, headerHeight),
              ),
            ),

            // ── Controls row (shuffle / play-pause / add) ────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 8.0,
                ),
                child: Row(
                  children: [
                    // Shuffle
                    Tooltip(
                      message: tr.tShufflePlayAll,
                      child: IconButton(
                        onPressed: _isLoading
                            ? null
                            : () {
                                final songsCopy = List<MediaItemModel>.from(
                                  _album.songs,
                                );
                                songsCopy.shuffle();
                                final shuffledPlaylist = MediaPlaylist(
                                  playlistName: _album.name,
                                  source: _album.source,
                                  permaURL: _album.sourceURL,
                                  imgUrl: _album.imageURL,
                                  mediaItems: songsCopy,
                                  artists: _album.artists,
                                  description: _album.description,
                                  isAlbum: true,
                                );
                                context
                                    .read<PlayerProvider>()
                                    .aniplixPlayer
                                    .loadPlaylist(
                                      shuffledPlaylist,
                                      doPlay: true,
                                    );
                              },
                        icon: AppIcon(
                          AppIcons.shuffle,
                          color: theme.appColors.onSurface,
                          size: 26,
                        ),
                      ),
                    ),
                    SizedBox(width: 4),
                    // Play / Pause
                    StreamBuilder<String>(
                      stream: context
                          .read<PlayerProvider>()
                          .aniplixPlayer
                          .queueTitle,
                      builder: (context, snapshot) {
                        final isCurrent =
                            snapshot.hasData && snapshot.data == _album.name;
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
                                final isSongLoading =
                                    loadingSnap.data != null;
                                return PlayPauseButton(
                                  size: 26,
                                  isPlaying: showPause,
                                  isLoading: isSongLoading && isCurrent,
                                  onPlay: _isLoading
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
                                                  _album.playlist,
                                                  doPlay: true,
                                                );
                                          }
                                        },
                                  onPause: _isLoading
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
                    SizedBox(width: 8),
                    // Add to Queue (Tap: Add to End, Long Press: Play Next)
                    Tooltip(
                      message: tr.tAddToQueue,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onLongPress: _isLoading || _album.songs.isEmpty
                              ? null
                              : () async {
                                  final player = context.read<PlayerProvider>().aniplixPlayer;
                                  await player.addPlayNextItems(_album.songs);
                                  if (context.mounted) {
                                    UnifiedNotification.show(
                                      context,
                                      message: tr.tAddedToNextIn,
                                      duration: const Duration(seconds: 1),
                                    );
                                  }
                                },
                          child: IconButton(
                            onPressed: _isLoading || _album.songs.isEmpty
                                ? null
                                : () async {
                                    final player = context.read<PlayerProvider>().aniplixPlayer;
                                    await player.addQueueItems(_album.songs, queueName: _album.name, atLast: true);
                                    if (context.mounted) {
                                      UnifiedNotification.show(
                                        context,
                                        message: tr.tAddedToQueue,
                                        duration: const Duration(seconds: 1),
                                      );
                                    }
                                  },
                            icon: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                AppIcon(
                                  AppIcons.queue,
                                  color: theme.appColors.onSurface,
                                  size: 24,
                                ),
                                Positioned(
                                  right: -4,
                                  bottom: -2,
                                  child: Container(
                                    padding: const EdgeInsets.all(1.5),
                                    decoration: BoxDecoration(
                                      color: theme.appColors.primaryAccent,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.add,
                                      size: 10,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 4),
                    // Add to Library
                    Tooltip(
                      message: tr.tAddToLibrary,
                      child: IconButton(
                        onPressed: _isLoading
                            ? null
                            : () async {
                                UnifiedNotification.show(
                                  context,
                                  message: tr.tAddingToLibrary,
                                  duration: const Duration(seconds: 2),
                                );
                                for (final item in _album.songs) {
                                  await MusicDBService.addMediaItem(
                                    MediaItem2MediaItemDB(item),
                                    _album.name,
                                  );
                                }
                                await MusicDBService.createPlaylistInfo(
                                  _album.name,
                                  artURL: _album.imageURL,
                                  description: _album.description,
                                  permaURL: _album.sourceURL,
                                  source: _album.source,
                                  artists: _album.artists,
                                  isAlbum: true,
                                );
                                if (context.mounted) {
                                  UnifiedNotification.show(
                                    context,
                                    message: tr.tAddedToLibrary,
                                    duration: const Duration(seconds: 2),
                                  );
                                }
                              },
                        icon: AppIcon(
                          AppIcons.bookmark,
                          color: theme.appColors.onSurface,
                          size: 24,
                        ),
                      ),
                    ),
                    SizedBox(width: 4),
                    // Download All
                    Tooltip(
                      message: tr.tDownloadAll,
                      child: IconButton(
                        onPressed: _isLoading
                            ? null
                            : () {
                                debugPrint('=====================================================');
                                debugPrint('📥 [AlbumDetailPage] DOWNLOAD ALL BUTTON CLICKED');
                                debugPrint('   - Album Name: ${_album.name}');
                                debugPrint('   - Artists: ${_album.artists}');
                                debugPrint('   - Total Tracks: ${_album.songs.length}');
                                debugPrint('=====================================================');

                                final downloader = context.read<DownloaderProvider>();
                                int queued = 0;
                                bool hasShownSnack = false;

                                for (final song in _album.songs) {
                                  debugPrint('   → Queuing Track $queued: "${song.title}" (ID: ${song.id})');
                                  downloader.downloadSong(
                                    song,
                                    onMessage: (msg) {
                                      debugPrint('     [Downloader Callback] Song "${song.title}": $msg');
                                      if (!hasShownSnack && context.mounted) {
                                        hasShownSnack = true;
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
                                debugPrint('=====================================================');
                                debugPrint('📥 [AlbumDetailPage] Bulk queuing completed: $queued tracks sent to downloader.');
                                debugPrint('=====================================================');

                                if (context.mounted) {
                                  UnifiedNotification.show(
                                    context,
                                    message: tr.tQueuedSongsForDownload('$queued'),
                                    duration: const Duration(seconds: 2),
                                  );
                                }
                              },
                        icon: AppIcon(
                          AppIcons.download,
                          color: theme.appColors.onSurface,
                          size: 26,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (!_isLoading)
                      Text(
                        "${_album.songs.length} songs",
                        style: TextStyle(
                          color: theme.appColors.onSurface.withValues(
                            alpha: 0.6,
                          ),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // ── Song list ─────────────────────────────────────────────────
            SliverPadding(
              padding: const EdgeInsets.only(top: 4, bottom: 100),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final song = songsToDisplay[index];
                  return SongTile(
                    song: song,
                    onTap: _isLoading
                        ? null
                        : () {
                            context
                                .read<PlayerProvider>()
                                .aniplixPlayer
                                .loadPlaylist(
                                  _album.playlist,
                                  idx: index,
                                  doPlay: true,
                                );
                          },
                  );
                }, childCount: songsToDisplay.length),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Immersive hero header ─────────────────────────────────────────────
  Widget _buildHeader(BuildContext context, ThemeData theme, double height) {
    final coverUrl = _coverImageUrl;
    final fallbackUrl = _fallbackCoverImageUrl;
    final isDark = theme.brightness == Brightness.dark;

    Widget coverChild = coverUrl.isNotEmpty
        ? CachedNetworkImage(
            imageUrl: coverUrl,
            fit: BoxFit.cover,
            placeholder: (_, _) =>
                Container(color: theme.appColors.surfaceContainerHighest),
            errorWidget: (context, url, error) {
              debugPrint('[AlbumDetailPage] ❌ Error loading hero cover image "$url": $error');
              if (url.contains('maxresdefault')) {
                final fallbackHq = url.replaceAll('maxresdefault', 'hqdefault');
                return CachedNetworkImage(
                  imageUrl: fallbackHq,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Container(
                    color: theme.appColors.surfaceContainerHighest,
                    child: AppIcon(
                      AppIcons.musicNote,
                      size: 60,
                      color: theme.appColors.onSurface.withValues(alpha: 0.3),
                    ),
                  ),
                );
              }
              if (fallbackUrl.isNotEmpty && fallbackUrl != url) {
                return CachedNetworkImage(
                  imageUrl: fallbackUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Container(
                    color: theme.appColors.surfaceContainerHighest,
                    child: AppIcon(
                      AppIcons.musicNote,
                      size: 60,
                      color: theme.appColors.onSurface.withValues(alpha: 0.3),
                    ),
                  ),
                );
              }
              return Container(
                color: theme.appColors.surfaceContainerHighest,
                child: AppIcon(
                  AppIcons.musicNote,
                  size: 60,
                  color: theme.appColors.onSurface.withValues(alpha: 0.3),
                ),
              );
            },
          )
        : Container(
            color: theme.appColors.surfaceContainerHighest,
            child: AppIcon(
              AppIcons.queue,
              size: 80,
              color: theme.appColors.onSurface.withValues(alpha: 0.2),
            ),
          );

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Full-bleed background image ─────────────────────────────
          coverChild,

          // ── Gradient overlay ───────────────────────────────────────
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.35, 0.70, 1.0],
                  colors: [
                    Colors.black.withValues(alpha: isDark ? 0.30 : 0.15),
                    Colors.black.withValues(alpha: 0.05),
                    theme.scaffoldBackgroundColor.withValues(alpha: 0.65),
                    theme.scaffoldBackgroundColor,
                  ],
                ),
              ),
            ),
          ),

          // ── Info overlay at the bottom ────────────────────────────
          Positioned(
            left: 16,
            right: 16,
            bottom: 12,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Thumbnail
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 90,
                    height: 90,
                    child: coverUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: coverUrl,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Container(
                              color: theme.appColors.surfaceContainerHighest,
                            ),
                            errorWidget: (context, url, error) {
                              debugPrint('[AlbumDetailPage] ❌ Error loading thumb cover image "$url": $error');
                              if (url.contains('maxresdefault')) {
                                final fallbackHq = url.replaceAll('maxresdefault', 'hqdefault');
                                return CachedNetworkImage(
                                  imageUrl: fallbackHq,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => Container(
                                    color: theme.appColors.surfaceContainerHighest,
                                    child: AppIcon(AppIcons.musicNote, size: 36),
                                  ),
                                );
                              }
                              if (fallbackUrl.isNotEmpty && fallbackUrl != url) {
                                return CachedNetworkImage(
                                  imageUrl: fallbackUrl,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => Container(
                                    color: theme.appColors.surfaceContainerHighest,
                                    child: AppIcon(AppIcons.musicNote, size: 36),
                                  ),
                                );
                              }
                              return Container(
                                color: theme.appColors.surfaceContainerHighest,
                                child: AppIcon(AppIcons.musicNote, size: 36),
                              );
                            },
                          )
                        : Container(
                            color: theme.appColors.surfaceContainerHighest,
                            child: AppIcon(AppIcons.musicNote,
                              size: 36,
                            ),
                          ),
                  ),
                ),
                SizedBox(width: 14),
                // Title / subtitle – wrapped in Expanded to prevent overflow
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _album.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: theme.appColors.onSurface,
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.45),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        _album.artists,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.appColors.onSurface.withValues(
                            alpha: 0.75,
                          ),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        tr.tAlbum26bd(_album.source == 'youtube' ? 'YouTube' : 'Saavn'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.appColors.onSurface.withValues(
                            alpha: 0.55,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
