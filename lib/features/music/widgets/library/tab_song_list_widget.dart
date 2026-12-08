import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';
import 'package:desktop_music_player/features/music/widgets/common/artist_avatar_stack.dart';
import 'package:desktop_music_player/features/music/widgets/common/song_playing_cover_indicator.dart';

export 'package:desktop_music_player/features/music/widgets/common/artist_avatar_stack.dart';
// credit goes to: https://stackoverflow.com/a/72817531/21571707
class PagingScrollPhysics extends ScrollPhysics {
  const PagingScrollPhysics({
    required this.itemDimension,
    required this.itemCount,
    super.parent,
  });

  final double itemDimension;
  final int itemCount;

  @override
  PagingScrollPhysics applyTo(ScrollPhysics? ancestor) => PagingScrollPhysics(
    itemDimension: itemDimension,
    itemCount: itemCount,
    parent: buildParent(ancestor),
  );

  @override
  SpringDescription get spring => const SpringDescription(
    mass: 0.5,
    stiffness: 140.0,
    damping: 16.7,
  );

  List<double> _getSnapPoints(ScrollMetrics position) {
    final points = <double>[];
    for (int i = 0; i < itemCount; i++) {
      final p = (i * itemDimension).clamp(0.0, position.maxScrollExtent);
      if (points.isEmpty || (p - points.last).abs() > 10.0) {
        points.add(p);
      }
    }
    if (points.isEmpty ||
        (position.maxScrollExtent - points.last).abs() > 10.0) {
      points.add(position.maxScrollExtent);
    }
    return points;
  }

  double _getTargetPixels(
    ScrollMetrics position,
    Tolerance tolerance,
    double velocity,
  ) {
    if (itemDimension <= 0 || itemCount <= 1) return position.pixels;

    final points = _getSnapPoints(position);
    if (points.length <= 1) return 0.0;

    final pixels = position.pixels;

    if (pixels <= points.first) return points.first;
    if (pixels >= points.last) return points.last;

    int i = 0;
    while (i < points.length - 2 && points[i + 1] <= pixels) {
      i++;
    }

    final left = points[i];
    final right = points[i + 1];

    if (velocity > tolerance.velocity) {
      return right;
    } else if (velocity < -tolerance.velocity) {
      return left;
    } else {
      return (pixels - left) < (right - pixels) ? left : right;
    }
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final Tolerance tolerance = toleranceFor(position);
    final double target = _getTargetPixels(position, tolerance, velocity);
    if (target != position.pixels) {
      return ScrollSpringSimulation(
        spring,
        position.pixels,
        target,
        velocity.clamp(-800.0, 800.0),
        tolerance: tolerance,
      );
    }
    return null;
  }

  @override
  bool get allowImplicitScrolling => false;
}

class CategoryLabel extends StatelessWidget {
  final String category;

  const CategoryLabel({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      child: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: RotatedBox(
          quarterTurns: 3,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.appTextColor,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ColumnsCards extends StatelessWidget {
  final List<Widget> list;
  final int columnSize;
  final ScrollController scrollController;

  const ColumnsCards({
    super.key,
    required this.list,
    required this.columnSize,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    if (list.isEmpty) return Container();

    return LayoutBuilder(
      builder: (context, constraints) {
        final double viewWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : (MediaQuery.of(context).size.width - 40);
        final double itemWidth = (viewWidth * 0.74).clamp(230.0, 300.0);
        final double trailingSpace =
            (viewWidth - itemWidth).clamp(0.0, double.infinity);

        final List<Widget> cards = List.generate(
          (list.length / columnSize).ceil(),
          (index) {
            final startIndex = index * columnSize;
            final endIndex = (startIndex + columnSize).clamp(0, list.length);
            final currentRow = list.sublist(startIndex, endIndex);

            return SizedBox(
              width: itemWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: currentRow,
              ),
            );
          },
        );

        return SizedBox(
          height: 52 * columnSize.toDouble(),
          child: ListView(
            controller: scrollController,
            shrinkWrap: true,
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.only(right: trailingSpace),
            physics: PagingScrollPhysics(
              itemDimension: itemWidth,
              itemCount: cards.length,
            ),
            itemExtent: itemWidth,
            children: cards,
          ),
        );
      },
    );
  }
}

class TabSongListWidget extends StatelessWidget {
  final List<Widget> list;
  final String category;
  final int columnSize;
  final bool showHeader;

  const TabSongListWidget({
    super.key,
    required this.list,
    required this.category,
    required this.columnSize,
    this.showHeader = true,
  });

  @override
  Widget build(BuildContext context) {
    final ScrollController scrollController = ScrollController();

    return Column(
      children: [
        if (showHeader)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CategoryLabel(category: category),
              Expanded(
                child: ColumnsCards(
                  list: list,
                  columnSize: columnSize,
                  scrollController: scrollController,
                ),
              ),
            ],
          )
        else
          ColumnsCards(
            list: list,
            columnSize: columnSize,
            scrollController: scrollController,
          ),
      ],
    );
  }
}

class SongCardWidget extends StatelessWidget {
  final MediaItemModel song;
  final bool showOptions;
  final bool showCopyBtn;
  final bool isWide;
  final VoidCallback? onOptionsTap;
  final VoidCallback? onTap;

  const SongCardWidget({
    super.key,
    required this.song,
    this.showOptions = true,
    this.showCopyBtn = false,
    this.isWide = false,
    this.onOptionsTap,
    this.onTap,
  });

  Widget _buildAlbumArt(MediaItemModel song, BuildContext context) {
    final artUriStr = song.artUri.toString();
    final theme = Theme.of(context);

    if (artUriStr.isEmpty || artUriStr == 'null') {
      return Container(
        color: theme.appColors.surfaceContainerHighest,
        child: AppIcon(AppIcons.musicNote),
      );
    }

    if (artUriStr.startsWith('data:')) {
      return Image.memory(
        Uri.parse(artUriStr).data!.contentAsBytes(),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          color: theme.appColors.surfaceContainerHighest,
          child: AppIcon(AppIcons.musicNote),
        ),
      );
    }

    return CachedNetworkImage(
      imageUrl: formatImgURL(artUriStr, ImageQuality.low),
      fit: BoxFit.cover,
      placeholder: (_, _) =>
          Container(color: theme.appColors.surfaceContainerHighest),
      errorWidget: (_, _, _) => Container(
        color: theme.appColors.surfaceContainerHighest,
        child: AppIcon(AppIcons.musicNote),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final rawArtist = song.artist?.trim() ?? '';
    final allArtists = rawArtist.isEmpty
        ? <String>[]
        : rawArtist
            .split(
              RegExp(
                r'[,&/]|\s+ft\.?\s+|\s+feat\.?\s+|\s+x\s+',
                caseSensitive: false,
              ),
            )
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty && e.toLowerCase() != 'unknown artist')
            .toList();

    final primaryText = allArtists.isEmpty
        ? (rawArtist.isNotEmpty ? rawArtist : 'Unknown')
        : allArtists.first;

    final remainingArtists =
        allArtists.length > 1 ? allArtists.sublist(1) : <String>[];

    return SizedBox(
      height: 52,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          children: [
            _SongCardProgressFill(songId: song.id),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              splashColor: theme.appColors.onSurface.withValues(alpha: 0.08),
              hoverColor: theme.appColors.onSurface.withValues(alpha: 0.05),
              highlightColor: theme.appColors.onSurface.withValues(alpha: 0.05),
              onTap: onTap,
              onSecondaryTap: onOptionsTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
            children: [
              // Album art
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: isWide ? 62 : 44,
                  height: 44,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildAlbumArt(song, context),
                      SongPlayingCoverIndicator(
                        songId: song.id,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Title / artist
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      song.title,
                      textAlign: TextAlign.start,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: theme.appColors.onSurface,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            primaryText,
                            textAlign: TextAlign.start,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                            style: TextStyle(
                              color: theme.appColors.onSurface.withValues(
                                alpha: 0.7,
                              ),
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                        if (remainingArtists.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          ArtistAvatarStack(
                            artists: remainingArtists,
                            videoId: song.id,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              // Copy button
              if (showCopyBtn)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Tooltip(
                    message: tr.tCopyToClipboarda612,
                    child: IconButton(
                      iconSize: 20,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      icon: AppIcon(
                        AppIcons.copy,
                        size: 20,
                        color: theme.appColors.onSurface,
                      ),
                      onPressed: () {
                        try {
                          Clipboard.setData(
                            ClipboardData(
                              text: "${song.title} by ${song.artist}",
                            ),
                          );
                          UnifiedNotification.show(
                            context,
                            message: tr.tCopiedToClipboard,
                            duration: const Duration(seconds: 4),
                          );
                        } catch (e) {
                          UnifiedNotification.show(
                            context,
                            message: tr.tFailedToCopy(song.title),
                            duration: const Duration(seconds: 4),
                          );
                        }
                      },
                    ),
                  ),
                ),
              // Options button
              if (showOptions)
                IconButton(
                  iconSize: 20,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  icon: RotatedBox(
                    quarterTurns: 1,
                    child: AppIcon(
                      AppIcons.moreVert,
                      size: 20,
                      color: theme.appColors.onSurface,
                    ),
                  ),
                  onPressed: onOptionsTap,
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
    final color = context.appColors.onSurfaceVariant;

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

class _SongCardProgressFill extends StatelessWidget {
  final String songId;

  const _SongCardProgressFill({required this.songId});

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
