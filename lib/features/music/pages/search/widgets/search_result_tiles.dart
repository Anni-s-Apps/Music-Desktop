import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import 'package:desktop_music_player/features/music/widgets/common/artist_avatar_stack.dart';
import 'package:desktop_music_player/features/music/widgets/common/song_playing_cover_indicator.dart';

class SongFullWidthRow extends StatefulWidget {
  final String title;
  final String subtitle;
  final String imageUrl;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;
  final bool? isWide;
  final String? songId;

  const SongFullWidthRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.onTap,
    this.onMoreTap,
    this.isWide,
    this.songId,
  });

  @override
  State<SongFullWidthRow> createState() => _SongFullWidthRowState();
}

class _SongFullWidthRowState extends State<SongFullWidthRow> {
  double _aspectRatio = 1.0;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  @override
  void initState() {
    super.initState();
    _loadImageAspectRatio();
  }

  @override
  void didUpdateWidget(SongFullWidthRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl || oldWidget.isWide != widget.isWide) {
      _loadImageAspectRatio();
    }
  }

  void _loadImageAspectRatio() {
    if (widget.imageUrl.isEmpty || widget.imageUrl == 'null') {
      setState(() {
        _aspectRatio = 1.0;
      });
      return;
    }

    // Fast heuristic before image stream resolves
    if (widget.isWide == true) {
      _aspectRatio = 16 / 9;
    } else {
      final urlLower = widget.imageUrl.toLowerCase();
      if (urlLower.contains('/vi/') ||
          urlLower.contains('default.jpg') ||
          urlLower.contains('default.webp') ||
          urlLower.contains('hqdefault') ||
          urlLower.contains('mqdefault')) {
        _aspectRatio = 16 / 9;
      } else {
        _aspectRatio = 1.0;
      }
    }

    // Auto-detect exact natural dimensions via image stream
    final ImageProvider provider;
    if (widget.imageUrl.startsWith('/') || widget.imageUrl.startsWith('file://')) {
      final path = widget.imageUrl.startsWith('file://')
          ? Uri.parse(widget.imageUrl).toFilePath()
          : widget.imageUrl;
      provider = FileImage(File(path));
    } else {
      final formattedUrl = formatImgURL(widget.imageUrl, ImageQuality.high);
      provider = CachedNetworkImageProvider(formattedUrl);
    }

    if (_imageListener != null) {
      _imageStream?.removeListener(_imageListener!);
    }
    _imageStream = provider.resolve(ImageConfiguration.empty);
    _imageListener = ImageStreamListener(
      (ImageInfo info, bool _) {
        if (mounted) {
          final ratio = info.image.width / info.image.height;
          if ((ratio - _aspectRatio).abs() > 0.05) {
            setState(() {
              _aspectRatio = ratio;
            });
          }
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
    if (_imageListener != null) {
      _imageStream?.removeListener(_imageListener!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      height: 54,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          children: [
            if (widget.songId != null)
              _SearchSongProgressFill(songId: widget.songId!),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              splashColor: theme.appColors.primary.withValues(alpha: 0.12),
              hoverColor: theme.appColors.onSurface.withValues(alpha: 0.05),
              highlightColor: theme.appColors.onSurface.withValues(alpha: 0.05),
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: Row(
                  children: [
                    // Thumbnail / Artwork with native dynamic aspect ratio & MusicAlbumArt
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxHeight: 44,
                          maxWidth: 82,
                        ),
                        child: AspectRatio(
                          aspectRatio: _aspectRatio.clamp(0.7, 1.8),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              MusicAlbumArt(
                                artUriStr: widget.imageUrl,
                                fit: BoxFit.cover,
                                quality: ImageQuality.high,
                              ),
                              if (widget.songId != null)
                                SongPlayingCoverIndicator(
                                  songId: widget.songId!,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Title & Subtitle
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: theme.appColors.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Builder(
                            builder: (context) {
                              final split = ArtistSplitResult.fromString(
                                widget.subtitle,
                              );
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      split.primaryText,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: theme.appColors.onSurface
                                            .withValues(alpha: 0.65),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (split.remainingArtists.isNotEmpty) ...[
                                    const SizedBox(width: 4),
                                    ArtistAvatarStack(
                                      artists: split.remainingArtists,
                                      videoId: widget.songId ?? '',
                                      maxAvatars: 4,
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    // Options button
                    if (widget.onMoreTap != null)
                      IconButton(
                        icon: RotatedBox(
                          quarterTurns: 1,
                          child: AppIcon(AppIcons.moreVert, size: 20),
                        ),
                        color: theme.appColors.onSurface.withValues(alpha: 0.5),
                        onPressed: widget.onMoreTap,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchNowPlayingIndicator extends StatefulWidget {
  const _SearchNowPlayingIndicator();

  @override
  State<_SearchNowPlayingIndicator> createState() => _SearchNowPlayingIndicatorState();
}

class _SearchNowPlayingIndicatorState extends State<_SearchNowPlayingIndicator>
    with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  static const _durations = [450, 550, 400];
  static const _minHeights = [4.0, 3.0, 5.0];
  static const _maxHeights = [16.0, 13.0, 18.0];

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
    final color = context.appColors.primary;
    return Container(
      width: 18,
      height: 20,
      padding: const EdgeInsets.only(right: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(3, (i) {
          return AnimatedBuilder(
            animation: _animations[i],
            builder: (_, _) => Container(
              width: 3.0,
              height: _animations[i].value,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.4),
                    blurRadius: 3,
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class PlaylistFullWidthRow extends StatefulWidget {
  final String title;
  final String subtitle;
  final String imageUrl;
  final VoidCallback onTap;
  final bool? isWide;

  const PlaylistFullWidthRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.onTap,
    this.isWide,
  });

  @override
  State<PlaylistFullWidthRow> createState() => _PlaylistFullWidthRowState();
}

class _PlaylistFullWidthRowState extends State<PlaylistFullWidthRow> {
  double _aspectRatio = 1.0;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  @override
  void initState() {
    super.initState();
    _loadImageAspectRatio();
  }

  @override
  void didUpdateWidget(PlaylistFullWidthRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl || oldWidget.isWide != widget.isWide) {
      _loadImageAspectRatio();
    }
  }

  void _loadImageAspectRatio() {
    if (widget.imageUrl.isEmpty || widget.imageUrl == 'null') {
      setState(() {
        _aspectRatio = 1.0;
      });
      return;
    }

    if (widget.isWide == true) {
      _aspectRatio = 16 / 9;
    } else {
      final urlLower = widget.imageUrl.toLowerCase();
      if (urlLower.contains('/vi/') ||
          urlLower.contains('default.jpg') ||
          urlLower.contains('default.webp') ||
          urlLower.contains('hqdefault') ||
          urlLower.contains('mqdefault')) {
        _aspectRatio = 16 / 9;
      } else {
        _aspectRatio = 1.0;
      }
    }

    final ImageProvider provider;
    if (widget.imageUrl.startsWith('/') || widget.imageUrl.startsWith('file://')) {
      final path = widget.imageUrl.startsWith('file://')
          ? Uri.parse(widget.imageUrl).toFilePath()
          : widget.imageUrl;
      provider = FileImage(File(path));
    } else {
      final formattedUrl = formatImgURL(widget.imageUrl, ImageQuality.high);
      provider = CachedNetworkImageProvider(formattedUrl);
    }

    if (_imageListener != null) {
      _imageStream?.removeListener(_imageListener!);
    }
    _imageStream = provider.resolve(ImageConfiguration.empty);
    _imageListener = ImageStreamListener(
      (ImageInfo info, bool _) {
        if (mounted) {
          final ratio = info.image.width / info.image.height;
          if ((ratio - _aspectRatio).abs() > 0.05) {
            setState(() {
              _aspectRatio = ratio;
            });
          }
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
    if (_imageListener != null) {
      _imageStream?.removeListener(_imageListener!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattedUrl = formatImgURL(widget.imageUrl, ImageQuality.high);

    return SizedBox(
      height: 68,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        splashColor: theme.appColors.primary.withValues(alpha: 0.12),
        hoverColor: theme.appColors.onSurface.withValues(alpha: 0.05),
        highlightColor: theme.appColors.onSurface.withValues(alpha: 0.05),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxHeight: 54,
                    maxWidth: 96,
                  ),
                  child: AspectRatio(
                    aspectRatio: _aspectRatio.clamp(0.7, 1.8),
                    child: CachedNetworkImage(
                      imageUrl: formattedUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(
                        color: theme.appColors.onSurface.withValues(alpha: 0.08),
                      ),
                      errorWidget: (_, _, _) => Container(
                        color: theme.appColors.onSurface.withValues(alpha: 0.1),
                        child: Center(
                          child: AppIcon(AppIcons.album, size: 24, color: theme.appColors.onSurface.withValues(alpha: 0.5)),
                        ),
                      ),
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
                      widget.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: theme.appColors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.appColors.onSurface.withValues(alpha: 0.65),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              AppIcon(
                AppIcons.chevronRight,
                size: 16,
                color: theme.appColors.onSurface.withValues(alpha: 0.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ArtistFullWidthRow extends StatelessWidget {
  final String name;
  final String imageUrl;
  final String? subtitle;
  final VoidCallback onTap;

  const ArtistFullWidthRow({
    super.key,
    required this.name,
    required this.imageUrl,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattedUrl = formatImgURL(imageUrl, ImageQuality.high);

    return SizedBox(
      height: 68,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        splashColor: theme.appColors.primary.withValues(alpha: 0.12),
        hoverColor: theme.appColors.onSurface.withValues(alpha: 0.05),
        highlightColor: theme.appColors.onSurface.withValues(alpha: 0.05),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 54,
                  height: 54,
                  child: CachedNetworkImage(
                    imageUrl: formattedUrl,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => Container(
                      color: theme.appColors.onSurface.withValues(alpha: 0.08),
                    ),
                    errorWidget: (_, _, _) => Container(
                      color: theme.appColors.onSurface.withValues(alpha: 0.1),
                      child: Center(
                        child: AppIcon(AppIcons.person, size: 24, color: theme.appColors.onSurface.withValues(alpha: 0.5)),
                      ),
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
                      name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: theme.appColors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle ?? 'Artist',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.appColors.onSurface.withValues(alpha: 0.65),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              AppIcon(
                AppIcons.chevronRight,
                size: 16,
                color: theme.appColors.onSurface.withValues(alpha: 0.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Spotify/SuvMusic style circular card for Artists & YouTube Channels in horizontal carousel
class ArtistSearchCard extends StatelessWidget {
  final String name;
  final String imageUrl;
  final String? subtitle;
  final VoidCallback onTap;

  const ArtistSearchCard({
    super.key,
    required this.name,
    required this.imageUrl,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattedUrl = formatImgURL(imageUrl, ImageQuality.high);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 100,
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipOval(
                child: CachedNetworkImage(
                  imageUrl: formattedUrl,
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Container(
                    color: theme.appColors.onSurface.withValues(alpha: 0.08),
                    child: AppIcon(AppIcons.person, size: 32, color: theme.appColors.onSurface.withValues(alpha: 0.4)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.appColors.onSurface,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle?.isNotEmpty == true ? subtitle! : 'Artist',
              style: TextStyle(
                fontSize: 10,
                color: theme.appColors.onSurface.withValues(alpha: 0.55),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Spotify/SuvMusic style squircle card for Albums and Playlists in horizontal carousel
class MediaSquareCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final String imageUrl;
  final VoidCallback onTap;
  final bool? isWide;

  const MediaSquareCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.onTap,
    this.isWide,
  });

  @override
  State<MediaSquareCard> createState() => _MediaSquareCardState();
}

class _MediaSquareCardState extends State<MediaSquareCard> {
  double _aspectRatio = 1.0;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  @override
  void initState() {
    super.initState();
    _loadImageAspectRatio();
  }

  @override
  void didUpdateWidget(MediaSquareCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl || oldWidget.isWide != widget.isWide) {
      _loadImageAspectRatio();
    }
  }

  void _loadImageAspectRatio() {
    if (widget.imageUrl.isEmpty || widget.imageUrl == 'null') {
      setState(() {
        _aspectRatio = 1.0;
      });
      return;
    }

    if (widget.isWide == true) {
      _aspectRatio = 16 / 9;
    } else {
      final urlLower = widget.imageUrl.toLowerCase();
      if (urlLower.contains('/vi/') ||
          urlLower.contains('default.jpg') ||
          urlLower.contains('default.webp') ||
          urlLower.contains('hqdefault') ||
          urlLower.contains('mqdefault')) {
        _aspectRatio = 16 / 9;
      } else {
        _aspectRatio = 1.0;
      }
    }

    final ImageProvider provider;
    if (widget.imageUrl.startsWith('/') || widget.imageUrl.startsWith('file://')) {
      final path = widget.imageUrl.startsWith('file://')
          ? Uri.parse(widget.imageUrl).toFilePath()
          : widget.imageUrl;
      provider = FileImage(File(path));
    } else {
      final formattedUrl = formatImgURL(widget.imageUrl, ImageQuality.high);
      provider = CachedNetworkImageProvider(formattedUrl);
    }

    if (_imageListener != null) {
      _imageStream?.removeListener(_imageListener!);
    }
    _imageStream = provider.resolve(ImageConfiguration.empty);
    _imageListener = ImageStreamListener(
      (ImageInfo info, bool _) {
        if (mounted) {
          final ratio = info.image.width / info.image.height;
          if ((ratio - _aspectRatio).abs() > 0.05) {
            setState(() {
              _aspectRatio = ratio;
            });
          }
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
    if (_imageListener != null) {
      _imageStream?.removeListener(_imageListener!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattedUrl = formatImgURL(widget.imageUrl, ImageQuality.high);

    final isWideRatio = _aspectRatio > 1.25;
    final double imgHeight = isWideRatio ? 100.0 : 120.0;
    final double imgWidth = isWideRatio
        ? (imgHeight * _aspectRatio).clamp(120.0, 175.0)
        : 120.0;
    final double cardWidth = imgWidth + 8.0;

    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: cardWidth,
        padding: const EdgeInsets.all(4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: imgWidth,
              height: imgHeight,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: CachedNetworkImage(
                  imageUrl: formattedUrl,
                  width: imgWidth,
                  height: imgHeight,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Container(
                    color: theme.appColors.onSurface.withValues(alpha: 0.08),
                    child: AppIcon(AppIcons.album, size: 40, color: theme.appColors.onSurface.withValues(alpha: 0.4)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.appColors.onSurface,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              widget.subtitle,
              style: TextStyle(
                fontSize: 10,
                color: theme.appColors.onSurface.withValues(alpha: 0.55),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shimmer Skeleton loading placeholders for search results
class SearchResultsSkeleton extends StatefulWidget {
  const SearchResultsSkeleton({super.key});

  @override
  State<SearchResultsSkeleton> createState() => _SearchResultsSkeletonState();
}

class _SearchResultsSkeletonState extends State<SearchResultsSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final baseColor = theme.appColors.onSurface.withValues(alpha: 0.06);
    final highlightColor = theme.appColors.onSurface.withValues(alpha: 0.12);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final shimmerColor = Color.lerp(baseColor, highlightColor, _controller.value)!;

        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          physics: const NeverScrollableScrollPhysics(),
          children: [
            // Artists Horizontal Carousel Skeleton
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Container(
                width: 100,
                height: 16,
                decoration: BoxDecoration(
                  color: shimmerColor,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 125,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 4,
                separatorBuilder: (_, index) => const SizedBox(width: 12),
                itemBuilder: (_, index) => Column(
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: shimmerColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 60,
                      height: 10,
                      decoration: BoxDecoration(
                        color: shimmerColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 40,
                      height: 8,
                      decoration: BoxDecoration(
                        color: shimmerColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Songs Vertical Rows Skeleton
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Container(
                width: 70,
                height: 16,
                decoration: BoxDecoration(
                  color: shimmerColor,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ...List.generate(
              5,
              (_) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: shimmerColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: double.infinity,
                            height: 12,
                            decoration: BoxDecoration(
                              color: shimmerColor,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: 140,
                            height: 10,
                            decoration: BoxDecoration(
                              color: shimmerColor,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SearchSongProgressFill extends StatelessWidget {
  final String songId;

  const _SearchSongProgressFill({required this.songId});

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
