import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/providers/downloader_provider.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class ReelsSidebarControls extends StatelessWidget {
  final MediaItemModel model;
  final bool showLyricsOverlay;
  final VoidCallback onToggleLyrics;
  final VoidCallback onOpenQueue;
  final Color paletteColor;
  final void Function(Offset pos)? onLikeBurst;

  const ReelsSidebarControls({
    super.key,
    required this.model,
    required this.showLyricsOverlay,
    required this.onToggleLyrics,
    required this.onOpenQueue,
    required this.paletteColor,
    this.onLikeBurst,
  });

  @override
  Widget build(BuildContext context) {
    final lyricsProvider = context.watch<MusicLyricsProvider>();
    final isCurrentMedia = lyricsProvider.currentMediaItem?.id == model.id;
    final hasLyrics = isCurrentMedia &&
        lyricsProvider.status == LyricsStatus.loaded &&
        (lyricsProvider.lyrics.lyricsPlain.trim().isNotEmpty ||
            (lyricsProvider.lyrics.parsedLyrics?.lyrics.isNotEmpty ?? false));

    final screenHeight = MediaQuery.of(context).size.height;
    final buttonSize = (screenHeight * 0.056).clamp(42.0, 48.0);
    final spacing = (screenHeight * 0.014).clamp(10.0, 14.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Play/Pause Button
        _ReelsPlayPauseButton(paletteColor: paletteColor, size: buttonSize),
        SizedBox(height: spacing),

        // 2. Like Button
        _ReelsLikeButton(
          model: model,
          paletteColor: paletteColor,
          size: buttonSize,
          onLikeBurst: onLikeBurst,
        ),
        SizedBox(height: spacing),

        // 3. Download Button
        _ReelsDownloadButton(model: model, paletteColor: paletteColor, size: buttonSize),
        SizedBox(height: spacing),

        // 4. Lyrics Button
        ReelsSquircleIconButton(
          icon: showLyricsOverlay
              ? AppIcons.musicNote
              : AppIcons.musicNote,
          label: tr.tLyrics,
          isActive: showLyricsOverlay && hasLyrics,
          isEnabled: hasLyrics,
          onTap: onToggleLyrics,
          paletteColor: paletteColor,
          size: buttonSize,
        ),
        SizedBox(height: spacing),

        // 5. Queue Button (Tap: Open Queue, Long Press: Add to Music Queue)
        ReelsSquircleIconButton(
          icon: AppIcons.queue,
          label: tr.tQueue,
          onTap: onOpenQueue,
          onLongPress: () {
            HapticFeedback.mediumImpact();
            context.read<PlayerProvider>().aniplixPlayer.addQueueItem(model);
            UnifiedNotification.show(
              context,
              message: tr.tAddedToQueue,
              duration: const Duration(seconds: 1),
            );
          },
          paletteColor: paletteColor,
          size: buttonSize,
        ),
      ],
    );
  }
}

class ReelsSquircleIconButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isActive;
  final double size;
  final Widget? customContent;
  final Color paletteColor;
  final bool isEnabled;

  const ReelsSquircleIconButton({
    super.key,
    required this.icon,
    this.label = '',
    required this.onTap,
    this.onLongPress,
    required this.paletteColor,
    this.isActive = false,
    this.size = 42.0,
    this.customContent,
    this.isEnabled = true,
  });

  @override
  State<ReelsSquircleIconButton> createState() => _ReelsSquircleIconButtonState();
}

class _ReelsSquircleIconButtonState extends State<ReelsSquircleIconButton> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (!widget.isEnabled || _isPressed == value) return;
    setState(() => _isPressed = value);
  }

  Future<void> _handleTap() async {
    if (!widget.isEnabled) return;
    await HapticFeedback.selectionClick();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(14);
    final hsl = HSLColor.fromColor(widget.paletteColor);
    final isNeutral =
        widget.paletteColor == Colors.black || hsl.saturation < 0.12;
    final activeAccent = isNeutral
        ? Colors.white
        : hsl
            .withLightness(hsl.lightness.clamp(0.42, 0.56))
            .withSaturation(hsl.saturation.clamp(0.45, 0.85))
            .toColor();

    final containerColor = !widget.isEnabled
        ? Colors.black.withValues(alpha: 0.25)
        : (widget.isActive
            ? (isNeutral
                ? Colors.white.withValues(alpha: 0.94)
                : activeAccent.withValues(alpha: 0.90))
            : Colors.black.withValues(alpha: 0.52));

    final borderColor = !widget.isEnabled
        ? Colors.white.withValues(alpha: 0.08)
        : (widget.isActive
            ? Colors.white.withValues(alpha: isNeutral ? 1.0 : 0.45)
            : Colors.white.withValues(alpha: 0.22));

    final iconColor = !widget.isEnabled
        ? Colors.white.withValues(alpha: 0.25)
        : (widget.isActive && isNeutral ? Colors.black87 : Colors.white);

    // Label is ALWAYS consistent, crisp white with strong black shadow (never tinted or washed out)
    final labelColor = !widget.isEnabled
        ? Colors.white.withValues(alpha: 0.35)
        : Colors.white;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedScale(
          scale: _isPressed ? 0.90 : 1.0,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: containerColor,
              borderRadius: borderRadius,
              border: Border.all(
                color: borderColor,
                width: widget.isActive ? 1.4 : 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.40),
                  blurRadius: _isPressed ? 4 : 8,
                  offset: const Offset(0, 3),
                ),
                if (widget.isEnabled && widget.isActive && !isNeutral)
                  BoxShadow(
                    color: activeAccent.withValues(alpha: 0.35),
                    blurRadius: _isPressed ? 4 : 10,
                    spreadRadius: 0.5,
                  ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: borderRadius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                mouseCursor: widget.isEnabled
                    ? SystemMouseCursors.click
                    : SystemMouseCursors.basic,
                onTap: widget.isEnabled ? _handleTap : null,
                onLongPress: widget.isEnabled ? widget.onLongPress : null,
                onTapDown: widget.isEnabled ? (_) => _setPressed(true) : null,
                onTapUp: widget.isEnabled ? (_) => _setPressed(false) : null,
                onTapCancel: widget.isEnabled ? () => _setPressed(false) : null,
                child: widget.customContent ??
                    AppIcon(
                      widget.icon,
                      color: iconColor,
                      size: widget.size * 0.50,
                    ),
              ),
            ),
          ),
        ),
        if (widget.label.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            widget.label,
            style: AppTypography.inter(
              fontSize: (widget.size * 0.24).clamp(10.0, 11.5),
              fontWeight: FontWeight.w700,
              color: labelColor,
              shadows: [
                Shadow(
                  color: Colors.black.withValues(alpha: 0.90),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ReelsPlayPauseButton extends StatelessWidget {
  final Color paletteColor;
  final double size;

  const _ReelsPlayPauseButton({required this.paletteColor, required this.size});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();

    return StreamBuilder<String?>(
      stream: player.aniplixPlayer.loadingMediaId,
      builder: (context, loadSnap) {
        final isLoading = loadSnap.data != null;
        return StreamBuilder<bool>(
          stream: player.aniplixPlayer.audioPlayer.playingStream,
          builder: (context, playSnap) {
            final isPlaying = playSnap.data ?? false;
            if (isLoading) {
              return ReelsSquircleIconButton(
                icon: AppIcons.musicNote,
                label: tr.tLoading,
                isActive: true,
                paletteColor: paletteColor,
                onTap: () {},
                size: size,
                customContent: Center(
                  child: SizedBox(
                    width: size * 0.52,
                    height: size * 0.52,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ),
              );
            }
            return ReelsSquircleIconButton(
              icon: isPlaying ? AppIcons.pause : AppIcons.play,
              label: isPlaying ? 'Pause' : 'Play',
              isActive: isPlaying,
              paletteColor: paletteColor,
              size: size,
              onTap: () {
                if (isPlaying) {
                  player.aniplixPlayer.pause();
                } else {
                  player.aniplixPlayer.play();
                }
              },
            );
          },
        );
      },
    );
  }
}

class _ReelsLikeButton extends StatefulWidget {
  final MediaItemModel model;
  final Color paletteColor;
  final double size;
  final void Function(Offset pos)? onLikeBurst;

  const _ReelsLikeButton({
    required this.model,
    required this.paletteColor,
    required this.size,
    this.onLikeBurst,
  });

  @override
  State<_ReelsLikeButton> createState() => _ReelsLikeButtonState();
}

class _ReelsLikeButtonState extends State<_ReelsLikeButton> {
  bool _isLiked = false;

  @override
  void initState() {
    super.initState();
    _checkFavorite();
    MusicDBService.favoritesChangeNotifier.addListener(_onFavoritesChanged);
  }

  @override
  void dispose() {
    MusicDBService.favoritesChangeNotifier.removeListener(_onFavoritesChanged);
    super.dispose();
  }

  void _onFavoritesChanged() {
    _checkFavorite();
  }

  @override
  void didUpdateWidget(covariant _ReelsLikeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.model.id != widget.model.id) {
      _checkFavorite();
    }
  }

  Future<void> _checkFavorite() async {
    final isFav = await MusicDBService.isFavorite(widget.model.id);
    debugPrint('[Reels Sidebar] 🔍 _checkFavorite for "${widget.model.title}" (id=${widget.model.id}) -> isFav=$isFav');
    if (mounted) setState(() => _isLiked = isFav);
  }

  Future<void> _toggleFavorite() async {
    final wasLiked = _isLiked;
    debugPrint('[Reels Sidebar] 🔘 Like button tapped for "${widget.model.title}" (id=${widget.model.id}), currently _isLiked=$_isLiked');
    if (!wasLiked) {
      final box = context.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        final pos = box.localToGlobal(Offset(box.size.width / 2, box.size.height / 2));
        widget.onLikeBurst?.call(pos);
      }
    }
    try {
      await MusicDBService.toggleFavorite(widget.model);
      final newFav = await MusicDBService.isFavorite(widget.model.id);
      debugPrint('[Reels Sidebar] ✅ Toggled like button for "${widget.model.title}", new DB state isFav=$newFav');
      if (mounted) setState(() => _isLiked = newFav);
    } catch (e, st) {
      debugPrint('[Reels Sidebar] ❌ Error in _toggleFavorite: $e\n$st');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ReelsSquircleIconButton(
      icon: AppIcons.favorite,
      label: _isLiked ? 'Liked' : tr.tLike98b8,
      isActive: _isLiked,
      onTap: _toggleFavorite,
      paletteColor: _isLiked ? const Color(0xFFFF2D55) : widget.paletteColor,
      size: widget.size,
    );
  }
}

class _ReelsDownloadButton extends StatelessWidget {
  final MediaItemModel model;
  final Color paletteColor;
  final double size;

  const _ReelsDownloadButton({
    required this.model,
    required this.paletteColor,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<DownloaderProvider>(
      builder: (context, downloader, _) {
        final isDownloading =
            downloader.downloads.any((p) => p.task.song.id == model.id);
        final isDownloaded =
            downloader.downloaded.any((s) => s.id == model.id);

        if (isDownloading) {
          final activeDownload = downloader.downloads.firstWhere(
            (p) => p.task.song.id == model.id,
          );
          final pct = (activeDownload.status.progress * 100).toInt();

          return ReelsSquircleIconButton(
            icon: AppIcons.download,
            label: '$pct%',
            isActive: true,
            onTap: () {},
            paletteColor: paletteColor,
            size: size,
            customContent: Center(
              child: SizedBox(
                width: size * 0.48,
                height: size * 0.48,
                child: CircularProgressIndicator(
                  value: activeDownload.status.progress,
                  strokeWidth: 2.2,
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
            ),
          );
        }

        if (isDownloaded) {
          return ReelsSquircleIconButton(
            icon: AppIcons.downloadDone,
            label: tr.tSaved,
            isActive: true,
            onTap: () {
              UnifiedNotification.show(
                context,
                message: tr.tSongIsSavedOffline,
                duration: const Duration(seconds: 2),
              );
            },
            paletteColor: paletteColor,
            size: size,
          );
        }

        return ReelsSquircleIconButton(
          icon: AppIcons.download,
          label: tr.tSavec9cc,
          isActive: false,
          onTap: () {
            downloader.downloadSong(
              model,
              onMessage: (msg) {
                UnifiedNotification.show(
                  context,
                  message: msg,
                  duration: const Duration(seconds: 2),
                );
              },
            );
          },
          paletteColor: paletteColor,
          size: size,
        );
      },
    );
  }
}
