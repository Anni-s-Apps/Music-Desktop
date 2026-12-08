import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/downloader_provider.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class DownloadButtonWidget extends StatelessWidget {
  final MediaItemModel song;
  final double size;
  final Color? color;
  final bool showLabel;

  const DownloadButtonWidget({
    super.key,
    required this.song,
    this.size = 28.0,
    this.color,
    this.showLabel = false,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = color ?? context.appColors.primaryAccent;

    return Consumer<DownloaderProvider>(
      builder: (context, downloader, _) {
        final isDownloading = downloader.downloads.any((p) => p.task.song.id == song.id);
        final isDownloaded = downloader.downloaded.any((s) => s.id == song.id);

        if (isDownloading) {
          final activeDownload = downloader.downloads.firstWhere(
            (p) => p.task.song.id == song.id,
          );
          final status = activeDownload.status;
          final pct = (status.progress * 100).toInt();
          return Padding(
            padding: showLabel ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8) : const EdgeInsets.all(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: size,
                      height: size,
                      child: CircularProgressIndicator(
                        value: status.progress,
                        strokeWidth: 2.5,
                        backgroundColor: activeColor.withValues(alpha: 0.2),
                        valueColor: AlwaysStoppedAnimation<Color>(activeColor),
                      ),
                    ),
                    Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: size * 0.3,
                        fontWeight: FontWeight.bold,
                        color: activeColor,
                      ),
                    ),
                  ],
                ),
                if (showLabel) ...[
                  SizedBox(width: 8),
                  Text(
                    tr.tDownloading677e('$pct'),
                    style: TextStyle(color: context.appTextColor, fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ],
              ],
            ),
          );
        }

        if (isDownloaded) {
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () {
              UnifiedNotification.show(
                context,
                message: tr.tSongIsAlreadyDownloaded,
                duration: const Duration(seconds: 4),
              );
            },
            child: Padding(
              padding: showLabel ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8) : const EdgeInsets.all(8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    AppIcons.checkCircle,
                    size: size,
                    color: color ?? context.appColors.textSecondaryColor,
                  ),
                  if (showLabel) ...[
                    SizedBox(width: 8),
                    Text(
                      tr.tDownloaded,
                      style: TextStyle(color: context.appTextColor, fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                  ],
                ],
              ),
            ),
            ),
          );
        }

        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () {
            downloader.downloadSong(
              song,
              onMessage: (msg) {
                UnifiedNotification.show(
                  context,
                  message: msg,
                  duration: const Duration(seconds: 4),
                );
              },
            );
          },
          child: Padding(
            padding: showLabel ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8) : const EdgeInsets.all(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(
                  AppIcons.download,
                  size: size,
                  color: activeColor,
                ),
                if (showLabel) ...[
                  SizedBox(width: 8),
                  Text(
                    tr.tDownload,
                    style: TextStyle(color: context.appTextColor, fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ],
              ],
            ),
          ),
          ),
        );
      },
    );
  }
}
