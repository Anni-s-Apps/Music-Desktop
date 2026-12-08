import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/services/player/palette_service.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/pages/now_playing/widgets/now_playing_artwork_card.dart';
import 'package:desktop_music_player/features/music_reels/widgets/reels_sidebar_controls.dart';
import 'package:desktop_music_player/features/music_reels/widgets/reels_lyrics_overlay.dart';
import 'package:desktop_music_player/features/music_reels/widgets/reels_progress_bar.dart';
import 'package:desktop_music_player/features/music_reels/widgets/reels_top_app_bar.dart';
import 'package:desktop_music_player/features/music_reels/widgets/reels_video_layer.dart';
import 'package:desktop_music_player/features/music_reels/widgets/reels_heart_burst.dart';

class ReelsPageItem extends StatefulWidget {
  final MediaItem mediaItem;
  final bool showLyricsOverlay;
  final VoidCallback onToggleLyrics;
  final VoidCallback onOpenQueue;
  final Function(IconData) onTapFeedback;

  /// A live card is the current reel or one taking part in a swipe. Every other
  /// card of the stack (the ones peeking out behind) is a flat coloured box:
  /// before this, six full cards (lyrics list, sliders, palette, artwork) were
  /// built and kept repainting at the same time.
  final bool isLive;

  /// True only for the reel that is actually playing (lyrics, progress, video).
  final bool isCurrent;

  const ReelsPageItem({
    super.key,
    required this.mediaItem,
    required this.showLyricsOverlay,
    required this.onToggleLyrics,
    required this.onOpenQueue,
    required this.onTapFeedback,
    this.isLive = true,
    this.isCurrent = true,
  });

  @override
  State<ReelsPageItem> createState() => _ReelsPageItemState();
}

class _ReelsPageItemState extends State<ReelsPageItem> {
  final GlobalKey<ReelsHeartBurstOverlayState> _heartBurstKey = GlobalKey<ReelsHeartBurstOverlayState>();
  Offset _lastTapPosition = Offset.zero;
  Future<Color> _colorFuture = Future.value(Colors.black);
  String? _lastUrl;
  bool? _wasDark;
  bool _cleanMode = false;

  @override
  void initState() {
    super.initState();
    // Will be initialized in didChangeDependencies
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_wasDark != isDark) {
      _wasDark = isDark;
      _updateColorFuture();
    }
  }

  void _updateColorFuture() {
    if (!widget.isLive) return;
    final model = mediaItem2MediaItemModel(widget.mediaItem);
    final artUriStr = model.artUri?.toString() ?? '';
    final formattedUrl = artUriStr.isNotEmpty
        ? formatImgURL(artUriStr, ImageQuality.low)
        : '';
    _lastUrl = formattedUrl;
    _colorFuture = ArtworkPaletteService.getColorFromArtwork(formattedUrl, isDark: true);
  }

  @override
  void didUpdateWidget(ReelsPageItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    final model = mediaItem2MediaItemModel(widget.mediaItem);
    final artUriStr = model.artUri?.toString() ?? '';
    final formattedUrl = artUriStr.isNotEmpty
        ? formatImgURL(artUriStr, ImageQuality.low)
        : '';
    if (!widget.isLive) return;
    if (_lastUrl != formattedUrl || (!oldWidget.isLive && widget.isLive)) {
      setState(() {
        _lastUrl = formattedUrl;
        _colorFuture = ArtworkPaletteService.getColorFromArtwork(formattedUrl, isDark: true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final model = mediaItem2MediaItemModel(widget.mediaItem);
    final artUriStr = model.artUri?.toString() ?? '';

    if (!widget.isLive) {
      final art = artUriStr.isNotEmpty ? formatImgURL(artUriStr, ImageQuality.low) : '';
      return ColoredBox(
        color: ArtworkPaletteService.peek(art, isDark: true) ?? const Color(0xFF0B0B11),
      );
    }

    // read, not watch: PlayerProvider notifies every second while a sleep timer
    // runs, which used to rebuild every card of the stack each second.
    final player = context.read<PlayerProvider>();
    final cacheW = (MediaQuery.of(context).size.width * MediaQuery.of(context).devicePixelRatio)
        .round()
        .clamp(256, 1080);

    final topPadding = MediaQuery.of(context).padding.top;

    return FutureBuilder<Color>(
      future: _colorFuture,
      builder: (context, colorSnap) {
        final paletteColor = colorSnap.data ?? const Color(0xFF0B0B11);

        return Stack(
          fit: StackFit.expand,
          children: [
            // Deep cinematic backdrop (always dark so white lyrics & controls pop)
            AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(paletteColor, const Color(0xFF0B0B11), 0.35)!,
                    const Color(0xFF09090E),
                  ],
                ),
              ),
            ),

            // Center Tap & Double-Tap / Long-Press Gesture Detector
            GestureDetector(
              onTapDown: (details) {
                debugPrint('[Reels Gesture] 👆 TapDown at pos=(${details.localPosition.dx.toStringAsFixed(1)}, ${details.localPosition.dy.toStringAsFixed(1)}) for song="${model.title}" (id=${model.id})');
              },
              onTap: () {
                final isPlaying = player.aniplixPlayer.audioPlayer.playing;
                debugPrint('[Reels Gesture] ⏯️ Single Tap received! Currently isPlaying=$isPlaying');
                if (isPlaying) {
                  player.aniplixPlayer.pause();
                  widget.onTapFeedback(AppIcons.pause);
                } else {
                  player.aniplixPlayer.play();
                  widget.onTapFeedback(AppIcons.play);
                }
              },
              onDoubleTapDown: (details) {
                _lastTapPosition = details.localPosition;
                debugPrint('[Reels Gesture] ❤️ DoubleTapDown at pos=(${details.localPosition.dx.toStringAsFixed(1)}, ${details.localPosition.dy.toStringAsFixed(1)}) for song="${model.title}"');
              },
              onDoubleTapCancel: () {
                debugPrint('[Reels Gesture] ⚠️ DoubleTapCancel! Arena rejected or timed out');
              },
              onDoubleTap: () async {
                debugPrint('[Reels Gesture] 🔥 DoubleTap FIRED for song="${model.title}" (id=${model.id})');
                // Trigger Instagram/TikTok style multi-heart burst animation right at tap location
                final renderBox = context.findRenderObject() as RenderBox?;
                final pos = (_lastTapPosition != Offset.zero)
                    ? _lastTapPosition
                    : (renderBox != null
                        ? Offset(renderBox.size.width / 2, renderBox.size.height / 2)
                        : const Offset(200, 350));
                _heartBurstKey.currentState?.triggerBurst(pos);

                try {
                  final beforeFav = await MusicDBService.isFavorite(model.id);
                  debugPrint('[Reels Gesture] 📊 Before toggleFavorite: isFav=$beforeFav');
                  // Double-tap ensures the song is liked and updates sidebar
                  await MusicDBService.setFavorite(model, true);
                  final afterFav = await MusicDBService.isFavorite(model.id);
                  debugPrint('[Reels Gesture] ✅ After setFavorite: isFav=$afterFav');
                } catch (e, st) {
                  debugPrint('[Reels Gesture] ❌ ERROR during onDoubleTap favorite toggle: $e\n$st');
                }
              },
              onLongPress: () {
                debugPrint('[Reels Gesture] ⏱️ LongPress triggered! Toggling cleanMode to ${!_cleanMode}');
                HapticFeedback.mediumImpact();
                setState(() => _cleanMode = !_cleanMode);
              },
              behavior: HitTestBehavior.translucent,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Compact Desktop Artwork Card & Middle Lyrics column
                  Positioned(
                    top: topPadding + 68,
                    bottom: 66,
                    left: 16,
                    right: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: SizedBox(
                            width: 210,
                            height: 210,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: widget.isCurrent && reelHasVideo(model)
                                  ? ReelsVideoLayer(
                                      key: ValueKey('rv_${model.id}'),
                                      song: model,
                                      poster: NowPlayingArtworkCard(
                                        artUriStr: artUriStr,
                                        cacheWidth: cacheW,
                                      ),
                                    )
                                  : NowPlayingArtworkCard(
                                      artUriStr: artUriStr,
                                      cacheWidth: cacheW,
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 8, right: 64),
                            child: ReelsLyricsOverlay(
                              isVisible: widget.showLyricsOverlay && widget.isCurrent,
                              mediaItem: model,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Right Side Vertical Glassmorphic Control Sidebar (Clean Video Mode aware)
            Positioned(
              right: 12,
              bottom: 64,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: _cleanMode ? 0.0 : 1.0,
                child: IgnorePointer(
                  ignoring: _cleanMode,
                  child: ReelsSidebarControls(
                    model: model,
                    showLyricsOverlay: widget.showLyricsOverlay,
                    onToggleLyrics: widget.onToggleLyrics,
                    onOpenQueue: widget.onOpenQueue,
                    paletteColor: paletteColor,
                    onLikeBurst: (globalPos) {
                      final box = context.findRenderObject() as RenderBox?;
                      final localPos = (box != null && box.hasSize)
                          ? box.globalToLocal(globalPos)
                          : globalPos;
                      _heartBurstKey.currentState?.triggerBurst(localPos, showMainHeart: false);
                    },
                  ),
                ),
              ),
            ),

            // Bottom Interactive Seeking Progress Bar (Clean Video Mode aware)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: _cleanMode ? 0.0 : 1.0,
                child: IgnorePointer(
                  ignoring: _cleanMode,
                  child: widget.isCurrent
                      ? ReelsProgressBar(player: player, paletteColor: paletteColor)
                      : const SizedBox(height: 40),
                ),
              ),
            ),

            // Top Bar Header with dynamic palette color styling (Clean Video Mode aware)
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 12,
              right: 12,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: _cleanMode ? 0.0 : 1.0,
                child: IgnorePointer(
                  ignoring: _cleanMode,
                  child: ReelsTopAppBar(model: model, paletteColor: paletteColor),
                ),
              ),
            ),

            // Instagram/TikTok style Multi-Heart Burst Overlay
            ReelsHeartBurstOverlay(key: _heartBurstKey),
          ],
        );
      },
    );
  }
}
