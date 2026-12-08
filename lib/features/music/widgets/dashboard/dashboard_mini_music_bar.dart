import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/core/providers/app_ui_settings_provider.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/pages/explore/music_page.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/widgets/common/artist_avatar_stack.dart';
import 'package:desktop_music_player/features/music/widgets/player/current_lyric_strip.dart';
import 'package:desktop_music_player/features/music/widgets/player/mini_player_dismissal.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';

/// Morphing Mini Music Player dock attached right above the bottom navigation bar.
///
/// - Hidden completely when idle / no active track.
/// - Expands to full width on track start or tap on collapsed pill, then auto-collapses
///   to a compact right-aligned icon pill after [collapseDelay].
/// - Tapping collapsed pill expands it; tapping expanded bar opens [MusicPage].
class DashboardMiniMusicBar extends StatefulWidget {
  final bool attachedToNavbar;
  final bool isFloatingNavbar;
  final Duration collapseDelay;
  final ValueNotifier<({bool active, bool expanded})>? dockStateNotifier;

  const DashboardMiniMusicBar({
    super.key,
    this.attachedToNavbar = true,
    this.isFloatingNavbar = false,
    this.collapseDelay = const Duration(seconds: 7),
    this.dockStateNotifier,
  });

  @override
  State<DashboardMiniMusicBar> createState() => _DashboardMiniMusicBarState();
}

class _DashboardMiniMusicBarState extends State<DashboardMiniMusicBar> {
  final MiniPlayerDismissal _dismissal = MiniPlayerDismissal();
  bool _isExpanded = true;
  Timer? _collapseTimer;
  String? _lastMediaId;
  bool _wasActive = false;
  bool? _prevAutoCollapseEnabled;
  int? _prevCollapseSeconds;

  @override
  void dispose() {
    _collapseTimer?.cancel();
    super.dispose();
  }

  void _openMusicExplore(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const MusicPage()));
  }

  void _notifyDockState({required bool active, required bool expanded}) {
    final notifier = widget.dockStateNotifier;
    if (notifier == null) return;
    final next = (active: active, expanded: expanded);
    if (notifier.value == next) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (notifier.value != next) {
        notifier.value = next;
      }
    });
  }

  void _startOrResetCollapseTimer({
    required bool autoCollapseEnabled,
    required Duration delay,
  }) {
    _collapseTimer?.cancel();
    if (!autoCollapseEnabled) return;
    _collapseTimer = Timer(delay, () {
      if (mounted && _isExpanded) {
        setState(() => _isExpanded = false);
        _notifyDockState(active: true, expanded: false);
      }
    });
  }

  void _expandFromCollapsed({
    required bool autoCollapseEnabled,
    required Duration delay,
  }) {
    setState(() => _isExpanded = true);
    _notifyDockState(active: true, expanded: true);
    _startOrResetCollapseTimer(
      autoCollapseEnabled: autoCollapseEnabled,
      delay: delay,
    );
  }

  void _syncActiveTrack(
    String mediaId, {
    required bool autoCollapseEnabled,
    required Duration delay,
  }) {
    final effectiveExpanded = autoCollapseEnabled ? _isExpanded : true;
    _notifyDockState(active: true, expanded: effectiveExpanded);
    if (!autoCollapseEnabled) {
      _collapseTimer?.cancel();
      if (!_isExpanded) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_isExpanded) {
            setState(() => _isExpanded = true);
          }
        });
      }
    } else if (_prevAutoCollapseEnabled == false ||
        (_prevCollapseSeconds != null &&
            _prevCollapseSeconds != delay.inSeconds &&
            _isExpanded)) {
      _startOrResetCollapseTimer(
        autoCollapseEnabled: autoCollapseEnabled,
        delay: delay,
      );
    }
    _prevAutoCollapseEnabled = autoCollapseEnabled;
    _prevCollapseSeconds = delay.inSeconds;
    if (_wasActive && _lastMediaId == mediaId) return;
    _wasActive = true;
    _lastMediaId = mediaId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_isExpanded) {
        setState(() => _isExpanded = true);
      }
      _notifyDockState(active: true, expanded: true);
      _startOrResetCollapseTimer(
        autoCollapseEnabled: autoCollapseEnabled,
        delay: delay,
      );
    });
  }

  void _clearActiveTrack() {
    _notifyDockState(active: false, expanded: false);
    if (!_wasActive && _lastMediaId == null) return;
    _wasActive = false;
    _lastMediaId = null;
    _collapseTimer?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final uiSettings = context.watch<AppUiSettingsProvider>();
    final autoCollapseEnabled = uiSettings.musicDockAutoCollapseEnabled;
    final collapseDelay = uiSettings.initialized
        ? Duration(seconds: uiSettings.musicDockCollapseSeconds)
        : widget.collapseDelay;

    return Consumer<PlayerProvider>(
      builder: (context, player, _) {
        if (!player.hasPlayer) {
          _clearActiveTrack();
          return const SizedBox.shrink();
        }

        return ValueListenableBuilder<int>(
          valueListenable: player.aniplixPlayer.playEpoch,
          builder: (context, epoch, _) => StreamBuilder<MediaItem?>(
            stream: player.aniplixPlayer.mediaItem,
            builder: (context, snapshot) {
              final mediaItem = snapshot.data;
              if (mediaItem == null ||
                  _dismissal.isHidden(mediaItem.id, epoch)) {
                _clearActiveTrack();
                return const SizedBox.shrink();
              }

              final model = mediaItem2MediaItemModel(mediaItem);
              final split = ArtistSplitResult.fromString(model.artist);

              return StreamBuilder<ProcessingState>(
                stream: player.aniplixPlayer.audioPlayer.processingStateStream,
                builder: (context, procSnap) {
                  final procState = procSnap.data ?? ProcessingState.idle;
                  if (procState == ProcessingState.idle) {
                    _clearActiveTrack();
                    return const SizedBox.shrink();
                  }

                  _syncActiveTrack(
                    mediaItem.id,
                    autoCollapseEnabled: autoCollapseEnabled,
                    delay: collapseDelay,
                  );

                  return StreamBuilder<Duration>(
                    stream: player.aniplixPlayer.audioPlayer.positionStream,
                    builder: (context, posSnap) {
                      final pos = posSnap.data ?? Duration.zero;
                      final dur =
                          player.aniplixPlayer.audioPlayer.duration ??
                          Duration.zero;
                      final progress = dur.inMilliseconds > 0
                          ? (pos.inMilliseconds / dur.inMilliseconds).clamp(
                              0.0,
                              1.0,
                            )
                          : 0.0;
                      final isCompleted =
                          procState == ProcessingState.completed;
                      final hasNext = player.aniplixPlayer.hasNextSong;
                      final showReplay = isCompleted && !hasNext;

                      return StreamBuilder<bool>(
                        stream: player.aniplixPlayer.audioPlayer.playingStream,
                        builder: (context, playSnap) {
                          final isPlaying = playSnap.data ?? false;
                          final artwork = MusicAlbumArt(
                            artUriStr: model.artUri.toString(),
                            fit: BoxFit.cover,
                            cacheWidth: 120,
                          );

                          void resetTimer() => _startOrResetCollapseTimer(
                            autoCollapseEnabled: autoCollapseEnabled,
                            delay: collapseDelay,
                          );

                          return _MorphingMusicDock(
                            dismissKey: ValueKey('music_dock_${mediaItem.id}_$epoch'),
                            onDismissed: () {
                              _dismissal.dismiss(mediaItem.id, epoch);
                              _clearActiveTrack();
                              player.aniplixPlayer.clearQueue();
                              if (mounted) {
                                setState(() {});
                              }
                            },
                            isExpanded: autoCollapseEnabled
                                ? _isExpanded
                                : true,
                              isFloatingNavbar: widget.isFloatingNavbar,
                              title: model.title,
                              artist: split.primaryText,
                              thirdLine: _CompactLiveLyricLine(position: pos),
                              progress: progress,
                              artwork: artwork,
                              isPlaying: isPlaying,
                              playIcon: showReplay
                                  ? AppIcons.refresh
                                  : (isPlaying
                                        ? AppIcons.pause
                                        : AppIcons.play),
                              onCollapsedTap: () => _expandFromCollapsed(
                                autoCollapseEnabled: autoCollapseEnabled,
                                delay: collapseDelay,
                              ),
                              onExpandedBodyTap: () {
                                resetTimer();
                                _openMusicExplore(context);
                              },
                              onPrevTap: () {
                                resetTimer();
                                player.aniplixPlayer.skipToPrevious();
                              },
                              onPlayTap: () {
                                resetTimer();
                                if (showReplay) {
                                  player.aniplixPlayer.seek(Duration.zero);
                                  player.aniplixPlayer.play();
                                } else if (isPlaying) {
                                  player.aniplixPlayer.pause();
                                } else {
                                  player.aniplixPlayer.play();
                                }
                              },
                              onNextTap: () {
                                resetTimer();
                                player.aniplixPlayer.skipToNext();
                              },
                            );
                        },
                      );
                    },
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _CompactLiveLyricLine extends StatelessWidget {
  final Duration position;

  const _CompactLiveLyricLine({required this.position});

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;

    return Consumer<MusicLyricsProvider>(
      builder: (context, lyricsProv, _) {
        final List<ParsedLyric>? lines = lyricsProv.lyrics.parsedLyrics?.lyrics;
        final bool hasSynced = lines != null && lines.isNotEmpty;

        int activeIndex = -1;
        String activeText = '';
        if (hasSynced) {
          for (int i = 0; i < lines.length; i++) {
            if (lines[i].start <= position) {
              activeIndex = i;
              activeText = lines[i].text.trim();
            } else {
              break;
            }
          }
        }

        final bool hasLine =
            hasSynced && activeIndex >= 0 && activeText.isNotEmpty;
        final String displayKey = hasLine ? 'lyric_$activeIndex' : 'no_lyric';
        final String displayText = hasLine
            ? activeText
            : (!hasSynced ? 'Lyrics unavailable' : '♪ Instrumental');

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 650),
          switchInCurve: Curves.easeInOutCubic,
          switchOutCurve: Curves.easeInOutCubic,
          transitionBuilder: (child, animation) {
            return GradientWipeTransition(animation: animation, child: child);
          },
          child: Align(
            key: ValueKey(displayKey),
            alignment: Alignment.centerLeft,
            child: Text(
              displayText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.inter(
                fontSize: 10.5,
                fontWeight: hasLine ? FontWeight.w600 : FontWeight.w500,
                color: hasLine
                    ? cs.primary.withValues(alpha: 0.92)
                    : cs.onSurface.withValues(alpha: 0.42),
                height: 1.15,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MorphingMusicDock extends StatelessWidget {
  final Key dismissKey;
  final VoidCallback onDismissed;
  final bool isExpanded;
  final bool isFloatingNavbar;
  final String title;
  final String artist;
  final Widget thirdLine;
  final double progress;
  final Widget artwork;
  final bool isPlaying;
  final IconData playIcon;
  final VoidCallback onCollapsedTap;
  final VoidCallback onExpandedBodyTap;
  final VoidCallback onPrevTap;
  final VoidCallback onPlayTap;
  final VoidCallback onNextTap;

  const _MorphingMusicDock({
    required this.dismissKey,
    required this.onDismissed,
    required this.isExpanded,
    required this.isFloatingNavbar,
    required this.title,
    required this.artist,
    required this.thirdLine,
    required this.progress,
    required this.artwork,
    required this.isPlaying,
    required this.playIcon,
    required this.onCollapsedTap,
    required this.onExpandedBodyTap,
    required this.onPrevTap,
    required this.onPlayTap,
    required this.onNextTap,
  });

  Widget _buildProgressArtwork(
    ColorScheme cs, {
    required double ringSize,
    required double artSize,
  }) {
    return Stack(
      alignment: Alignment.center,
      children: [
        SizedBox(
          width: ringSize,
          height: ringSize,
          child: CircularProgressIndicator(
            value: progress,
            strokeWidth: 2.0,
            backgroundColor: cs.outlineVariant.withValues(alpha: 0.2),
            valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(artSize / 2),
          child: SizedBox(width: artSize, height: artSize, child: artwork),
        ),
      ],
    );
  }

  Widget _buildExpandedContent(
    BuildContext context,
    ColorScheme cs,
    double fullWidth,
  ) {
    return ClipRect(
      key: const ValueKey('expanded_music_dock'),
      child: OverflowBox(
        alignment: Alignment.centerRight,
        minWidth: fullWidth,
        maxWidth: fullWidth,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onExpandedBodyTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 8, 2),
              child: Row(
                children: [
                  _buildProgressArtwork(cs, ringSize: 40, artSize: 33),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2.5),
                        Text(
                          artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: cs.onSurface.withValues(alpha: 0.56),
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2.5),
                        thirdLine,
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: AppIcon(
                      AppIcons.skipPrev,
                      size: 18,
                      color: cs.onSurface.withValues(alpha: 0.78),
                    ),
                    onPressed: onPrevTap,
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    icon: AppIcon(playIcon, size: 19, color: cs.onSurface),
                    onPressed: onPlayTap,
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: AppIcon(
                      AppIcons.skipNext,
                      size: 18,
                      color: cs.onSurface.withValues(alpha: 0.78),
                    ),
                    onPressed: onNextTap,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollapsedContent(BuildContext context, ColorScheme cs) {
    return Material(
      key: const ValueKey('collapsed_music_dock'),
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onCollapsedTap,
        child: Center(
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              _buildProgressArtwork(cs, ringSize: 36, artSize: 29),
              Positioned(
                right: -1,
                bottom: -1,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.appColors.pageBgColor,
                      width: 1.4,
                    ),
                  ),
                  child: Center(
                    child: AppIcon(
                      isPlaying ? AppIcons.musicNote : AppIcons.play,
                      size: 8,
                      color: cs.onPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final cs = context.cs;

    final horizontalPadding = isFloatingNavbar ? 12.0 : 0.0;
    final collapsedWidth = isFloatingNavbar ? 48.0 : 52.0;
    final collapsedHeight = isFloatingNavbar ? 44.0 : 46.0;
    final expandedHeight = isFloatingNavbar ? 56.0 : 58.0;

    final bgColor = isFloatingNavbar
        ? appColors.pageBgColor.withValues(alpha: 0.95)
        : appColors.cardBgColor;

    final BorderRadius? dockRadius = isFloatingNavbar
        ? const BorderRadius.vertical(top: Radius.circular(14))
        : (isExpanded
              ? null
              : const BorderRadius.only(topLeft: Radius.circular(14)));

    final Border dockBorder = isFloatingNavbar
        ? Border(
            top: BorderSide(
              color: appColors.borderColorSubtle.withValues(alpha: 0.14),
              width: 1.2,
            ),
            left: BorderSide(
              color: appColors.borderColorSubtle.withValues(alpha: 0.14),
              width: 1.2,
            ),
            right: BorderSide(
              color: appColors.borderColorSubtle.withValues(alpha: 0.14),
              width: 1.2,
            ),
          )
        : Border.all(
            color: appColors.borderColorSubtle,
            width: 1.0,
          );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fullWidth = constraints.maxWidth;
          return Align(
            alignment: Alignment.centerRight,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutCubic,
              width: isExpanded ? fullWidth : collapsedWidth,
              height: isExpanded ? expandedHeight : collapsedHeight,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: dockRadius,
                border: dockBorder,
                boxShadow: isFloatingNavbar
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 12,
                          offset: const Offset(0, -3),
                        ),
                      ],
              ),
              child: Dismissible(
                key: dismissKey,
                direction: DismissDirection.down,
                onDismissed: (_) => onDismissed(),
                child: Column(
                  children: [
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: isExpanded
                            ? _buildExpandedContent(context, cs, fullWidth)
                            : _buildCollapsedContent(context, cs),
                      ),
                    ),
                    if (isFloatingNavbar)
                      Container(
                        height: 0.8,
                        color: cs.onSurface.withValues(alpha: 0.08),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
