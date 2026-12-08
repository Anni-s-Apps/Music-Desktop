import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart'
    hide DownloadProgress;
import 'package:provider/provider.dart';

import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/downloader_provider.dart';
import 'package:desktop_music_player/features/music/utils/dload.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/services/video_download_service.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class DownloadingCardWidget extends StatelessWidget {
  final DownloadProgress? downloadProgress;
  // Video-specific fields if used for a video task
  final String? videoId;
  final double? videoProgress;
  final MediaItemModel? videoSong;
  final VoidCallback? onVideoCancel;

  const DownloadingCardWidget({
    super.key,
    required this.downloadProgress,
  })  : videoId = null,
        videoProgress = null,
        videoSong = null,
        onVideoCancel = null;

  const DownloadingCardWidget.video({
    super.key,
    required this.videoId,
    required this.videoProgress,
    this.videoSong,
    required this.onVideoCancel,
  })  : downloadProgress = null;

  bool get isVideo => videoId != null;

  bool get _isActive {
    if (isVideo) {
      return !VideoDownloadService.instance.isPaused(videoId!);
    }
    final s = downloadProgress!.status.state;
    return s == DownloadState.queued ||
        s == DownloadState.resolving ||
        s == DownloadState.fetchingMetadata ||
        s == DownloadState.downloading ||
        s == DownloadState.retrying;
  }

  bool get _isPaused {
    if (isVideo) {
      return VideoDownloadService.instance.isPaused(videoId!);
    }
    return downloadProgress!.status.state == DownloadState.paused;
  }

  @override
  Widget build(BuildContext context) {
    final DownloaderProvider downloader = context.read<DownloaderProvider>();

    String title;
    String subtitle;
    String? coverUrl;
    double progress;
    bool isPaused = _isPaused;
    bool isActive = _isActive;
    VoidCallback? onPause;
    VoidCallback? onResume;
    VoidCallback onCancel;

    if (isVideo) {
      title = videoSong?.title ?? tr.tMusicVideo1b76('$videoId');
      subtitle = videoSong?.artist ?? tr.tYoutubeMusicVideo;
      coverUrl = videoSong?.artUri?.toString();
      progress = videoProgress ?? 0.0;
      onPause = () => VideoDownloadService.instance.pauseDownload(videoId!);
      onResume = () => VideoDownloadService.instance.resumeDownload(videoId!);
      onCancel = onVideoCancel ?? () {};
    } else {
      final task = downloadProgress!.task;
      final song = task.song;
      final status = downloadProgress!.status;
      title = song.title;
      subtitle = song.artist ?? "Unknown Artist";
      coverUrl = song.artUri?.toString();
      progress = status.progress;
      onPause = () => downloader.pauseDownload(task);
      onResume = () => downloader.resumeDownload(task);
      onCancel = () => downloader.cancelDownload(task);
    }

    final formattedCover = (coverUrl != null && coverUrl.isNotEmpty)
        ? formatImgURL(coverUrl, ImageQuality.low)
        : null;

    final pct = (progress * 100).clamp(0, 100).toInt();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Container(
        constraints: const BoxConstraints(minHeight: 74),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? context.appColors.surfaces.surface2
              : context.appColors.surfaces.glass.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isPaused
                ? Colors.orange.withValues(alpha: 0.4)
                : context.appColors.borders.subtle.withValues(alpha: 0.6),
            width: 1.0,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            children: [
              // ── Background Progress Overlay (Faded mask clearing up left-to-right, matching DownloadTaskCard) ────
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FractionallySizedBox(
                    widthFactor: (1.0 - progress).clamp(0.0, 1.0),
                    heightFactor: 1.0,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.18),
                    ),
                  ),
                ),
              ),
              // Subtle tint fill on active progress
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: progress.clamp(0.0, 1.0),
                    heightFactor: 1.0,
                    child: Container(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? (isPaused ? Colors.orange : Colors.white)
                              .withValues(alpha: 0.14)
                          : (isPaused ? Colors.orange : context.appColors.primary)
                              .withValues(alpha: 0.08),
                    ),
                  ),
                ),
              ),

              // ── Foreground Content ──────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    // Cover Art / Thumbnail
                    SizedBox(
                      width: 48,
                      height: 58,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: formattedCover != null && formattedCover.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: formattedCover,
                                width: 48,
                                height: 58,
                                fit: BoxFit.cover,
                                placeholder: (_, _) => Container(
                                  color: context.appColors.surfaces.surface3,
                                  child: AppIcon(
                                    isVideo ? AppIcons.movie : AppIcons.musicNote,
                                    size: 20,
                                    color: context.appColors.onSurfaceVariant,
                                  ),
                                ),
                                errorWidget: (_, _, _) => Container(
                                  color: context.appColors.surfaces.surface3,
                                  child: AppIcon(
                                    isVideo ? AppIcons.movie : AppIcons.musicNote,
                                    size: 20,
                                    color: context.appColors.onSurfaceVariant,
                                  ),
                                ),
                              )
                            : Container(
                                color: context.appColors.surfaces.surface3,
                                child: AppIcon(
                                  isVideo ? AppIcons.movie : AppIcons.musicNote,
                                  size: 20,
                                  color: context.appColors.onSurfaceVariant,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(width: 10),

                    // Vertical Divider
                    Container(
                      width: 1,
                      height: 44,
                      color: context.appColors.borders.subtle.withValues(alpha: 0.6),
                    ),

                    const SizedBox(width: 10),

                    // Title, Subtitle, Status & Stats
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Title
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                              color: context.appColors.text.primary,
                            ),
                          ),
                          const SizedBox(height: 2),

                          // Subtitle (Artist or status message)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: context.appColors.text.secondary,
                            ),
                          ),
                          const SizedBox(height: 4),

                          // Status row with pill chip + type badge & Action buttons at right bottom
                          Row(
                            children: [
                              _buildStatusChip(context, pct),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isVideo ? tr.tVideo1a2b('$pct') : tr.tAudioc554('$pct'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: context.appColors.text.secondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              // Action Buttons (Right Bottom)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isActive || isPaused) ...[
                                    _buildActionButton(
                                      context: context,
                                      icon: isPaused ? AppIcons.play : AppIcons.pause,
                                      iconColor: isPaused
                                          ? Colors.orange
                                          : context.appColors.primary,
                                      backgroundColor:
                                          context.appColors.surfaces.surface2,
                                      tooltip: isPaused ? tr.tResume : 'Pause',
                                      onTap: () {
                                        if (isPaused) {
                                          onResume?.call();
                                        } else {
                                          onPause?.call();
                                        }
                                      },
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  _buildActionButton(
                                    context: context,
                                    icon: AppIcons.close,
                                    iconColor: context.appColors.error,
                                    backgroundColor:
                                        context.appColors.error.withValues(alpha: 0.12),
                                    tooltip: tr.tCancelea47,
                                    onTap: onCancel,
                                  ),
                                ],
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
        ),
      ),
    );
  }

  Widget _buildStatusChip(BuildContext context, int pct) {
    Color color;
    IconData icon;
    String label;

    if (isVideo) {
      if (_isPaused) {
        color = Colors.orange;
        icon = AppIcons.pauseCircle;
        label = 'Paused';
      } else {
        color = context.appColors.status.info;
        icon = AppIcons.download;
        label = 'Downloading';
      }
    } else {
      final state = downloadProgress!.status.state;
      switch (state) {
        case DownloadState.queued:
          color = context.appColors.status.warning;
          icon = AppIcons.clock;
          label = 'Queued';
          break;
        case DownloadState.resolving:
          color = context.appColors.status.info;
          icon = AppIcons.speed;
          label = 'Resolving';
          break;
        case DownloadState.fetchingMetadata:
          color = context.appColors.status.info;
          icon = AppIcons.musicNote;
          label = 'Metadata';
          break;
        case DownloadState.downloading:
          color = context.appColors.status.info;
          icon = AppIcons.download;
          label = 'Downloading';
          break;
        case DownloadState.completed:
          color = context.appColors.status.success;
          icon = AppIcons.checkCircle;
          label = 'Completed';
          break;
        case DownloadState.failed:
          color = context.appColors.status.warning;
          icon = AppIcons.error;
          label = 'Failed';
          break;
        case DownloadState.retrying:
          color = context.appColors.status.warning;
          icon = AppIcons.refresh;
          label = 'Retrying';
          break;
        case DownloadState.cancelled:
          color = context.appColors.onSurfaceVariant;
          icon = AppIcons.close;
          label = 'Cancelled';
          break;
        case DownloadState.paused:
          color = Colors.orange;
          icon = AppIcons.pauseCircle;
          label = 'Paused';
          break;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 10, color: color),
          const SizedBox(width: 3.5),
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required Color backgroundColor,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 28,
            height: 28,
            child: Center(
              child: AppIcon(
                icon,
                size: 13.5,
                color: iconColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
