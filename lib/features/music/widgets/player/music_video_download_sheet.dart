import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/services/video_download_service.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class MusicVideoDownloadSheet extends StatefulWidget {
  final String songId;
  final String title;
  final String artist;
  final String? coverUrl;
  final MediaItemModel? song;
  final VoidCallback? onDownloadStarted;

  const MusicVideoDownloadSheet({
    super.key,
    required this.songId,
    required this.title,
    this.artist = 'YouTube Music',
    this.coverUrl,
    this.song,
    this.onDownloadStarted,
  });

  static Future<void> show(
    BuildContext context, {
    required String songId,
    required String title,
    String artist = 'YouTube Music',
    String? coverUrl,
    MediaItemModel? song,
    VoidCallback? onDownloadStarted,
  }) {
    return showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => MusicVideoDownloadSheet(
        songId: songId,
        title: title,
        artist: artist,
        coverUrl: coverUrl,
        song: song,
        onDownloadStarted: onDownloadStarted,
      ),
    );
  }

  @override
  State<MusicVideoDownloadSheet> createState() =>
      _MusicVideoDownloadSheetState();
}

class _MusicVideoDownloadSheetState extends State<MusicVideoDownloadSheet> {
  bool _isCheckingStatus = true;
  bool _isAlreadyDownloaded = false;

  final List<Map<String, String?>> _qualityOptions = [
    {
      'quality': '1080p',
      'title': tr.t1080pFullHd,
      'badge': 'FULL HD',
      'desc': tr.tHighestQualityBestVisual,
    },
    {
      'quality': '720p',
      'title': tr.t720pHd,
      'badge': 'RECOMMENDED',
      'desc': tr.tHighDefinitionBalancedSpeed,
    },
    {
      'quality': '480p',
      'title': tr.t480pStandard,
      'badge': null,
      'desc': tr.tStandardQualitySmoothPlayba,
    },
    {
      'quality': '360p',
      'title': tr.t360pDataSaver,
      'badge': null,
      'desc': tr.tSmallestFileSizeQuick,
    },
  ];

  @override
  void initState() {
    super.initState();
    _checkInitialStatus();
  }

  Future<void> _checkInitialStatus() async {
    final downloaded = await VideoDownloadService.instance.isVideoDownloaded(
      widget.songId,
    );
    if (mounted) {
      setState(() {
        _isAlreadyDownloaded = downloaded;
        _isCheckingStatus = false;
      });
    }
  }

  void _onSelectQuality(String quality) async {
    Navigator.pop(context);
    HapticFeedback.selectionClick();

    UnifiedNotification.show(
      context,
      message: tr.tStartingDownloadIn(quality),
      icon: AppIcons.download,
      duration: const Duration(seconds: 2),
    );

    widget.onDownloadStarted?.call();

    final model =
        widget.song ??
        MediaItemModel(
          id: widget.songId,
          title: widget.title,
          artist: widget.artist,
          artUri:
              (widget.coverUrl != null && widget.coverUrl!.isNotEmpty)
                  ? Uri.tryParse(widget.coverUrl!)
                  : null,
        );

    final success = await VideoDownloadService.instance.downloadVideo(
      model,
      quality: quality,
    );

    if (mounted) {
      UnifiedNotification.show(
        context,
        message:
            success
                ? tr.tVideoSavedToDownloads(quality)
                : tr.tVideoDownloadFailed,
        icon: success ? AppIcons.checkCircle : AppIcons.error,
        duration: const Duration(seconds: 3),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.pageBgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: colors.borders.subtle, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 4),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header row with Icon badge, Title, Subtitle, and Close button
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: AppIcon(
                        AppIcons.download,
                        color: colors.primary,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr.tDownloadVideoQuality,
                          style: AppTypography.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.outfit(
                            fontSize: 12,
                            color: colors.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: AppIcon(
                      AppIcons.close,
                      color: colors.onSurfaceVariant,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: colors.borders.subtle),

            // Active downloading stream indicator
            StreamBuilder<Map<String, double>>(
              stream: VideoDownloadService.instance.allProgressStream,
              builder: (context, snapshot) {
                final isDownloading = VideoDownloadService.instance
                    .isDownloading(widget.songId);
                final progress = VideoDownloadService.instance.getProgress(
                  widget.songId,
                );

                if (isDownloading) {
                  return Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            progress != null && progress > 0
                                ? tr.tDownloadingVideo('${(progress * 100).toInt()}')
                                : tr.tDownloadingVideoInProgress,
                            style: AppTypography.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                if (!_isCheckingStatus && _isAlreadyDownloaded) {
                  return Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.statusSuccess.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colors.statusSuccess.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        AppIcon(
                          AppIcons.checkCircle,
                          size: 18,
                          color: colors.statusSuccess,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr.tVideoIsAlreadyDownloaded,
                            style: AppTypography.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return const SizedBox(height: 6);
              },
            ),

            const SizedBox(height: 6),

            // Quality Cards
            ..._qualityOptions.asMap().entries.map((entry) {
              final index = entry.key;
              final opt = entry.value;
              final q = opt['quality']!;
              final qTitle = opt['title']!;
              final badge = opt['badge'];
              final desc = opt['desc']!;
              final isHighlighted = q == '1080p' || q == '720p';

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _onSelectQuality(q),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            // Quality badge (identical standard to MovieDownloadSheet)
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color:
                                    isHighlighted
                                        ? colors.primary.withValues(alpha: 0.12)
                                        : colors.surfaceContainerHighest
                                            .withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      isHighlighted
                                          ? colors.primary.withValues(
                                            alpha: 0.35,
                                          )
                                          : colors.borders.subtle,
                                  width: 0.8,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                q,
                                style: AppTypography.outfit(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  color:
                                      isHighlighted
                                          ? colors.primary
                                          : colors.onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),

                            // Labels: Quality title + badge + description
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        qTitle,
                                        style: AppTypography.outfit(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          color: colors.onSurface,
                                        ),
                                      ),
                                      if (badge != null) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colors.primary.withValues(
                                              alpha: 0.15,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            badge,
                                            style: AppTypography.outfit(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              color: colors.primary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    desc,
                                    style: AppTypography.outfit(
                                      fontSize: 12,
                                      color: colors.onSurface.withValues(
                                        alpha: 0.55,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Trailing download icon button
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.08),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: AppIcon(
                                  AppIcons.download,
                                  size: 18,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (index < _qualityOptions.length - 1)
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: colors.borders.subtle.withValues(alpha: 0.4),
                    ),
                ],
              );
            }),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
