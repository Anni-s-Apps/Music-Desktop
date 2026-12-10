import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/services/player/palette_service.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';

import 'package:desktop_music_player/features/music/pages/now_playing/widgets/now_playing_artwork_card.dart';
import 'package:desktop_music_player/features/music/pages/now_playing/widgets/now_playing_song_info.dart';
import 'package:desktop_music_player/features/music/pages/now_playing/widgets/now_playing_controls.dart';
import 'package:desktop_music_player/features/music/pages/now_playing/widgets/now_playing_extra_sections.dart';
import 'package:desktop_music_player/features/music/services/artist_info_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:desktop_music_player/features/music/services/player/aniplix_player.dart';
import 'package:desktop_music_player/features/music/widgets/player/current_lyric_strip.dart';
import 'package:desktop_music_player/features/music/widgets/player/lyrics_provider_sheet.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_fullscreen_page.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/pages/now_playing/widgets/soft_mode_bar.dart';
import 'package:desktop_music_player/features/music/services/system_volume_service.dart';
import 'package:desktop_music_player/features/music/services/volume_boost_service.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  static Route route() => anniSheetRoute(const NowPlayingScreen());

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen>
    with SingleTickerProviderStateMixin {
  /// Index of the currently front artwork card.
  int _currentIdx = 0;

  /// Cached queue for artwork stack.
  List<MediaItem> _queue = [];

  /// Non-null during a transition — the index we're coming FROM.
  int? _transFrom;

  /// The index we're transitioning TO.
  int? _transTo;

  bool _isDragging = false;
  bool _snappingBack = false;
  bool _hasVibratedThreshold = false;

  /// X position where the current horizontal drag started.
  double _dragStartX = 0;

  /// Width of the screen (updated during build).
  double _screenWidth = 360;

  /// Animation controller: 0.0 = settled, 1.0 = transition complete.
  late AnimationController _ctrl;

  bool _boostSettingOn = false;
  StreamSubscription<bool>? _softSub;
  AniplixMusicPlayer? _audioRef;

  StreamSubscription<List<MediaItem>>? _queueSub;
  StreamSubscription<MediaItem?>? _mediaItemSub;

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    debugPrint("🎬 [NOW_PLAYING] Screen initState started.");

    final player = context.read<PlayerProvider>();
    _initVolumeBoost(player);
    _currentIdx = player.aniplixPlayer.currentPlayingIdx;
    _queue = player.aniplixPlayer.queue.value;

    _ctrl = AnimationController(vsync: this);
    _ctrl.addStatusListener(_onAnimStatus);

    // Track queue changes so artwork stack has fresh data.
    _queueSub = player.aniplixPlayer.queue.listen((q) {
      if (!mounted) return;
      setState(() {
        _queue = q;
        if (_transFrom == null && q.isNotEmpty) {
          final currentId = player.aniplixPlayer.mediaItem.value?.id;
          final syncedIdx = currentId != null
              ? q.indexWhere((m) => m.id == currentId)
              : player.aniplixPlayer.currentPlayingIdx;
          if (syncedIdx != -1) {
            _currentIdx = syncedIdx.clamp(0, q.length - 1);
          }
        }
      });
    });

    // Track player-initiated song changes (auto-next, queue tap, etc.)
    // and animate the artwork stack accordingly.
    _mediaItemSub = player.aniplixPlayer.mediaItem.listen((item) {
      if (item == null || !mounted) return;
      final idx = _queue.indexWhere((q) => q.id == item.id);
      if (idx == -1 || idx == _currentIdx) return;
      debugPrint('🎬 [NowPlayingScreen] ⏭️ MediaItem changed in queue (oldIdx: $_currentIdx -> newIdx: $idx) | Title: "${item.title}"');
      if (_transFrom != null) return; // already animating
      setState(() {
        _transFrom = _currentIdx;
        _transTo = idx;
      });
      _ctrl.animateTo(
        1.0,
        duration: const Duration(milliseconds: 450),
        curve: const Cubic(0.22, 0.9, 0.2, 1.0),
      );
    });
  }

  /// Volume Boost (100-200%) on Now Playing. Only takes over the hardware keys
  /// when the user turned "Music volume boost" on and Soft Mode is off;
  /// otherwise the keys keep behaving exactly as before.
  Future<void> _initVolumeBoost(PlayerProvider player) async {
    final audio = player.aniplixPlayer;
    _audioRef = audio;
    // One shared "Volume Boost" setting for video and music.
    final boostOn = (await SharedPreferences.getInstance())
            .getBool('player_volume_boost') ??
        false;
    if (!mounted) return;
    _boostSettingOn = boostOn;
    void sync() {
      if (!mounted) return;
      final active = _boostSettingOn && !audio.softMode.value;
      if (active) {
        VolumeBoostService.instance.register(
          this,
          maxLevel: 2.0,
          sink: (g) => audio.setBoostGain(g),
        );
      } else {
        VolumeBoostService.instance.unregister(this);
        audio.setBoostGain(1.0);
      }
    }

    sync();
    _softSub = audio.softMode.listen((_) => sync());
  }

  @override
  void dispose() {
    debugPrint("🎬 [NOW_PLAYING] Screen disposed/closed.");
    _softSub?.cancel();
    VolumeBoostService.instance.unregister(this);
    _audioRef?.setBoostGain(1.0);
    _queueSub?.cancel();
    _mediaItemSub?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  // ── Animation status ──────────────────────────────────────────────────────

  void _onAnimStatus(AnimationStatus s) {
    if (!mounted) return;
    if (s == AnimationStatus.completed) {
      // Safety guard: spurious 'completed' during snap-back must not change song.
      if (_snappingBack) {
        setState(() {
          _transFrom = null;
          _transTo = null;
          _isDragging = false;
          _snappingBack = false;
        });
        _ctrl.value = 0;
        return;
      }
      final committed = _transTo ?? _currentIdx;
      setState(() {
        _currentIdx = committed;
        _transFrom = null;
        _transTo = null;
        _isDragging = false;
        _snappingBack = false;
      });
      _ctrl.value = 0;
    } else if (s == AnimationStatus.dismissed) {
      setState(() {
        _transFrom = null;
        _transTo = null;
        _isDragging = false;
        _snappingBack = false;
      });
    }
  }

  // ── Artwork drag handlers ──────────────────────────────────────────────────

  void _onHDragStart(DragStartDetails d) {
    _dragStartX = d.localPosition.dx;
    _hasVibratedThreshold = false;
  }

  void _onHDragUpdate(DragUpdateDetails d, PlayerProvider player) {
    if (_transFrom != null && !_isDragging) return;

    final totalDx = d.localPosition.dx - _dragStartX;

    if (!_isDragging) {
      if (totalDx.abs() < 8) return;
      final targetIdx = totalDx < 0 ? _currentIdx + 1 : _currentIdx - 1;
      if (targetIdx < 0 || targetIdx >= _queue.length) return;
      setState(() {
        _transFrom = _currentIdx;
        _transTo = targetIdx;
        _isDragging = true;
      });
      _ctrl.value = 0;
      _hasVibratedThreshold = false;
    }

    // Map total horizontal drag → animation progress [0, 1].
    final goingNext = _transTo! > _currentIdx;
    final rawProgress =
        goingNext ? (-totalDx / _screenWidth) : (totalDx / _screenWidth);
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

  void _onHDragEnd(DragEndDetails d, PlayerProvider player) {
    if (_transFrom == null || _transTo == null) return;
    final progress = _ctrl.value;
    _isDragging = false;
    _hasVibratedThreshold = false;

    // Complete if dragged ≥ 35 % of screen width
    if (progress >= 0.35) {
      setState(() => _snappingBack = false);
      player.aniplixPlayer.skipToQueueItem(_transTo!);
      _ctrl.animateTo(
        1.0,
        duration: Duration(
            milliseconds: ((1 - progress) * 400).toInt().clamp(60, 400)),
        curve: const Cubic(0.22, 0.9, 0.2, 1.0),
      );
    } else {
      setState(() => _snappingBack = true);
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
            milliseconds: (progress * 400).toInt().clamp(100, 400)),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _onHDragCancel() {
    if (_transFrom == null) return;
    _isDragging = false;
    _hasVibratedThreshold = false;
    setState(() => _snappingBack = true);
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

  // ── Artwork settled position helper ───────────────────────────────────────

  /// Horizontal page card-stack settled position.
  ///
  ///  diff == 0  →  front, full size
  ///  diff  < 0  →  past card: peeks from the LEFT (−22 px × depth)
  ///  diff  > 0  →  future card: hidden to the RIGHT (off screen)
  ({double offsetX, double scale}) _pageSettled(
      int cardIdx, int refCurrent, double screenW) {
    final diff = cardIdx - refCurrent;
    if (diff == 0) return (offsetX: 0.0, scale: 1.0);
    if (diff < 0) {
      final depth = (-diff).clamp(0, 3).toDouble();
      return (offsetX: -22.0 * depth, scale: 1.0 - 0.04 * depth);
    }
    return (offsetX: screenW * 1.05, scale: 1.0);
  }

  // ── Info / Queue sheets ────────────────────────────────────────────────────

  void _showInfoSheet(BuildContext context, MediaItemModel model) {
    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: context.appColors.cardBgColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          padding: EdgeInsets.fromLTRB(
            24,
            16,
            24,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.appColors.borderColorSubtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              SizedBox(height: 20),
              Text(
                tr.tSongInfo,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: context.appColors.textPrimaryColor,
                ),
              ),
              SizedBox(height: 18),
              _buildDetailRow(context, AppIcons.edit, 'Title', model.title),
              if (model.artist != null && model.artist!.isNotEmpty) ...[
                SizedBox(height: 14),
                _buildDetailRow(
                    context, AppIcons.person, 'Artist', model.artist!),
              ],
              if (model.album != null && model.album!.isNotEmpty) ...[
                SizedBox(height: 14),
                _buildDetailRow(
                    context, AppIcons.album, 'Album', model.album!),
              ],
              FutureBuilder<SongDetails?>(
                future: ArtistInfoService.getSongDetails(model.id),
                builder: (context, snapshot) {
                  final details = snapshot.data;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (details?.viewCount.isNotEmpty == true) ...[
                        SizedBox(height: 14),
                        _buildDetailRow(context, AppIcons.play,
                            'Plays', details!.viewCount),
                      ],
                      if (details?.likeCount.isNotEmpty == true) ...[
                        SizedBox(height: 14),
                        _buildDetailRow(context, AppIcons.favorite,
                            'Likes', details!.likeCount),
                      ],
                      if (details?.uploadDate.isNotEmpty == true) ...[
                        SizedBox(height: 14),
                        _buildDetailRow(context, AppIcons.calendar,
                            'Published', details!.uploadDate),
                      ],
                      SizedBox(height: 14),
                      _buildDetailRow(context, AppIcons.link,
                          'YouTube URL', 'https://youtu.be/${model.id}'),
                    ],
                  );
                },
              ),
              SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(
      BuildContext context, IconData icon, String label, String value) {
    return Row(
      children: [
        AppIcon(icon,
            size: 16,
            color: context.appColors.primaryAccent),
        SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: context.appColors.textSecondaryColor,
          ),
        ),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: context.appColors.textPrimaryColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  void _showUpNextSheet(BuildContext context, PlayerProvider player) {
    final theme = Theme.of(context);
    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.40,
          maxChildSize: 0.85,
          expand: false,
          builder: (context, scrollController) {
            bool hasAutoScrolled = false;
            return Container(
              decoration: BoxDecoration(
                color: context.appColors.cardBgColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: Column(
                children: [
                  SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.appColors.borderColorSubtle,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                    child: Row(
                      children: [
                        AppIcon(AppIcons.queue,
                            color: context.appColors.textPrimaryColor),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr.tUpNext9191,
                            style: TextStyle(
                              color: context.appColors.textPrimaryColor,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: tr.tClose,
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: AppIcon(AppIcons.close, color: context.appColors.textPrimaryColor),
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
                          return Center(child: Text(tr.tQueueIsEmpty));
                        }
                        final currentMedia =
                            player.aniplixPlayer.mediaItem.value;
                        int activeIdx = player.aniplixPlayer.currentPlayingIdx;
                        if (currentMedia != null) {
                          final foundIdx = queue
                              .indexWhere((m) => m.id == currentMedia.id);
                          if (foundIdx != -1) activeIdx = foundIdx;
                        }
                        if (!hasAutoScrolled && activeIdx > 0) {
                          hasAutoScrolled = true;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            Future.delayed(const Duration(milliseconds: 380),
                                () {
                              if (scrollController.hasClients) {
                                const double itemHeight = 50.0;
                                final maxExtent = scrollController
                                    .position.maxScrollExtent;
                                final targetOffset =
                                    (activeIdx * itemHeight).clamp(0.0, maxExtent);
                                if (targetOffset > 0) {
                                  scrollController.animateTo(targetOffset,
                                      duration:
                                          const Duration(milliseconds: 500),
                                      curve: Curves.easeOutCubic);
                                }
                              }
                            });
                          });
                        }
                        return ReorderableListView.builder(
                          scrollController: scrollController,
                          buildDefaultDragHandles: false,
                          proxyDecorator: (child, index, animation) {
                            return AnimatedBuilder(
                              animation: animation,
                              builder: (context, child) {
                                final t = Curves.easeInOut
                                    .transform(animation.value);
                                return Material(
                                  elevation: 6.0 * t,
                                  color: context.appColors.cardBgColor,
                                  borderRadius: BorderRadius.circular(12),
                                  clipBehavior: Clip.antiAlias,
                                  child: child,
                                );
                              },
                              child: child,
                            );
                          },
                          itemCount: queue.length,
                          onReorderItem: (oldIndex, newIndex) {
                            player.aniplixPlayer.moveQueueItem(
                                oldIndex, newIndex);
                          },
                          itemBuilder: (context, index) {
                            final item = queue[index];
                            final songModel = mediaItem2MediaItemModel(item);
                            final isCurrent = index == activeIdx;
                            final tile = SongTile(
                              song: songModel,
                              compact: true,
                              enableLongPress: false,
                              showPlaybackProgress: false,
                              onTap: () {
                                player.aniplixPlayer.skipToQueueItem(index);
                                Navigator.pop(sheetContext);
                              },
                            );
                            final itemWidget = Container(
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: context.appColors.borderColorSubtle,
                                    width: 0.8,
                                  ),
                                ),
                              ),
                              child: Stack(
                                children: [
                                  if (isCurrent)
                                    Positioned.fill(
                                      child: StreamBuilder<Duration>(
                                        stream: player.aniplixPlayer.audioPlayer.positionStream,
                                        builder: (context, posSnap) {
                                          final pos = posSnap.data ?? player.aniplixPlayer.audioPlayer.position;
                                          final dur = player.aniplixPlayer.audioPlayer.duration ?? item.duration ?? Duration.zero;
                                          final progress = dur.inMilliseconds > 0
                                              ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
                                              : 0.0;
                                          if (progress <= 0) return const SizedBox.shrink();
                                          final isDark = Theme.of(context).brightness == Brightness.dark;
                                          return IgnorePointer(
                                            child: TweenAnimationBuilder<double>(
                                              tween: Tween<double>(begin: 0.0, end: progress),
                                              duration: const Duration(milliseconds: 400),
                                              curve: Curves.fastOutSlowIn,
                                              builder: (context, animProgress, _) {
                                                return Align(
                                                  alignment: Alignment.centerLeft,
                                                  child: FractionallySizedBox(
                                                    widthFactor: animProgress.clamp(0.0, 1.0),
                                                    heightFactor: 1.0,
                                                    child: Container(
                                                      color: isDark
                                                          ? Colors.white.withValues(alpha: 0.14)
                                                          : context.appColors.primaryAccent.withValues(alpha: 0.14),
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  tile,
                                ],
                              ),
                            );
                            return Dismissible(
                              key: ValueKey('queue_dismiss_${item.id}'),
                              direction: DismissDirection.endToStart,
                              dismissThresholds: const {
                                DismissDirection.endToStart: 0.45
                              },
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                color: theme.appColors.errorContainer,
                                child: AppIcon(AppIcons.delete,
                                    color:
                                        theme.appColors.onErrorContainer),
                              ),
                              onDismissed: (direction) {
                                final currentQueue = player.aniplixPlayer.queue.value;
                                final removeIdx = currentQueue.indexWhere((m) => m.id == item.id);
                                if (removeIdx != -1) {
                                  player.aniplixPlayer
                                      .removeQueueItemAt(removeIdx);
                                  UnifiedNotification.show(
                                    context,
                                    message: tr.tRemovedFromQueue(songModel.title),
                                    duration: const Duration(seconds: 2),
                                    onTap: () => player.aniplixPlayer
                                        .insertQueueItem(removeIdx, item),
                                  );
                                }
                              },
                              child: ReorderableDelayedDragStartListener(
                                index: index,
                                child: itemWidget,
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

  // ── Full Page Card Builder ─────────────────────────────────────────────────

  Widget _buildFullPageCard(BuildContext context, PlayerProvider player, MediaItem mediaItem) {
    final theme = Theme.of(context);
    final model = mediaItem2MediaItemModel(mediaItem);
    final artUriStr = model.artUri?.toString() ?? '';
    final formattedUrl = artUriStr.isNotEmpty
        ? formatImgURL(artUriStr, ImageQuality.low)
        : '';

    final isDark = theme.brightness == Brightness.dark;

    return FutureBuilder<Color>(
      future: ArtworkPaletteService.getColorFromArtwork(formattedUrl, isDark: isDark),
      builder: (context, colorSnap) {
        final extractedColor =
            colorSnap.data ?? theme.scaffoldBackgroundColor;

        return Stack(
          children: [
            // ── Dynamic Palette Background ──────────────────────────
            AnimatedContainer(
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeInOut,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? [
                          extractedColor,
                          Color.lerp(extractedColor, Colors.black, 0.45)!,
                          Color.lerp(extractedColor, Colors.black, 0.85)!,
                        ]
                      : [
                          extractedColor,
                          Color.lerp(extractedColor, Colors.white, 0.12)!,
                          Color.lerp(extractedColor, Colors.white, 0.24)!,
                        ],
                ),
              ),
            ),

            // ── Foreground Content ──────────────────────────────────
            Scaffold(
              backgroundColor: Colors.transparent,
              extendBodyBehindAppBar: true,
              body: LayoutBuilder(
                builder: (context, constraints) {
                  final topPadding = MediaQuery.of(context).padding.top;
                  final bottomPadding = MediaQuery.of(context).padding.bottom;
                  final screenHeight = constraints.maxHeight;
                  // In landscape the viewport height is very small. Subtract
                  // the -100 offset only when we have enough room (portrait).
                  // This prevents the inner Column from overflowing.
                  final isLandscape =
                      constraints.maxWidth > constraints.maxHeight;
                  final topFoldHeight = isLandscape
                      ? screenHeight // fill the full viewport in landscape
                      : (screenHeight - bottomPadding - 100);

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: topFoldHeight,
                          child: ClipRect(
                            child: Column(
                              children: [
                              SizedBox(height: topPadding),

                              // ── Top Bar ───────────────────────
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // True-center: Playing From title
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          tr.tPlayingFrom,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.2,
                                            color: context.appColors.textPrimaryColor
                                                .withValues(alpha: 0.60),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        StreamBuilder<String>(
                                          stream: player.aniplixPlayer.queueTitle,
                                          builder: (context, snap) {
                                            final qTitle =
                                                (snap.data?.isNotEmpty == true)
                                                    ? snap.data!
                                                    : tr.tNowPlaying;
                                            return Text(
                                              qTitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: context.appColors.textPrimaryColor,
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),

                                    // Left: back button
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: IconButton(
                                        icon: AppIcon(
                                          AppIcons.chevronDown,
                                          color: context.appColors.iconPrimaryColor,
                                          size: 26,
                                        ),
                                        onPressed: () =>
                                            Navigator.of(context).pop(),
                                      ),
                                    ),

                                    // Right: studio + more
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: Transform.rotate(
                                              angle: 1.5707963, // 90°
                                              child: AppIcon(
                                                AppIcons.moreVert,
                                                color: context.appColors.iconPrimaryColor,
                                                size: 24,
                                              ),
                                            ),
                                            onPressed: () => showDefaultOptionsSheet(
                                              context,
                                              model,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // ── Artwork Card + Compact Action Pills ────
                              Expanded(
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 2,
                                        ),
                                        child: Center(
                                          child: Listener(
                                            onPointerSignal: (event) {
                                              if (event is PointerScrollEvent) {
                                                final boost = VolumeBoostService.instance;
                                                final next = (boost.level -
                                                        event.scrollDelta.dy / 1200.0)
                                                    .clamp(0.0, boost.maxLevel);
                                                boost.setLevel(next);
                                                SystemVolumeService.instance.triggerOverlay();
                                              }
                                            },
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onVerticalDragUpdate: (d) {
                                                final boost = VolumeBoostService.instance;
                                                final next = (boost.level -
                                                        d.delta.dy / 220.0)
                                                    .clamp(0.0, boost.maxLevel);
                                                boost.setLevel(next);
                                                SystemVolumeService.instance.triggerOverlay();
                                              },
                                              child: NowPlayingArtworkCard(
                                                artUriStr: mediaItem.artUri
                                                        ?.toString() ??
                                                    '',
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SoftModeBar(
                                      player: player.aniplixPlayer,
                                    ),
                                  ],
                                ),
                              ),

                              // ── Song Info & Controls ───────────
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    NowPlayingSongInfo(model: model),
                                    SizedBox(height: 8),
                                    Consumer<MusicLyricsProvider>(
                                      builder: (context, lyricsProv, _) {
                                        return CurrentLyricStripWidget(
                                          lyricsLines: lyricsProv.lyrics.parsedLyrics?.lyrics,
                                          currentPosition: player.aniplixPlayer.audioPlayer.position,
                                          activeProvider: lyricsProv.lyrics.provider,
                                          isPlaying: player.aniplixPlayer.audioPlayer.playing,
                                          onTap: () {
                                            if (lyricsProv.status == LyricsStatus.loaded &&
                                                (lyricsProv.lyrics.lyricsPlain.isNotEmpty ||
                                                    lyricsProv.lyrics.parsedLyrics != null)) {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (_) => const LyricsFullscreenPage()),
                                              );
                                            } else {
                                              showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
                                                context: context,
                                                backgroundColor: Colors.transparent,
                                                isScrollControlled: true,
                                                builder: (_) => LyricsProviderSheetWidget(
                                                  currentProvider: lyricsProv.lyrics.provider,
                                                  song: model,
                                                  onSelectProvider: (prov) {
                                                    lyricsProv.changeLyricsProvider(prov);
                                                  },
                                                ),
                                              );
                                            }
                                          },
                                          onProviderTap: () {
                                            showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
                                              context: context,
                                              backgroundColor: Colors.transparent,
                                              isScrollControlled: true,
                                              builder: (_) => LyricsProviderSheetWidget(
                                                currentProvider: lyricsProv.lyrics.provider,
                                                song: model,
                                                onSelectProvider: (prov) {
                                                  lyricsProv.changeLyricsProvider(prov);
                                                },
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    ),
                                    SizedBox(height: 8),
                                    NowPlayingControls(
                                      model: model,
                                      onInfoTap: () =>
                                          _showInfoSheet(context, model),
                                      onQueueTap: () =>
                                          _showUpNextSheet(context, player),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          ),
                        ),

                        SizedBox(height: 12),

                        // ── Extra Sections (Lyrics / Artist) ────
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: NowPlayingExtraSections(
                            model: model,
                            paletteColor: extractedColor,
                          ),
                        ),

                        SizedBox(height: bottomPadding + 24),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final player = context.watch<PlayerProvider>();
    _screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: StreamBuilder<List<MediaItem>>(
        stream: player.aniplixPlayer.queue,
        builder: (context, queueSnap) {
          _queue = queueSnap.data ?? [];

          if (_queue.isEmpty) {
            return Scaffold(
              backgroundColor: theme.scaffoldBackgroundColor,
              body: Center(
                child: Text(
                  tr.tNoSongPlaying8eea,
                  style: TextStyle(
                    color: context.appColors.textSecondaryColor,
                  ),
                ),
              ),
            );
          }

          final from = _transFrom;
          final to = _transTo;

          // Compute render stack indices: past 2 cards + current + 1 upcoming
          final indices = <int>{};
          for (int i = (_currentIdx - 2).clamp(0, _queue.length - 1);
              i <= (_currentIdx + 1).clamp(0, _queue.length - 1);
              i++) {
            indices.add(i);
          }
          if (from != null) {
            for (int i = (from - 2).clamp(0, _queue.length - 1);
                i <= (from + 1).clamp(0, _queue.length - 1);
                i++) {
              indices.add(i);
            }
          }
          if (to != null) indices.add(to);

          // Paint order: going NEXT → incoming (to) on top; settled/going PREV/snap-back → current on top.
          final topCard = (!_snappingBack && from != null && to != null && to > from)
              ? to
              : _currentIdx;

          final sorted = indices.toList()
            ..sort((a, b) {
              if (a == topCard && b != topCard) return 1;
              if (b == topCard && a != topCard) return -1;
              return a.compareTo(b);
            });

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: _onHDragStart,
            onHorizontalDragUpdate: (d) => _onHDragUpdate(d, player),
            onHorizontalDragEnd: (d) => _onHDragEnd(d, player),
            onHorizontalDragCancel: _onHDragCancel,
            child: Stack(
              children: [
                // Render each card with Translate & Scale transforms
                for (final i in sorted)
                  if (i < _queue.length)
                    AnimatedBuilder(
                      key: ValueKey(_queue[i].id),
                      animation: _ctrl,
                      builder: (ctx, child) {
                        final double offsetX, scale;
                        final t = _ctrl.value;

                        if (from != null && to != null) {
                          final s0 = _pageSettled(i, from, _screenWidth);
                          final s1 = _pageSettled(i, to, _screenWidth);
                          offsetX = s0.offsetX + (s1.offsetX - s0.offsetX) * t;
                          scale = s0.scale + (s1.scale - s0.scale) * t;
                        } else {
                          final s = _pageSettled(i, _currentIdx, _screenWidth);
                          offsetX = s.offsetX;
                          scale = s.scale;
                        }

                        return Transform.translate(
                          offset: Offset(offsetX, 0),
                          child: Transform.scale(
                            scale: scale.clamp(0.0, 1.0),
                            alignment: Alignment.centerLeft,
                            child: child,
                          ),
                        );
                      },
                      child: _buildFullPageCard(context, player, _queue[i]),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}
