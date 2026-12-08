import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/db_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/repositories/mixed_api.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';
class SmartReplaceSheet extends StatefulWidget {
  final MediaItemModel track;

  const SmartReplaceSheet({super.key, required this.track});

  @override
  State<SmartReplaceSheet> createState() => _SmartReplaceSheetState();
}

class _SmartReplaceSheetState extends State<SmartReplaceSheet> {
  bool _isLoading = true;
  List<MediaItemModel> _candidates = [];
  MediaItemModel? _selectedCandidate;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchCandidates();
  }

  Future<void> _fetchCandidates() async {
    try {
      final query = "${widget.track.title} ${widget.track.artist ?? ''}";
      final list = await MixedAPI().getYtTrackCandidates(query);
      if (mounted) {
        setState(() {
          _candidates = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _applyReplacement() async {
    if (_selectedCandidate == null) return;

    final dbProvider = context.read<DBProvider>();
    final playerProvider = context.read<PlayerProvider>();

    try {
      // 1. Update Isar Database
      await dbProvider.updateTrackMediaId(
        widget.track.id,
        _selectedCandidate!.id,
        newArtUrl: _selectedCandidate!.artUri?.toString(),
      );

      // 2. Update active playing queue if present
      if (playerProvider.hasPlayer) {
        await playerProvider.aniplixPlayer.replaceTrackInQueue(
          widget.track.id,
          _selectedCandidate!,
        );
      }

      if (mounted) {
        Navigator.pop(context);
        UnifiedNotification.show(
          context,
          message: tr.tSuccessfullyReplaced(widget.track.title),
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      if (mounted) {
        UnifiedNotification.show(
          context,
          message: tr.tErrorReplacingTrack('$e'),
          duration: const Duration(seconds: 4),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.appColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.appColors.onSurface.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: theme.appColors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: AppIcon(
                    AppIcons.sync,
                    color: theme.appColors.onPrimaryContainer,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr.tSmartReplace,
                        style: AppTypography.outfit(
                          color: theme.appColors.onSurface,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        tr.tOriginal3b0e(widget.track.title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.appColors.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: AppIcon(AppIcons.close),
                  tooltip: tr.tClose,
                ),
              ],
            ),
            SizedBox(height: 20),
            const Divider(height: 1),
            SizedBox(height: 16),
            if (_isLoading)
              SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              SizedBox(
                height: 200,
                child: Center(
                  child: Text(
                    'Error: $_errorMessage',
                    style: TextStyle(color: context.appTextColor),
                  ),
                ),
              )
            else if (_candidates.isEmpty)
              SizedBox(
                height: 200,
                child: Center(
                  child: Text(tr.tNoAlternateCandidatesFound),
                ),
              )
            else
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _candidates.length,
                      itemBuilder: (context, index) {
                        final candidate = _candidates[index];

                        return RadioListTile<MediaItemModel>(
                          value: candidate,
                          // ignore: deprecated_member_use
                          groupValue: _selectedCandidate,
                          activeColor: theme.appColors.primary,
                          contentPadding: EdgeInsets.zero,
                          title: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: SizedBox(
                                  width: 40,
                                  height: 40,
                                  child: CachedNetworkImage(
                                    imageUrl: formatImgURL(
                                      candidate.artUri.toString(),
                                      ImageQuality.low,
                                    ),
                                    fit: BoxFit.cover,
                                    errorWidget: (_, _, _) =>
                                        AppIcon(AppIcons.musicNote),
                                  ),
                                ),
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      candidate.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      candidate.artist ?? tr.tUnknownChannel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: theme.appColors.onSurface
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          // ignore: deprecated_member_use
                          onChanged: (val) {
                            setState(() {
                              _selectedCandidate = val;
                            });
                          },
                        );
                      },
                    ),
                    SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(tr.tCancelea47),
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _selectedCandidate == null
                                ? null
                                : _applyReplacement,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.appColors.primary,
                              foregroundColor: theme.appColors.onPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(tr.tApply),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
