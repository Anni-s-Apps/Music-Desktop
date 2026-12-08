import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';

class LyricsMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool loading;
  final Widget? action;

  const LyricsMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.loading = false,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final primaryInk = context.appTextPrimaryColor;
    final secondaryInk = context.appTextSecondaryColor;
    final mutedInk = context.appTextMutedColor;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              CircularProgressIndicator(color: primaryInk)
            else
              AppIcon(
                icon,
                color: secondaryInk,
                size: 54,
              ),
            SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: primaryInk,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: mutedInk,
                fontSize: 14,
              ),
            ),
            if (action != null) ...[SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

class PlainLyricsView extends StatelessWidget {
  final Lyrics lyrics;
  final bool isDesktop;
  final List<String>? translatedLines;

  const PlainLyricsView({
    super.key,
    required this.lyrics,
    required this.isDesktop,
    this.translatedLines,
  });

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) {
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: [0.0, 0.2, 0.8, 1.0],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          vertical: MediaQuery.of(context).size.height * 0.35,
          horizontal: 32,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: (translatedLines != null && translatedLines!.isNotEmpty)
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0;
                          i < lyrics.lyricsPlain.split('\n').length;
                          i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                lyrics.lyricsPlain.split('\n')[i],
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: context.appTextPrimaryColor
                                      .withValues(alpha: 0.85),
                                  fontSize: isDesktop ? 20 : 18,
                                  height: 1.4,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (i < translatedLines!.length &&
                                  translatedLines![i].trim().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: TweenAnimationBuilder<double>(
                                    key: ValueKey(
                                      'plain_tr_${i}_${translatedLines![i]}',
                                    ),
                                    tween: Tween<double>(begin: 0.0, end: 1.0),
                                    duration: Duration(
                                      milliseconds:
                                          (350 + (i * 45)).clamp(350, 1200),
                                    ),
                                    curve: Curves.easeOutCubic,
                                    builder: (_, t, _) {
                                      final words = translatedLines![i]
                                          .trim()
                                          .split(RegExp(r'\s+'));
                                      final count = (t * words.length)
                                          .ceil()
                                          .clamp(1, words.length);
                                      final shown = words.take(count).join(' ');
                                      return Opacity(
                                        opacity: (0.35 + 0.65 * t)
                                            .clamp(0.0, 1.0),
                                        child: Text(
                                          count < words.length
                                              ? '$shown ▍'
                                              : shown,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: context.appTextPrimaryColor
                                                .withValues(alpha: 0.58),
                                            fontSize: isDesktop ? 15 : 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  )
                : Text(
                    lyrics.lyricsPlain,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.appTextPrimaryColor.withValues(alpha: 0.85),
                      fontSize: isDesktop ? 20 : 18,
                      height: 1.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
