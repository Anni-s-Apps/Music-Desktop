import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/services/music_haptics_service.dart';
import 'package:desktop_music_player/features/music/services/system_volume_service.dart';
import 'package:desktop_music_player/features/music/services/volume_boost_service.dart';
import 'package:desktop_music_player/features/video_player/widgets/controls/custom_video_slider.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
/// App-wide floating volume slider overlay.
/// Responds to physical device volume keys and in-app gestures across the entire application.
/// Supports two visual styles selectable in Settings:
/// 1. 'segmented': The beloved classic AniPlix 16-pill stepped slider (CustomVideoSlider)
/// 2. 'fluid': Cyber Fluid Capsule with plasma meniscus wave, live EQ & haptic drag
class GlobalVolumeSliderOverlay extends StatefulWidget {
  const GlobalVolumeSliderOverlay({super.key});

  @override
  State<GlobalVolumeSliderOverlay> createState() =>
      _GlobalVolumeSliderOverlayState();
}

class _GlobalVolumeSliderOverlayState extends State<GlobalVolumeSliderOverlay> {
  bool _isVisible = false;
  bool _isEnabled = true;
  bool _isExpanded = false;
  bool _isMultiStreamEnabled = true;
  String _style = 'segmented';
  double _currentVolume = 0.5;
  double _lastNonZeroVolume = 0.5;

  double _ringVolume = 0.5;
  double _lastNonZeroRingVolume = 0.5;
  double _notificationVolume = 0.5;
  double _lastNonZeroNotificationVolume = 0.5;
  double _alarmVolume = 0.5;
  double _lastNonZeroAlarmVolume = 0.5;

  double _yPositionRatio = 0.5;
  bool _isDraggingPosition = false;

  bool _isInteracting = false;
  int _lastHapticStep = -1;

  Timer? _hideTimer;
  StreamSubscription<double>? _volumeSub;
  StreamSubscription<double>? _ringSub;
  StreamSubscription<double>? _notificationSub;
  StreamSubscription<double>? _alarmSub;
  StreamSubscription<String>? _styleSub;
  StreamSubscription<bool>? _enabledSub;
  StreamSubscription<bool>? _multiStreamSub;
  StreamSubscription<double>? _yPosSub;
  StreamSubscription<void>? _previewSub;
  StreamSubscription<void>? _overlayTriggerSub;
  StreamSubscription<double>? _levelSub;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    _initService();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (!_isEnabled) return false;
    // The video player has its own volume bar; keep this overlay out of its way.
    if (VolumeBoostService.instance.ownerHasOwnBar) return false;
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.audioVolumeUp) {
        // With a boost-capable player open, keys go through the unified 0-200% scale.
        VolumeBoostService.instance.stepUp();
        _triggerOverlay();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.audioVolumeDown) {
        VolumeBoostService.instance.stepDown();
        _triggerOverlay();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.audioVolumeMute) {
        _toggleMute();
        _triggerOverlay();
        return true;
      }
    } else if (event is KeyUpEvent) {
      if (event.logicalKey == LogicalKeyboardKey.audioVolumeUp ||
          event.logicalKey == LogicalKeyboardKey.audioVolumeDown ||
          event.logicalKey == LogicalKeyboardKey.audioVolumeMute) {
        return true;
      }
    }
    return false;
  }

  Future<void> _initService() async {
    final service = SystemVolumeService.instance;
    await service.init();

    if (!mounted) return;
    setState(() {
      _currentVolume = service.currentVolume;
      if (_currentVolume > 0) _lastNonZeroVolume = _currentVolume;
      _ringVolume = service.ringVolume;
      if (_ringVolume > 0) _lastNonZeroRingVolume = _ringVolume;
      _notificationVolume = service.notificationVolume;
      if (_notificationVolume > 0) {
        _lastNonZeroNotificationVolume = _notificationVolume;
      }
      _alarmVolume = service.alarmVolume;
      if (_alarmVolume > 0) _lastNonZeroAlarmVolume = _alarmVolume;
      _style = service.currentStyle;
      _isEnabled = service.isEnabled;
      _isMultiStreamEnabled = service.isMultiStreamEnabled;
      _yPositionRatio = service.currentYPosition;
    });

    _levelSub = VolumeBoostService.instance.levelStream.listen((_) {
      if (mounted && _isVisible) setState(() {});
    });

    _overlayTriggerSub = service.overlayTriggerStream.listen((_) {
      if (!mounted || !_isEnabled) return;
      if (VolumeBoostService.instance.ownerHasOwnBar) return;
      setState(() {
        _currentVolume = service.currentVolume;
        if (_currentVolume > 0) _lastNonZeroVolume = _currentVolume;
      });
      _triggerOverlay();
    });

    _volumeSub = service.volumeStream.listen((newVol) {
      if (!mounted || !_isEnabled) return;
      setState(() {
        _currentVolume = newVol;
        if (newVol > 0) _lastNonZeroVolume = newVol;
      });
    });

    _ringSub = service.ringVolumeStream.listen((newVol) {
      if (!mounted) return;
      setState(() {
        _ringVolume = newVol;
        if (newVol > 0) _lastNonZeroRingVolume = newVol;
      });
    });

    _notificationSub = service.notificationVolumeStream.listen((newVol) {
      if (!mounted) return;
      setState(() {
        _notificationVolume = newVol;
        if (newVol > 0) _lastNonZeroNotificationVolume = newVol;
      });
    });

    _alarmSub = service.alarmVolumeStream.listen((newVol) {
      if (!mounted) return;
      setState(() {
        _alarmVolume = newVol;
        if (newVol > 0) _lastNonZeroAlarmVolume = newVol;
      });
    });

    _styleSub = service.styleStream.listen((newStyle) {
      if (mounted) setState(() => _style = newStyle);
    });

    _enabledSub = service.enabledStream.listen((enabled) {
      if (mounted) setState(() => _isEnabled = enabled);
    });

    _multiStreamSub = service.multiStreamEnabledStream.listen((enabled) {
      if (mounted) setState(() => _isMultiStreamEnabled = enabled);
    });

    _yPosSub = service.yPositionStream.listen((y) {
      if (mounted && !_isDraggingPosition) {
        setState(() => _yPositionRatio = y);
      }
    });

    _previewSub = service.previewStream.listen((_) {
      if (mounted && _isEnabled) {
        _triggerOverlay();
      }
    });
  }

  void _triggerOverlay() {
    if (!_isEnabled) return;
    _hideTimer?.cancel();
    if (!_isVisible && mounted) {
      setState(() => _isVisible = true);
    }
    _scheduleHide();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    if (_isExpanded) {
      // When expanded in Studio Mixer mode, never auto-close so the user can mix uninterrupted
      return;
    }
    _hideTimer = Timer(const Duration(milliseconds: 2000), () {
      if (mounted && !_isInteracting && !_isExpanded) {
        setState(() {
          _isVisible = false;
          _isExpanded = false;
        });
      }
    });
  }

  void _onVolumeChanged(double val) {
    if (!_isEnabled) return;
    _triggerOverlay();
    final boost = VolumeBoostService.instance;
    if (boost.hasOwner && boost.maxLevel > 1.0) {
      boost.setLevel(val);
    }
    final clamped = val.clamp(0.0, 1.0);
    if (!(boost.hasOwner && boost.maxLevel > 1.0)) {
      SystemVolumeService.instance.setSystemVolume(clamped);
    }
    setState(() {
      _currentVolume = clamped;
      if (clamped > 0) _lastNonZeroVolume = clamped;
    });
  }

  void _onRingVolumeChanged(double val) {
    if (!_isEnabled) return;
    _triggerOverlay();
    final clamped = val.clamp(0.0, 1.0);
    SystemVolumeService.instance.setRingVolume(clamped);
    setState(() {
      _ringVolume = clamped;
      if (clamped > 0) _lastNonZeroRingVolume = clamped;
    });
  }

  void _onNotificationVolumeChanged(double val) {
    if (!_isEnabled) return;
    _triggerOverlay();
    final clamped = val.clamp(0.0, 1.0);
    SystemVolumeService.instance.setNotificationVolume(clamped);
    setState(() {
      _notificationVolume = clamped;
      if (clamped > 0) _lastNonZeroNotificationVolume = clamped;
    });
  }

  void _onAlarmVolumeChanged(double val) {
    if (!_isEnabled) return;
    _triggerOverlay();
    final clamped = val.clamp(0.0, 1.0);
    SystemVolumeService.instance.setAlarmVolume(clamped);
    setState(() {
      _alarmVolume = clamped;
      if (clamped > 0) _lastNonZeroAlarmVolume = clamped;
    });
  }

  void _toggleMute() {
    _triggerOverlay();
    MusicHapticsService.instance.triggerControl();

    if (_currentVolume > 0.0) {
      _lastNonZeroVolume = _currentVolume;
      SystemVolumeService.instance.setSystemVolume(0.0);
      setState(() => _currentVolume = 0.0);
    } else {
      final target = _lastNonZeroVolume > 0.0 ? _lastNonZeroVolume : 0.5;
      SystemVolumeService.instance.setSystemVolume(target);
      setState(() => _currentVolume = target);
    }
  }

  void _toggleRingMute() {
    _triggerOverlay();
    MusicHapticsService.instance.triggerControl();
    if (_ringVolume > 0.0) {
      _lastNonZeroRingVolume = _ringVolume;
      SystemVolumeService.instance.setRingVolume(0.0);
      setState(() => _ringVolume = 0.0);
    } else {
      final target =
          _lastNonZeroRingVolume > 0.0 ? _lastNonZeroRingVolume : 0.5;
      SystemVolumeService.instance.setRingVolume(target);
      setState(() => _ringVolume = target);
    }
  }

  void _toggleNotificationMute() {
    _triggerOverlay();
    MusicHapticsService.instance.triggerControl();
    if (_notificationVolume > 0.0) {
      _lastNonZeroNotificationVolume = _notificationVolume;
      SystemVolumeService.instance.setNotificationVolume(0.0);
      setState(() => _notificationVolume = 0.0);
    } else {
      final target = _lastNonZeroNotificationVolume > 0.0
          ? _lastNonZeroNotificationVolume
          : 0.5;
      SystemVolumeService.instance.setNotificationVolume(target);
      setState(() => _notificationVolume = target);
    }
  }

  void _toggleAlarmMute() {
    _triggerOverlay();
    MusicHapticsService.instance.triggerControl();
    if (_alarmVolume > 0.0) {
      _lastNonZeroAlarmVolume = _alarmVolume;
      SystemVolumeService.instance.setAlarmVolume(0.0);
      setState(() => _alarmVolume = 0.0);
    } else {
      final target =
          _lastNonZeroAlarmVolume > 0.0 ? _lastNonZeroAlarmVolume : 0.5;
      SystemVolumeService.instance.setAlarmVolume(target);
      setState(() => _alarmVolume = target);
    }
  }

  void _handleChannelDrag(
    DragUpdateDetails details,
    double totalHeight,
    ValueChanged<double> onChanged,
  ) {
    _triggerOverlay();
    final pct =
        (1.0 - (details.localPosition.dy / totalHeight)).clamp(0.0, 1.0);
    final step = (pct * 20).round();
    if (step != _lastHapticStep) {
      _lastHapticStep = step;
      HapticFeedback.selectionClick();
    }
    onChanged(pct);
  }

  // ── Unified 0-200% scale (shared by every overlay style) ──
  static const Color _boostColor = Color(0xFFFF9F1C);
  bool get _boostOn =>
      VolumeBoostService.instance.hasOwner &&
      VolumeBoostService.instance.maxLevel > 1.0;
  double get _scale => _boostOn ? VolumeBoostService.instance.maxLevel : 1.0;
  double get _lvl => _boostOn ? VolumeBoostService.instance.level : _currentVolume;

  /// Boost look: the track keeps its normal colour for 0-100% (lower half) and
  /// the upper half (100-200%) is drawn in orange, like the segmented slider.
  Widget _splitTrack(double h, Widget Function(Color accent) build) {
    final base = context.appColors.primaryAccent;
    if (_lvl <= 1.0) return build(base);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        build(base),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: h / 2,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: h,
              maxHeight: h,
              child: build(_boostColor),
            ),
          ),
        ),
      ],
    );
  }

  void _updateFluidVolumeFromDrag(double localY, double totalHeight) {
    if (!_isEnabled) return;
    _triggerOverlay();

    final pct = (1.0 - (localY / totalHeight)).clamp(0.0, 1.0);
    final step = (pct * 20).round();
    if (step != _lastHapticStep) {
      _lastHapticStep = step;
      HapticFeedback.selectionClick();
    }
    _onVolumeChanged(pct * _scale);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _hideTimer?.cancel();
    _volumeSub?.cancel();
    _ringSub?.cancel();
    _notificationSub?.cancel();
    _alarmSub?.cancel();
    _styleSub?.cancel();
    _enabledSub?.cancel();
    _multiStreamSub?.cancel();
    _yPosSub?.cancel();
    _previewSub?.cancel();
    _overlayTriggerSub?.cancel();
    _levelSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isEnabled) return const SizedBox.shrink();

    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final yAlign = isLandscape
        ? 0.0
        : ((_yPositionRatio - 0.5) * 2.0).clamp(-0.80, 0.80);

    return AnimatedPositioned(
      duration: _isDraggingPosition
          ? Duration.zero
          : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      right: _isVisible ? 14 : -360,
      top: 0,
      bottom: 0,
      child: Align(
        alignment: Alignment(1.0, yAlign),
        child: AnimatedOpacity(
          opacity: _isVisible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: AnimatedScale(
            scale: _isVisible ? (_isDraggingPosition ? 1.06 : 1.0) : 0.85,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            child: IgnorePointer(
              ignoring: !_isVisible,
              child: Material(
                type: MaterialType.transparency,
                child: _buildMorphingVolumeCard(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMorphingVolumeCard(BuildContext context) {
    final appColors = context.appColors;
    final primaryAccent = appColors.primaryAccent;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      width: _isExpanded ? 186.0 : 42.0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Channels Area: Media always visible on left, Ring + Notif + Alarm animate in
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. Media Channel (Anchor channel - smoothly stays in place)
              _buildMixerChannelStrip(
                title: 'Media',
                activeIcon: Icons.volume_up_rounded,
                mutedIcon: Icons.volume_off_rounded,
                volume: _currentVolume,
                onChanged: _onVolumeChanged,
                onMute: _toggleMute,
              ),

              // 2, 3, 4. Ring, Notif, Alarm Channels (Animated horizontal expansion)
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                width: _isExpanded ? 144.0 : 0.0,
                child: ClipRect(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const NeverScrollableScrollPhysics(),
                    child: SizedBox(
                      width: 144.0,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(width: 6),
                          _buildMixerChannelStrip(
                            title: tr.tRing,
                            activeIcon: Icons.notifications_active_rounded,
                            mutedIcon: Icons.notifications_off_rounded,
                            volume: _ringVolume,
                            onChanged: _onRingVolumeChanged,
                            onMute: _toggleRingMute,
                          ),
                          const SizedBox(width: 6),
                          _buildMixerChannelStrip(
                            title: tr.tNotif,
                            activeIcon: Icons.chat_bubble_rounded,
                            mutedIcon: Icons.chat_bubble_outline_rounded,
                            volume: _notificationVolume,
                            onChanged: _onNotificationVolumeChanged,
                            onMute: _toggleNotificationMute,
                          ),
                          const SizedBox(width: 6),
                          _buildMixerChannelStrip(
                            title: tr.tAlarm,
                            activeIcon: Icons.alarm_rounded,
                            mutedIcon: Icons.alarm_off_rounded,
                            volume: _alarmVolume,
                            onChanged: _onAlarmVolumeChanged,
                            onMute: _toggleAlarmMute,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          if (_isMultiStreamEnabled) ...[
            const SizedBox(height: 6),

            // Bottom Area: Compact Icon morphs smoothly into Studio Mixer Bar
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_isDraggingPosition) return;
                MusicHapticsService.instance.triggerControl();
                setState(() => _isExpanded = !_isExpanded);
                if (_isExpanded) {
                  _triggerOverlay();
                } else {
                  _scheduleHide();
                }
              },
              onLongPressStart: (details) {
                final isLandscape =
                    MediaQuery.of(context).orientation == Orientation.landscape;
                if (isLandscape) return;
                MusicHapticsService.instance.triggerControl();
                HapticFeedback.heavyImpact();
                _hideTimer?.cancel();
                setState(() => _isDraggingPosition = true);
              },
              onLongPressMoveUpdate: (details) {
                final isLandscape =
                    MediaQuery.of(context).orientation == Orientation.landscape;
                if (isLandscape) return;
                final screenHeight = MediaQuery.of(context).size.height;
                if (screenHeight > 0) {
                  final newRatio =
                      (details.globalPosition.dy / screenHeight).clamp(0.15, 0.85);
                  setState(() => _yPositionRatio = newRatio);
                }
              },
              onLongPressEnd: (_) {
                final isLandscape =
                    MediaQuery.of(context).orientation == Orientation.landscape;
                if (!isLandscape) {
                  HapticFeedback.selectionClick();
                  SystemVolumeService.instance.setYPosition(_yPositionRatio);
                }
                setState(() => _isDraggingPosition = false);
                _scheduleHide();
              },
              onLongPressCancel: () {
                setState(() => _isDraggingPosition = false);
                _scheduleHide();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                width: _isExpanded ? 186.0 : 42.0,
                height: _isExpanded ? 34.0 : 32.0,
                padding: EdgeInsets.symmetric(
                  horizontal: _isExpanded ? 8.0 : 0.0,
                  vertical: _isExpanded ? 4.0 : 0.0,
                ),
                decoration: BoxDecoration(
                  color: appColors.cardBgColor,
                  borderRadius: BorderRadius.circular(_isExpanded ? 12 : 10),
                  border: Border.all(
                    color: _isExpanded
                        ? primaryAccent.withValues(alpha: 0.5)
                        : appColors.borders.subtle,
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: appColors.borders.subtle.withValues(alpha: 0.2),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRect(
                  child: _isExpanded
                      ? SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const NeverScrollableScrollPhysics(),
                          child: SizedBox(
                            width: 170.0,
                            child: Row(
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: primaryAccent.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Center(
                                    child: AppIcon(
                                      AppIcons.tune,
                                      size: 12,
                                      color: primaryAccent,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tr.tStudioMixer,
                                  style: AppTypography.inter(
                                    fontSize: 9.0,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.6,
                                    color: appColors.text.primary,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primaryAccent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: primaryAccent.withValues(alpha: 0.3),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    _styleLabel.toUpperCase(),
                                    style: AppTypography.inter(
                                      fontSize: 7.5,
                                      fontWeight: FontWeight.w900,
                                      color: primaryAccent,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: appColors.surfaces.surface2,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: appColors.borders.subtle),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      Icons.keyboard_arrow_right_rounded,
                                      size: 14,
                                      color: appColors.text.secondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Center(
                          child: AppIcon(
                            AppIcons.tune,
                            size: 15,
                            color: primaryAccent,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMixerChannelStrip({
    required String title,
    required IconData activeIcon,
    required IconData mutedIcon,
    required double volume,
    required ValueChanged<double> onChanged,
    required VoidCallback onMute,
  }) {
    final appColors = context.appColors;
    final isMedia = title == 'Media';
    final shown = isMedia ? _lvl : volume;
    final primaryAccent = appColors.primaryAccent;
    final isMuted = volume <= 0.001;
    final pct = (shown * 100).round();
    final volumePct = isMedia
        ? (shown / _scale).clamp(0.0, 1.0)
        : volume.clamp(0.0, 1.0);
    final ValueChanged<double> emit =
        isMedia ? (v) => onChanged(v * _scale) : onChanged;
    const trackHeight = 140.0;
    const trackWidth = 42.0;

    return SizedBox(
      width: trackWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 1. Channel Title Badge
          if (_isExpanded) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2.5),
              decoration: BoxDecoration(
                color: isMuted
                    ? const Color(0xFFD32F2F)
                    : appColors.cardBgColor,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isMuted
                      ? const Color(0xFFFF5252)
                      : appColors.borders.subtle,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isMuted
                        ? const Color(0xFFD32F2F).withValues(alpha: 0.3)
                        : appColors.borders.subtle.withValues(alpha: 0.15),
                    blurRadius: 4,
                    offset: const Offset(0, 1.5),
                  ),
                ],
              ),
              child: Text(
                title.toUpperCase(),
                style: AppTypography.inter(
                  fontSize: 8.0,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                  color: isMuted ? Colors.white : appColors.text.primary,
                ),
              ),
            ),
            const SizedBox(height: 5),
          ],

        // 2. Exact Slider Component Match
        if (_style == 'segmented')
          CustomVideoSlider(
            value: isMedia ? shown : volumePct,
            max: isMedia ? _scale : 1.0,
            boostFrom: isMedia && _boostOn ? 1.0 : null,
            boostColor: _boostColor,
            segmentCount: 16,
            icon: isMuted ? mutedIcon : activeIcon,
            label: title,
            activeColor: primaryAccent,
            isForceInteracting: _isInteracting,
            onInteractionStart: () {
              _isInteracting = true;
              _hideTimer?.cancel();
            },
            onInteractionEnd: () {
              _isInteracting = false;
              _scheduleHide();
            },
            onChanged: onChanged,
          )
        else ...[
          // Cyber HUD Badge
          _buildMixerTopHudBadge(
            pct: pct,
            isMuted: isMuted,
            primaryAccent: primaryAccent,
          ),
          const SizedBox(height: 6),

          // High-Fidelity Style-Specific Track
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (_) {
              _isInteracting = true;
              _hideTimer?.cancel();
            },
            onVerticalDragUpdate: (details) {
              _handleChannelDrag(details, trackHeight, emit);
            },
            onVerticalDragEnd: (_) {
              _isInteracting = false;
              _scheduleHide();
            },
            onVerticalDragCancel: () {
              _isInteracting = false;
              _scheduleHide();
            },
            onTapDown: (details) {
              _isInteracting = true;
              _hideTimer?.cancel();
              _triggerOverlay();
              final tappedPct =
                  (1.0 - (details.localPosition.dy / trackHeight)).clamp(0.0, 1.0);
              HapticFeedback.selectionClick();
              emit(tappedPct);
            },
            onTapUp: (_) {
              _isInteracting = false;
              _scheduleHide();
            },
            child: _buildMixerChannelTrack(
              trackWidth: trackWidth,
              trackHeight: trackHeight,
              volume: volumePct,
              primaryAccent: primaryAccent,
              isMuted: isMuted,
              activeIcon: activeIcon,
              mutedIcon: mutedIcon,
              isMedia: isMedia,
            ),
          ),
        ],
        const SizedBox(height: 6),

        // 3. Tactile Circular Mute Button
        _buildMixerMuteButton(
          isMuted: isMuted,
          activeIcon: activeIcon,
          mutedIcon: mutedIcon,
          onMute: onMute,
          primaryAccent: primaryAccent,
        ),
      ],
    ),
  );
}

  Widget _buildMixerTopHudBadge({
    required int pct,
    required bool isMuted,
    required Color primaryAccent,
  }) {
    final appColors = context.appColors;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      constraints: const BoxConstraints(minWidth: 46),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: isMuted
            ? const Color(0xFFD32F2F)
            : appColors.cardBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isMuted
              ? const Color(0xFFFF5252)
              : appColors.borders.subtle,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isMuted
                ? const Color(0xFFD32F2F).withValues(alpha: 0.3)
                : appColors.borders.subtle.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          isMuted ? tr.tMute : '$pct%',
          maxLines: 1,
          softWrap: false,
          style: AppTypography.inter(
            fontSize: isMuted ? 8.5 : 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.3,
            color: isMuted ? Colors.white : appColors.text.primary,
          ).copyWith(decoration: TextDecoration.none),
        ),
      ),
    );
  }

  Widget _buildMixerMuteButton({
    required bool isMuted,
    required IconData activeIcon,
    required IconData mutedIcon,
    required VoidCallback onMute,
    required Color primaryAccent,
  }) {
    final appColors = context.appColors;
    return GestureDetector(
      onTap: onMute,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isMuted
              ? const Color(0xFFD32F2F)
              : appColors.cardBgColor,
          border: Border.all(
            color: isMuted
                ? const Color(0xFFFF5252)
                : appColors.borders.subtle,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: isMuted
                  ? const Color(0xFFD32F2F).withValues(alpha: 0.3)
                  : appColors.borders.subtle.withValues(alpha: 0.15),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            isMuted ? mutedIcon : activeIcon,
            size: 16,
            color: isMuted ? Colors.white : appColors.text.primary,
          ),
        ),
      ),
    );
  }

  String get _styleLabel {
    switch (_style) {
      case 'segmented':
        return 'Pills';
      case 'spectrum':
        return 'Spectrum';
      case 'glyph_matrix':
        return 'Glyph';
      case 'sonic_wave':
        return 'Sonic';
      case 'fluid':
      default:
        return 'Fluid';
    }
  }

  Widget _buildMixerChannelTrack({
    required double trackWidth,
    required double trackHeight,
    required double volume,
    required Color primaryAccent,
    required bool isMuted,
    required IconData activeIcon,
    required IconData mutedIcon,
    bool isMedia = false,
  }) {
    if (!isMedia) {
      return _buildMixerChannelTrackRaw(
        trackWidth: trackWidth,
        trackHeight: trackHeight,
        volume: volume,
        primaryAccent: primaryAccent,
        isMuted: isMuted,
        activeIcon: activeIcon,
        mutedIcon: mutedIcon,
      );
    }
    return _splitTrack(
      trackHeight,
      (acc) => _buildMixerChannelTrackRaw(
        trackWidth: trackWidth,
        trackHeight: trackHeight,
        volume: volume,
        primaryAccent: acc,
        isMuted: isMuted,
        activeIcon: activeIcon,
        mutedIcon: mutedIcon,
      ),
    );
  }

  Widget _buildMixerChannelTrackRaw({
    required double trackWidth,
    required double trackHeight,
    required double volume,
    required Color primaryAccent,
    required bool isMuted,
    required IconData activeIcon,
    required IconData mutedIcon,
  }) {
    switch (_style) {
      case 'segmented':
        return _buildMixerSegmentedTrack(
          trackWidth: trackWidth,
          trackHeight: trackHeight,
          volume: volume,
          primaryAccent: primaryAccent,
          isMuted: isMuted,
        );
      case 'spectrum':
        return _buildMixerSpectrumTrack(
          trackWidth: trackWidth,
          trackHeight: trackHeight,
          volume: volume,
          primaryAccent: primaryAccent,
          isMuted: isMuted,
        );
      case 'glyph_matrix':
        return _buildMixerGlyphMatrixTrack(
          trackWidth: trackWidth,
          trackHeight: trackHeight,
          volume: volume,
          primaryAccent: primaryAccent,
          isMuted: isMuted,
        );
      case 'sonic_wave':
        return _buildMixerSonicWaveTrack(
          trackWidth: trackWidth,
          trackHeight: trackHeight,
          volume: volume,
          primaryAccent: primaryAccent,
          isMuted: isMuted,
        );
      case 'fluid':
      default:
        return _buildMixerFluidTrack(
          trackWidth: trackWidth,
          trackHeight: trackHeight,
          volume: volume,
          primaryAccent: primaryAccent,
          isMuted: isMuted,
          activeIcon: activeIcon,
          mutedIcon: mutedIcon,
        );
    }
  }

  Widget _buildMixerSegmentedTrack({
    required double trackWidth,
    required double trackHeight,
    required double volume,
    required Color primaryAccent,
    required bool isMuted,
  }) {
    final appColors = context.appColors;
    const segmentCount = 16;
    final volumePct = volume.clamp(0.0, 1.0);

    return Container(
      width: trackWidth,
      height: trackHeight,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
      decoration: BoxDecoration(
        color: isMuted
            ? const Color(0xFF1E1012)
            : appColors.cardBgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isMuted
              ? const Color(0xFFE53935)
              : appColors.borders.subtle,
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: isMuted
                ? const Color(0xFFD32F2F).withValues(alpha: 0.3)
                : appColors.borders.subtle.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
          if (!isMuted)
            BoxShadow(
              color: primaryAccent.withValues(alpha: 0.15),
              blurRadius: 8,
              spreadRadius: -2,
            ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(segmentCount, (i) {
          final threshold = (segmentCount - 1 - i) / (segmentCount - 1);
          final isActive = !isMuted && (volumePct >= threshold * 0.95);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            width: trackWidth - 10,
            height: 5.5,
            decoration: BoxDecoration(
              color: isMuted
                  ? const Color(0xFFB71C1C).withValues(alpha: 0.2)
                  : (isActive
                      ? primaryAccent
                      : primaryAccent.withValues(alpha: 0.12)),
              borderRadius: BorderRadius.circular(2.5),
              boxShadow: isActive && !isMuted
                  ? [
                      BoxShadow(
                        color: primaryAccent.withValues(alpha: 0.65),
                        blurRadius: 4,
                        spreadRadius: 0.5,
                      ),
                    ]
                  : null,
            ),
          );
        }),
      ),
    );
  }

  Widget _buildMixerFluidTrack({
    required double trackWidth,
    required double trackHeight,
    required double volume,
    required Color primaryAccent,
    required bool isMuted,
    required IconData activeIcon,
    required IconData mutedIcon,
  }) {
    final volumePct = volume.clamp(0.0, 1.0);

    // Resolve center acoustic glyph
    final IconData centerGlyph;
    if (isMuted) {
      centerGlyph = mutedIcon;
    } else if (activeIcon == Icons.volume_up_rounded) {
      if (volumePct < 0.33) {
        centerGlyph = Icons.volume_mute_rounded;
      } else if (volumePct < 0.66) {
        centerGlyph = Icons.volume_down_rounded;
      } else {
        centerGlyph = Icons.volume_up_rounded;
      }
    } else {
      centerGlyph = activeIcon;
    }

    return Container(
      width: trackWidth,
      height: trackHeight,
      decoration: BoxDecoration(
        color: isMuted ? const Color(0xFF1E1012) : null,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isMuted
              ? const Color(0xFFE53935)
              : primaryAccent.withValues(alpha: 0.45),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: isMuted
                ? const Color(0xFFB71C1C).withValues(alpha: 0.35)
                : Colors.black.withValues(alpha: 0.55),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
          if (!isMuted)
            BoxShadow(
              color: primaryAccent.withValues(alpha: 0.22),
              blurRadius: 14,
              spreadRadius: -2,
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // Base Dark Liquid Chamber
              Container(
                color: isMuted
                    ? const Color(0xFF160B0D)
                    : const Color(0xE00A0E17),
              ),

              // Laser-etched Studio Graduation Ticks
              Positioned(
                right: 4,
                top: 14,
                bottom: 14,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(5, (index) {
                    final isMajor = index == 0 || index == 2 || index == 4;
                    return Container(
                      width: isMajor ? 4.5 : 2.5,
                      height: 1.0,
                      decoration: BoxDecoration(
                        color: isMajor
                            ? Colors.white.withValues(alpha: 0.35)
                            : Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    );
                  }),
                ),
              ),

              // Animated Liquid Plasma Fill
              FractionallySizedBox(
                alignment: Alignment.bottomCenter,
                heightFactor: volumePct,
                widthFactor: 1.0,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 60),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: isMuted
                          ? [
                              const Color(0xFFB71C1C).withValues(alpha: 0.5),
                              const Color(0xFFE53935),
                            ]
                          : [
                              primaryAccent.withValues(alpha: 0.4),
                              primaryAccent.withValues(alpha: 0.8),
                              primaryAccent,
                            ],
                      stops: isMuted
                          ? const [0.0, 1.0]
                          : const [0.0, 0.65, 1.0],
                    ),
                  ),
                ),
              ),

              // Luminous Surface Meniscus / Plasma Wave Line
              if (volumePct > 0.02)
                Positioned(
                  bottom: (trackHeight * volumePct - 2.0).clamp(
                    0.0,
                    trackHeight - 4.0,
                  ),
                  left: 3,
                  right: 3,
                  child: Container(
                    height: 2.5,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      gradient: LinearGradient(
                        colors: isMuted
                            ? [
                                const Color(0xFFFF8A80),
                                const Color(0xFFFF5252),
                                const Color(0xFFFF8A80),
                              ]
                            : [
                                Colors.white.withValues(alpha: 0.2),
                                Colors.white,
                                primaryAccent,
                                Colors.white,
                                Colors.white.withValues(alpha: 0.2),
                              ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isMuted
                              ? const Color(0xFFFF5252).withValues(alpha: 0.9)
                              : Colors.white.withValues(alpha: 0.95),
                          blurRadius: 5,
                          spreadRadius: 0.8,
                        ),
                        BoxShadow(
                          color: isMuted
                              ? const Color(0xFFD32F2F)
                              : primaryAccent,
                          blurRadius: 8,
                          spreadRadius: 1.0,
                        ),
                      ],
                    ),
                  ),
                ),

              // Vertical Cylindrical Glass Sheen (3D depth reflection)
              Positioned(
                top: 10,
                bottom: 10,
                left: 4,
                child: Container(
                  width: 2.0,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(1.5),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.45),
                        Colors.white.withValues(alpha: 0.15),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),

              // Floating Center Acoustic Glyph
              Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Icon(
                    centerGlyph,
                    key: ValueKey<int>(isMuted ? 0 : centerGlyph.codePoint),
                    size: 18,
                    color: isMuted
                        ? const Color(0xFFFF5252)
                        : (volumePct > 0.50
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.9)),
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMixerSpectrumTrack({
    required double trackWidth,
    required double trackHeight,
    required double volume,
    required Color primaryAccent,
    required bool isMuted,
  }) {
    final volumePct = volume.clamp(0.0, 1.0);
    const barMultipliers = [0.65, 0.95, 1.0, 0.88, 0.70];

    return Container(
      width: trackWidth,
      height: trackHeight,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      decoration: BoxDecoration(
        color: isMuted ? const Color(0xFF1E1012) : const Color(0xF00D111A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isMuted
              ? const Color(0xFFE53935)
              : primaryAccent.withValues(alpha: 0.45),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
          if (!isMuted)
            BoxShadow(
              color: primaryAccent.withValues(alpha: 0.18),
              blurRadius: 10,
              spreadRadius: -2,
            ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableHeight = constraints.maxHeight;
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(5, (i) {
              final mult = barMultipliers[i];
              final targetH = isMuted
                  ? 3.5
                  : (availableHeight * (volumePct * mult)).clamp(4.0, availableHeight);

              return AnimatedContainer(
                duration: const Duration(milliseconds: 70),
                width: 4.0,
                height: targetH,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2.5),
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: isMuted
                        ? [
                            const Color(0xFFB71C1C),
                            const Color(0xFFFF5252),
                          ]
                        : [
                            primaryAccent.withValues(alpha: 0.5),
                            primaryAccent,
                            Colors.white,
                          ],
                    stops: isMuted ? const [0.0, 1.0] : const [0.0, 0.75, 1.0],
                  ),
                  boxShadow: (!isMuted && targetH > 8)
                      ? [
                          BoxShadow(
                            color: primaryAccent.withValues(alpha: 0.45),
                            blurRadius: 5,
                            spreadRadius: 0.8,
                          ),
                        ]
                      : null,
                ),
              );
            }),
          );
        },
      ),
    );
  }

  Widget _buildMixerGlyphMatrixTrack({
    required double trackWidth,
    required double trackHeight,
    required double volume,
    required Color primaryAccent,
    required bool isMuted,
  }) {
    final volumePct = volume.clamp(0.0, 1.0);
    const rowCount = 10;

    return Container(
      width: trackWidth,
      height: trackHeight,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: isMuted ? const Color(0xFF1E1012) : const Color(0xF00C0F17),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isMuted
              ? const Color(0xFFE53935)
              : primaryAccent.withValues(alpha: 0.45),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
          if (!isMuted)
            BoxShadow(
              color: primaryAccent.withValues(alpha: 0.18),
              blurRadius: 10,
              spreadRadius: -2,
            ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(rowCount, (rowIndex) {
          final threshold = (rowCount - 1 - rowIndex) / (rowCount - 1);
          final isActive = !isMuted && (volumePct >= threshold * 0.95);

          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildMixerLedDot(isActive, isMuted, primaryAccent),
              const SizedBox(width: 6),
              _buildMixerLedDot(isActive, isMuted, primaryAccent),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildMixerLedDot(bool isActive, bool isMuted, Color primaryAccent) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      width: 5.5,
      height: 5.5,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isMuted
            ? const Color(0xFFFF5252).withValues(alpha: 0.3)
            : (isActive ? Colors.white : Colors.white.withValues(alpha: 0.12)),
        boxShadow: isActive && !isMuted
            ? [
                BoxShadow(
                  color: primaryAccent,
                  blurRadius: 5,
                  spreadRadius: 0.8,
                ),
                const BoxShadow(
                  color: Colors.white,
                  blurRadius: 2.5,
                ),
              ]
            : null,
      ),
    );
  }

  Widget _buildMixerSonicWaveTrack({
    required double trackWidth,
    required double trackHeight,
    required double volume,
    required Color primaryAccent,
    required bool isMuted,
  }) {
    final volumePct = volume.clamp(0.0, 1.0);
    const waveWidths = [
      10.0,
      16.0,
      22.0,
      28.0,
      22.0,
      26.0,
      30.0,
      24.0,
      18.0,
      26.0,
      18.0,
      10.0,
    ];
    final totalBars = waveWidths.length;

    return Container(
      width: trackWidth,
      height: trackHeight,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
      decoration: BoxDecoration(
        color: isMuted ? const Color(0xFF1E1012) : const Color(0xF00B0E16),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isMuted
              ? const Color(0xFFE53935)
              : primaryAccent.withValues(alpha: 0.45),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
          if (!isMuted)
            BoxShadow(
              color: primaryAccent.withValues(alpha: 0.18),
              blurRadius: 10,
              spreadRadius: -2,
            ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(totalBars, (i) {
          final threshold = (totalBars - 1 - i) / (totalBars - 1);
          final isActive = !isMuted && (volumePct >= threshold * 0.95);

          return Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 70),
              width: waveWidths[i],
              height: 4.5,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2.5),
                gradient: LinearGradient(
                  colors: isMuted
                      ? [
                          const Color(0xFFB71C1C),
                          const Color(0xFFFF5252),
                          const Color(0xFFB71C1C),
                        ]
                      : [
                          primaryAccent.withValues(alpha: isActive ? 0.6 : 0.15),
                          isActive ? Colors.white : primaryAccent.withValues(alpha: 0.25),
                          primaryAccent.withValues(alpha: isActive ? 0.6 : 0.15),
                        ],
                ),
                boxShadow: isActive && !isMuted
                    ? [
                        BoxShadow(
                          color: primaryAccent.withValues(alpha: 0.7),
                          blurRadius: 5,
                          spreadRadius: 0.5,
                        ),
                      ]
                    : null,
              ),
            ),
          );
        }),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildActiveSlider(BuildContext context) {
    switch (_style) {
      case 'segmented':
        return _buildSegmentedSlider(context);
      case 'spectrum':
        return _buildSpectrumSlider(context);
      case 'glyph_matrix':
        return _buildGlyphMatrixSlider(context);
      case 'sonic_wave':
        return _buildSonicWaveSlider(context);
      case 'fluid':
      default:
        return _buildFluidSlider(context);
    }
  }

  // ─── Style 1: Classic AniPlix Segmented Pills ───────────────────────────
  Widget _buildSegmentedSlider(BuildContext context) {
    final appColors = context.appColors;
    final primaryAccent = appColors.primaryAccent;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: appColors.cardBgColor.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: primaryAccent.withValues(alpha: 0.3),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Classic 16-segment slider with percentage badge and haptic feedback
          CustomVideoSlider(
            value: VolumeBoostService.instance.maxLevel > 1.0
                ? VolumeBoostService.instance.level
                : _currentVolume,
            max: VolumeBoostService.instance.maxLevel,
            boostFrom:
                VolumeBoostService.instance.maxLevel > 1.0 ? 1.0 : null,
            boostColor: const Color(0xFFFF9F1C),
            segmentCount: 16,
            icon: _currentVolume <= 0 ? AppIcons.volumeMute : AppIcons.volumeUp,
            label: tr.tVolume,
            activeColor: primaryAccent,
            isForceInteracting: _isInteracting,
            onInteractionStart: () {
              _isInteracting = true;
              _hideTimer?.cancel();
            },
            onInteractionEnd: () {
              _isInteracting = false;
              _scheduleHide();
            },
            onChanged: _onVolumeChanged,
          ),
          const SizedBox(height: 6),

          // Mute / Unmute circular action
          _buildBottomMuteButton(_currentVolume <= 0.001, primaryAccent),
        ],
      ),
    );
  }

  // ─── Style 2: Cyber Fluid Capsule (Neon) ────────────────────────────────
  Widget _buildFluidSlider(BuildContext context) {
    final appColors = context.appColors;
    final primaryAccent = appColors.primaryAccent;
    final pct = (_lvl * 100).round();
    final volumePct = (_lvl / _scale).clamp(0.0, 1.0);
    final isMuted = _currentVolume <= 0.001;
    const capsuleHeight = 195.0;
    const capsuleWidth = 48.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // ── 1. Top Cyber HUD Pill (Clean Percentage & Static Mute) ──
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: isMuted
                ? const Color(0xFFD32F2F)
                : Colors.black.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isMuted
                  ? const Color(0xFFFF5252)
                  : primaryAccent.withValues(alpha: 0.5),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: isMuted
                    ? const Color(0xFFD32F2F).withValues(alpha: 0.5)
                    : primaryAccent.withValues(alpha: 0.25),
                blurRadius: 12,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Text(
            isMuted ? tr.tMuted : '$pct%',
            style: AppTypography.inter(
              fontSize: isMuted ? 10 : 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
              color: Colors.white,
            ).copyWith(decoration: TextDecoration.none),
          ),
        ),
        const SizedBox(height: 8),

        // ── 2. The Liquid Plasma Capsule Tube ──
        GestureDetector(
          onVerticalDragStart: (_) {
            _isInteracting = true;
            _hideTimer?.cancel();
          },
          onVerticalDragUpdate: (details) {
            _updateFluidVolumeFromDrag(
              details.localPosition.dy,
              capsuleHeight,
            );
          },
          onVerticalDragEnd: (_) {
            _isInteracting = false;
            _scheduleHide();
          },
          onVerticalDragCancel: () {
            _isInteracting = false;
            _scheduleHide();
          },
          onTapDown: (details) {
            _isInteracting = true;
            _updateFluidVolumeFromDrag(
              details.localPosition.dy,
              capsuleHeight,
            );
          },
          onTapUp: (_) {
            _isInteracting = false;
            _scheduleHide();
          },
          child: _splitTrack(capsuleHeight, (primaryAccent) => Container(
            width: capsuleWidth,
            height: capsuleHeight,
            decoration: BoxDecoration(
              color: isMuted ? const Color(0xFF1E1012) : null,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: isMuted
                    ? const Color(0xFFE53935)
                    : primaryAccent.withValues(alpha: 0.45),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: isMuted
                      ? const Color(0xFFB71C1C).withValues(alpha: 0.35)
                      : Colors.black.withValues(alpha: 0.55),
                  blurRadius: 22,
                  offset: const Offset(0, 6),
                ),
                if (!isMuted)
                  BoxShadow(
                    color: primaryAccent.withValues(alpha: 0.25),
                    blurRadius: 18,
                    spreadRadius: -2,
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    // Base Dark Liquid Chamber
                    Container(
                      color: isMuted
                          ? const Color(0xFF160B0D)
                          : const Color(0xE00A0E17),
                    ),

                    // Laser-etched Studio Graduation Ticks
                    Positioned(
                      right: 5,
                      top: 18,
                      bottom: 18,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(7, (index) {
                          final isMajor =
                              index == 0 || index == 3 || index == 6;
                          return Container(
                            width: isMajor ? 5.5 : 3.0,
                            height: 1.2,
                            decoration: BoxDecoration(
                              color: isMajor
                                  ? Colors.white.withValues(alpha: 0.35)
                                  : Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(1),
                            ),
                          );
                        }),
                      ),
                    ),

                    // Animated Liquid Plasma Fill
                    FractionallySizedBox(
                      alignment: Alignment.bottomCenter,
                      heightFactor: volumePct,
                      widthFactor: 1.0,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 60),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: isMuted
                                ? [
                                    const Color(0xFFB71C1C).withValues(alpha: 0.5),
                                    const Color(0xFFE53935),
                                  ]
                                : [
                                    primaryAccent.withValues(alpha: 0.4),
                                    primaryAccent.withValues(alpha: 0.8),
                                    primaryAccent,
                                  ],
                            stops: isMuted
                                ? const [0.0, 1.0]
                                : const [0.0, 0.65, 1.0],
                          ),
                        ),
                      ),
                    ),

                    // Luminous Surface Meniscus / Plasma Wave Line
                    if (volumePct > 0.02)
                      Positioned(
                        bottom: (capsuleHeight * volumePct - 2.5).clamp(
                          0.0,
                          capsuleHeight - 4.0,
                        ),
                        left: 4,
                        right: 4,
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            gradient: LinearGradient(
                              colors: isMuted
                                  ? [
                                      const Color(0xFFFF8A80),
                                      const Color(0xFFFF5252),
                                      const Color(0xFFFF8A80),
                                    ]
                                  : [
                                      Colors.white.withValues(alpha: 0.2),
                                      Colors.white,
                                      primaryAccent,
                                      Colors.white,
                                      Colors.white.withValues(alpha: 0.2),
                                    ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: isMuted
                                    ? const Color(0xFFFF5252).withValues(alpha: 0.9)
                                    : Colors.white.withValues(alpha: 0.95),
                                blurRadius: 6,
                                spreadRadius: 1,
                              ),
                              BoxShadow(
                                color: isMuted
                                    ? const Color(0xFFD32F2F)
                                    : primaryAccent,
                                blurRadius: 10,
                                spreadRadius: 1.5,
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Vertical Cylindrical Glass Sheen (3D depth reflection)
                    Positioned(
                      top: 12,
                      bottom: 12,
                      left: 6,
                      child: Container(
                        width: 2.5,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.45),
                              Colors.white.withValues(alpha: 0.15),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Floating Center Acoustic Glyph
                    Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Icon(
                          isMuted
                              ? Icons.volume_off_rounded
                              : volumePct < 0.33
                                  ? Icons.volume_mute_rounded
                                  : volumePct < 0.66
                                      ? Icons.volume_down_rounded
                                      : Icons.volume_up_rounded,
                          key: ValueKey<int>(
                            isMuted
                                ? 0
                                : volumePct < 0.33
                                    ? 1
                                    : volumePct < 0.66
                                        ? 2
                                        : 3,
                          ),
                          size: 22,
                          color: isMuted
                              ? const Color(0xFFFF5252)
                              : (volumePct > 0.52
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.9)),
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.5),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )),
        ),
        const SizedBox(height: 8),

        // ── 3. Tactile Mute Dial Button ──
        _buildBottomMuteButton(isMuted, primaryAccent),
      ],
    );
  }

  // ─── Style 3: Audio Spectrum Waves (Sleek Studio EQ) ───────────────────
  Widget _buildSpectrumSlider(BuildContext context) {
    final appColors = context.appColors;
    final primaryAccent = appColors.primaryAccent;
    final pct = (_lvl * 100).round();
    final volumePct = (_lvl / _scale).clamp(0.0, 1.0);
    final isMuted = _currentVolume <= 0.001;
    const boxHeight = 195.0;
    const boxWidth = 48.0;

    // 5 harmonic frequency bars for a sleek, compact profile
    const barMultipliers = [0.65, 0.95, 1.0, 0.88, 0.70];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildTopHudBadge(pct, isMuted, primaryAccent),
        const SizedBox(height: 8),

        // Spectrum Equalizer Frame (48px sleek width)
        GestureDetector(
          onVerticalDragStart: (_) {
            _isInteracting = true;
            _hideTimer?.cancel();
          },
          onVerticalDragUpdate: (details) {
            _updateFluidVolumeFromDrag(
              details.localPosition.dy,
              boxHeight,
            );
          },
          onVerticalDragEnd: (_) {
            _isInteracting = false;
            _scheduleHide();
          },
          onVerticalDragCancel: () {
            _isInteracting = false;
            _scheduleHide();
          },
          onTapDown: (details) {
            _isInteracting = true;
            _updateFluidVolumeFromDrag(
              details.localPosition.dy,
              boxHeight,
            );
          },
          onTapUp: (_) {
            _isInteracting = false;
            _scheduleHide();
          },
          child: _splitTrack(boxHeight, (primaryAccent) => Container(
            width: boxWidth,
            height: boxHeight,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            decoration: BoxDecoration(
              color: isMuted
                  ? const Color(0xFF1E1012)
                  : const Color(0xF00D111A),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isMuted
                    ? const Color(0xFFE53935)
                    : primaryAccent.withValues(alpha: 0.45),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                ),
                if (!isMuted)
                  BoxShadow(
                    color: primaryAccent.withValues(alpha: 0.2),
                    blurRadius: 14,
                    spreadRadius: -2,
                  ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, boxConstraints) {
                final availableHeight = boxConstraints.maxHeight;
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(5, (i) {
                    final mult = barMultipliers[i];
                    final targetH = isMuted
                        ? 4.0
                        : (availableHeight * (volumePct * mult)).clamp(5.0, availableHeight);

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 70),
                      width: 4.5,
                      height: targetH,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2.5),
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: isMuted
                              ? [
                                  const Color(0xFFB71C1C),
                                  const Color(0xFFFF5252),
                                ]
                              : [
                                  primaryAccent.withValues(alpha: 0.5),
                                  primaryAccent,
                                  Colors.white,
                                ],
                          stops: isMuted
                              ? const [0.0, 1.0]
                              : const [0.0, 0.75, 1.0],
                        ),
                        boxShadow: isMuted
                            ? null
                            : [
                                BoxShadow(
                                  color: primaryAccent.withValues(alpha: 0.45),
                                  blurRadius: 5,
                                  spreadRadius: 1,
                                ),
                              ],
                      ),
                    );
                  }),
                );
              },
            ),
          )),
        ),
        const SizedBox(height: 8),

        _buildBottomMuteButton(isMuted, primaryAccent),
      ],
    );
  }

  // ─── Style 4: Dot Matrix Glyph (Nothing OS / Retro-Cyber) ───────────────
  Widget _buildGlyphMatrixSlider(BuildContext context) {
    final appColors = context.appColors;
    final primaryAccent = appColors.primaryAccent;
    final pct = (_lvl * 100).round();
    final volumePct = (_lvl / _scale).clamp(0.0, 1.0);
    final isMuted = _currentVolume <= 0.001;
    const boxHeight = 195.0;
    const boxWidth = 46.0;
    const rowCount = 12;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildTopHudBadge(pct, isMuted, primaryAccent),
        const SizedBox(height: 8),

        // Dot Matrix Frame (12 rows of dual LED diodes)
        GestureDetector(
          onVerticalDragStart: (_) {
            _isInteracting = true;
            _hideTimer?.cancel();
          },
          onVerticalDragUpdate: (details) {
            _updateFluidVolumeFromDrag(
              details.localPosition.dy,
              boxHeight,
            );
          },
          onVerticalDragEnd: (_) {
            _isInteracting = false;
            _scheduleHide();
          },
          onVerticalDragCancel: () {
            _isInteracting = false;
            _scheduleHide();
          },
          onTapDown: (details) {
            _isInteracting = true;
            _updateFluidVolumeFromDrag(
              details.localPosition.dy,
              boxHeight,
            );
          },
          onTapUp: (_) {
            _isInteracting = false;
            _scheduleHide();
          },
          child: _splitTrack(boxHeight, (primaryAccent) => Container(
            width: boxWidth,
            height: boxHeight,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              color: isMuted
                  ? const Color(0xFF1E1012)
                  : const Color(0xF00C0F17),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isMuted
                    ? const Color(0xFFE53935)
                    : primaryAccent.withValues(alpha: 0.45),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                ),
                if (!isMuted)
                  BoxShadow(
                    color: primaryAccent.withValues(alpha: 0.2),
                    blurRadius: 14,
                    spreadRadius: -2,
                  ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(rowCount, (rowIndex) {
                // Top row is index 0 (100%), bottom row is index 11 (0%)
                final threshold = (rowCount - 1 - rowIndex) / (rowCount - 1);
                final isActive = !isMuted && (volumePct >= threshold * 0.95);

                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildLedDot(isActive, isMuted, primaryAccent),
                    const SizedBox(width: 8),
                    _buildLedDot(isActive, isMuted, primaryAccent),
                  ],
                );
              }),
            ),
          )),
        ),
        const SizedBox(height: 8),

        _buildBottomMuteButton(isMuted, primaryAccent),
      ],
    );
  }

  Widget _buildLedDot(bool isActive, bool isMuted, Color primaryAccent) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      width: 6.5,
      height: 6.5,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isMuted
            ? const Color(0xFFFF5252).withValues(alpha: 0.3)
            : (isActive ? Colors.white : Colors.white.withValues(alpha: 0.12)),
        boxShadow: isActive && !isMuted
            ? [
                BoxShadow(
                  color: primaryAccent,
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
                const BoxShadow(
                  color: Colors.white,
                  blurRadius: 3,
                ),
              ]
            : null,
      ),
    );
  }

  // ─── Style 5: Sonic Waveform Strip (DAW Audio Workstation) ───────────────
  Widget _buildSonicWaveSlider(BuildContext context) {
    final appColors = context.appColors;
    final primaryAccent = appColors.primaryAccent;
    final pct = (_lvl * 100).round();
    final volumePct = (_lvl / _scale).clamp(0.0, 1.0);
    final isMuted = _currentVolume <= 0.001;
    const boxHeight = 195.0;
    const boxWidth = 48.0;

    // 14 horizontal acoustic envelope bars with varied sound frequencies
    const waveWidths = [
      12.0, 18.0, 26.0, 32.0, 24.0, 30.0, 34.0,
      28.0, 22.0, 32.0, 26.0, 20.0, 16.0, 10.0,
    ];
    final totalBars = waveWidths.length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildTopHudBadge(pct, isMuted, primaryAccent),
        const SizedBox(height: 8),

        // Waveform Strip
        GestureDetector(
          onVerticalDragStart: (_) {
            _isInteracting = true;
            _hideTimer?.cancel();
          },
          onVerticalDragUpdate: (details) {
            _updateFluidVolumeFromDrag(
              details.localPosition.dy,
              boxHeight,
            );
          },
          onVerticalDragEnd: (_) {
            _isInteracting = false;
            _scheduleHide();
          },
          onVerticalDragCancel: () {
            _isInteracting = false;
            _scheduleHide();
          },
          onTapDown: (details) {
            _isInteracting = true;
            _updateFluidVolumeFromDrag(
              details.localPosition.dy,
              boxHeight,
            );
          },
          onTapUp: (_) {
            _isInteracting = false;
            _scheduleHide();
          },
          child: _splitTrack(boxHeight, (primaryAccent) => Container(
            width: boxWidth,
            height: boxHeight,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
            decoration: BoxDecoration(
              color: isMuted
                  ? const Color(0xFF1E1012)
                  : const Color(0xF00B0E16),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isMuted
                    ? const Color(0xFFE53935)
                    : primaryAccent.withValues(alpha: 0.45),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                ),
                if (!isMuted)
                  BoxShadow(
                    color: primaryAccent.withValues(alpha: 0.2),
                    blurRadius: 14,
                    spreadRadius: -2,
                  ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(totalBars, (i) {
                // Top bar is index 0, bottom is totalBars - 1
                final threshold = (totalBars - 1 - i) / (totalBars - 1);
                final isActive = !isMuted && (volumePct >= threshold * 0.95);

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 60),
                  width: waveWidths[i],
                  height: 3.5,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    color: isMuted
                        ? const Color(0xFFB71C1C).withValues(alpha: 0.4)
                        : (isActive
                            ? (i == ((1.0 - volumePct) * (totalBars - 1)).round()
                                ? Colors.white
                                : primaryAccent)
                            : Colors.white.withValues(alpha: 0.12)),
                    boxShadow: isActive && !isMuted
                        ? [
                            BoxShadow(
                              color: primaryAccent.withValues(alpha: 0.7),
                              blurRadius: 5,
                              spreadRadius: 0.5,
                            ),
                          ]
                        : null,
                  ),
                );
              }),
            ),
          )),
        ),
        const SizedBox(height: 8),

        _buildBottomMuteButton(isMuted, primaryAccent),
      ],
    );
  }

  // ─── Shared Top HUD Badge ────────────────────────────────────────────────
  Widget _buildTopHudBadge(int pct, bool isMuted, Color primaryAccent) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4.5),
      decoration: BoxDecoration(
        color: isMuted
            ? const Color(0xFFD32F2F)
            : Colors.black.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMuted
              ? const Color(0xFFFF5252)
              : primaryAccent.withValues(alpha: 0.5),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isMuted
                ? const Color(0xFFD32F2F).withValues(alpha: 0.5)
                : primaryAccent.withValues(alpha: 0.25),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Text(
        isMuted ? tr.tMuted : '$pct%',
        style: AppTypography.inter(
          fontSize: isMuted ? 10 : 12,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
          color: Colors.white,
        ).copyWith(decoration: TextDecoration.none),
      ),
    );
  }

  // ─── Shared Tactile Mute Button ──────────────────────────────────────────
  Widget _buildBottomMuteButton(bool isMuted, Color primaryAccent) {
    return GestureDetector(
      onTap: _toggleMute,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isMuted
              ? const Color(0xFFD32F2F)
              : Colors.black.withValues(alpha: 0.75),
          border: Border.all(
            color: isMuted
                ? const Color(0xFFFF5252)
                : primaryAccent.withValues(alpha: 0.4),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: isMuted
                  ? const Color(0xFFD32F2F).withValues(alpha: 0.45)
                  : Colors.black.withValues(alpha: 0.35),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            size: 17,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
