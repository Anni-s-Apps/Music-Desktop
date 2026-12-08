import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/services/player/palette_service.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';
import 'package:desktop_music_player/features/music_reels/widgets/reels_page_item.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class MusicReelsScreen extends StatefulWidget {
  const MusicReelsScreen({super.key});

  static Route route() => anniSheetRoute(const MusicReelsScreen());

  @override
  State<MusicReelsScreen> createState() => _MusicReelsScreenState();
}

class _MusicReelsScreenState extends State<MusicReelsScreen>
    with SingleTickerProviderStateMixin {
  StreamSubscription<MediaItem?>? _mediaItemSub;
  DateTime? _lastManualNavigation;
  bool _showLyricsOverlay = true;
  bool _showTapPlayPauseIcon = false;
  IconData _lastGestureIcon = AppIcons.play;

  int _current = 0;
  bool _hasVibratedThreshold = false;

  /// Non-null while a transition is happening (drag or animated).
  /// The card index we're transitioning FROM.
  int? _transFrom;

  /// The card index we're transitioning TO.
  int? _transTo;

  /// True only while the user is actively dragging (finger on screen).
  bool _isDragging = false;

  /// True while a snap-back animation is running (user released before 80 %).
  /// Keeps the CURRENT card on top so the retreating next card is hidden.
  bool _snappingBack = false;

  /// Cached queue so drag handlers can access it without needing the
  /// StreamBuilder context.
  List<MediaItem> _queue = [];

  /// Cached screen height, updated every build.
  double _screenH = 800;

  /// Y position where the current drag gesture started (in local coords).
  /// Used to compute the TOTAL drag distance, not just per-frame delta.
  double _dragStartY = 0;

  /// The animation controller drives the transition progress 0.0 → 1.0.
  /// During interactive drag, its value is set directly (no duration).
  /// On release, it's animated to 1.0 (complete) or 0.0 (snap back).
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    final player = context.read<PlayerProvider>();
    _current = player.aniplixPlayer.currentPlayingIdx;
    _queue = player.aniplixPlayer.queue.value;

    _ctrl = AnimationController(vsync: this);
    _ctrl.addStatusListener(_onAnimStatus);

    _initAutoScroll(player);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _warmAround(player, _current);
    });
  }

  /// Web-style prefetch: while the user watches reel N, the stream URLs of the
  /// next reels are resolved/warmed and their artwork + palette are cached, so
  /// the swipe lands on a card that is already painted.
  void _warmAround(PlayerProvider player, int idx) {
    if (_queue.isEmpty) return;
    player.aniplixPlayer.prefetchAround(idx, ahead: 2);
    for (var k = 1; k <= 2; k++) {
      final i = idx + k;
      if (i < 0 || i >= _queue.length) break;
      final model = mediaItem2MediaItemModel(_queue[i]);
      final art = model.artUri?.toString() ?? '';
      if (art.isEmpty || !art.startsWith('http')) continue;
      final low = formatImgURL(art, ImageQuality.low);
      // Palette (also decodes + caches the small artwork) and the card artwork.
      unawaited(ArtworkPaletteService.getColorFromArtwork(low, isDark: true));
      if (mounted) {
        final media = MediaQuery.maybeOf(context);
        final w = media != null
            ? (media.size.width * media.devicePixelRatio).round().clamp(256, 1080)
            : 720;
        precacheImage(
          ResizeImage.resizeIfNeeded(w, null, CachedNetworkImageProvider(formatImgURL(art, ImageQuality.high))),
          context,
        ).catchError((_) {});
      }
    }
  }

  void _onAnimStatus(AnimationStatus s) {
    debugPrint('[Reels] ── AnimStatus: $s | current=$_current from=$_transFrom to=$_transTo snapping=$_snappingBack ctrl=${_ctrl.value.toStringAsFixed(3)}');
    if (!mounted) return;

    if (s == AnimationStatus.completed) {
      // SAFETY GUARD: If we're snapping back, 'completed' is a spurious Flutter
      // edge-case caused by direct _ctrl.value assignment during drag. DO NOT
      // commit _current = _transTo in this case — the song must NOT change.
      if (_snappingBack) {
        debugPrint('[Reels]    ⚠️ Spurious completed during snap-back! Resetting, song stays at $_current');
        setState(() {
          _transFrom = null;
          _transTo = null;
          _isDragging = false;
          _snappingBack = false;
          // _current is intentionally NOT changed
        });
        _ctrl.value = 0; // fires dismissed (harmless since state is already cleared)
        return;
      }

      // Legitimate transition finished → commit the new current index.
      final committed = _transTo ?? _current;
      debugPrint('[Reels]    completed → _current: $_current ➔ $committed');
      _warmAround(context.read<PlayerProvider>(), committed);
      setState(() {
        _current = committed;
        _transFrom = null;
        _transTo = null;
        _isDragging = false;
        _snappingBack = false;
      });
      _ctrl.value = 0;
    } else if (s == AnimationStatus.dismissed) {
      // Snap-back finished → stay on current.
      debugPrint('[Reels]    dismissed → staying at current=$_current');
      setState(() {
        _transFrom = null;
        _transTo = null;
        _isDragging = false;
        _snappingBack = false;
      });
    }
  }

  /// Listen for player-driven track changes (auto-next, etc.) and animate.
  void _initAutoScroll(PlayerProvider player) {
    _mediaItemSub = player.aniplixPlayer.mediaItem.listen((item) {
      if (item == null || !mounted) return;
      // NOTE: no "is loading" guard any more. prepare4play() publishes the new
      // mediaItem and flags loading in the same tick, so that guard swallowed
      // every automatic advance: the song changed but the reel (card, title,
      // artist, lyrics) stayed on the old item.
      final manual = _lastManualNavigation;
      if (manual != null &&
          DateTime.now().difference(manual) < const Duration(milliseconds: 500)) {
        return;
      }
      final queue = player.aniplixPlayer.queue.value;
      final idx = queue.indexWhere((q) => q.id == item.id);
      if (idx == -1 || idx == _current) return;
      if (_transFrom != null) return;
      setState(() {
        _transFrom = _current;
        _transTo = idx;
      });
      _ctrl.animateTo(
        1.0,
        duration: const Duration(milliseconds: 550),
        curve: const Cubic(0.22, 0.9, 0.2, 1.0),
      );
    });
  }

  @override
  void dispose() {
    _mediaItemSub?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  // ── Drag handlers ─────────────────────────────────────────────────────────

  void _onDragStart(DragStartDetails d) {
    // Record where the finger landed so we can compute total distance later.
    _dragStartY = d.localPosition.dy;
    _hasVibratedThreshold = false;
    debugPrint('[Reels] ── DragStart at y=${d.localPosition.dy.toStringAsFixed(1)}, current=$_current');
  }

  void _onDragUpdate(DragUpdateDetails d, PlayerProvider player) {
    // Don't interfere with a programmatic (non-drag) animation.
    if (_transFrom != null && !_isDragging) return;

    // Total vertical distance the finger has travelled since drag started.
    final totalDy = d.localPosition.dy - _dragStartY;

    if (!_isDragging) {
      // Need at least 8 px total movement to lock in a direction.
      if (totalDy.abs() < 8) return;

      final targetIdx = totalDy < 0 ? _current + 1 : _current - 1;
      if (targetIdx < 0 || targetIdx >= _queue.length) return;

      // Start the drag — set state so build() picks up from/to.
      setState(() {
        _transFrom = _current;
        _transTo = targetIdx;
        _isDragging = true;
      });
      _ctrl.value = 0;
      _hasVibratedThreshold = false;
      debugPrint('[Reels] ── DragLocked: from=$_current to=$targetIdx (totalDy=${totalDy.toStringAsFixed(1)})');
    }

    // Map total drag distance → animation progress [0, 1].
    // The card tracks the finger 1-to-1 across the whole screen height.
    final goingNext = _transTo! > _current;
    final rawProgress = goingNext
        ? (-totalDy / _screenH)   // swipe UP  = positive progress
        : (totalDy / _screenH);   // swipe DOWN = positive progress
    _ctrl.value = rawProgress.clamp(0.0, 1.0);

    // Haptic feedback logic
    final progress = _ctrl.value;
    const threshold = 0.35;
    if (progress >= threshold && !_hasVibratedThreshold) {
      HapticFeedback.lightImpact();
      _hasVibratedThreshold = true;
    } else if (progress < threshold && _hasVibratedThreshold) {
      HapticFeedback.lightImpact();
      _hasVibratedThreshold = false;
    }
  }

  void _onDragEnd(DragEndDetails d, PlayerProvider player) {
    if (_transFrom == null || _transTo == null) return;

    final progress = _ctrl.value;
    _isDragging = false;
    _hasVibratedThreshold = false;

    final velocity = d.primaryVelocity ?? 0;
    final goingNext = _transTo! > _transFrom!;
    final isFlick = (velocity < -280 && goingNext) || (velocity > 280 && !goingNext);

    // Complete if user dragged ≥ 30 % of screen height OR performed a velocity flick.
    if (progress >= 0.30 || isFlick) {
      debugPrint('[Reels]    ✅ COMPLETE → song changes to index $_transTo (flick: $isFlick)');
      _snappingBack = false;
      _lastManualNavigation = DateTime.now();
      player.aniplixPlayer.skipToQueueItem(_transTo!);
      // Auto-prefetch related songs as we approach the end of queue for an endless discovery experience
      if (_transTo! >= _queue.length - 2) {
        player.aniplixPlayer.check4RelatedSongs();
      }
      final remaining = 1.0 - progress;
      _ctrl.animateTo(
        1.0,
        duration: Duration(
          milliseconds: (remaining * 400).toInt().clamp(60, 400),
        ),
        curve: const Cubic(0.22, 0.9, 0.2, 1.0),
      );
    } else {
      // ── Snap back — current card comes to top IMMEDIATELY ──
      debugPrint('[Reels]    ↩️  SNAP BACK (${(progress * 100).toStringAsFixed(1)}% < 35%) → song stays at $_current');
      // setState so build() re-runs NOW and topCard switches to _current
      setState(() {
        _snappingBack = true;
      });
      if (progress < 0.001) {
        setState(() {
          _transFrom = null;
          _transTo = null;
          _snappingBack = false;
        });
        return;
      }
      _ctrl.animateTo(
        0.0,
        duration: Duration(
          // Proportional to how far they got — slow, satisfying snap-back
          milliseconds: (progress * 500).toInt().clamp(150, 500),
        ),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _onDragCancel() {
    if (_transFrom == null) return;
    _isDragging = false;
    _snappingBack = true;
    _hasVibratedThreshold = false;
    debugPrint('[Reels] ── DragCancel: snapping back to $_current');
    final progress = _ctrl.value;
    if (progress < 0.001) {
      setState(() {
        _transFrom = null;
        _transTo = null;
        _snappingBack = false;
      });
    } else {
      _ctrl.animateTo(
        0.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  // ── Programmatic navigation (from queue sheet) ────────────────────────────

  void _navigateTo(PlayerProvider player, int newIndex) {
    if (_transFrom != null) return;
    if (newIndex < 0 || newIndex >= _queue.length) return;
    _lastManualNavigation = DateTime.now();
    setState(() {
      _transFrom = _current;
      _transTo = newIndex;
    });
    player.aniplixPlayer.skipToQueueItem(newIndex);
    _ctrl.animateTo(
      1.0,
      duration: const Duration(milliseconds: 550),
      curve: const Cubic(0.22, 0.9, 0.2, 1.0),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  void _triggerTapFeedback(IconData icon) {
    debugPrint('[Reels Feedback] 🎯 _triggerTapFeedback called with icon=$icon');
    setState(() {
      _lastGestureIcon = icon;
      _showTapPlayPauseIcon = true;
    });
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _showTapPlayPauseIcon = false);
    });
  }

  /// Compute the settled transform for [cardIdx] when [refCurrent] is front.
  ///
  ///  diff == 0  →  front, full size
  ///  diff  < 0  →  past card, peeks behind (−20 px × depth, scale −3 % × depth)
  ///  diff  > 0  →  future card, hidden below screen
  ({double offsetY, double scale}) _settled(
      int cardIdx, int refCurrent, double screenH) {
    final diff = cardIdx - refCurrent;
    if (diff == 0) return (offsetY: 0.0, scale: 1.0);
    if (diff < 0) {
      final depth = (-diff).clamp(0, 5).toDouble();
      return (offsetY: -20.0 * depth, scale: 1.0 - 0.03 * depth);
    }
    return (offsetY: screenH, scale: 1.0);
  }

  void _showUpNextSheet(BuildContext context, PlayerProvider player) {
    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.40,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: context.appColors.cardBgColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: Column(
                children: [
                  SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.appColors.borderColorSubtle,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                    child: Row(
                      children: [
                        AppIcon(AppIcons.queue,
                            color: context.appColors.primaryAccent),
                        SizedBox(width: 10),
                        Text(
                          tr.tReelsQueue,
                          style: TextStyle(
                            color: context.appColors.textPrimaryColor,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: AppIcon(AppIcons.close, color: context.appColors.textPrimaryColor),
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: StreamBuilder<List<MediaItem>>(
                      stream: player.aniplixPlayer.queue,
                      builder: (context, snapshot) {
                        final queue = snapshot.data ?? [];
                        if (queue.isEmpty) {
                          return Center(
                            child: Text(
                              tr.tQueueIsEmpty,
                              style: TextStyle(color: context.appColors.textSecondaryColor),
                            ),
                          );
                        }
                        return ListView.builder(
                          controller: scrollController,
                          itemCount: queue.length,
                          itemBuilder: (context, index) {
                            final item = queue[index];
                            final songModel = mediaItem2MediaItemModel(item);
                            final isCurrent = index == _current;
                            return Container(
                              color: isCurrent
                                  ? context.appColors.primaryAccent
                                      .withValues(alpha: 0.15)
                                  : null,
                              child: SongTile(
                                song: songModel,
                                compact: true,
                                onTap: () {
                                  _navigateTo(player, index);
                                  Navigator.pop(sheetContext);
                                },
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // read: the stream builders below drive the updates; watching the provider
    // rebuilt the whole reel stack on every sleep-timer tick.
    final player = context.read<PlayerProvider>();
    _screenH = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: Colors.black,
      body: StreamBuilder<List<MediaItem>>(
        stream: player.aniplixPlayer.queue,
        builder: (context, queueSnap) {
          _queue = queueSnap.data ?? [];

          if (_queue.isEmpty) {
            return Center(
              child: Text(
                tr.tNoMusicInQueue,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
              ),
            );
          }

          final from = _transFrom;
          final to = _transTo;

          // Determine which card indices to render:
          //   • Up to 4 past cards (visible peeking behind current)
          //   • Current card
          //   • 1 upcoming card (hidden below, ready to slide in)
          //   • Any extra indices involved in the current transition
          final indices = <int>{};
          for (int i = (_current - 4).clamp(0, _queue.length - 1);
              i <= (_current + 1).clamp(0, _queue.length - 1);
              i++) {
            indices.add(i);
          }
          if (from != null) {
            for (int i = (from - 4).clamp(0, _queue.length - 1);
                i <= (from + 1).clamp(0, _queue.length - 1);
                i++) {
              indices.add(i);
            }
          }
          if (to != null) indices.add(to);

          // Paint order depends on transition direction:
          //   Going NEXT → incoming (to) card on TOP (slides up over current)
          //   Snap-back  → _current card on TOP immediately (hides retreating card)
          //   Going PREV → current/outgoing (from) card on TOP
          //   No transition → current card on top.
          final topCard = (!_snappingBack && from != null && to != null && to > from)
              ? to       // going next (forward): incoming on top
              : _current; // snap-back / going prev / settled: current on top

          // Cards that need real content: the current reel and the ones in a swipe.
          final live = <int>{_current, ?from, ?to};

          final sorted = indices.toList()
            ..sort((a, b) {
              if (a == topCard && b != topCard) return 1;
              if (b == topCard && a != topCard) return -1;
              return a.compareTo(b);
            });

          return Listener(
            onPointerSignal: (event) {
              if (event is PointerScrollEvent && _transFrom == null && !_isDragging) {
                final now = DateTime.now();
                if (_lastManualNavigation != null &&
                    now.difference(_lastManualNavigation!) <
                        const Duration(milliseconds: 420)) {
                  return;
                }
                if (event.scrollDelta.dy > 12 && _current < _queue.length - 1) {
                  _lastManualNavigation = now;
                  player.aniplixPlayer.skipToQueueItem(_current + 1);
                  if (_current + 1 >= _queue.length - 2) {
                    player.aniplixPlayer.check4RelatedSongs();
                  }
                } else if (event.scrollDelta.dy < -12 && _current > 0) {
                  _lastManualNavigation = now;
                  player.aniplixPlayer.skipToQueueItem(_current - 1);
                }
              }
            },
            child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onVerticalDragStart: _onDragStart,
            onVerticalDragUpdate: (d) => _onDragUpdate(d, player),
            onVerticalDragEnd: (d) => _onDragEnd(d, player),
            onVerticalDragCancel: _onDragCancel,
            child: Stack(
              children: [
                // ── Card stack ──────────────────────────────────────────
                for (final i in sorted)
                  AnimatedBuilder(
                    key: ValueKey(i), // ← Crucial: prevents Flutter from mixing up card states when sorted reorders
                    animation: _ctrl,
                    builder: (ctx, child) {
                      final double offsetY, scale;
                      final t = _ctrl.value;

                      if (from != null && to != null) {
                        // Interpolate: settled-at-from → settled-at-to
                        final s0 = _settled(i, from, _screenH);
                        final s1 = _settled(i, to, _screenH);
                        offsetY = s0.offsetY + (s1.offsetY - s0.offsetY) * t;
                        scale = s0.scale + (s1.scale - s0.scale) * t;
                      } else {
                        final s = _settled(i, _current, _screenH);
                        offsetY = s.offsetY;
                        scale = s.scale;
                      }

                      return Transform.translate(
                        offset: Offset(0, offsetY),
                        child: Transform.scale(
                          scale: scale.clamp(0.0, 1.0),
                          alignment: Alignment.topCenter,
                          child: Container(
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(28),
                              ),
                              // A blurred shadow on every card is a saveLayer per
                              // frame: only draw it while cards are moving.
                              boxShadow: (from != null && to != null)
                                  ? const [
                                      BoxShadow(
                                        color: Colors.black54,
                                        blurRadius: 24,
                                        offset: Offset(0, -6),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: RepaintBoundary(child: child),
                          ),
                        ),
                      );
                    },
                    child: ReelsPageItem(
                      isLive: live.contains(i),
                      isCurrent: i == _current,
                      mediaItem: _queue[i],
                      showLyricsOverlay: _showLyricsOverlay,
                      onToggleLyrics: () => setState(
                          () => _showLyricsOverlay = !_showLyricsOverlay),
                      onOpenQueue: () => _showUpNextSheet(context, player),
                      onTapFeedback: _triggerTapFeedback,
                    ),
                  ),

                // ── Tap feedback icon (Play/Pause only - double-tap like has its own heart burst) ────
                if (_showTapPlayPauseIcon && _lastGestureIcon != AppIcons.favorite)
                  Center(
                    child: AnimatedOpacity(
                      opacity: _showTapPlayPauseIcon ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 300),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                        child: AppIcon(
                          _lastGestureIcon,
                          color: Colors.white,
                          size: 48,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          );
        },
      ),
    );
  }
}
