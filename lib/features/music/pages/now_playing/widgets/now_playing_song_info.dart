import 'package:flutter/material.dart';
import 'package:solar_iconkit/solar_iconkit.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/db_provider.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/widgets/common/download_button_widget.dart';
import 'package:desktop_music_player/features/music/services/artist_resolver.dart';
import 'package:desktop_music_player/features/music/services/music_haptics_service.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/widgets/heart_burst_emitter.dart';
import 'package:desktop_music_player/features/music/widgets/common/artist_avatar_stack.dart';

class NowPlayingSongInfo extends StatefulWidget {
  final MediaItemModel model;

  const NowPlayingSongInfo({
    super.key,
    required this.model,
  });

  @override
  State<NowPlayingSongInfo> createState() => _NowPlayingSongInfoState();
}

class _NowPlayingSongInfoState extends State<NowPlayingSongInfo> {
  bool? _isLikedOverride;

  @override
  void initState() {
    super.initState();
    MusicDBService.favoritesChangeNotifier.addListener(_onFavoritesChanged);
  }

  @override
  void dispose() {
    MusicDBService.favoritesChangeNotifier.removeListener(_onFavoritesChanged);
    super.dispose();
  }

  void _onFavoritesChanged() {
    if (mounted) {
      setState(() {
        _isLikedOverride = null;
      });
    }
  }

  @override
  void didUpdateWidget(covariant NowPlayingSongInfo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.model.id != widget.model.id) {
      _isLikedOverride = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dbProvider = context.watch<DBProvider>();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.model.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.appColors.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Builder(
                  builder: (context) {
                    final split = ArtistSplitResult.fromString(widget.model.artist);
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () {
                          final artistName = widget.model.artist;
                          if (artistName != null &&
                              artistName.isNotEmpty &&
                              artistName != 'Unknown Artist') {
                            ArtistNavigator.openForSong(context, widget.model);
                          }
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                split.primaryText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: theme.appColors.onSurface.withValues(alpha: 0.65),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (split.remainingArtists.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              ArtistAvatarStack(
                                artists: split.remainingArtists,
                                videoId: widget.model.id,
                              avatarSize: 18.0,
                              maxAvatars: 4,
                            ),
                          ],
                        ],
                      ),
                    ),
                    );
                  },
                ),
              ],
            ),
          ),
          FutureBuilder<bool>(
            future: dbProvider.isLiked(widget.model),
            builder: (context, snapshot) {
              final isLikedDB = snapshot.data ?? false;
              final isLiked = _isLikedOverride ?? isLikedDB;

              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Download Button
                  DownloadButtonWidget(
                    song: widget.model,
                    size: 24,
                    color: theme.appColors.onSurface.withValues(alpha: 0.70),
                  ),
                  // Like Button with Bubbly Spring Animation & Solid Crimson Heart
                  BouncyHeartButton(
                    isLiked: isLiked,
                    size: 26,
                    onTap: () async {
                      final nextLiked = !isLiked;
                      setState(() {
                        _isLikedOverride = nextLiked;
                      });
                      await dbProvider.setLike(widget.model, isLiked: nextLiked);
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Bubbly Bouncy Animated Heart Button
class BouncyHeartButton extends StatefulWidget {
  final bool isLiked;
  final VoidCallback onTap;
  final double size;

  const BouncyHeartButton({
    super.key,
    required this.isLiked,
    required this.onTap,
    this.size = 26.0,
  });

  @override
  State<BouncyHeartButton> createState() => _BouncyHeartButtonState();
}

class _BouncyHeartButtonState extends State<BouncyHeartButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.35)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.35, end: 0.88)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.88, end: 1.0)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 30,
      ),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(BouncyHeartButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLiked != oldWidget.isLiked) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const Color likedColor = Color(0xFFFF2A55);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          MusicHapticsService.instance.triggerControl();
          _controller.forward(from: 0.0);
          if (!widget.isLiked) {
            HeartBurstEmitter.burst(context, showMainHeart: false);
          }
          widget.onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: AppIcon(
              AppIcons.favorite,
              style: widget.isLiked ? SolarIconStyle.bold : SolarIconStyle.linear,
              color: widget.isLiked
                  ? likedColor
                  : theme.appColors.onSurface.withValues(alpha: 0.70),
              size: widget.size,
            ),
          ),
        ),
      ),
    );
  }
}
