import 'package:url_launcher/url_launcher.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';

import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/features/music/providers/downloader_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';
import 'package:desktop_music_player/features/music/widgets/common/downloading_card_widget.dart';
import 'package:desktop_music_player/features/music/services/video_download_service.dart';
import 'package:desktop_music_player/features/music/widgets/player/ringtone_trimmer_sheet.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class MusicDownloadsScreen extends StatefulWidget {
  const MusicDownloadsScreen({super.key});

  @override
  State<MusicDownloadsScreen> createState() => _MusicDownloadsScreenState();
}

class _MusicDownloadsScreenState extends State<MusicDownloadsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _downloadSearchController = TextEditingController();
  bool _isSearchingDownloads = false;
  String _downloadSearchQuery = '';

  List<MediaItemModel> _downloadedVideos = [];
  bool _isLoadingVideos = true;
  Map<String, String> _videoFileSizes = {};

  @override
  void initState() {
    super.initState();
    final hasActive = context.read<DownloaderProvider>().downloads.isNotEmpty ||
        VideoDownloadService.instance.activeSongs.isNotEmpty;
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: hasActive ? 0 : 1,
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });

    _downloadSearchController.addListener(() {
      setState(() {
        _downloadSearchQuery = _downloadSearchController.text.trim().toLowerCase();
      });
    });

    _loadDownloadedVideos();
    VideoDownloadService.instance.videosUpdatedStream.listen((_) {
      _loadDownloadedVideos();
    });
  }

  Future<void> _loadDownloadedVideos() async {
    final list = await VideoDownloadService.instance.getDownloadedVideos();
    final Map<String, String> sizes = {};
    for (final v in list) {
      String? formatted = v.extras?['fileSize'] as String?;
      if (formatted == null || formatted.isEmpty) {
        try {
          final f = await VideoDownloadService.instance.getLocalVideoFile(v.id);
          if (f != null && await f.exists()) {
            final bytes = await f.length();
            formatted = _formatBytes(bytes);
          }
        } catch (_) {}
      }
      if (formatted != null && formatted.isNotEmpty) {
        sizes[v.id] = formatted;
        sizes[v.id.replaceAll('youtube', '')] = formatted;
        sizes['youtube${v.id.replaceAll('youtube', '')}'] = formatted;
      }
    }
    if (mounted) {
      setState(() {
        _downloadedVideos = list;
        _videoFileSizes = sizes;
        _isLoadingVideos = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _downloadSearchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteAllDownloads(
    BuildContext context,
    List<MediaItemModel> songs,
  ) async {
    final count = songs.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          title: Text(tr.tDeleteAllAudioDownloads22a7),
          content: Text(
            tr.tThisWillRemoveDownloaded('$count', count == 1 ? 'song' : 'songs'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr.tCancelea47),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.appColors.error,
                foregroundColor: theme.appColors.onError,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr.tDeleteAll0450),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    await context.read<DownloaderProvider>().deleteDownloads(songs);
    if (!context.mounted) return;

    UnifiedNotification.show(
      context,
      message: tr.tDeletedDownloaded('$count', count == 1 ? 'song' : 'songs'),
      duration: const Duration(seconds: 4),
    );
  }

  Future<void> _confirmDeleteVideo(BuildContext context, MediaItemModel video) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          title: Text(tr.tDeleteOfflineVideo),
          content: Text(tr.tRemoveFromOfflineVideos(video.title)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr.tCancelea47),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.appColors.error,
                foregroundColor: theme.appColors.onError,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr.tDelete),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    await VideoDownloadService.instance.deleteDownloadedVideo(video.id);
    await _loadDownloadedVideos();
    if (!context.mounted) return;

    UnifiedNotification.show(
      context,
      message: tr.tDeletedFromOfflineVideos(video.title),
      duration: const Duration(seconds: 3),
    );
  }

  Future<void> _confirmDeleteAllVideos(BuildContext context) async {
    final count = _downloadedVideos.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          title: Text(tr.tDeleteAllOfflineVideos),
          content: Text(
            tr.tThisWillRemoveDownloaded('$count', count == 1 ? 'video' : 'videos'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr.tCancelea47),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.appColors.error,
                foregroundColor: theme.appColors.onError,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr.tDeleteAll0450),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    for (final video in List<MediaItemModel>.from(_downloadedVideos)) {
      await VideoDownloadService.instance.deleteDownloadedVideo(video.id);
    }
    await _loadDownloadedVideos();
    if (!context.mounted) return;

    UnifiedNotification.show(
      context,
      message: tr.tDeletedOffline('$count', count == 1 ? 'video' : 'videos'),
      duration: const Duration(seconds: 3),
    );
  }

  Future<void> _playInCustomVideoPlayer(
    BuildContext context,
    MediaItemModel video,
  ) async {
    final f = await VideoDownloadService.instance.getLocalVideoFile(video.id);
    if (f == null || !f.existsSync()) {
      if (context.mounted) {
        UnifiedNotification.show(
          context,
          message: tr.tOfflineVideoFileNot,
          duration: const Duration(seconds: 2),
        );
      }
      return;
    }
    await launchUrl(Uri.file(f.path));
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Widget _buildTabChip(int index, dynamic icon, String label) {
    final cs = Theme.of(context).colorScheme;
    final unselectedBg = cs.surfaceContainerHighest.withValues(alpha: 0.4);
    final selectedBg = cs.primary;
    final unselectedFg = cs.onSurface.withValues(alpha: 0.5);
    final selectedFg = cs.onPrimary;

    return Tab(
      height: 34,
      child: AnimatedBuilder(
        animation: _tabController.animation ?? _tabController,
        builder: (context, _) {
          final animValue =
              _tabController.animation?.value ??
              _tabController.index.toDouble();
          final diff = (animValue - index).abs();
          final progress = (1.0 - diff).clamp(0.0, 1.0);

          final bgColor = Color.lerp(unselectedBg, selectedBg, progress)!;
          final fgColor = Color.lerp(unselectedFg, selectedFg, progress)!;

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(icon, size: 14, color: fgColor),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // Header Bar & Search
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  if (_isSearchingDownloads)
                    Expanded(
                      child: TextField(
                        controller: _downloadSearchController,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: _tabController.index == 2
                              ? tr.tSearchVideoDownloads
                              : tr.tSearchAudioDownloads,
                          border: InputBorder.none,
                          suffixIcon: IconButton(
                            icon: AppIcon(AppIcons.close),
                            onPressed: () {
                              setState(() {
                                _isSearchingDownloads = false;
                                _downloadSearchController.clear();
                                _downloadSearchQuery = '';
                              });
                            },
                          ),
                        ),
                      ),
                    )
                  else ...[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Downloads',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: context.appColors.textPrimaryColor,
                            ),
                          ),
                          Consumer<DownloaderProvider>(
                            builder: (context, downloader, _) {
                              return StreamBuilder<Map<String, double>>(
                                stream: VideoDownloadService.instance.allProgressStream,
                                initialData: const {},
                                builder: (context, vSnap) {
                                  final activeCount = downloader.downloads.length +
                                      (vSnap.data ?? {}).length;
                                  final audioCount = downloader.downloaded.length;
                                  final videoCount = _downloadedVideos.length;
                                  return Text(
                                    tr.tActiveSongsVideosOffline('$activeCount', '$audioCount', '$videoCount'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.appColors.textSecondaryColor,
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: AppIcon(AppIcons.search),
                      onPressed: () => setState(() => _isSearchingDownloads = true),
                      tooltip: tr.tSearchDownloads,
                    ),
                    if (_tabController.index == 1)
                      Consumer<DownloaderProvider>(
                        builder: (context, downloader, _) {
                          if (downloader.downloaded.isNotEmpty) {
                            return IconButton(
                              icon: AppIcon(
                                AppIcons.delete,
                                color: theme.appColors.error,
                              ),
                              onPressed: () => _confirmDeleteAllDownloads(
                                context,
                                downloader.downloaded,
                              ),
                              tooltip: tr.tDeleteAllAudioDownloads,
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      )
                    else if (_tabController.index == 2 && _downloadedVideos.isNotEmpty)
                      IconButton(
                        icon: AppIcon(
                          AppIcons.delete,
                          color: theme.appColors.error,
                        ),
                        onPressed: () => _confirmDeleteAllVideos(context),
                        tooltip: tr.tDeleteAllVideoDownloads,
                      ),
                  ],
                ],
              ),
            ),

            // Low Storage Warning
            FutureBuilder<double?>(
              future: Future<double?>.value(null),
              builder: (context, snapshot) {
                final freeSpace = snapshot.data;
                if (freeSpace != null && freeSpace < 500) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: theme.appColors.errorContainer.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.appColors.error.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        AppIcon(AppIcons.warning,
                            color: context.appColors.icons.primary, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr.tLowStorageOnlyMb(freeSpace.toStringAsFixed(0)),
                            style: TextStyle(
                              color: theme.appColors.onErrorContainer,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),

            // Animated 3-Tab Bar (Active, Songs, Videos)
            Consumer<DownloaderProvider>(
              builder: (context, downloader, _) {
                return StreamBuilder<Map<String, double>>(
                  stream: VideoDownloadService.instance.allProgressStream,
                  initialData: const {},
                  builder: (context, videoSnapshot) {
                    final videoActiveCount = (videoSnapshot.data ?? {}).length;
                    final activeTotal = downloader.downloads.length + videoActiveCount;
                    final audioCount = downloader.downloaded.length;
                    final videoCount = _downloadedVideos.length;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: SizedBox(
                        height: 38,
                        child: TabBar(
                          controller: _tabController,
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                          dividerColor: Colors.transparent,
                          indicatorColor: Colors.transparent,
                          indicator: const BoxDecoration(color: Colors.transparent),
                          splashFactory: NoSplash.splashFactory,
                          overlayColor: WidgetStateProperty.all(Colors.transparent),
                          tabs: [
                            _buildTabChip(0, AppIcons.download, tr.tActive9d79('$activeTotal')),
                            _buildTabChip(1, AppIcons.musicNote, tr.tSongs('$audioCount')),
                            _buildTabChip(2, AppIcons.movie, tr.tVideos8bdb('$videoCount')),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),

            // Tab Views
            Expanded(
              child: TabBarView(
                controller: _tabController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  // Tab 0: Active Downloads
                  _buildActiveTab(context),

                  // Tab 1: Audio Downloads
                  _buildAudioTab(context),

                  // Tab 2: Video Downloads
                  _buildVideosTab(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Tab 0: Active Downloads ────────────────────────────────────────────────
  Widget _buildActiveTab(BuildContext context) {
    final theme = Theme.of(context);
    return Consumer<DownloaderProvider>(
      builder: (context, downloader, _) {
        final activeAudioTasks = downloader.downloads;

        return StreamBuilder<Map<String, double>>(
          stream: VideoDownloadService.instance.allProgressStream,
          initialData: const {},
          builder: (context, videoSnapshot) {
            final activeVideoMap = videoSnapshot.data ?? {};
            final activeVideoEntries = activeVideoMap.entries.toList();

            final bool hasActiveTasks =
                activeAudioTasks.isNotEmpty || activeVideoEntries.isNotEmpty;

            if (!hasActiveTasks) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(
                      AppIcons.download,
                      size: 56,
                      color: theme.appColors.onSurface.withValues(alpha: 0.2),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      tr.tNoActiveDownloads,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.appColors.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr.tAnySongsOrVideos,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.appColors.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              );
            }

            return ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                // Audio downloading tasks
                for (final task in activeAudioTasks)
                  DownloadingCardWidget(
                    downloadProgress: task,
                  ),

                // Video downloading tasks
                for (final entry in activeVideoEntries)
                  DownloadingCardWidget.video(
                    videoId: entry.key,
                    videoProgress: entry.value,
                    videoSong: VideoDownloadService.instance.activeSongs[entry.key],
                    onVideoCancel: () {
                      VideoDownloadService.instance.cancelDownload(entry.key);
                    },
                  ),
              ],
            );
          },
        );
      },
    );
  }

  // ── Tab 1: Audio Downloads ────────────────────────────────────────────────
  Widget _buildAudioTab(BuildContext context) {
    final theme = Theme.of(context);
    return Consumer<DownloaderProvider>(
      builder: (context, downloader, _) {
        final downloadedSongs = downloader.downloaded;

        final filteredDownloaded = downloadedSongs.where((song) {
          if (_downloadSearchQuery.isNotEmpty) {
            return song.title.toLowerCase().contains(_downloadSearchQuery) ||
                (song.artist?.toLowerCase().contains(_downloadSearchQuery) ?? false);
          }
          return true;
        }).toList();

        final isEmpty = downloadedSongs.isEmpty;

        if (isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(
                  AppIcons.download,
                  size: 56,
                  color: theme.appColors.onSurface.withValues(alpha: 0.2),
                ),
                const SizedBox(height: 14),
                Text(
                  tr.tNoSongsDownloaded,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.appColors.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr.tDownloadYourFavoriteTracks,
                  style: TextStyle(
                    fontSize: 12,
                    color: context.appColors.textSecondaryColor,
                  ),
                ),
              ],
            ),
          );
        }

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // Header Action Bar for Downloaded Audio
            if (filteredDownloaded.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      // Play All
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () {
                            final pl = MediaPlaylist(
                              mediaItems: downloadedSongs,
                              playlistName: "Downloads",
                            );
                            context
                                .read<PlayerProvider>()
                                .aniplixPlayer
                                .loadPlaylist(pl, idx: 0, doPlay: true);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: theme.appColors.primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(AppIcons.play, size: 14, color: theme.appColors.primary),
                                const SizedBox(width: 4),
                                Text(
                                  tr.tPlayAll,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: theme.appColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Shuffle All
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () {
                            final shuffled = List<MediaItemModel>.from(downloadedSongs)..shuffle();
                            final pl = MediaPlaylist(
                              mediaItems: shuffled,
                              playlistName: "Downloads - Shuffle",
                            );
                            context
                                .read<PlayerProvider>()
                                .aniplixPlayer
                                .loadPlaylist(pl, idx: 0, doPlay: true);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: theme.appColors.onSurface.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(AppIcons.shuffle, size: 14, color: theme.appColors.onSurface),
                                const SizedBox(width: 4),
                                Text(
                                  'Shuffle',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.appColors.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Queue All
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () async {
                            final player = context.read<PlayerProvider>().aniplixPlayer;
                            await player.addQueueItems(
                              filteredDownloaded,
                              queueName: "Downloads",
                              atLast: true,
                            );
                            if (context.mounted) {
                              UnifiedNotification.show(
                                context,
                                message: tr.tAddedToQueue,
                                duration: const Duration(seconds: 1),
                              );
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: theme.appColors.onSurface.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(AppIcons.queue, size: 14, color: theme.appColors.onSurface),
                                const SizedBox(width: 4),
                                Text(
                                  tr.tAddToQueue,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.appColors.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${filteredDownloaded.length} songs',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.appColors.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Downloaded songs list
            if (filteredDownloaded.isNotEmpty)
              SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final song = filteredDownloaded[index];
                  return SongTile(
                    song: song,
                    onTap: () {
                      final pl = MediaPlaylist(
                        mediaItems: downloadedSongs,
                        playlistName: "Downloads",
                      );
                      context
                          .read<PlayerProvider>()
                          .aniplixPlayer
                          .loadPlaylist(
                            pl,
                            idx: downloadedSongs.indexOf(song),
                            doPlay: true,
                          );
                    },
                    onOptionsTap: () {
                      showDefaultOptionsSheet(context, song);
                    },
                  );
                }, childCount: filteredDownloaded.length),
              )
            else if (_downloadSearchQuery.isNotEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    tr.tNoDownloadedSongsMatch(_downloadSearchQuery),
                    style: TextStyle(color: context.appColors.textSecondaryColor),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  // ── Tab 2: Video Downloads ────────────────────────────────────────────────
  Widget _buildVideosTab(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoadingVideos) {
      return const Center(child: CircularProgressIndicator());
    }

    final filteredVideos = _downloadedVideos.where((video) {
      if (_downloadSearchQuery.isNotEmpty) {
        return video.title.toLowerCase().contains(_downloadSearchQuery) ||
            (video.artist?.toLowerCase().contains(_downloadSearchQuery) ?? false);
      }
      return true;
    }).toList();

    if (filteredVideos.isEmpty && _downloadSearchQuery.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              AppIcons.movie,
              size: 56,
              color: theme.appColors.onSurface.withValues(alpha: 0.2),
            ),
            const SizedBox(height: 14),
            Text(
              tr.tNoVideosDownloaded,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: theme.appColors.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tr.tDownloadMusicVideosFrom,
              style: TextStyle(
                fontSize: 12,
                color: context.appColors.textSecondaryColor,
              ),
            ),
          ],
        ),
      );
    }

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // Top action summary bar
        if (filteredVideos.isNotEmpty && _downloadSearchQuery.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${filteredVideos.length} ${filteredVideos.length == 1 ? 'Video' : 'Videos'} Offline',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.appColors.textSecondaryColor,
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _playInCustomVideoPlayer(context, filteredVideos.first),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIcon(
                            AppIcons.play,
                            size: 14,
                            color: context.appColors.primaryAccent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            tr.tPlayAll,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: context.appColors.primaryAccent,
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

        // Downloaded video tiles
        if (filteredVideos.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final video = filteredVideos[index];
                  return _buildVideoCard(context, video);
                },
                childCount: filteredVideos.length,
              ),
            ),
          )
        else if (_downloadSearchQuery.isNotEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Text(
                tr.tNoDownloadedVideosMatch(_downloadSearchQuery),
                style: TextStyle(color: context.appColors.textSecondaryColor),
              ),
            ),
          ),
      ],
    );
  }

  String _getVideoFileSize(MediaItemModel video) {
    final cached = video.extras?['fileSize'] as String? ??
        _videoFileSizes[video.id] ??
        _videoFileSizes[video.id.replaceAll('youtube', '')];
    if (cached != null && cached.isNotEmpty) return cached;

    if (video.extras?['fileSizeBytes'] != null) {
      return _formatBytes(video.extras!['fileSizeBytes'] as int);
    }

    return '';
  }

  Widget _fileSizePill(BuildContext context, String sizeStr) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: context.appColors.primaryAccent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: context.appColors.primaryAccent.withValues(alpha: 0.25),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            AppIcons.downloadDone,
            size: 10,
            color: context.appColors.primaryAccent,
          ),
          const SizedBox(width: 3.5),
          Text(
            sizeStr,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: context.appColors.primaryAccent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFileSizeBadge(BuildContext context, MediaItemModel video) {
    final inMemory = _getVideoFileSize(video);
    if (inMemory.isNotEmpty) {
      return _fileSizePill(context, inMemory);
    }

    return FutureBuilder<File?>(
      future: VideoDownloadService.instance.getLocalVideoFile(video.id),
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data != null) {
          final len = snapshot.data!.lengthSync();
          final formatted = _formatBytes(len);
          _videoFileSizes[video.id] = formatted;
          return _fileSizePill(context, formatted);
        }
        return _fileSizePill(context, 'MP4');
      },
    );
  }

  Widget _buildVideoCard(BuildContext context, MediaItemModel video) {
    final theme = Theme.of(context);
    final artUrl = formatImgURL(video.artUri?.toString() ?? '', ImageQuality.medium);
    final durationText = (video.duration != null && video.duration!.inSeconds > 0)
        ? _formatDuration(video.duration!)
        : 'HD';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: context.appColors.cardBgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: context.appColors.borderColorSubtle.withValues(alpha: 0.6),
          width: 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _playInCustomVideoPlayer(context, video),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 7, 6, 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 16:9 Thumbnail preview with play overlay, duration badge & offline indicator
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 106,
                  height: 62,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      artUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: artUrl,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Container(
                                color: context.appColors.borderColorSubtle.withValues(alpha: 0.3),
                                child: Center(
                                  child: AppIcon(
                                    AppIcons.movie,
                                    size: 22,
                                    color: context.appColors.textSecondaryColor,
                                  ),
                                ),
                              ),
                            )
                          : Container(
                              color: context.appColors.borderColorSubtle.withValues(alpha: 0.3),
                              child: Center(
                                child: AppIcon(
                                  AppIcons.movie,
                                  size: 22,
                                  color: context.appColors.textSecondaryColor,
                                ),
                              ),
                            ),

                      // Subtle gradient overlay for badge readability
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.65),
                            ],
                          ),
                        ),
                      ),

                      // Center Play icon
                      Center(
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 0.8,
                            ),
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),

                      // Bottom-left: OFFLINE Tag
                      Positioned(
                        bottom: 4,
                        left: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 1),
                          decoration: BoxDecoration(
                            color: context.appColors.primaryAccent.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                size: 8,
                                color: Colors.white,
                              ),
                              SizedBox(width: 2),
                              Text(
                                tr.tOffline,
                                style: TextStyle(
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Bottom-right: Duration badge
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            durationText,
                            style: const TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(width: 10),

              // Video Info: Title, Artist, and Badges (Size + Format)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        height: 1.2,
                        color: context.appColors.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      video.artist ?? tr.tYoutubeMusic,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: context.appColors.textSecondaryColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Badges row: File Size badge & Format badge
                    Row(
                      children: [
                        // File size badge
                        _buildFileSizeBadge(context, video),
                        const SizedBox(width: 6),
                        // Format badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: context.appColors.borderColorSubtle.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            tr.tMp4720p,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: context.appColors.textSecondaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Actions Menu - Placed at TOP RIGHT
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: RotatedBox(
                  quarterTurns: 1,
                  child: AppIcon(
                    AppIcons.moreVert,
                    size: 19,
                    color: context.appColors.textSecondaryColor,
                  ),
                ),
                color: context.appColors.sheetBgColor,
                onSelected: (val) {
                  if (val == 'play') {
                    _playInCustomVideoPlayer(context, video);
                  } else if (val == 'ringtone') {
                    showRingtoneTrimmerSheet(context, video);
                  } else if (val == 'delete') {
                    _confirmDeleteVideo(context, video);
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'play',
                    child: Row(
                      children: [
                        AppIcon(
                          AppIcons.play,
                          size: 18,
                          color: context.appColors.primaryAccent,
                        ),
                        const SizedBox(width: 8),
                        Text(tr.tPlayInCustomPlayer),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'ringtone',
                    child: Row(
                      children: [
                        AppIcon(AppIcons.notification, size: 18),
                        const SizedBox(width: 8),
                        Text(tr.tSetAsRingtone),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        AppIcon(
                          AppIcons.delete,
                          size: 18,
                          color: theme.appColors.error,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          tr.tDeleteVideo,
                          style: TextStyle(color: theme.appColors.error),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
