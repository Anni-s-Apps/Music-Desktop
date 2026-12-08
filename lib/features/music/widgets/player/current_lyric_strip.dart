import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
/// Stationary Gradient Wipe Transition (Erase & Reveal)
/// Old lyric line is erased left-to-right (mit-ta hai) while stationary.
/// New lyric line is revealed left-to-right (wipe in) while stationary without any sliding/kiskana.
class GradientWipeTransition extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;

  const GradientWipeTransition({
    super.key,
    required this.animation,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, childWidget) {
        final double value = animation.value;
        final bool isIncoming = animation.status == AnimationStatus.forward ||
            animation.status == AnimationStatus.completed;

        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (Rect bounds) {
            if (bounds.width == 0 || bounds.height == 0) {
              return const LinearGradient(colors: [Colors.black, Colors.black])
                  .createShader(bounds);
            }

            if (isIncoming) {
              // Reveal from Left to Right: black opaque region expands left to right
              final double lead = (value * 1.3 - 0.15).clamp(0.0, 1.0);
              final double tail = (value * 1.3).clamp(0.0, 1.0);
              return LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: const [
                  Colors.black,
                  Colors.black,
                  Colors.transparent,
                  Colors.transparent,
                ],
                stops: [0.0, lead, tail, 1.0],
              ).createShader(bounds);
            } else {
              // Erase from Left to Right: transparent region expands left to right (mit-ta hai)
              final double eraseProgress = (1.0 - value);
              final double lead = (eraseProgress * 1.3 - 0.15).clamp(0.0, 1.0);
              final double tail = (eraseProgress * 1.3).clamp(0.0, 1.0);
              return LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: const [
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black,
                  Colors.black,
                ],
                stops: [0.0, lead, tail, 1.0],
              ).createShader(bounds);
            }
          },
          child: childWidget,
        );
      },
      child: child,
    );
  }
}

class CurrentLyricStripWidget extends StatelessWidget {
  final List<ParsedLyric>? lyricsLines;
  final Duration? currentPosition;
  final LyricsProvider? activeProvider;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback? onProviderTap;

  const CurrentLyricStripWidget({
    super.key,
    required this.lyricsLines,
    this.currentPosition,
    required this.onTap,
    this.activeProvider,
    this.isPlaying = true,
    this.onProviderTap,
  });

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();

    return StreamBuilder<Duration>(
      stream: player.aniplixPlayer.audioPlayer.positionStream,
      initialData: currentPosition ?? player.aniplixPlayer.audioPlayer.position,
      builder: (context, snapshot) {
        final pos = snapshot.data ?? Duration.zero;
        final bool hasSynced = lyricsLines != null && lyricsLines!.isNotEmpty;

        int activeIndex = -1;
        String activeText = '';

        if (hasSynced) {
          for (int i = 0; i < lyricsLines!.length; i++) {
            if (lyricsLines![i].start <= pos) {
              activeIndex = i;
              activeText = lyricsLines![i].text;
            } else {
              break;
            }
          }
        }

        final bool isInstrumental = hasSynced && activeText.trim().isEmpty;
        final String currentKey = activeIndex >= 0 ? '$activeIndex' : 'empty';

        return InkWell(
          onTap: onTap,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Top: Pure Left-to-Right Erase/Reveal Wipe Animated Lyric Line (Stationary) ────
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 800),
                    switchInCurve: Curves.easeInOutCubic,
                    switchOutCurve: Curves.easeInOutCubic,
                    transitionBuilder: (Widget child, Animation<double> animation) {
                      return GradientWipeTransition(
                        animation: animation,
                        child: child,
                      );
                    },
                    child: Align(
                      alignment: Alignment.centerLeft,
                      key: ValueKey(currentKey),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isInstrumental) ...[
                            Icon(
                              Icons.music_note_rounded,
                              size: 15,
                              color: context.appColors.text.secondary,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              !hasSynced
                                  ? tr.tTapForSyncedLyrics
                                  : isInstrumental
                                      ? tr.tInstrumental
                                      : activeText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: !hasSynced || isInstrumental
                                    ? context.appColors.text.secondary.withValues(alpha: 0.8)
                                    : context.appColors.text.primary,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ── Bottom: Left-Aligned Clickable Provider Name Text ────
                  if (activeProvider != null && activeProvider != LyricsProvider.none) ...[
                    const SizedBox(height: 2),
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: onProviderTap,
                        child: Text(
                          activeProvider!.displayName,
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: context.appColors.text.secondary.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
