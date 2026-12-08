import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';

/// Overlay placed over a song's cover art / thumbnail.
/// When the song is actively playing or paused in the player, shows
/// a dimmed scrim with animated equalizer bars.
class SongPlayingCoverIndicator extends StatelessWidget {
  final String songId;
  final BorderRadius? borderRadius;
  final Color? barColor;
  final double? maxBarHeight;

  const SongPlayingCoverIndicator({
    super.key,
    required this.songId,
    this.borderRadius,
    this.barColor,
    this.maxBarHeight,
  });

  bool _isMatch(String currentId, String targetId) {
    if (currentId == targetId) return true;
    final c1 = currentId.replaceAll('youtube', '');
    final c2 = targetId.replaceAll('youtube', '');
    return c1.isNotEmpty && c1 == c2;
  }

  @override
  Widget build(BuildContext context) {
    final playerProvider = context.read<PlayerProvider>();
    final player = playerProvider.aniplixPlayer;

    return StreamBuilder<MediaItem?>(
      stream: player.mediaItem,
      builder: (context, mediaSnapshot) {
        final currentItem = mediaSnapshot.data;
        if (currentItem == null || !_isMatch(currentItem.id, songId)) {
          return const SizedBox.shrink();
        }

        return StreamBuilder<bool>(
          stream: player.audioPlayer.playingStream,
          builder: (context, playingSnapshot) {
            final isPlaying =
                playingSnapshot.data ?? player.audioPlayer.playing;

            final effectiveColor = barColor ?? Colors.white;

            return Positioned.fill(
              child: IgnorePointer(
                child: ClipRRect(
                  borderRadius: borderRadius ?? BorderRadius.circular(6),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.45),
                    alignment: Alignment.center,
                    child: _AnimatedEqualizerBars(
                      isPlaying: isPlaying,
                      color: effectiveColor,
                      maxHeight: maxBarHeight ?? 14.0,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _AnimatedEqualizerBars extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final double maxHeight;

  const _AnimatedEqualizerBars({
    required this.isPlaying,
    required this.color,
    this.maxHeight = 14.0,
  });

  @override
  State<_AnimatedEqualizerBars> createState() => _AnimatedEqualizerBarsState();
}

class _AnimatedEqualizerBarsState extends State<_AnimatedEqualizerBars>
    with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  static const _durations = [380, 520, 320, 460];
  static const _minHeights = [3.0, 4.0, 2.5, 3.5];

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(4, (index) {
      return AnimationController(
        vsync: this,
        duration: Duration(milliseconds: _durations[index]),
      );
    });

    _animations = List.generate(4, (index) {
      return Tween<double>(
        begin: _minHeights[index],
        end: widget.maxHeight,
      ).animate(
        CurvedAnimation(
          parent: _controllers[index],
          curve: Curves.easeInOut,
        ),
      );
    });

    _updateAnimation();
  }

  @override
  void didUpdateWidget(_AnimatedEqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _updateAnimation();
    }
  }

  void _updateAnimation() {
    if (widget.isPlaying) {
      for (final c in _controllers) {
        if (!c.isAnimating) c.repeat(reverse: true);
      }
    } else {
      for (final c in _controllers) {
        c.stop();
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(4, (i) {
        return AnimatedBuilder(
          animation: _animations[i],
          builder: (context, _) {
            final h = widget.isPlaying ? _animations[i].value : _minHeights[i];
            return Container(
              width: 2.4,
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 1.0),
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(1.2),
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(alpha: 0.4),
                    blurRadius: 3,
                  ),
                ],
              ),
            );
          },
        );
      }),
    );
  }
}
