import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:share_plus/share_plus.dart';
import 'package:desktop_music_player/features/music/models/playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/yt_music_model.dart';
import 'package:desktop_music_player/features/music/models/saavn_model.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/saavn_api.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/youtube_api.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/providers/downloader_provider.dart';
import 'package:desktop_music_player/features/music/providers/db_provider.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';
import 'package:desktop_music_player/features/music/widgets/player/play_pause_button.dart';
import 'package:desktop_music_player/features/music/services/music_backup_service.dart';
import 'package:desktop_music_player/features/music/pages/details/edit_playlist_page.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/global_db.dart';
import 'package:desktop_music_player/features/music/widgets/library/add_to_playlist_sheet.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
/// Unified Master Playlist Detail Page for AniPlix.
/// Consolidates Local Playlists, YouTube Playlists, JioSaavn Playlists, and Albums into a single page.
class PlaylistDetailPage extends StatefulWidget {
  final PlaylistOnlModel? playlist;
  final String? playlistName;
  final String? id;
  final String? title;
  final String? subtitle;
  final String? imgPath;
  final String? type;

  const PlaylistDetailPage({
    super.key,
    this.playlist,
    this.playlistName,
    this.id,
    this.title,
    this.subtitle,
    this.imgPath,
    this.type,
  });

  @override
  State<PlaylistDetailPage> createState() => _PlaylistDetailPageState();
}

class _PlaylistDetailPageState extends State<PlaylistDetailPage> {
  bool _isLoading = true;
  String? _error;

  // Local playlist fields
  String _currentPlaylistName = '';
  String _customArtURL = '';
  bool _isLocalPlaylist = false;

  // General loaded songs & metadata
  List<MediaItemModel> _songs = [];
  String _title = '';
  String _subtitle = '';
  String _coverImage = '';
  String _sourceName = 'Playlist';
  String _sourceURL = '';

  // Multi-select & Reorder modes
  bool _isSelectionMode = false;
  final Set<String> _selectedIds = {};
  bool _isReorderMode = false;

  void _enterSelectionMode(MediaItemModel song) {
    setState(() {
      _isReorderMode = false;
      _isSelectionMode = true;
      _selectedIds.add(song.id);
    });
  }

  void _toggleSelection(MediaItemModel song) {
    setState(() {
      if (_selectedIds.contains(song.id)) {
        _selectedIds.remove(song.id);
        if (_selectedIds.isEmpty) _isSelectionMode = false;
      } else {
        _selectedIds.add(song.id);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
  }

  List<MediaItemModel> get _selectedSongs =>
      _songs.where((s) => _selectedIds.contains(s.id)).toList();

  @override
  void initState() {
    super.initState();
    _initAndLoad();
    MusicDBService.favoritesChangeNotifier.addListener(_onFavoritesChanged);
  }

  void _onFavoritesChanged() {
    if (!mounted || !_isLocalPlaylist) return;
    _loadLocalPlaylist();
  }

  @override
  void dispose() {
    MusicDBService.favoritesChangeNotifier.removeListener(_onFavoritesChanged);
    super.dispose();
  }

  Future<void> _initAndLoad() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final effectiveLocalName = widget.playlistName;
    final isExplicitLocal = widget.type == 'local' || effectiveLocalName != null;

    if (isExplicitLocal) {
      _isLocalPlaylist = true;
      _currentPlaylistName = effectiveLocalName ?? widget.title ?? 'Playlist';
      await _loadLocalPlaylist();
      return;
    }

    // Check if passed via PlaylistOnlModel
    if (widget.playlist != null) {
      final p = widget.playlist!;
      _title = p.name;
      _subtitle = p.artists;
      _coverImage = p.imageURL;
      _sourceURL = p.sourceURL;
      _sourceName = p.source == 'youtube'
          ? 'YouTube'
          : p.source == 'jiosaavn' || p.source == 'saavn'
              ? 'JioSaavn'
              : 'Online';
      _songs = p.songs;

      if (p.songs.isNotEmpty) {
        setState(() => _isLoading = false);
        return;
      }

      // Need to fetch online playlist songs
      await _loadOnlinePlaylist(
        source: p.source,
        sourceId: p.sourceId,
        sourceURL: p.sourceURL,
      );
      return;
    }

    // Check if passed via ID/type (e.g. YouTube playlist/album)
    if (widget.id != null) {
      _title = widget.title ?? 'Playlist';
      _subtitle = widget.subtitle ?? 'YouTube';
      _coverImage = (widget.imgPath != null && widget.imgPath != 'null') ? widget.imgPath! : '';
      _sourceName = 'YouTube';

      final cleanId = widget.id!.replaceAll("youtubeVL", "").replaceAll("youtube", "");
      final isAlbum = widget.type == 'album' || cleanId.startsWith("MPRE") || cleanId.startsWith("MPED");
      _sourceURL = 'https://music.youtube.com/playlist?list=$cleanId';

      await _loadOnlinePlaylist(
        source: 'youtube',
        sourceId: cleanId,
        sourceURL: _sourceURL,
        isAlbum: isAlbum,
      );
      return;
    }

    // Default fallback
    _title = widget.title ?? 'Playlist';
    setState(() => _isLoading = false);
  }

  Future<void> _loadLocalPlaylist() async {
    try {
      final db = context.read<DBProvider>();
      final playlistData = await db.getPlaylistItems(
        MediaPlaylistDB(playlistName: _currentPlaylistName),
      );
      final info = await MusicDBService.getPlaylistInfo(_currentPlaylistName);
      final desc = info?.description;

      if (mounted) {
        setState(() {
          _songs = playlistData.mediaItems;
          _title = _currentPlaylistName;
          _subtitle = (desc != null && desc.isNotEmpty)
              ? desc
              : '${_songs.length} Tracks • Local Library';
          _customArtURL = info?.artURL ?? '';
          _coverImage = _customArtURL.isNotEmpty
              ? _customArtURL
              : (_songs.isNotEmpty ? _songs.first.artUri.toString() : '');
          _sourceName = 'Local';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadOnlinePlaylist({
    required String source,
    required String sourceId,
    required String sourceURL,
    bool isAlbum = false,
  }) async {
    try {
      if (source == 'saavn' || source == 'jiosaavn') {
        final uri = Uri.tryParse(sourceURL);
        final token = (uri != null && uri.pathSegments.isNotEmpty)
            ? uri.pathSegments.last
            : sourceId;
        final res = await SaavnAPI().fetchPlaylistDetails(token);
        if (res['songs'] != null && (res['songs'] as List).isNotEmpty) {
          _songs = fromSaavnSongMapList2MediaItemList(res['songs']);
        }
      } else {
        // YouTube / YTMusic
        final cleanId = sourceId.replaceAll("youtubeVL", "").replaceAll("youtube", "");
        Map<dynamic, dynamic>? res;

        if (cleanId.startsWith("MPED")) {
          final vid = cleanId.replaceFirst("MPED", "");
          res = {
            "playlistId": cleanId,
            "songs": [
              {
                "title": _title.isNotEmpty ? _title : tr.tTrack,
                "artists": _subtitle,
                "videoId": vid,
                "thumbnail": _coverImage,
                "perma_url": "https://music.youtube.com/watch?v=$vid",
                "type": "video",
              }
            ]
          };
        } else if (isAlbum || cleanId.startsWith("MPRE")) {
          res = await YTMusic().getAlbumFull(cleanId);
        } else {
          res = await YTMusic().getPlaylistFull(cleanId);
          if (res == null || (res["songs"] as List?)?.isEmpty == true) {
            res = await YTMusic().getAlbumFull(cleanId);
          }
          if (res == null || (res["songs"] as List?)?.isEmpty == true) {
            try {
              final ytSongs = await YouTubeServices().getPlaylistSongs(cleanId);
              if (ytSongs.isNotEmpty) {
                res = {
                  "playlistId": cleanId,
                  "songs": ytSongs.map((v) => {
                    "title": v.title,
                    "artists": v.author,
                    "videoId": v.id.value,
                    "thumbnail": v.thumbnails.highResUrl,
                    "duration": v.duration?.inSeconds.toString(),
                    "perma_url": "https://music.youtube.com/watch?v=${v.id.value}",
                  }).toList(),
                };
              }
            } catch (e) {
              debugPrint('[PlaylistDetailPage] YouTubeServices fallback error: $e');
            }
          }
        }

        if (res != null) {
          if ((_coverImage.isEmpty || _coverImage == 'null') && res["image"] != null) {
            _coverImage = res["image"].toString();
          } else if ((_coverImage.isEmpty || _coverImage == 'null') && res["thumbnail"] != null) {
            _coverImage = res["thumbnail"].toString();
          }
          if (res["songs"] != null && (res["songs"] as List).isNotEmpty) {
            _songs = ytmMapList2MediaItemList(res["songs"] as List);
          }
        }
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _retryLoad() {
    _initAndLoad();
  }

  String get _resolvedCoverImageUrl {
    if (_coverImage.isNotEmpty && !_coverImage.startsWith('data:') && _coverImage != 'null') {
      final formatted = formatImgURL(_coverImage, ImageQuality.high);
      if (formatted.isNotEmpty) return formatted;
    }
    if (!_isLoading && _songs.isNotEmpty) {
      final firstArt = _songs.first.artUri.toString();
      if (firstArt.isNotEmpty && !firstArt.startsWith('data:') && firstArt != 'null') {
        final formatted = formatImgURL(firstArt, ImageQuality.high);
        if (formatted.isNotEmpty) return formatted;
      }
    }
    return '';
  }

  String get _fallbackCoverImageUrl {
    if (_coverImage.isNotEmpty && !_coverImage.startsWith('data:') && _coverImage != 'null') {
      return _coverImage;
    }
    if (_songs.isNotEmpty) {
      final firstArt = _songs.first.artUri.toString();
      if (firstArt.isNotEmpty && !firstArt.startsWith('data:') && firstArt != 'null') {
        return firstArt;
      }
    }
    return '';
  }

  Future<void> _removeLocalSong(MediaItemModel song) async {
    final db = context.read<DBProvider>();
    if (_currentPlaylistName == "Liked") {
      await db.setLike(song, isLiked: false);
    } else {
      await db.removeMediaFromPlaylist(song, MediaPlaylistDB(playlistName: _currentPlaylistName));
    }
    await _loadLocalPlaylist();
  }

  Future<void> _showShareOptionsSheet() async {
    final hasUrl = _sourceURL.trim().isNotEmpty;
    final canExportJson = _isLocalPlaylist;
    final colors = context.appColors;

    await showModalBottomSheet<void>(
      sheetAnimationStyle: kAnniSheetAnimationStyle,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          decoration: BoxDecoration(
            color: colors.cardBgColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border.all(color: colors.borderColorSubtle),
          ),
          child: Material(
            color: Colors.transparent,
            child: SafeArea(
              child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.borderColorSubtle,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Share Playlist',
                    style: AppTypography.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (hasUrl) ...[
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: AppIcon(AppIcons.share, color: colors.primaryAccent),
                      title: Text(
                        'Share Playlist Link',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimaryColor,
                        ),
                      ),
                      subtitle: Text(
                        _sourceURL,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.textSecondaryColor,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        Share.share(
                          '$_title - $_subtitle\n$_sourceURL',
                          subject: _title,
                        );
                      },
                    ),
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: AppIcon(AppIcons.copy, color: colors.primaryAccent),
                      title: Text(
                        'Copy Playlist Link',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimaryColor,
                        ),
                      ),
                      onTap: () async {
                        await Clipboard.setData(ClipboardData(text: _sourceURL));
                        if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                        if (mounted) {
                          UnifiedNotification.show(
                            context,
                            message: 'Playlist link copied',
                            icon: AppIcons.check,
                          );
                        }
                      },
                    ),
                  ],
                  if (canExportJson)
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: AppIcon(AppIcons.downloadDone,
                          color: colors.primaryAccent),
                      title: Text(
                        'Share as JSON File',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimaryColor,
                        ),
                      ),
                      subtitle: Text(
                        'Export "${_currentPlaylistName}" for import in AnRit Music',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.textSecondaryColor,
                        ),
                      ),
                      onTap: () async {
                        Navigator.pop(sheetCtx);
                        final ok = await MusicBackupService
                            .shareSinglePlaylistJson(_currentPlaylistName);
                        if (!ok && mounted) {
                          UnifiedNotification.show(
                            context,
                            message: 'Could not export playlist JSON',
                            icon: AppIcons.warning,
                          );
                        }
                      },
                    ),
                  if (_songs.isNotEmpty)
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: AppIcon(AppIcons.playlist,
                          color: colors.textSecondaryColor),
                      title: Text(
                        'Copy Tracklist (${_songs.length} songs)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimaryColor,
                        ),
                      ),
                      onTap: () async {
                        final lines = [
                          _title,
                          ..._songs.asMap().entries.map(
                              (e) => '${e.key + 1}. ${e.value.title} - ${e.value.artist ?? ''}'),
                        ].join('\n');
                        await Clipboard.setData(ClipboardData(text: lines));
                        if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                        if (mounted) {
                          UnifiedNotification.show(
                            context,
                            message: 'Tracklist copied to clipboard',
                            icon: AppIcons.check,
                          );
                        }
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
        );
      },
    );
  }

  Future<void> _editLocalPlaylistDetails() async {
    final updatedName = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: 'Edit Playlist'),
        builder: (_) => EditPlaylistPage(
          playlistName: _currentPlaylistName,
          songs: _songs,
        ),
      ),
    );
    if (updatedName != null && mounted) {
      setState(() {
        _currentPlaylistName = updatedName;
      });
      await _loadLocalPlaylist();
    }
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
    final songsToDisplay = _isLoading ? _dummyItems() : _songs;

    if (_error != null) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  icon: AppIcon(AppIcons.back, color: theme.appColors.onSurface),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppIcon(AppIcons.error, size: 56, color: theme.appColors.error),
                      const SizedBox(height: 16),
                      Text(
                        tr.tCouldNotLoadPlaylist,
                        style: TextStyle(
                          color: theme.appColors.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 40.0),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.appColors.onSurface.withValues(alpha: 0.6),
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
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
        child: CustomScrollView(
          slivers: [
            // ── Hero App Bar ─────────────────────────────────────────────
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
                if (_isLocalPlaylist)
                  Center(
                    child: IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: context.appColors.circularButtonBgColor,
                        foregroundColor: context.appColors.iconPrimaryColor,
                      ),
                      onPressed: _editLocalPlaylistDetails,
                      icon: AppIcon(AppIcons.edit, size: 20),
                    ),
                  ),
                const SizedBox(width: 8),
                Center(
                  child: IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: context.appColors.circularButtonBgColor,
                      foregroundColor: context.appColors.iconPrimaryColor,
                    ),
                    onPressed: _isLoading ? null : _showShareOptionsSheet,
                    icon: AppIcon(AppIcons.share, size: 20),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                background: _buildHeader(context, theme, headerHeight),
              ),
            ),

            // ── Action Bar ────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    // Shuffle
                    IconButton(
                      onPressed: _isLoading || _songs.isEmpty
                          ? null
                          : () {
                              final shuffled = List<MediaItemModel>.from(_songs)..shuffle();
                              context.read<PlayerProvider>().aniplixPlayer.loadPlaylist(
                                    MediaPlaylist(mediaItems: shuffled, playlistName: "$_title - Shuffle"),
                                    idx: 0,
                                    doPlay: true,
                                  );
                            },
                      icon: AppIcon(
                        AppIcons.shuffle,
                        color: theme.appColors.onSurface,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 4),
                    // Play / Pause Button
                    StreamBuilder<String>(
                      stream: context.read<PlayerProvider>().aniplixPlayer.queueTitle,
                      builder: (context, snapshot) {
                        final isCurrent = snapshot.hasData && snapshot.data == _title;
                        return StreamBuilder<bool>(
                          stream: context.read<PlayerProvider>().aniplixPlayer.audioPlayer.playingStream,
                          builder: (context, playSnap) {
                            final showPause = isCurrent && (playSnap.data ?? false);
                            return StreamBuilder<String?>(
                              stream: context.read<PlayerProvider>().aniplixPlayer.loadingMediaId,
                              builder: (context, loadingSnap) {
                                final isSongLoading = loadingSnap.data != null;
                                return PlayPauseButton(
                                  size: 26,
                                  isPlaying: showPause,
                                  isLoading: isSongLoading && isCurrent,
                                  onPlay: _isLoading || _songs.isEmpty
                                      ? null
                                      : () {
                                          if (isCurrent) {
                                            context.read<PlayerProvider>().aniplixPlayer.play();
                                          } else {
                                            context.read<PlayerProvider>().aniplixPlayer.loadPlaylist(
                                                  MediaPlaylist(mediaItems: _songs, playlistName: _title),
                                                  doPlay: true,
                                                );
                                          }
                                        },
                                  onPause: _isLoading
                                      ? null
                                      : () {
                                          context.read<PlayerProvider>().aniplixPlayer.pause();
                                        },
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(width: 8),

                    // Add to Queue (Tap: Add to End, Long Press: Play Next)
                    Tooltip(
                      message: tr.tAddToQueue,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onLongPress: _isLoading || _songs.isEmpty
                              ? null
                              : () async {
                                  final player = context.read<PlayerProvider>().aniplixPlayer;
                                  await player.addPlayNextItems(_songs);
                                  if (context.mounted) {
                                    UnifiedNotification.show(
                                      context,
                                      message: tr.tAddedToNextIn,
                                      duration: const Duration(seconds: 1),
                                    );
                                  }
                                },
                          child: IconButton(
                            onPressed: _isLoading || _songs.isEmpty
                                ? null
                                : () async {
                                    final player = context.read<PlayerProvider>().aniplixPlayer;
                                    await player.addQueueItems(_songs, queueName: _title, atLast: true);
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
                    const SizedBox(width: 4),

                    // Add to Library (for online playlists)
                    if (!_isLocalPlaylist)
                      Tooltip(
                        message: tr.tAddToLibrary,
                        child: IconButton(
                          onPressed: _isLoading || _songs.isEmpty
                              ? null
                              : () async {
                                  UnifiedNotification.show(
                                    context,
                                    message: tr.tAddingToLibrary,
                                    duration: const Duration(seconds: 2),
                                  );
                                  for (final item in _songs) {
                                    await MusicDBService.addMediaItem(
                                      MediaItem2MediaItemDB(item),
                                      _title,
                                    );
                                  }
                                  await MusicDBService.createPlaylistInfo(
                                    _title,
                                    artURL: _coverImage,
                                    description: _subtitle,
                                    permaURL: _sourceURL,
                                    source: _sourceName,
                                    artists: _subtitle,
                                    isAlbum: widget.type == 'album',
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

                    // Download All
                    Tooltip(
                      message: tr.tDownloadAll,
                      child: IconButton(
                        onPressed: _isLoading || _songs.isEmpty
                            ? null
                            : () {
                                final downloader = context.read<DownloaderProvider>();
                                int queued = 0;
                                bool hasShownSnack = false;

                                for (final song in _songs) {
                                  downloader.downloadSong(
                                    song,
                                    onMessage: (msg) {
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

                    if (!_isLoading && _isLocalPlaylist) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: _isReorderMode ? 'Done Reordering' : 'Reorder Tracks',
                        onPressed: () {
                          setState(() {
                            _isSelectionMode = false;
                            _selectedIds.clear();
                            _isReorderMode = !_isReorderMode;
                          });
                        },
                        icon: AppIcon(
                          _isReorderMode ? AppIcons.checkCircle : AppIcons.filter,
                          color: _isReorderMode
                              ? theme.appColors.primary
                              : theme.appColors.onSurface,
                          size: 24,
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (!_isLoading)
                      Text(
                        "${_songs.length} songs",
                        style: TextStyle(
                          color: theme.appColors.onSurface.withValues(alpha: 0.6),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ),
            ),

            if (_isSelectionMode)
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: context.appColors.cardBgColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.appColors.borderColorSubtle),
                  ),
                  child: Row(
                    children: [
                      Text(
                        '${_selectedIds.length} selected',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: context.appColors.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (_selectedIds.length == _songs.length) {
                              _selectedIds.clear();
                              _isSelectionMode = false;
                            } else {
                              _selectedIds.addAll(_songs.map((s) => s.id));
                            }
                          });
                        },
                        child: Text(
                          _selectedIds.length == _songs.length
                              ? 'Clear'
                              : 'Select All',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Add / Copy to Playlist',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => showBulkAddToPlaylistSheet(
                          context,
                          _selectedSongs,
                          onDone: _exitSelectionMode,
                        ),
                        icon: AppIcon(AppIcons.playlist,
                            size: 19, color: context.appColors.textPrimaryColor),
                      ),
                      if (_isLocalPlaylist)
                        IconButton(
                          tooltip: 'Move to Playlist',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => showBulkAddToPlaylistSheet(
                            context,
                            _selectedSongs,
                            moveFromPlaylistName: _currentPlaylistName,
                            onDone: () {
                              _exitSelectionMode();
                              _loadLocalPlaylist();
                            },
                          ),
                          icon: AppIcon(AppIcons.send,
                              size: 19, color: context.appColors.textPrimaryColor),
                        ),
                      IconButton(
                        tooltip: 'Add to Queue',
                        visualDensity: VisualDensity.compact,
                        onPressed: () async {
                          final ap = context.read<PlayerProvider>().aniplixPlayer;
                          for (final s in _selectedSongs) {
                            await ap.addQueueItem(s);
                          }
                          final count = _selectedSongs.length;
                          _exitSelectionMode();
                          if (context.mounted) {
                            UnifiedNotification.show(
                              context,
                              message: 'Added $count songs to queue',
                              icon: AppIcons.queue,
                            );
                          }
                        },
                        icon: AppIcon(AppIcons.queue,
                            size: 19, color: context.appColors.textPrimaryColor),
                      ),
                      if (_isLocalPlaylist)
                        IconButton(
                          tooltip: 'Remove Selected',
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            final db = context.read<DBProvider>();
                            final pl = MediaPlaylistDB(
                                playlistName: _currentPlaylistName);
                            for (final s in _selectedSongs) {
                              await db.removeMediaFromPlaylist(s, pl);
                            }
                            _exitSelectionMode();
                            await _loadLocalPlaylist();
                          },
                          icon: AppIcon(AppIcons.delete,
                              size: 19, color: Colors.redAccent),
                        ),
                      IconButton(
                        tooltip: 'Cancel',
                        visualDensity: VisualDensity.compact,
                        onPressed: _exitSelectionMode,
                        icon: AppIcon(AppIcons.close,
                            size: 19, color: context.appColors.textSecondaryColor),
                      ),
                    ],
                  ),
                ),
              ),

            // ── Song List ─────────────────────────────────────────────────
            SliverPadding(
              padding: const EdgeInsets.only(top: 4, bottom: 100),
              sliver: _isReorderMode && _isLocalPlaylist
                  ? SliverReorderableList(
                      itemCount: songsToDisplay.length,
                      onReorder: (oldIndex, newIndex) async {
                        if (newIndex > oldIndex) newIndex -= 1;
                        setState(() {
                          final item = _songs.removeAt(oldIndex);
                          _songs.insert(newIndex, item);
                        });
                        await context
                            .read<DBProvider>()
                            .reorderPositionOfItemInDB(
                              _currentPlaylistName,
                              oldIndex,
                              newIndex,
                            );
                      },
                      itemBuilder: (context, index) {
                        final song = songsToDisplay[index];
                        return Material(
                          key: ValueKey('reorder_${song.id}_$index'),
                          color: Colors.transparent,
                          child: Row(
                            children: [
                              Expanded(
                                child: SongTile(
                                  song: song,
                                  enableLongPress: false,
                                  showOptions: false,
                                  onTap: null,
                                ),
                              ),
                              ReorderableDragStartListener(
                                index: index,
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 16),
                                  child: AppIcon(
                                    AppIcons.moreVert,
                                    size: 20,
                                    color: context.appColors.textSecondaryColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    )
                  : SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final song = songsToDisplay[index];
                          final isSelected = _selectedIds.contains(song.id);
                          return Dismissible(
                            key: Key('${song.id}_$index'),
                            direction: (_isLocalPlaylist && !_isSelectionMode)
                                ? DismissDirection.endToStart
                                : DismissDirection.none,
                            background: Container(
                              color: Colors.red.shade900,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              child: const Icon(Icons.delete, color: Colors.white),
                            ),
                            onDismissed: (_) {
                              if (_isLocalPlaylist) {
                                _removeLocalSong(song);
                              }
                            },
                            child: Container(
                              color: isSelected
                                  ? context.appColors.primaryAccent
                                      .withValues(alpha: 0.12)
                                  : Colors.transparent,
                              child: Row(
                                children: [
                                  if (_isSelectionMode)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 14),
                                      child: MouseRegion(
                                        cursor: SystemMouseCursors.click,
                                        child: GestureDetector(
                                          onTap: () => _toggleSelection(song),
                                          child: AppIcon(
                                            isSelected
                                                ? AppIcons.checkCircle
                                                : AppIcons.add,
                                            size: 20,
                                            color: isSelected
                                                ? context.appColors.primaryAccent
                                                : context.appColors
                                                    .textSecondaryColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  Expanded(
                                    child: SongTile(
                                      song: song,
                                      showOptions: !_isSelectionMode,
                                      onLongPress: _isLoading
                                          ? null
                                          : () => _enterSelectionMode(song),
                                      onTap: _isLoading
                                          ? null
                                          : () {
                                              if (_isSelectionMode) {
                                                _toggleSelection(song);
                                                return;
                                              }
                                              context
                                                  .read<PlayerProvider>()
                                                  .aniplixPlayer
                                                  .loadPlaylist(
                                                    MediaPlaylist(
                                                        mediaItems: _songs,
                                                        playlistName: _title),
                                                    idx: index,
                                                    doPlay: true,
                                                  );
                                            },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                        childCount: songsToDisplay.length,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Immersive Hero Header ─────────────────────────────────────────────
  Widget _buildHeader(BuildContext context, ThemeData theme, double height) {
    final coverUrl = _resolvedCoverImageUrl;
    final fallbackUrl = _fallbackCoverImageUrl;
    final isDark = theme.brightness == Brightness.dark;

    Widget coverChild = coverUrl.isNotEmpty
        ? CachedNetworkImage(
            imageUrl: coverUrl,
            fit: BoxFit.cover,
            placeholder: (_, _) => Container(color: theme.appColors.surfaceContainerHighest),
            errorWidget: (context, url, error) {
              debugPrint('[PlaylistDetailPage] ❌ Error loading hero cover image "$url": $error');
              if (url.contains('maxresdefault')) {
                final fallbackHq = url.replaceAll('maxresdefault', 'hqdefault');
                return CachedNetworkImage(
                  imageUrl: fallbackHq,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => _buildCoverPlaceholder(theme, 60),
                );
              }
              if (fallbackUrl.isNotEmpty && fallbackUrl != url) {
                return CachedNetworkImage(
                  imageUrl: fallbackUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => _buildCoverPlaceholder(theme, 60),
                );
              }
              return _buildCoverPlaceholder(theme, 60);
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
          coverChild,

          // Gradient overlay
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

          // Header Info
          Positioned(
            left: 16,
            right: 16,
            bottom: 12,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Cover Art Thumbnail
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 90,
                    height: 90,
                    child: coverUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: coverUrl,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Container(color: theme.appColors.surfaceContainerHighest),
                            errorWidget: (context, url, error) {
                              debugPrint('[PlaylistDetailPage] ❌ Error loading thumb cover image "$url": $error');
                              if (url.contains('maxresdefault')) {
                                final fallbackHq = url.replaceAll('maxresdefault', 'hqdefault');
                                return CachedNetworkImage(
                                  imageUrl: fallbackHq,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => _buildThumbPlaceholder(theme),
                                );
                              }
                              if (fallbackUrl.isNotEmpty && fallbackUrl != url) {
                                return CachedNetworkImage(
                                  imageUrl: fallbackUrl,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => _buildThumbPlaceholder(theme),
                                );
                              }
                              return _buildThumbPlaceholder(theme);
                            },
                          )
                        : _buildThumbPlaceholder(theme),
                  ),
                ),
                const SizedBox(width: 14),
                // Title, Subtitle, Meta Chips
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _title,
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
                      if (_subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          _subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.appColors.onSurface.withValues(alpha: 0.75),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _buildMetaChip(
                            context,
                            theme,
                            "${_songs.length} tracks",
                            Icons.music_note_rounded,
                          ),
                          if (_formattedPlaylistDuration.isNotEmpty)
                            _buildMetaChip(
                              context,
                              theme,
                              _formattedPlaylistDuration,
                              Icons.schedule_rounded,
                            ),
                          _buildMetaChip(
                            context,
                            theme,
                            "$_sourceName Playlist",
                            Icons.playlist_play_rounded,
                          ),
                        ],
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

  String get _formattedPlaylistDuration {
    int totalSecs = 0;
    for (final song in _songs) {
      if (song.duration != null) {
        totalSecs += song.duration!.inSeconds;
      }
    }
    if (totalSecs <= 0) return '';
    final hrs = totalSecs ~/ 3600;
    final mins = (totalSecs % 3600) ~/ 60;
    if (hrs > 0) {
      return '$hrs hr $mins min';
    }
    return '$mins min';
  }

  Widget _buildMetaChip(
    BuildContext context,
    ThemeData theme,
    String label,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white.withValues(alpha: 0.9)),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverPlaceholder(ThemeData theme, double iconSize) {
    return Container(
      color: theme.appColors.surfaceContainerHighest,
      child: Center(
        child: AppIcon(
          AppIcons.musicNote,
          size: iconSize,
          color: theme.appColors.onSurface.withValues(alpha: 0.3),
        ),
      ),
    );
  }

  Widget _buildThumbPlaceholder(ThemeData theme) {
    return Container(
      color: theme.appColors.surfaceContainerHighest,
      child: Center(
        child: AppIcon(AppIcons.musicNote, size: 36),
      ),
    );
  }
}
