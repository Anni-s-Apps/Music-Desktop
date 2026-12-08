import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';

/// Optional adapter allowing standalone audio players (e.g. AudiobookPlayerPage)
/// to reuse Music's exact [SleepTimerSheet] UI without depending on [PlayerProvider].
class SleepTimerDelegate {
  final ValueListenable<Duration?> remainingListenable;
  final ValueListenable<bool>? sleepAtEndListenable;
  final ValueChanged<Duration> onStart;
  final VoidCallback onCancel;
  final VoidCallback? onToggleSleepAtEnd;
  final String? sleepAtEndLabel;
  final String? sleepAtEndActiveLabel;

  const SleepTimerDelegate({
    required this.remainingListenable,
    this.sleepAtEndListenable,
    required this.onStart,
    required this.onCancel,
    this.onToggleSleepAtEnd,
    this.sleepAtEndLabel,
    this.sleepAtEndActiveLabel,
  });
}

class SleepTimerSheet extends StatefulWidget {
  final SleepTimerDelegate? delegate;

  const SleepTimerSheet({super.key, this.delegate});

  @override
  State<SleepTimerSheet> createState() => _SleepTimerSheetState();
}

class _SleepTimerSheetState extends State<SleepTimerSheet> {
  Duration _selectedDuration = const Duration(minutes: 30);
  
  late FixedExtentScrollController _hourController;
  late FixedExtentScrollController _minuteController;
  late FixedExtentScrollController _secondController;

  bool _isDragging = false;
  Duration? _lastRemaining;

  @override
  void initState() {
    super.initState();
    _hourController = FixedExtentScrollController(initialItem: _selectedDuration.inHours);
    _minuteController = FixedExtentScrollController(initialItem: _selectedDuration.inMinutes.remainder(60));
    _secondController = FixedExtentScrollController(initialItem: _selectedDuration.inSeconds.remainder(60));
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    _secondController.dispose();
    super.dispose();
  }

  void _updateControllersToDuration(Duration duration) {
    if (_hourController.hasClients) {
      _hourController.jumpToItem(duration.inHours);
    }
    if (_minuteController.hasClients) {
      _minuteController.jumpToItem(duration.inMinutes.remainder(60));
    }
    if (_secondController.hasClients) {
      _secondController.jumpToItem(duration.inSeconds.remainder(60));
    }
  }

  void _onWheelChanged() {
    if (_hourController.hasClients && _minuteController.hasClients && _secondController.hasClients) {
      final hours = _hourController.selectedItem;
      final minutes = _minuteController.selectedItem;
      final seconds = _secondController.selectedItem;
      
      final newDuration = Duration(hours: hours, minutes: minutes, seconds: seconds);
      if (newDuration != _selectedDuration) {
        setState(() {
          _selectedDuration = newDuration;
        });
      }
    }
  }

  Widget _buildPresetButton(BuildContext context, String label, Duration duration) {
    final theme = Theme.of(context);
    final isSelected = _selectedDuration == duration;

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0),
        child: InkWell(
          onTap: () {
            setState(() {
              _selectedDuration = duration;
            });
            _updateControllersToDuration(duration);
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: isSelected
                  ? theme.appColors.primary
                  : theme.appColors.onSurface.withValues(alpha: 0.05),
              border: Border.all(
                color: isSelected
                    ? theme.appColors.primary
                    : theme.appColors.onSurface.withValues(alpha: 0.08),
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppTypography.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isSelected
                    ? theme.appColors.onPrimaryAccent
                    : theme.appColors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final delegate = widget.delegate;
    if (delegate != null) {
      return ListenableBuilder(
        listenable: Listenable.merge([
          delegate.remainingListenable,
          if (delegate.sleepAtEndListenable != null)
            delegate.sleepAtEndListenable!,
        ]),
        builder: (context, _) => _buildSheet(
          context,
          remaining: delegate.remainingListenable.value,
          sleepAtEnd: delegate.sleepAtEndListenable?.value ?? false,
          onStart: delegate.onStart,
          onCancel: delegate.onCancel,
          onToggleEnd: delegate.onToggleSleepAtEnd,
          endLabel: delegate.sleepAtEndLabel ?? tr.tStopAfterThisSong,
          endActiveLabel:
              delegate.sleepAtEndActiveLabel ?? tr.tWillStopAfterThis0dd1,
        ),
      );
    }

    final playerProvider = context.watch<PlayerProvider>();
    return _buildSheet(
      context,
      remaining: playerProvider.hasSleepTimer ? playerProvider.sleepRemaining : null,
      sleepAtEnd: playerProvider.sleepAtEndOfSong,
      onStart: playerProvider.setSleepTimer,
      onCancel: playerProvider.cancelSleepTimer,
      onToggleEnd: () {
        if (playerProvider.sleepAtEndOfSong) {
          playerProvider.cancelSleepTimer();
        } else {
          playerProvider.setSleepAtEndOfSong();
        }
        setState(() {});
      },
      endLabel: tr.tStopAfterThisSong,
      endActiveLabel: tr.tWillStopAfterThis0dd1,
    );
  }

  Widget _buildSheet(
    BuildContext context, {
    required Duration? remaining,
    required bool sleepAtEnd,
    required ValueChanged<Duration> onStart,
    required VoidCallback onCancel,
    required VoidCallback? onToggleEnd,
    required String endLabel,
    required String endActiveLabel,
  }) {
    final theme = Theme.of(context);
    final isTimerActive = remaining != null || sleepAtEnd;

    // Countdown sync: If active and user is NOT dragging/scrolling, animate wheels smoothly
    if (remaining != null && remaining.inSeconds != _lastRemaining?.inSeconds && !_isDragging) {
      _lastRemaining = remaining;
      _selectedDuration = remaining;
      
      final targetHours = remaining.inHours;
      final targetMinutes = remaining.inMinutes.remainder(60);
      final targetSeconds = remaining.inSeconds.remainder(60);
      
      if (_hourController.hasClients && _hourController.selectedItem != targetHours) {
        _hourController.animateToItem(targetHours, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
      }
      if (_minuteController.hasClients && _minuteController.selectedItem != targetMinutes) {
        _minuteController.animateToItem(targetMinutes, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
      }
      if (_secondController.hasClients && _secondController.selectedItem != targetSeconds) {
        _secondController.animateToItem(targetSeconds, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: theme.appColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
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
                  color: theme.appColors.onSurface.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            SizedBox(height: 24),
            Row(
              children: [
                AppIcon(
                  AppIcons.clock,
                  color: theme.appColors.primary,
                  size: 26,
                ),
                SizedBox(width: 12),
                Text(
                  tr.tSleepTimer,
                  style: AppTypography.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: theme.appColors.onSurface,
                  ),
                ),
              ],
            ),
            SizedBox(height: 24),
            
            if (!isTimerActive) ...[
              Text(
                tr.tSelectDuration,
                style: AppTypography.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: theme.appColors.onSurface.withValues(alpha: 0.7),
                ),
              ),
              SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildPresetButton(context, '15 Min', const Duration(minutes: 15)),
                  _buildPresetButton(context, '30 Min', const Duration(minutes: 30)),
                  _buildPresetButton(context, '45 Min', const Duration(minutes: 45)),
                  _buildPresetButton(context, '1 Hour', const Duration(hours: 1)),
                ],
              ),
              if (onToggleEnd != null) ...[
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onToggleEnd,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: sleepAtEnd
                          ? theme.appColors.primary
                          : theme.appColors.onSurface.withValues(alpha: 0.05),
                      border: Border.all(
                        color: sleepAtEnd
                            ? theme.appColors.primary
                            : theme.appColors.onSurface.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Text(
                      sleepAtEnd ? endActiveLabel : endLabel,
                      textAlign: TextAlign.center,
                      style: AppTypography.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: sleepAtEnd
                            ? theme.appColors.onPrimaryAccent
                            : theme.appColors.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
              SizedBox(height: 24),
            ],
            
            Text(
              isTimerActive ? tr.tRemainingDuration : tr.tCustomDuration,
              style: AppTypography.outfit(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: theme.appColors.onSurface.withValues(alpha: 0.7),
              ),
            ),
            SizedBox(height: 12),
            
            // Raw touch listener wrapper to detect when user is scrolling the Custom Cupertino Picker wheels
            Listener(
              onPointerDown: (_) {
                setState(() {
                  _isDragging = true;
                });
              },
              onPointerUp: (_) {
                // Wait for scroll velocity momentum to settle before resuming countdown updates
                Future.delayed(const Duration(milliseconds: 600), () {
                  if (mounted) {
                    setState(() {
                      _isDragging = false;
                    });
                  }
                });
              },
              onPointerCancel: (_) {
                Future.delayed(const Duration(milliseconds: 600), () {
                  if (mounted) {
                    setState(() {
                      _isDragging = false;
                    });
                  }
                });
              },
              child: Container(
                height: 150,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: theme.appColors.onSurface.withValues(alpha: 0.02),
                  border: Border.all(
                    color: theme.appColors.onSurface.withValues(alpha: 0.05),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Hours Picker
                    Expanded(
                      child: CupertinoPicker(
                        scrollController: _hourController,
                        itemExtent: 40,
                        selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
                          background: theme.appColors.primary.withValues(alpha: 0.08),
                        ),
                        onSelectedItemChanged: (_) {
                          HapticFeedback.selectionClick();
                          _onWheelChanged();
                        },
                        children: List.generate(24, (i) => Center(
                          child: Text(
                            i.toString().padLeft(2, '0'),
                            style: AppTypography.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: theme.appColors.onSurface,
                            ),
                          ),
                        )),
                      ),
                    ),
                    Text(
                      'h',
                      style: AppTypography.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: theme.appColors.primary,
                      ),
                    ),
                    SizedBox(width: 8),
                    
                    // Minutes Picker
                    Expanded(
                      child: CupertinoPicker(
                        scrollController: _minuteController,
                        itemExtent: 40,
                        selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
                          background: theme.appColors.primary.withValues(alpha: 0.08),
                        ),
                        onSelectedItemChanged: (_) {
                          HapticFeedback.selectionClick();
                          _onWheelChanged();
                        },
                        children: List.generate(60, (i) => Center(
                          child: Text(
                            i.toString().padLeft(2, '0'),
                            style: AppTypography.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: theme.appColors.onSurface,
                            ),
                          ),
                        )),
                      ),
                    ),
                    Text(
                      'm',
                      style: AppTypography.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: theme.appColors.primary,
                      ),
                    ),
                    SizedBox(width: 8),
                    
                    // Seconds Picker
                    Expanded(
                      child: CupertinoPicker(
                        scrollController: _secondController,
                        itemExtent: 40,
                        selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
                          background: theme.appColors.primary.withValues(alpha: 0.08),
                        ),
                        onSelectedItemChanged: (_) {
                          HapticFeedback.selectionClick();
                          _onWheelChanged();
                        },
                        children: List.generate(60, (i) => Center(
                          child: Text(
                            i.toString().padLeft(2, '0'),
                            style: AppTypography.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: theme.appColors.onSurface,
                            ),
                          ),
                        )),
                      ),
                    ),
                    Text(
                      's',
                      style: AppTypography.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: theme.appColors.primary,
                      ),
                    ),
                    SizedBox(width: 16),
                  ],
                ),
              ),
            ),
            SizedBox(height: 28),
            
            Row(
              children: [
                if (isTimerActive) ...[
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.appColors.error,
                        side: BorderSide(color: theme.appColors.error),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () {
                        onCancel();
                        setState(() {
                          _selectedDuration = const Duration(minutes: 30);
                          _updateControllersToDuration(const Duration(minutes: 30));
                        });
                      },
                      child: Text(
                        tr.tStopTimer,
                        style: AppTypography.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12),
                ],
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.appColors.primary,
                      foregroundColor: theme.appColors.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    onPressed: () {
                      if (_selectedDuration.inSeconds > 0) {
                        onStart(_selectedDuration);
                      }
                    },
                    child: Text(
                      isTimerActive ? tr.tUpdateTimer : tr.tStartTimer,
                      style: AppTypography.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
