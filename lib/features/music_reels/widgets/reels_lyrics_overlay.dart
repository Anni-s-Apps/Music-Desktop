import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class ReelsLyricsOverlay extends StatefulWidget {
  final bool isVisible;
  final MediaItem? mediaItem;

  const ReelsLyricsOverlay({
    super.key,
    required this.isVisible,
    this.mediaItem,
  });

  @override
  State<ReelsLyricsOverlay> createState() => _ReelsLyricsOverlayState();
}

class _ReelsLyricsOverlayState extends State<ReelsLyricsOverlay> {
  final ItemScrollController _itemScrollController = ItemScrollController();
  final ItemPositionsListener _itemPositionsListener =
      ItemPositionsListener.create();
  final ValueNotifier<Duration> _positionNotifier =
      ValueNotifier<Duration>(Duration.zero);
  StreamSubscription? _posSub;
  int _currentLineIndex = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bindPositionStream();
    });
  }

  void _bindPositionStream() {
    final player = context.read<PlayerProvider>();
    _posSub?.cancel();
    _posSub = player.aniplixPlayer.audioPlayer.positionStream.listen((pos) {
      if (!mounted) return;
      _positionNotifier.value = pos; // Update position notifier for karaoke sweep
      if (widget.isVisible) {
        _updateLyricPosition(pos);
      }
    });
  }

  void _updateLyricPosition(Duration position) {
    final lyricsProvider = context.read<MusicLyricsProvider>();
    final parsed = lyricsProvider.lyrics.parsedLyrics;
    if (parsed == null || parsed.lyrics.isEmpty) return;

    final list = parsed.lyrics;
    var index = -1;

    if (position < list[0].start) {
      index = 0;
    } else if (position >= list.last.start) {
      index = list.length - 1;
    } else {
      for (var i = 0; i < list.length; i++) {
        final nextStart = i + 1 < list.length
            ? list[i + 1].start
            : const Duration(days: 1);
        if (position >= list[i].start && position < nextStart) {
          index = i;
          break;
        }
      }
    }

    if (index != -1 && index != _currentLineIndex) {
      setState(() => _currentLineIndex = index);
      if (_itemScrollController.isAttached) {
        _itemScrollController.scrollTo(
          index: index,
          duration: const Duration(milliseconds: 600), // Apple Music style smooth scroll duration
          curve: Curves.easeOutQuart,                  // Cinematic curve
          alignment: 0.30,                             // Centered active line
        );
      }
    }
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _positionNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isVisible) return const SizedBox.shrink();

    return Consumer<MusicLyricsProvider>(
      builder: (context, provider, _) {
        // Guard against track desync: if the provider's lyrics belong to a different song, show loading
        final isCorrectSong = widget.mediaItem == null ||
            provider.currentMediaItem?.id == widget.mediaItem?.id;
        if (!isCorrectSong ||
            provider.status == LyricsStatus.loading ||
            provider.status == LyricsStatus.initial) {
          return _LyricsEmptyState(
            isLoading: true,
            title: tr.tLoadingLyricsb821,
            subtitle: tr.tFetchingSyncedLines,
          );
        }

        // Failed to fetch lyrics → show an error placeholder
        if (provider.status == LyricsStatus.error) {
          return _LyricsEmptyState(
            title: tr.tNoLyricsFound,
            subtitle: tr.tThisSongMightNot,
          );
        }

        final lyrics = provider.lyrics;
        final parsedLyrics = lyrics.parsedLyrics;
        final hasSynced =
            parsedLyrics != null && parsedLyrics.lyrics.isNotEmpty;

        if (!hasSynced && lyrics.lyricsPlain.isEmpty) {
          return _LyricsEmptyState(
            title: tr.tNoLyricsAvailable,
            subtitle: tr.tKeepEnjoyingTheMusic,
          );
        }

        return ShaderMask(
          shaderCallback: (rect) {
            return const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black,
                Colors.black,
                Colors.transparent,
              ],
              stops: [0.0, 0.18, 0.82, 1.0],
            ).createShader(rect);
          },
          blendMode: BlendMode.dstIn,
          child: hasSynced
              ? ScrollablePositionedList.builder(
                  itemScrollController: _itemScrollController,
                  itemPositionsListener: _itemPositionsListener,
                  itemCount: parsedLyrics.lyrics.length,
                  // User interaction is disabled — the list only auto-scrolls.
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  itemBuilder: (context, index) {
                    final line = parsedLyrics.lyrics[index];
                    final nextStart = index + 1 < parsedLyrics.lyrics.length
                        ? parsedLyrics.lyrics[index + 1].start
                        : line.start + const Duration(seconds: 5);

                    return KaraokeLyricLine(
                      text: line.text,
                      startTime: line.start,
                      endTime: nextStart,
                      isActive: index == _currentLineIndex,
                      isPast: index < _currentLineIndex,
                      positionNotifier: _positionNotifier,
                    );
                  },
                )
              : SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: Text(
                    lyrics.lyricsPlain,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 19.0,
                      fontWeight: FontWeight.w800,
                      color: Colors.white.withValues(alpha: 0.75),
                      height: 1.45,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.8),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class KaraokeLyricLine extends StatelessWidget {
  final String text;
  final Duration startTime;
  final Duration endTime;
  final bool isActive;
  final bool isPast;
  final ValueNotifier<Duration> positionNotifier;

  const KaraokeLyricLine({
    super.key,
    required this.text,
    required this.startTime,
    required this.endTime,
    required this.isActive,
    required this.isPast,
    required this.positionNotifier,
  });
  @override
  Widget build(BuildContext context) {
    // Dynamically scale down font size only for long lines that would wrap into 2 lines,
    // keeping the original premium default size (21.0) for normal lines.
    double baseFontSize = 21.0;
    if (text.length > 22) {
      baseFontSize = 16.0;
    }

    final textStyle = TextStyle(
      fontSize: baseFontSize,
      fontWeight: FontWeight.w800,
      height: 1.40,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: isActive ? 1.0 : (isPast ? 0.28 : 0.42),
          child: isActive
              ? ValueListenableBuilder<Duration>(
                  valueListenable: positionNotifier,
                  builder: (context, currentPosition, child) {
                    final elapsed =
                        currentPosition.inMilliseconds - startTime.inMilliseconds;
                    final total =
                        endTime.inMilliseconds - startTime.inMilliseconds;
                    final progress = total > 0
                        ? (elapsed / total).clamp(0.0, 1.0)
                        : 1.0;

                      return ShaderMask(
                        shaderCallback: (bounds) {
                          return LinearGradient(
                            colors: [
                              Colors.white,
                              Colors.white.withValues(alpha: 0.35),
                            ],
                            stops: [
                              progress,
                              (progress + 0.05).clamp(0.0, 1.0),
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ).createShader(bounds);
                        },
                        blendMode: BlendMode.srcIn,
                        child: child!,
                      );
                    },
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: textStyle,
                    ),
                  )
                : Text(
                    text,
                    textAlign: TextAlign.center,
                    style: textStyle.copyWith(color: Colors.white),
                  ),
          ),
        ),
      );
  }
}

class _LyricsEmptyState extends StatefulWidget {
  final bool isLoading;
  final String title;
  final String subtitle;

  const _LyricsEmptyState({
    this.isLoading = false,
    required this.title,
    required this.subtitle,
  });

  @override
  State<_LyricsEmptyState> createState() => _LyricsEmptyStateState();
}

class _LyricsEmptyStateState extends State<_LyricsEmptyState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading) {
      return _buildMinimalistLoading();
    }
    return _buildMinimalistEmpty();
  }

  Widget _buildMinimalistLoading() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;

        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Playful Bouncing Musical Notes (♪ ♫ ♩) with squash & stretch physics
              SizedBox(
                height: 52,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _buildCuteNote(
                      icon: AppIcons.musicNote,
                      t: t,
                      delay: 0.0,
                      size: 24.0,
                      color: const Color(0xFFFF9EB5), // Soft cute rose pink
                    ),
                    const SizedBox(width: 14),
                    _buildCuteNote(
                      icon: AppIcons.musicNote,
                      t: t,
                      delay: 0.28,
                      size: 30.0,
                      color: Colors.white,           // Crisp central white note
                    ),
                    const SizedBox(width: 14),
                    _buildCuteNote(
                      icon: AppIcons.musicNote,
                      t: t,
                      delay: 0.56,
                      size: 22.0,
                      color: const Color(0xFFC4B5FD), // Soft cute lavender
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2. Cute Minimal Caption with 3 Bouncing Dots
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Finding lyrics',
                    style: AppTypography.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85),
                      letterSpacing: 0.3,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.85),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  _buildBouncingDot(t, 0.0),
                  const SizedBox(width: 2.5),
                  _buildBouncingDot(t, 0.22),
                  const SizedBox(width: 2.5),
                  _buildBouncingDot(t, 0.44),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCuteNote({
    required IconData icon,
    required double t,
    required double delay,
    required double size,
    required Color color,
  }) {
    // Staggered loop phase
    final phase = ((t - delay) % 1.0);

    double hopY = 0.0;
    double scaleX = 1.0;
    double scaleY = 1.0;
    double rotation = 0.0;

    // Hop in the first 65% of the phase, rest softly in the remaining 35%
    if (phase < 0.65) {
      final subT = phase / 0.65;
      final jump = math.sin(subT * math.pi);
      hopY = -jump * 20.0;

      if (subT < 0.18) {
        // Takeoff stretch
        scaleX = 0.88;
        scaleY = 1.18;
        rotation = -0.06;
      } else if (subT > 0.82) {
        // Landing squash
        scaleX = 1.22;
        scaleY = 0.82;
        rotation = 0.04;
      } else {
        // Flight air wiggle
        scaleX = 1.02;
        scaleY = 1.02;
        rotation = math.sin(subT * math.pi * 2) * 0.12;
      }
    }

    return Transform.translate(
      offset: Offset(0, hopY),
      child: Transform.rotate(
        angle: rotation,
        child: Transform.scale(
          scaleX: scaleX,
          scaleY: scaleY,
          child: AppIcon(
            icon,
            size: size,
            color: color,
            shadows: [
              BoxShadow(
                color: color.withValues(alpha: 0.50),
                blurRadius: 8,
                spreadRadius: 1,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBouncingDot(double t, double delay) {
    final phase = ((t - delay) % 1.0);
    final dotHop = (phase < 0.50) ? -math.sin(phase / 0.50 * math.pi) * 4.0 : 0.0;

    return Transform.translate(
      offset: Offset(0, dotHop),
      child: Container(
        width: 3.5,
        height: 3.5,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.85),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.7),
              blurRadius: 3,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalistEmpty() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final floatY = math.sin(t * 2 * math.pi) * 6.0; // Gentle floating bob

        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Cute Floating Musical Note with Gentle Glowing Aura & Sparkles
                Transform.translate(
                  offset: Offset(0, floatY),
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      // Soft warm glowing aura
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFC4B5FD).withValues(alpha: 0.25),
                              blurRadius: 20,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Center(
                          child: AppIcon(
                            AppIcons.musicNote,
                            size: 26,
                            color: const Color(0xFFE9D5FF), // Cute pastel lavender note
                          ),
                        ),
                      ),
                      // Cute floating mini sparkles around the note
                      Positioned(
                        top: -6 + (math.sin((t + 0.3) * 2 * math.pi) * 3),
                        right: -10,
                        child: Opacity(
                          opacity: (0.65 + (math.sin(t * 2 * math.pi) * 0.25)).clamp(0.0, 1.0),
                          child: const Text('✨', style: TextStyle(fontSize: 14)),
                        ),
                      ),
                      Positioned(
                        bottom: -4 + (math.cos((t + 0.6) * 2 * math.pi) * 3),
                        left: -8,
                        child: Opacity(
                          opacity: (0.55 + (math.cos(t * 2 * math.pi) * 0.25)).clamp(0.0, 1.0),
                          child: const Text('♪', style: TextStyle(fontSize: 15, color: Color(0xFFFFB6C1), fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 2. Charming Clean Text
                Text(
                  widget.title.isNotEmpty ? widget.title : 'No Lyrics Found',
                  textAlign: TextAlign.center,
                  style: AppTypography.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.90),
                    letterSpacing: 0.2,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.85),
                        blurRadius: 6,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.subtitle.isNotEmpty
                      ? widget.subtitle
                      : 'Just feel the beat & enjoy the music ♪',
                  textAlign: TextAlign.center,
                  style: AppTypography.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                    color: Colors.white.withValues(alpha: 0.55),
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.75),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
