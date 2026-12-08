import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import 'package:desktop_music_player/features/music/services/artist_info_service.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_options_sheet.dart';
import 'package:desktop_music_player/features/music/services/volume_boost_service.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class NowPlayingArtworkCard extends StatefulWidget {
  final String artUriStr;

  /// Decode width in physical pixels for the artwork (null = full size).
  final int? cacheWidth;

  const NowPlayingArtworkCard({
    super.key,
    required this.artUriStr,
    this.cacheWidth,
  });

  @override
  State<NowPlayingArtworkCard> createState() => _NowPlayingArtworkCardState();
}

class _NowPlayingArtworkCardState extends State<NowPlayingArtworkCard>
    with SingleTickerProviderStateMixin {
  // Gesture state for Volume slider
  bool _isDraggingVolume = false;
  double _dragVolume = 0.0;
  Timer? _gestureHideTimer;

  // Dynamic aspect ratio calculation
  double _aspectRatio = 1.0;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  // 3D Flip state & controller
  late AnimationController _flipController;
  late Animation<double> _flipAnimation;
  bool _isFront = true;

  @override
  void initState() {
    super.initState();
    _loadImageAspectRatio();
    _flipController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _flipAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _flipController, curve: Curves.easeInOutBack),
    );
  }

  @override
  void didUpdateWidget(NowPlayingArtworkCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artUriStr != widget.artUriStr) {
      _loadImageAspectRatio();
    }
  }

  void _loadImageAspectRatio() {
    if (widget.artUriStr.isEmpty || widget.artUriStr == 'null') {
      setState(() {
        _aspectRatio = 1.0;
      });
      return;
    }

    final ImageProvider provider;
    if (widget.artUriStr.startsWith('/') || widget.artUriStr.startsWith('file://')) {
      final path = widget.artUriStr.startsWith('file://')
          ? Uri.parse(widget.artUriStr).toFilePath()
          : widget.artUriStr;
      provider = ResizeImage.resizeIfNeeded(widget.cacheWidth, null, FileImage(File(path)));
    } else {
      final formattedUrl = formatImgURL(widget.artUriStr, ImageQuality.high);
      provider = ResizeImage.resizeIfNeeded(
          widget.cacheWidth, null, CachedNetworkImageProvider(formattedUrl));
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
    _gestureHideTimer?.cancel();
    _flipController.dispose();
    super.dispose();
  }

  void _startGestureHideTimer() {
    _gestureHideTimer?.cancel();
    _gestureHideTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() {
          _isDraggingVolume = false;
        });
      }
    });
  }

  void _onDragStart(DragStartDetails details) {
    _gestureHideTimer?.cancel();
  }

  void _onDragUpdate(DragUpdateDetails details, PlayerProvider player) {
    final dy = details.delta.dy;

    if (!_isDraggingVolume && dy.abs() > 2) {
      _dragVolume = VolumeBoostService.instance.level;
      _isDraggingVolume = true;
    }

    if (_isDraggingVolume) {
      _dragVolume = (_dragVolume - dy * 0.005)
          .clamp(0.0, VolumeBoostService.instance.maxLevel);
      VolumeBoostService.instance.setLevel(_dragVolume);
      setState(() {});
    }
  }

  void _onDragEnd() {
    if (_isDraggingVolume) {
      _startGestureHideTimer();
    }
  }

  void _toggleCard() {
    if (_flipController.isAnimating) return;
    if (_isFront) {
      _flipController.forward();
    } else {
      _flipController.reverse();
    }
    setState(() {
      _isFront = !_isFront;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final player = context.watch<PlayerProvider>();
    final audioPlayer = player.aniplixPlayer.audioPlayer;

    // Retrieve active song metadata directly from PlayerProvider
    final mediaItem = player.aniplixPlayer.mediaItem.valueOrNull;
    final model = mediaItem != null ? mediaItem2MediaItemModel(mediaItem) : null;

    final artistNames = model?.artist
            ?.split(RegExp(r'[,&]|\s+ft\.?|\s+feat\.?|\s+x\s+', caseSensitive: false))
            .map((a) => a.trim())
            .where((a) => a.isNotEmpty)
            .toList() ??
        [];

    final videoId = model?.id.replaceAll('youtube', '') ?? '';
    final rawArtistString = model?.artist ?? '';
    final accentColor = context.appColors.primaryAccent;

    return Center(
      child: GestureDetector(
        onTap: _toggleCard,
        child: AnimatedBuilder(
          animation: _flipAnimation,
          builder: (context, child) {
            final transformValue = _flipAnimation.value * math.pi;
            final isBackSide = transformValue > math.pi / 2;

            return Transform(
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001) // 3D Perspective rotation
                ..rotateY(transformValue),
              alignment: Alignment.center,
              child: isBackSide
                  ? Transform(
                      transform: Matrix4.identity()..rotateY(math.pi),
                      alignment: Alignment.center,
                      child: _buildBackSide(context, artistNames, videoId, rawArtistString, accentColor, model),
                    )
                  : _buildFrontSide(context, player, theme, audioPlayer),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFrontSide(
    BuildContext context,
    PlayerProvider player,
    ThemeData theme,
    dynamic audioPlayer,
  ) {
    final decorationWidget = AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.transparent,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.40),
            blurRadius: 14,
            offset: const Offset(0, 5),
            spreadRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: AspectRatio(
          aspectRatio: _aspectRatio,
          child: MusicAlbumArt(
            artUriStr: widget.artUriStr,
            quality: ImageQuality.high,
            cacheWidth: widget.cacheWidth,
          ),
        ),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onHorizontalDragEnd: (details) {
            if (details.primaryVelocity != null) {
              if (details.primaryVelocity! < -300) {
                player.aniplixPlayer.skipToNext();
              } else if (details.primaryVelocity! > 300) {
                player.aniplixPlayer.skipToPrevious();
              }
            }
          },
          onVerticalDragStart: _onDragStart,
          onVerticalDragUpdate: (details) => _onDragUpdate(details, player),
          onVerticalDragEnd: (_) => _onDragEnd(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: decorationWidget,
          ),
        ),
      ],
    );
  }

  Widget _buildBackSide(
    BuildContext context,
    List<String> artistNames,
    String videoId,
    String rawArtistString,
    Color accentColor,
    MediaItemModel? model,
  ) {
    final isDark = context.isDark;

    final cardBgColor = isDark
        ? Colors.black.withValues(alpha: 0.45)
        : Colors.white.withValues(alpha: 0.65);
    final cardBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.15)
        : Colors.black.withValues(alpha: 0.15);
    final cardTextColor = isDark ? Colors.white : Colors.black87;
    final cardSubTextColor = isDark
        ? Colors.white.withValues(alpha: 0.85)
        : Colors.black.withValues(alpha: 0.70);
    final cardMutedTextColor = isDark
        ? Colors.white.withValues(alpha: 0.40)
        : Colors.black.withValues(alpha: 0.50);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.10);
    final tintOverlayColor = isDark
        ? Colors.black.withValues(alpha: 0.50)
        : Colors.white.withValues(alpha: 0.40);
    final shadowColor = isDark
        ? Colors.black.withValues(alpha: 0.35)
        : Colors.black.withValues(alpha: 0.15);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: AspectRatio(
        aspectRatio: _aspectRatio,
        child: Container(
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: cardBorderColor,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: shadowColor,
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Blurred cover art image as background
                ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 6.0, sigmaY: 6.0),
                  child: Opacity(
                    opacity: 0.40,
                    child: MusicAlbumArt(
                      artUriStr: widget.artUriStr,
                      quality: ImageQuality.low,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                // Dynamic tint overlay for text contrast
                Container(
                  color: tintOverlayColor,
                ),
                // Artist list content column
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Artists Section Header
                      Row(
                        children: [
                          AppIcon(
                            AppIcons.group,
                            color: accentColor,
                            size: 15,
                          ),
                          SizedBox(width: 8),
                          Text(
                            tr.tTrackArtists,
                            style: AppTypography.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: cardSubTextColor,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      // 2-column Grid with horizontal & vertical dividers
                      Expanded(
                        child: FutureBuilder<List<ArtistInfo>>(
                          future: ArtistInfoService.getMultiArtistInfo(
                            videoId,
                            rawArtistString,
                          ),
                          builder: (context, infoSnap) {
                            final infoList = infoSnap.data ?? [];

                            // Group artistNames into rows of size 2
                            final rows = <List<String>>[];
                            for (int i = 0; i < artistNames.length; i += 2) {
                              final end = i + 2 < artistNames.length ? i + 2 : artistNames.length;
                              rows.add(artistNames.sublist(i, end));
                            }

                            return ListView.separated(
                              padding: EdgeInsets.zero,
                              physics: const BouncingScrollPhysics(),
                              itemCount: rows.length,
                              separatorBuilder: (context, index) => Divider(
                                color: dividerColor,
                                height: 16,
                                thickness: 0.5,
                              ),
                              itemBuilder: (context, rowIndex) {
                                final rowItems = rows[rowIndex];
                                final leftName = rowItems[0];
                                final hasRight = rowItems.length > 1;
                                final rightName = hasRight ? rowItems[1] : '';

                                final leftInfo = infoList.firstWhere(
                                  (item) =>
                                      item.authorName.toLowerCase() == leftName.toLowerCase() ||
                                      leftName.toLowerCase().contains(item.authorName.toLowerCase()),
                                  orElse: () => ArtistInfo(
                                    authorName: leftName,
                                    logoUrl: '',
                                    subscriberCount: '',
                                    channelId: leftName,
                                  ),
                                );

                                final rightInfo = hasRight
                                    ? infoList.firstWhere(
                                        (item) =>
                                            item.authorName.toLowerCase() == rightName.toLowerCase() ||
                                            rightName.toLowerCase().contains(item.authorName.toLowerCase()),
                                        orElse: () => ArtistInfo(
                                          authorName: rightName,
                                          logoUrl: '',
                                          subscriberCount: '',
                                          channelId: rightName,
                                        ),
                                      )
                                    : null;

                                return IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      // Left Column (Artist 1)
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () {
                                            if (model != null) {
                                              showMultiArtistSheet(context, model);
                                            }
                                          },
                                          behavior: HitTestBehavior.opaque,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 4),
                                            child: Row(
                                              children: [
                                                CircleAvatar(
                                                  radius: 11,
                                                  backgroundColor: cardBorderColor,
                                                  backgroundImage: leftInfo.logoUrl.isNotEmpty
                                                      ? CachedNetworkImageProvider(leftInfo.logoUrl)
                                                      : null,
                                                  child: leftInfo.logoUrl.isEmpty
                                                      ? AppIcon(
                                                          AppIcons.person,
                                                          size: 11,
                                                          color: accentColor,
                                                        )
                                                      : null,
                                                ),
                                                SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    leftName,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: AppTypography.outfit(
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w600,
                                                      color: cardTextColor,
                                                    ),
                                                  ),
                                                ),
                                                AppIcon(
                                                  AppIcons.chevronRight,
                                                  size: 14,
                                                  color: cardMutedTextColor,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      // Middle Vertical Separator (Only if right side exists)
                                      if (hasRight)
                                        VerticalDivider(
                                          color: dividerColor,
                                          width: 16,
                                          thickness: 0.5,
                                        )
                                      else
                                        SizedBox(width: 16),
                                      // Right Column (Artist 2)
                                      Expanded(
                                        child: hasRight
                                            ? GestureDetector(
                                                onTap: () {
                                                  if (model != null) {
                                                    showMultiArtistSheet(context, model);
                                                  }
                                                },
                                                behavior: HitTestBehavior.opaque,
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                                  child: Row(
                                                    children: [
                                                      CircleAvatar(
                                                        radius: 11,
                                                        backgroundColor: cardBorderColor,
                                                        backgroundImage: rightInfo!.logoUrl.isNotEmpty
                                                            ? CachedNetworkImageProvider(rightInfo.logoUrl)
                                                            : null,
                                                        child: rightInfo.logoUrl.isEmpty
                                                            ? AppIcon(
                                                                AppIcons.person,
                                                                size: 11,
                                                                color: accentColor,
                                                              )
                                                            : null,
                                                      ),
                                                      SizedBox(width: 8),
                                                      Expanded(
                                                        child: Text(
                                                          rightName,
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: AppTypography.outfit(
                                                            fontSize: 11.5,
                                                            fontWeight: FontWeight.w600,
                                                            color: cardTextColor,
                                                          ),
                                                        ),
                                                      ),
                                                      AppIcon(
                                                        AppIcons.chevronRight,
                                                        size: 14,
                                                        color: cardMutedTextColor,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
