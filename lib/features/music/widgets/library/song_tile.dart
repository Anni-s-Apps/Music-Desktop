import 'dart:io';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart' hide DownloadProgress;
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/widgets/common/download_button_widget.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_options_sheet.dart';
import 'package:desktop_music_player/features/music/widgets/common/artist_avatar_stack.dart';
import 'package:desktop_music_player/features/music/widgets/common/song_playing_cover_indicator.dart';

export 'package:desktop_music_player/features/music/widgets/library/song_options_sheet.dart';

class SongTile extends StatefulWidget {
  final MediaItemModel song;
  final bool showOptions;
  final bool showPlayBtn;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onOptionsTap;
  final Widget? trailing;
  final bool compact;
  final double? height;
  final bool enableLongPress;
  final bool showPlaybackProgress;

  const SongTile({
    super.key,
    required this.song,
    this.showOptions = true,
    this.showPlayBtn = false,
    this.onTap,
    this.onLongPress,
    this.onOptionsTap,
    this.trailing,
    this.compact = false,
    this.height,
    this.enableLongPress = true,
    this.showPlaybackProgress = true,
  });

  @override
  State<SongTile> createState() => _SongTileState();
}

class _SongTileState extends State<SongTile> {
  double _aspectRatio = 1.0;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  @override
  void initState() {
    super.initState();
    _loadImageAspectRatio();
  }

  @override
  void didUpdateWidget(SongTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.artUri != widget.song.artUri) {
      _loadImageAspectRatio();
    }
  }

  void _loadImageAspectRatio() {
    final artUriStr = widget.song.artUri.toString();
    if (artUriStr.isEmpty || artUriStr == 'null') {
      setState(() {
        _aspectRatio = 1.0;
      });
      return;
    }

    final ImageProvider provider;
    if (artUriStr.startsWith('data:')) {
      try {
        provider = MemoryImage(Uri.parse(artUriStr).data!.contentAsBytes());
      } catch (_) {
        setState(() {
          _aspectRatio = 1.0;
        });
        return;
      }
    } else if (artUriStr.startsWith('/') || artUriStr.startsWith('file://')) {
      final path = artUriStr.startsWith('file://')
          ? Uri.parse(artUriStr).toFilePath()
          : artUriStr;
      provider = FileImage(File(path));
    } else {
      provider = CachedNetworkImageProvider(formatImgURL(artUriStr, ImageQuality.high));
    }

    _imageStream?.removeListener(_imageListener!);
    _imageStream = provider.resolve(ImageConfiguration.empty);
    _imageListener = ImageStreamListener(
      (ImageInfo info, bool _) {
        if (mounted) {
          setState(() {
            _aspectRatio = info.image.width / info.image.height;
          });
        }
      },
      onError: (dynamic exception, StackTrace? stackTrace) {
        if (mounted) {
          setState(() {
            _aspectRatio = 1.0;
          });
        }
      },
    );
    _imageStream!.addListener(_imageListener!);
  }

  @override
  void dispose() {
    _imageStream?.removeListener(_imageListener!);
    super.dispose();
  }

  Widget _buildAlbumArt(MediaItemModel song, BuildContext context) {
    final artUriStr = song.artUri.toString();
    final fallback = Container(
      color: context.appColors.cardBgColor,
      child: AppIcon(AppIcons.musicNote),
    );

    if (artUriStr.startsWith('data:')) {
      return Image.memory(
        Uri.parse(artUriStr).data!.contentAsBytes(),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      );
    }
    return CachedNetworkImage(
      imageUrl: formatImgURL(artUriStr, ImageQuality.high),
      fit: BoxFit.cover,
      placeholder: (context, url) =>
          Container(color: context.appColors.cardBgColor),
      errorWidget: (context, url, error) => fallback,
    );
  }

  @override
  Widget build(BuildContext context) {
    final trailingWidget = widget.trailing;

    return StreamBuilder<String?>(
      stream: context.read<PlayerProvider>().aniplixPlayer.loadingMediaId,
      builder: (context, loadSnap) {
            // True while this exact song is being loaded/fetched in the
            // background, so the tile shows a spinner instead of leaving the
            // user wondering whether their tap was registered.
            final isLoadingThis = loadSnap.data == widget.song.id;

            final tileHeight = widget.height ?? (widget.compact ? 48.0 : 54.0);
            final tileMaxImageHeight = widget.compact ? 36.0 : 44.0;

            return Container(
              height: tileHeight,
              margin: EdgeInsets.symmetric(
                horizontal: widget.compact ? 12 : 16,
                vertical: widget.compact ? 1 : 2,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  children: [
                    if (widget.showPlaybackProgress)
                      _SongTileProgressFill(songId: widget.song.id),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        splashColor: context.appColors.borderColorSubtle,
                        hoverColor: context.appColors.borderColorSubtle.withValues(alpha: 0.5),
                        highlightColor: context.appColors.borderColorSubtle.withValues(alpha: 0.5),
                        onTap: widget.onTap,
                        onLongPress: widget.enableLongPress
                            ? widget.onLongPress
                            : null,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: widget.compact ? 4 : 8,
                            vertical: widget.compact ? 2 : 3,
                          ),
                          child: Row(
                            children: [
                              if (isLoadingThis)
                                Padding(
                                  padding: const EdgeInsets.only(left: 4, right: 8),
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: context.appColors.primaryAccent,
                                    ),
                                  ),
                                ),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxHeight: tileMaxImageHeight,
                                    maxWidth: 82,
                                  ),
                                  child: AspectRatio(
                                    aspectRatio: _aspectRatio,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        _buildAlbumArt(widget.song, context),
                                        SongPlayingCoverIndicator(
                                          songId: widget.song.id,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.song.title,
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                        color: context.appColors.textPrimaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Builder(
                                      builder: (context) {
                                        final split = ArtistSplitResult.fromString(
                                          widget.song.artist,
                                        );
                                        final hasDuration = widget.song.duration != null &&
                                            widget.song.duration!.inSeconds > 0;
                                        final durationText = hasDuration
                                            ? "${widget.song.duration!.inMinutes}:${(widget.song.duration!.inSeconds % 60).toString().padLeft(2, '0')}"
                                            : null;

                                        return Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                split.primaryText,
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1,
                                                style: TextStyle(
                                                  color: context.appColors.textSecondaryColor,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                            if (split.remainingArtists.isNotEmpty) ...[
                                              const SizedBox(width: 4),
                                              ArtistAvatarStack(
                                                artists: split.remainingArtists,
                                                videoId: widget.song.id,
                                                maxAvatars: 4,
                                              ),
                                            ],
                                            if (durationText != null) ...[
                                              Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                                child: Text(
                                                  '•',
                                                  style: TextStyle(
                                                    color: context.appColors.textSecondaryColor.withValues(alpha: 0.6),
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                durationText,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w500,
                                                  color: context.appColors.textSecondaryColor,
                                                ),
                                              ),
                                            ],
                                          ],
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              if (widget.showPlayBtn)
                                StreamBuilder<String?>(
                                  stream: context
                                      .read<PlayerProvider>()
                                      .aniplixPlayer
                                      .loadingMediaId,
                                  builder: (context, loadingSnap) {
                                    final isLoading = loadingSnap.data == widget.song.id;
                                    return IconButton(
                                      icon: isLoading
                                          ? SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: context.appColors.primaryAccent,
                                              ),
                                            )
                                          : AppIcon(
                                              AppIcons.play,
                                              size: 28,
                                              color: context.appColors.primaryAccent,
                                            ),
                                      onPressed: isLoading ? null : widget.onTap,
                                    );
                                  },
                                ),
                              if (widget.showOptions) ...[
                                IconButton(
                                  icon: RotatedBox(
                                    quarterTurns: 1,
                                    child: AppIcon(
                                      AppIcons.moreVert,
                                      size: 20,
                                      color: context.appColors.textSecondaryColor,
                                    ),
                                  ),
                                  onPressed: widget.onOptionsTap ??
                                      () => showDefaultOptionsSheet(context, widget.song),
                                ),
                                DownloadButtonWidget(song: widget.song, size: 20),
                              ],
                              trailingWidget ?? const SizedBox.shrink(),
                            ],
                          ),
                        ),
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

class _NowPlayingIndicator extends StatefulWidget {
  const _NowPlayingIndicator();

  @override
  State<_NowPlayingIndicator> createState() => _NowPlayingIndicatorState();
}

class _NowPlayingIndicatorState extends State<_NowPlayingIndicator>
    with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  static const _durations = [450, 550, 400];
  static const _minHeights = [4.0, 3.0, 5.0];
  static const _maxHeights = [18.0, 14.0, 20.0];

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(3, (i) {
      return AnimationController(
        duration: Duration(milliseconds: _durations[i]),
        vsync: this,
      );
    });
    _animations = List.generate(3, (i) {
      return Tween<double>(begin: _minHeights[i], end: _maxHeights[i]).animate(
        CurvedAnimation(parent: _controllers[i], curve: Curves.easeInOut),
      );
    });
    for (int i = 0; i < 3; i++) {
      Future.delayed(Duration(milliseconds: i * 120), () {
        if (mounted) _controllers[i].repeat(reverse: true);
      });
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
    final color = context.appColors.primaryAccent;

    return Container(
      width: 20,
      height: 22,
      padding: const EdgeInsets.only(right: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(3, (i) {
          return AnimatedBuilder(
            animation: _animations[i],
            builder: (_, _) => Container(
              width: 3.5,
              height: _animations[i].value,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class SongTileSkeleton extends StatelessWidget {
  const SongTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: context.appColors.cardBgColor,
              ),
            ),
            SizedBox(width: 10),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 200,
                  height: 16,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: context.appColors.cardBgColor,
                  ),
                ),
                SizedBox(height: 6),
                Container(
                  width: 140,
                  height: 14,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: context.appColors.cardBgColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SongTileProgressFill extends StatelessWidget {
  final String songId;

  const _SongTileProgressFill({required this.songId});

  bool _isMatch(String currentId, String targetId) {
    if (currentId == targetId) return true;
    final c1 = currentId.replaceAll('youtube', '');
    final c2 = targetId.replaceAll('youtube', '');
    return c1.isNotEmpty && c1 == c2;
  }

  @override
  Widget build(BuildContext context) {
    final player = context.read<PlayerProvider>().aniplixPlayer;
    return StreamBuilder<MediaItem?>(
      stream: player.mediaItem,
      builder: (context, mediaSnap) {
        final currentItem = mediaSnap.data;
        if (currentItem == null || !_isMatch(currentItem.id, songId)) {
          return const SizedBox.shrink();
        }
        return StreamBuilder<Duration>(
          stream: player.audioPlayer.positionStream,
          builder: (context, posSnap) {
            final pos = posSnap.data ?? player.audioPlayer.position;
            final dur = player.audioPlayer.duration ??
                currentItem.duration ??
                Duration.zero;
            final progress = dur.inMilliseconds > 0
                ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
                : 0.0;
            if (progress <= 0) return const SizedBox.shrink();
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Positioned.fill(
              child: IgnorePointer(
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
                              : context.appColors.primary
                                  .withValues(alpha: 0.14),
                        ),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}
