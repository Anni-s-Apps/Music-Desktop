import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
/// A sleek, unboxed global pull-to-refresh widget for AniPlix that smoothly displaces
/// page content downward, features an active-task-style flat fill progress overlay during
/// actual refresh (0% to 100% over 5s), a clean bottom separator, and the loading Lottie animation.
///
/// Guaranteed to never get stuck, with smooth gesture handling across Clamping and Bouncing physics.
class GlobalPullRefresh extends StatefulWidget {
  final Widget child;
  final Future<void> Function() onRefresh;
  final String? idleText;
  final String? releaseText;
  final String? refreshingText;
  final bool enabled;
  final double triggerDistance;
  final double headerHeight;
  final Duration minRefreshDuration;

  const GlobalPullRefresh({
    super.key,
    required this.child,
    required this.onRefresh,
    this.idleText,
    this.releaseText,
    this.refreshingText,
    this.enabled = true,
    this.triggerDistance = 56.0,
    this.headerHeight = 52.0,
    this.minRefreshDuration = const Duration(seconds: 5),
  });

  @override
  State<GlobalPullRefresh> createState() => _GlobalPullRefreshState();
}

class _GlobalPullRefreshState extends State<GlobalPullRefresh>
    with TickerProviderStateMixin {
  AnimationController? _snapController;
  AnimationController? _refreshProgressController;
  Animation<double>? _snapAnimation;

  double _currentPullDistance = 0.0;
  bool _isRefreshing = false;
  bool _isDragging = false;
  bool _hasTriggeredHaptic = false;
  Timer? _safetyTimeoutTimer;

  AnimationController get _effectiveSnapController {
    if (_snapController == null) {
      _snapController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 280),
      );
      _snapController!.addListener(() {
        if (_snapAnimation != null && mounted) {
          final val = _snapAnimation!.value;
          if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks ||
              SchedulerBinding.instance.schedulerPhase == SchedulerPhase.midFrameMicrotasks) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                setState(() {
                  _currentPullDistance = val;
                });
              }
            });
          } else {
            setState(() {
              _currentPullDistance = val;
            });
          }
        }
      });
    }
    return _snapController!;
  }

  AnimationController get _effectiveProgressController {
    _refreshProgressController ??= AnimationController(
      vsync: this,
      duration: widget.minRefreshDuration,
    );
    return _refreshProgressController!;
  }

  @override
  void initState() {
    super.initState();
    _effectiveSnapController;
    _effectiveProgressController;
  }

  @override
  void didUpdateWidget(GlobalPullRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && (_isRefreshing || _currentPullDistance > 0)) {
      _finishRefresh();
    }
    if (widget.minRefreshDuration != oldWidget.minRefreshDuration) {
      _refreshProgressController?.duration = widget.minRefreshDuration;
    }
  }

  @override
  void dispose() {
    _safetyTimeoutTimer?.cancel();
    _safetyTimeoutTimer = null;
    _snapController?.dispose();
    _refreshProgressController?.dispose();
    super.dispose();
  }

  void _animateTo(double targetValue, {int durationMs = 280, VoidCallback? onComplete}) {
    void execute() {
      if (!mounted) return;
      _effectiveSnapController.stop();
      _snapAnimation = Tween<double>(
        begin: _currentPullDistance,
        end: targetValue,
      ).animate(
        CurvedAnimation(
          parent: _effectiveSnapController,
          curve: Curves.easeOutCubic,
        ),
      );
      _effectiveSnapController.duration = Duration(milliseconds: durationMs);
      _effectiveSnapController.forward(from: 0.0).then((_) {
        if (mounted) {
          setState(() {
            _currentPullDistance = targetValue;
          });
          onComplete?.call();
        }
      }).catchError((_) {
        if (mounted) {
          setState(() {
            _currentPullDistance = targetValue;
          });
          onComplete?.call();
        }
      });
    }

    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks ||
        SchedulerBinding.instance.schedulerPhase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => execute());
    } else {
      execute();
    }
  }

  Future<void> _startRefresh() async {
    if (_isRefreshing || !mounted || !widget.enabled) return;

    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks ||
        SchedulerBinding.instance.schedulerPhase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startRefresh();
      });
      return;
    }

    setState(() {
      _isRefreshing = true;
      _isDragging = false;
    });

    // Reset and start smooth 5-second progress fill animation (0% -> 100%)
    _effectiveProgressController.reset();
    _effectiveProgressController.forward(from: 0.0);

    // Animate smoothly to locked header height
    _animateTo(widget.headerHeight, durationMs: 200);

    // Fail-safe timeout (8s max) to guarantee it never gets stuck
    _safetyTimeoutTimer?.cancel();
    _safetyTimeoutTimer = Timer(const Duration(seconds: 8), () {
      if (mounted && _isRefreshing) {
        _finishRefresh();
      }
    });

    try {
      await Future.wait([
        widget.onRefresh().timeout(
          const Duration(seconds: 8),
          onTimeout: () {},
        ),
        Future<void>.delayed(widget.minRefreshDuration),
      ]);
    } catch (e) {
      // Refresh error ignored to protect UI
      debugPrint('Error during GlobalPullRefresh onRefresh: $e');
    } finally {
      if (mounted) {
        _finishRefresh();
      }
    }
  }

  void _finishRefresh() {
    _safetyTimeoutTimer?.cancel();
    _safetyTimeoutTimer = null;

    if (!mounted) return;

    // Immediately unlock state and reset progress so no 100% stuck state can occur
    setState(() {
      _isRefreshing = false;
      _isDragging = false;
    });
    _effectiveProgressController.reset();

    // Collapse header back smoothly to 0
    _animateTo(0.0, durationMs: 250, onComplete: () {
      if (mounted) {
        setState(() {
          _currentPullDistance = 0.0;
        });
      }
    });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (!widget.enabled || _isRefreshing) return false;

    if (notification.depth != 0) return false;

    final metrics = notification.metrics;
    final isAtTop = metrics.extentBefore <= 0.0;

    if (notification is ScrollStartNotification) {
      if (isAtTop && notification.dragDetails != null) {
        _isDragging = true;
        _hasTriggeredHaptic = false;
        _effectiveSnapController.stop();
      }
    } else if (notification is ScrollUpdateNotification) {
      // If dragDetails is null, user released touch and physics is settling
      if (notification.dragDetails == null) {
        if (_isDragging || _currentPullDistance > 0) {
          _isDragging = false;
          _hasTriggeredHaptic = false;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (_currentPullDistance >= widget.triggerDistance) {
              _startRefresh();
            } else {
              _animateTo(0.0, durationMs: 200);
            }
          });
        }
        return false;
      }

      final delta = notification.scrollDelta ?? 0.0;
      if (isAtTop && (delta < 0 || _currentPullDistance > 0)) {
        _effectiveSnapController.stop();
        _isDragging = true;
        if (delta < 0) {
          // Smooth rubber-band dampening resistance
          final progress = (_currentPullDistance / (widget.triggerDistance * 2)).clamp(0.0, 1.0);
          final dampening = (0.75 - (progress * 0.35)).clamp(0.35, 0.75);
          final rawPull = _currentPullDistance + (delta.abs() * dampening);
          final clamped = rawPull.clamp(0.0, widget.triggerDistance * 1.5);
          if (!_hasTriggeredHaptic && clamped >= widget.triggerDistance) {
            _hasTriggeredHaptic = true;
            HapticFeedback.mediumImpact();
          }
          setState(() {
            _currentPullDistance = clamped;
          });
        } else if (delta > 0 && _currentPullDistance > 0) {
          final rawPull = (_currentPullDistance - (delta * 0.75)).clamp(0.0, widget.triggerDistance * 1.5);
          if (rawPull < widget.triggerDistance) {
            _hasTriggeredHaptic = false;
          }
          setState(() {
            _currentPullDistance = rawPull;
          });
        }
      }
    } else if (notification is OverscrollNotification) {
      if (notification.overscroll < 0 && notification.dragDetails != null) {
        _effectiveSnapController.stop();
        _isDragging = true;
        final progress = (_currentPullDistance / (widget.triggerDistance * 2)).clamp(0.0, 1.0);
        final dampening = (0.75 - (progress * 0.35)).clamp(0.35, 0.75);
        final rawPull = _currentPullDistance + (notification.overscroll.abs() * dampening);
        final clamped = rawPull.clamp(0.0, widget.triggerDistance * 1.5);
        if (!_hasTriggeredHaptic && clamped >= widget.triggerDistance) {
          _hasTriggeredHaptic = true;
          HapticFeedback.mediumImpact();
        }
        setState(() {
          _currentPullDistance = clamped;
        });
      }
    } else if (notification is UserScrollNotification) {
      if (notification.direction == ScrollDirection.idle) {
        if (_isDragging || _currentPullDistance > 0) {
          _isDragging = false;
          _hasTriggeredHaptic = false;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (_currentPullDistance >= widget.triggerDistance) {
              _startRefresh();
            } else {
              _animateTo(0.0, durationMs: 200);
            }
          });
        }
      } else if (notification.direction == ScrollDirection.forward && isAtTop) {
        _effectiveSnapController.stop();
        _isDragging = true;
      }
    } else if (notification is ScrollEndNotification) {
      if (_isDragging || _currentPullDistance > 0) {
        _isDragging = false;
        _hasTriggeredHaptic = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (_currentPullDistance >= widget.triggerDistance) {
            _startRefresh();
          } else {
            _animateTo(0.0, durationMs: 200);
          }
        });
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final cs = context.cs;

    final visibleHeight = _currentPullDistance.clamp(0.0, widget.headerHeight);
    final isTriggerMet = _currentPullDistance >= widget.triggerDistance;

    final String statusText;
    if (_isRefreshing) {
      statusText = widget.refreshingText ?? tr.tSyncingRefreshing;
    } else if (isTriggerMet) {
      statusText = widget.releaseText ?? tr.tReleaseToRefresh;
    } else {
      statusText = widget.idleText ?? tr.tPullDownToRefresh;
    }

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Stack(
        children: [
          Column(
            children: [
              // Expandable Push-Down Refresh Header (Flat, Unboxed, Seamless with Page)
              SizedBox(
                height: visibleHeight,
                child: visibleHeight > 0.0
                    ? ClipRect(
                        child: OverflowBox(
                          minHeight: widget.headerHeight,
                          maxHeight: widget.headerHeight,
                          alignment: Alignment.bottomCenter,
                          child: Opacity(
                            opacity: (visibleHeight / widget.headerHeight).clamp(0.0, 1.0),
                            child: _buildFlatRefreshHeader(
                              context,
                              colors,
                              cs,
                              isTriggerMet,
                              statusText,
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),

              // Main Child Content Below
              Expanded(child: widget.child),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFlatRefreshHeader(
    BuildContext context,
    AppColors colors,
    ColorScheme cs,
    bool isTriggerMet,
    String statusText,
  ) {
    return Container(
      width: double.infinity,
      height: widget.headerHeight,
      decoration: BoxDecoration(
        color: colors.surfaces.bgBase.withValues(alpha: 0.8),
        border: Border(
          bottom: BorderSide(
            color: cs.onSurface.withValues(alpha: 0.08),
            width: 1.0,
          ),
        ),
      ),
      child: Stack(
        children: [
          // ── Background Flat Active-Fill Progress (Fills ONLY during actual refresh) ──
          if (_isRefreshing)
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _effectiveProgressController,
                builder: (context, _) {
                  final progress = _effectiveProgressController.value.clamp(0.0, 1.0);
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progress,
                      heightFactor: 1.0,
                      child: Container(
                        color: colors.primaryAccent.withValues(alpha: 0.14),
                      ),
                    ),
                  );
                },
              ),
            ),

          // ── Foreground Content ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                // Labels (Left/Center)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isRefreshing
                                  ? Colors.green
                                  : (isTriggerMet
                                      ? colors.primaryAccent
                                      : colors.primaryAccent.withValues(alpha: 0.5)),
                            ),
                          ),
                          const SizedBox(width: 5),
                          if (_isRefreshing)
                            AnimatedBuilder(
                              animation: _effectiveProgressController,
                              builder: (context, _) {
                                final percent = (_effectiveProgressController.value * 100).toInt();
                                return Text(
                                  tr.tUpdatingLibraryStorage('$percent'),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: cs.onSurface.withValues(alpha: 0.55),
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                );
                              },
                            )
                          else
                            Text(
                              isTriggerMet ? tr.tReadyToSyncUpdate : tr.tAniplixSmartSync,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: cs.onSurface.withValues(alpha: 0.55),
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Right Side Lottie Animation
                SizedBox(
                  width: 38,
                  height: 38,
                  child: Lottie.asset(
                    'assets/animations/loading.json',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.0,
                        color: colors.primaryAccent,
                      ),
                    ),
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
