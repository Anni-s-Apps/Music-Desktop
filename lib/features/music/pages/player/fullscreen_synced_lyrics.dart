import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:rxdart/rxdart.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';

class FullscreenSyncedLyrics extends StatefulWidget {
  final PlayerProvider player;
  final Lyrics lyrics;
  final ValueNotifier<Duration> positionNotifier;
  final Duration lyricOffset;
  final VoidCallback onInteraction;
  final bool isDesktop;
  final List<String>? translatedLines;

  const FullscreenSyncedLyrics({
    super.key,
    required this.player,
    required this.lyrics,
    required this.positionNotifier,
    required this.lyricOffset,
    required this.onInteraction,
    required this.isDesktop,
    this.translatedLines,
  });

  @override
  State<FullscreenSyncedLyrics> createState() =>
      _FullscreenSyncedLyricsState();
}

class _FullscreenSyncedLyricsState extends State<FullscreenSyncedLyrics> {
  StreamSubscription? _positionSubscription;
  StreamSubscription? _indexSubscription;
  final ItemScrollController _itemScrollController = ItemScrollController();
  final ItemPositionsListener _itemPositionsListener =
      ItemPositionsListener.create();

  int _currentIndex = -1;
  bool _userScrolling = false;
  Timer? _userScrollTimer;

  @override
  void initState() {
    super.initState();
    _setupPositionListener();
  }

  @override
  void didUpdateWidget(FullscreenSyncedLyrics oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lyricOffset != widget.lyricOffset ||
        oldWidget.lyrics.id != widget.lyrics.id) {
      _forceSyncRecalculation();
    }
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _indexSubscription?.cancel();
    _userScrollTimer?.cancel();
    super.dispose();
  }

  void _setupPositionListener() {
    final posStream = widget.player.aniplixPlayer.audioPlayer.positionStream;

    _positionSubscription = posStream.listen((rawPosition) {
      if (!mounted) return;
      widget.positionNotifier.value = rawPosition + widget.lyricOffset;
    });

    _indexSubscription = posStream
        .throttleTime(const Duration(milliseconds: 200))
        .listen((rawPosition) {
          if (!mounted) return;
          final adjustedPosition = rawPosition + widget.lyricOffset;
          final newIndex = _findCurrentLyricIndex(adjustedPosition);
          if (newIndex != _currentIndex && newIndex != -1) {
            setState(() => _currentIndex = newIndex);
            _scrollToCurrentLyric();
          }
        });
  }

  void _forceSyncRecalculation() {
    final adjustedPosition =
        widget.player.aniplixPlayer.audioPlayer.position + widget.lyricOffset;
    widget.positionNotifier.value = adjustedPosition;

    final newIndex = _findCurrentLyricIndex(adjustedPosition);
    if (newIndex != _currentIndex && newIndex != -1) {
      setState(() => _currentIndex = newIndex);
      _scrollToCurrentLyric();
    }
  }

  int _findCurrentLyricIndex(Duration currentPosition) {
    final lyrics = widget.lyrics.parsedLyrics?.lyrics;
    if (lyrics == null || lyrics.isEmpty) return 0;
    if (currentPosition < lyrics[0].start) return 0;
    if (currentPosition >= lyrics.last.start) return lyrics.length - 1;
    for (var i = 0; i < lyrics.length; i++) {
      final nextStart = i + 1 < lyrics.length
          ? lyrics[i + 1].start
          : const Duration(days: 1);
      if (currentPosition >= lyrics[i].start && currentPosition < nextStart) {
        return i;
      }
    }
    return lyrics.length - 1;
  }

  void _scrollToCurrentLyric() {
    if (_userScrolling) return;
    if (_itemScrollController.isAttached && _currentIndex >= 0) {
      _itemScrollController.scrollTo(
        index: _currentIndex,
        alignment: 0.4,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutQuart,
      );
    }
  }

  void _onUserScroll() {
    widget.onInteraction();
    _userScrolling = true;
    _userScrollTimer?.cancel();
    _userScrollTimer = Timer(const Duration(seconds: 4), () {
      _userScrolling = false;
      _scrollToCurrentLyric();
    });
  }

  @override
  Widget build(BuildContext context) {
    final lyrics = widget.lyrics.parsedLyrics?.lyrics ?? [];

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification &&
            notification.dragDetails != null) {
          _onUserScroll();
        }
        return false;
      },
      child: ShaderMask(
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
            stops: [0.0, 0.25, 0.75, 1.0],
          ).createShader(bounds);
        },
        blendMode: BlendMode.dstIn,
        child: ScrollablePositionedList.builder(
          itemScrollController: _itemScrollController,
          itemPositionsListener: _itemPositionsListener,
          // +1 for the branding outro card at the end
          itemCount: lyrics.length + 1,
          padding: EdgeInsets.fromLTRB(
            widget.isDesktop ? 64 : 18,
            MediaQuery.of(context).size.height * 0.4,
            widget.isDesktop ? 64 : 18,
            MediaQuery.of(context).size.height * 0.6,
          ),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          itemBuilder: (context, index) {
            // ── Branding outro card ───────────────────────────
            if (index == lyrics.length) {
              return StreamBuilder<MediaItem?>(
                stream: widget.player.aniplixPlayer.mediaItem,
                builder: (context, snap) {
                  final item = snap.data;
                  final artRaw = item?.artUri?.toString() ?? '';
                  final artUrl = (artRaw.isNotEmpty && artRaw != 'null' && !artRaw.startsWith('data:'))
                      ? formatImgURL(artRaw, ImageQuality.medium)
                      : null;
                  return _LyricsOutroCard(
                    title: item?.title ?? '',
                    artist: item?.artist ?? '',
                    artUrl: artUrl,
                    isDesktop: widget.isDesktop,
                  );
                },
              );
            }

            final lyric = lyrics[index];
            final nextStart = index + 1 < lyrics.length
                ? lyrics[index + 1].start
                : lyric.start + const Duration(seconds: 5);
            return MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  widget.onInteraction();
                  widget.player.aniplixPlayer.seek(
                    lyric.start - widget.lyricOffset,
                  );
                },
                child: KaraokeLyricLine(
                  text: lyric.text,
                  translatedText: (widget.translatedLines != null &&
                          index < widget.translatedLines!.length)
                      ? widget.translatedLines![index]
                      : null,
                  startTime: lyric.start,
                  endTime: nextStart,
                  isActive: index == _currentIndex,
                  isPast: index < _currentIndex,
                  positionNotifier: widget.positionNotifier,
                  isDesktop: widget.isDesktop,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class KaraokeLyricLine extends StatelessWidget {
  final String text;
  final String? translatedText;
  final Duration startTime;
  final Duration endTime;
  final bool isActive;
  final bool isPast;
  final ValueNotifier<Duration> positionNotifier;
  final bool isDesktop;

  const KaraokeLyricLine({
    super.key,
    required this.text,
    this.translatedText,
    required this.startTime,
    required this.endTime,
    required this.isActive,
    required this.isPast,
    required this.positionNotifier,
    required this.isDesktop,
  });

  @override
  Widget build(BuildContext context) {
    final primaryInk = context.appTextPrimaryColor;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: RepaintBoundary(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final defaultStyle = DefaultTextStyle.of(context).style;
                final textScaler = MediaQuery.textScalerOf(context);
                final fontSize = _fitFontSize(
                  text,
                  constraints.maxWidth,
                  isDesktop,
                  defaultStyle,
                  textScaler,
                );
                final textStyle = TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  height: 1.38,
                );
                final resolvedStyle = defaultStyle.merge(textStyle);

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: isActive ? 1.0 : (isPast ? 0.25 : 0.4),
                      child: isActive
                          ? Builder(
                              builder: (context) {
                                final visualLines = _splitVisualLines(
                                  text,
                                  resolvedStyle,
                                  constraints.maxWidth,
                                  textScaler,
                                );
                                return ValueListenableBuilder<Duration>(
                                  valueListenable: positionNotifier,
                                  builder: (context, currentPosition, _) {
                                    final elapsed =
                                        currentPosition.inMilliseconds -
                                        startTime.inMilliseconds;
                                    final total =
                                        endTime.inMilliseconds -
                                        startTime.inMilliseconds;
                                    final progress = total > 0
                                        ? (elapsed / total).clamp(0.0, 1.0)
                                        : 1.0;

                                    if (visualLines.length <= 1) {
                                      return _buildLineShader(
                                        text: text,
                                        style: textStyle,
                                        primaryInk: primaryInk,
                                        lineProgress: progress,
                                      );
                                    }

                                    final totalWidth = visualLines.fold<double>(
                                      0.0,
                                      (sum, l) => sum + l.width,
                                    );
                                    double cursor = 0.0;

                                    return Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (final line in visualLines)
                                          Builder(
                                            builder: (_) {
                                              final share = totalWidth > 0
                                                  ? line.width / totalWidth
                                                  : 1.0 / visualLines.length;
                                              final startFrac = cursor;
                                              final endFrac =
                                                  (cursor + share).clamp(0.0, 1.0);
                                              cursor = endFrac;
                                              final span = endFrac - startFrac;
                                              final lineProgress = span > 0.0001
                                                  ? ((progress - startFrac) / span)
                                                      .clamp(0.0, 1.0)
                                                  : (progress >= endFrac
                                                      ? 1.0
                                                      : 0.0);
                                              return _buildLineShader(
                                                text: line.text,
                                                style: textStyle,
                                                primaryInk: primaryInk,
                                                lineProgress: lineProgress,
                                              );
                                            },
                                          ),
                                      ],
                                    );
                                  },
                                );
                              },
                            )
                          : Text(
                              text,
                              textAlign: TextAlign.center,
                              style: textStyle.copyWith(color: primaryInk),
                            ),
                    ),
                    if (translatedText != null &&
                        translatedText!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: _AiStreamingTranslationText(
                          text: translatedText!,
                          color: primaryInk.withValues(
                            alpha: isActive ? 0.72 : 0.42,
                          ),
                          fontSize: isDesktop ? 15 : 13,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  double _fitFontSize(
    String rawText,
    double maxWidth,
    bool desktop,
    TextStyle defaultStyle,
    TextScaler textScaler,
  ) {
    final maxFont = desktop ? 24.0 : 21.0;
    final minSingleLineFont = desktop ? 17.5 : 15.0;
    if (rawText.isEmpty || maxWidth <= 0 || !maxWidth.isFinite) {
      return maxFont;
    }

    final probeStyle = defaultStyle.merge(
      TextStyle(
        fontSize: maxFont,
        fontWeight: FontWeight.w800,
        height: 1.38,
      ),
    );
    final painter = TextPainter(
      text: TextSpan(text: rawText, style: probeStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();

    final naturalWidth = painter.width;
    painter.dispose();

    if (naturalWidth <= maxWidth) return maxFont;

    final scaled = (maxFont * (maxWidth / naturalWidth) * 0.96).floorToDouble();
    if (scaled >= minSingleLineFont) {
      return scaled;
    }
    // Very long line: wrap cleanly into 2 balanced lines at readable size
    return desktop ? 19.0 : 16.5;
  }

  Widget _buildLineShader({
    required String text,
    required TextStyle style,
    required Color primaryInk,
    required double lineProgress,
  }) {
    return ShaderMask(
      shaderCallback: (bounds) {
        return LinearGradient(
          colors: [
            primaryInk,
            primaryInk.withValues(alpha: 0.35),
          ],
          stops: [
            lineProgress,
            (lineProgress + 0.05).clamp(0.0, 1.0),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ).createShader(bounds);
      },
      blendMode: BlendMode.srcIn,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: style,
      ),
    );
  }

  List<_VisualLine> _splitVisualLines(
    String rawText,
    TextStyle style,
    double maxWidth,
    TextScaler textScaler,
  ) {
    if (rawText.isEmpty || maxWidth <= 0 || !maxWidth.isFinite) {
      return [_VisualLine(rawText, 1.0)];
    }
    final painter = TextPainter(
      text: TextSpan(text: rawText, style: style),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout(maxWidth: maxWidth);

    final metrics = painter.computeLineMetrics();
    if (metrics.length <= 1) {
      final w = metrics.isNotEmpty ? metrics.first.width : 1.0;
      painter.dispose();
      return [_VisualLine(rawText, w > 0 ? w : 1.0)];
    }

    final result = <_VisualLine>[];
    int startOffset = 0;
    for (int i = 0; i < metrics.length; i++) {
      final m = metrics[i];
      final y = m.baseline - m.ascent * 0.35;
      final endOffset = i == metrics.length - 1
          ? rawText.length
          : painter
              .getPositionForOffset(Offset(maxWidth, y))
              .offset
              .clamp(startOffset, rawText.length);
      final slice = rawText.substring(startOffset, endOffset).trim();
      if (slice.isNotEmpty) {
        result.add(_VisualLine(slice, m.width > 0 ? m.width : 1.0));
      }
      startOffset = endOffset;
      while (startOffset < rawText.length && rawText[startOffset] == ' ') {
        startOffset++;
      }
    }
    painter.dispose();
    return result.isEmpty ? [_VisualLine(rawText, 1.0)] : result;
  }
}

class _VisualLine {
  final String text;
  final double width;
  const _VisualLine(this.text, this.width);
}

// ── Branding Outro Card ───────────────────────────────────────────────────────
class _LyricsOutroCard extends StatelessWidget {
  final String title;
  final String artist;
  final String? artUrl;
  final bool isDesktop;

  const _LyricsOutroCard({
    required this.title,
    required this.artist,
    required this.artUrl,
    required this.isDesktop,
  });

  @override
  Widget build(BuildContext context) {
    final artSize = isDesktop ? 120.0 : 88.0;

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: 40,
        horizontal: isDesktop ? 40 : 20,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── "You are listening to" label ──────────────
              Text(
                'You are listening to',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: isDesktop ? 13 : 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.6,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
              const SizedBox(height: 20),

              // ── Album Art ────────────────────────────────
              if (artUrl != null)
                Container(
                  width: artSize,
                  height: artSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 24,
                        spreadRadius: 2,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: CachedNetworkImage(
                    imageUrl: artUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => Container(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                ),
              const SizedBox(height: 18),

              // ── Song Title ────────────────────────────────
              if (title.isNotEmpty)
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isDesktop ? 22 : 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.3,
                  ),
                ),
              const SizedBox(height: 6),

              // ── Artist ────────────────────────────────────
              if (artist.isNotEmpty)
                Text(
                  artist,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isDesktop ? 14 : 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
              const SizedBox(height: 28),

              // ── "on AniPlix" branding pill ────────────────
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                  color: Colors.white.withValues(alpha: 0.07),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'on ',
                      style: TextStyle(
                        fontSize: isDesktop ? 13 : 11,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.5),
                        letterSpacing: 0.3,
                      ),
                    ),
                    Text(
                      'AniPlix',
                      style: TextStyle(
                        fontSize: isDesktop ? 13 : 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiStreamingTranslationText extends StatelessWidget {
  final String text;
  final Color color;
  final double fontSize;

  const _AiStreamingTranslationText({
    required this.text,
    required this.color,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final words = text.trim().split(RegExp(r'\s+'));
    final total = words.length.clamp(1, 60);
    final durationMs = (total * 55).clamp(240, 1100);

    return TweenAnimationBuilder<double>(
      key: ValueKey(text),
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: durationMs),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        final visibleCount = (t * words.length).ceil().clamp(1, words.length);
        final shown = words.take(visibleCount).join(' ');
        final isStreaming = visibleCount < words.length;

        return AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: (0.35 + 0.65 * t).clamp(0.0, 1.0),
          child: Text(
            isStreaming ? '$shown ▍' : shown,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontSize: fontSize,
              fontWeight: FontWeight.w500,
              height: 1.3,
            ),
          ),
        );
      },
    );
  }
}
