import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/services/ringtone_service.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
void showRingtoneTrimmerSheet(BuildContext context, MediaItemModel song) {
  showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (_) => RingtoneTrimmerSheet(song: song),
  );
}

class RingtoneTrimmerSheet extends StatefulWidget {
  final MediaItemModel song;

  const RingtoneTrimmerSheet({super.key, required this.song});

  @override
  State<RingtoneTrimmerSheet> createState() => _RingtoneTrimmerSheetState();
}

class _RingtoneTrimmerSheetState extends State<RingtoneTrimmerSheet> {
  final AudioPlayer _previewPlayer = AudioPlayer();

  File? _sourceFile;
  bool _isPreparing = true;
  String _prepareStatus = "Preparing audio...";
  double _prepareProgress = 0.05;

  bool _isProcessing = false;
  String? _processStatus;

  double _totalDurationMs = 180000.0; // 3 min fallback
  double _startMs = 0.0;
  double _endMs = 30000.0; // 30 sec default

  bool _isPlaying = false;
  StreamSubscription? _posSub;
  StreamSubscription? _playerStateSub;

  RingtoneTargetType _selectedTarget = RingtoneTargetType.ringtone;

  @override
  void initState() {
    super.initState();
    _initAudio();
  }

  Future<void> _initAudio() async {
    final dur = widget.song.duration;
    if (dur != null && dur.inMilliseconds > 1000) {
      _totalDurationMs = dur.inMilliseconds.toDouble();
      _endMs = _totalDurationMs > 30000 ? 30000.0 : _totalDurationMs;
    }

    final file = await RingtoneService.instance.prepareAudioFile(
      widget.song,
      onProgress: (p, status) {
        if (mounted) {
          setState(() {
            _prepareProgress = p;
            _prepareStatus = status;
          });
        }
      },
    );

    if (file != null && mounted) {
      _sourceFile = file;
      try {
        await _previewPlayer.setFilePath(file.path);
        final realDur = _previewPlayer.duration;
        if (realDur != null && realDur.inMilliseconds > 1000) {
          _totalDurationMs = realDur.inMilliseconds.toDouble();
          if (_endMs > _totalDurationMs) {
            _endMs = _totalDurationMs;
          }
        }

        _posSub = _previewPlayer.positionStream.listen((pos) {
          if (_isPlaying && pos.inMilliseconds >= _endMs.toInt()) {
            _previewPlayer.pause();
            if (mounted) setState(() => _isPlaying = false);
          }
        });

        _playerStateSub = _previewPlayer.playerStateStream.listen((state) {
          if (mounted) {
            setState(() => _isPlaying = state.playing);
          }
        });
      } catch (e) {
        debugPrint("Error loading preview player: $e");
      }

      setState(() => _isPreparing = false);
    } else if (mounted) {
      setState(() {
        _isPreparing = false;
        _prepareStatus = "Failed to load audio stream";
      });
    }
  }

  void _togglePreview() async {
    if (_isPlaying) {
      await _previewPlayer.pause();
    } else {
      await _previewPlayer.seek(Duration(milliseconds: _startMs.toInt()));
      await _previewPlayer.play();
    }
  }

  String _formatTime(double ms) {
    final totalSeconds = (ms / 1000).toInt();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Future<void> _applyRingtone() async {
    if (_sourceFile == null) return;

    // 1. Check WRITE_SETTINGS permission
    final canWrite = await RingtoneService.instance.canWriteSettings();
    if (!canWrite && mounted) {
      _showPermissionDialog();
      return;
    }

    setState(() {
      _isProcessing = true;
      _processStatus = "Trimming audio...";
    });

    await _previewPlayer.pause();

    // 2. Perform native high-speed trimming and set ringtone
    final result = await RingtoneService.instance.trimAndSetRingtone(
      inputPath: _sourceFile!.path,
      startMs: _startMs.toInt(),
      endMs: _endMs.toInt(),
      title: widget.song.title,
      artist: widget.song.artist ?? '',
      type: _selectedTarget,
    );

    if (mounted) {
      setState(() => _isProcessing = false);

      final success = result['success'] == true;
      if (success) {
        final targetName = _selectedTarget == RingtoneTargetType.ringtone
            ? tr.tPhoneRingtone
            : (_selectedTarget == RingtoneTargetType.notification
                ? tr.tNotificationSound
                : "Alarm Sound");

        Navigator.pop(context);
        UnifiedNotification.show(
          context,
          message: tr.tSetAs(widget.song.title, targetName),
          duration: const Duration(seconds: 3),
        );
      } else {
        UnifiedNotification.show(
          context,
          message: tr.tFailedToSetRingtone('${result['error'] ?? 'Unknown error'}'),
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (dlgContext) => AlertDialog(
        backgroundColor: context.appColors.cardBgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: context.appColors.borderColorSubtle, width: 1),
        ),
        title: Row(
          children: [
            AppIcon(AppIcons.settings, color: context.appColors.primaryAccent, size: 24),
            const SizedBox(width: 8),
            Text(
              tr.tPermissionRequired,
              style: TextStyle(
                color: context.appColors.textPrimaryColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          tr.tAndroidRequiresModifySystem,
          style: TextStyle(
            color: context.appColors.textSecondaryColor,
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgContext),
            child: Text(
              tr.tCancelea47,
              style: TextStyle(color: context.appColors.textTertiaryColor),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.appColors.primaryAccent,
              foregroundColor: context.appColors.onPrimaryAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(dlgContext);
              await RingtoneService.instance.requestWriteSettings();
            },
            child: Text(tr.tOpenSettings, style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _playerStateSub?.cancel();
    _previewPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final selectedDuration = (_endMs - _startMs);
    final isTooLong = selectedDuration > 40000;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            color: colors.sheetBgColor.withValues(alpha: 0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: colors.borderColorSubtle, width: 1),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: MediaQuery.of(context).padding.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Drag Handle
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.borderColorStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2. Header: Thumbnail + Song Details + Close Button
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: widget.song.artUri != null
                          ? CachedNetworkImage(
                              imageUrl: widget.song.artUri.toString(),
                              fit: BoxFit.cover,
                            )
                          : Container(
                              color: colors.cardBgColor,
                              child: AppIcon(
                                AppIcons.musicNote,
                                color: colors.iconSecondaryColor,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimaryColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.song.artist ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textSecondaryColor,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: AppIcon(
                      AppIcons.close,
                      color: colors.iconSecondaryColor,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // 3. Audio Prep State / Trimmer Area
              if (_isPreparing) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      CircularProgressIndicator(
                        value: _prepareProgress > 0 ? _prepareProgress : null,
                        color: colors.primaryAccent,
                        strokeWidth: 3,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _prepareStatus,
                        style: TextStyle(
                          color: colors.textSecondaryColor,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (_sourceFile == null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      _prepareStatus,
                      style: TextStyle(color: colors.statusError),
                    ),
                  ),
                ),
              ] else ...[
                // 4. Live Preview Play/Pause button
                Center(
                  child: InkWell(
                    onTap: _togglePreview,
                    borderRadius: BorderRadius.circular(32),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(
                        color: colors.primaryAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(
                          color: colors.primaryAccent.withValues(alpha: 0.4),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIcon(
                            _isPlaying ? AppIcons.pause : AppIcons.play,
                            color: colors.primaryAccent,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isPlaying ? tr.tPausePreview : tr.tPlaySelectionPreview,
                            style: TextStyle(
                              color: colors.primaryAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 5. Timestamps Row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: colors.cardBgColor,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.borderColorSubtle, width: 0.8),
                        ),
                        child: Text(
                          tr.tStarte14c(_formatTime(_startMs)),
                          style: TextStyle(
                            color: colors.textSecondaryColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: isTooLong
                              ? colors.statusWarning.withValues(alpha: 0.15)
                              : colors.cardBgColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isTooLong ? colors.statusWarning : colors.borderColorSubtle,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          tr.tLength(_formatTime(selectedDuration)),
                          style: TextStyle(
                            color: isTooLong ? colors.statusWarning : colors.textPrimaryColor,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: colors.cardBgColor,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.borderColorSubtle, width: 0.8),
                        ),
                        child: Text(
                          tr.tEndf12d(_formatTime(_endMs)),
                          style: TextStyle(
                            color: colors.textSecondaryColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 6. Dual-Thumb RangeSlider
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    activeTrackColor: colors.primaryAccent,
                    inactiveTrackColor: colors.borderColorSubtle,
                    rangeThumbShape: const RoundRangeSliderThumbShape(
                      enabledThumbRadius: 8,
                      elevation: 4,
                    ),
                    thumbColor: colors.primaryAccent,
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                  ),
                  child: RangeSlider(
                    values: RangeValues(_startMs, _endMs),
                    min: 0.0,
                    max: _totalDurationMs,
                    onChanged: (newRange) {
                      if (_isPlaying) {
                        _previewPlayer.pause();
                        setState(() => _isPlaying = false);
                      }
                      setState(() {
                        _startMs = newRange.start;
                        _endMs = newRange.end;
                      });
                    },
                  ),
                ),

                if (isTooLong)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Center(
                      child: Text(
                        tr.tTipRingtonesUnder30s,
                        style: TextStyle(
                          color: colors.statusWarning,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),

                // 7. Ringtone Target Selector (Phone / Notification / Alarm)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildTypeChip(
                      type: RingtoneTargetType.ringtone,
                      label: tr.tPhone,
                      icon: AppIcons.smartphone,
                    ),
                    const SizedBox(width: 8),
                    _buildTypeChip(
                      type: RingtoneTargetType.notification,
                      label: tr.tNotification,
                      icon: AppIcons.notification,
                    ),
                    const SizedBox(width: 8),
                    _buildTypeChip(
                      type: RingtoneTargetType.alarm,
                      label: tr.tAlarm,
                      icon: AppIcons.clock,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 8. Action Button
                ElevatedButton(
                  onPressed: _isProcessing ? null : _applyRingtone,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primaryAccent,
                    foregroundColor: colors.onPrimaryAccent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: _isProcessing
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.onPrimaryAccent,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              _processStatus ?? tr.tSettingRingtone,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: colors.onPrimaryAccent,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          tr.tSetAsRingtone,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: colors.onPrimaryAccent,
                          ),
                        ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeChip({
    required RingtoneTargetType type,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _selectedTarget == type;
    final colors = context.appColors;

    return InkWell(
      onTap: () => setState(() => _selectedTarget = type),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.primaryAccent.withValues(alpha: 0.2)
              : colors.cardBgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? colors.primaryAccent : colors.borderColorSubtle,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              icon,
              size: 14,
              color: isSelected ? colors.primaryAccent : colors.textSecondaryColor,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? colors.primaryAccent : colors.textSecondaryColor,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
