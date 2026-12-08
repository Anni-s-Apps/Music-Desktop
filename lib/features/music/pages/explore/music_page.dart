import 'package:flutter/material.dart';
import 'package:solar_iconkit/solar_iconkit.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/widgets/heart_burst_emitter.dart';
import 'package:audio_service/audio_service.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/pages/explore/explore_screen.dart';
import 'package:desktop_music_player/features/music/pages/search/search_page.dart';
import 'package:desktop_music_player/features/music/pages/library/library_screen.dart';
import 'package:desktop_music_player/features/music/pages/explore/simpmusic_home_page.dart';
import 'package:desktop_music_player/features/music/pages/now_playing/now_playing_screen.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import '../../widgets/player/mini_player_widget.dart';
import '../settings/music_settings_page.dart';
import 'package:desktop_music_player/features/music/pages/library/music_downloads_screen.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class MusicPage extends StatefulWidget {
  const MusicPage({super.key});

  @override
  State<MusicPage> createState() => _MusicPageState();
}

class _MusicPageState extends State<MusicPage> {
  late final PageController _pageController;
  int _currentIndex = 0;

  final List<Widget> _tabs = [
    ExploreScreen(),
    SimpMusicHomePage(),
    LibraryScreen(),
    MusicDownloadsScreen(),
  ];

  int _pageIndexToNavIndex(int pageIndex) {
    switch (pageIndex) {
      case 0:
        return 0;
      case 1:
        return 1;
      case 2:
        return 3;
      case 3:
      default:
        return 4;
    }
  }

  int _navIndexToPageIndex(int navIndex) {
    switch (navIndex) {
      case 0:
        return 0;
      case 1:
        return 1;
      case 3:
        return 2;
      case 4:
      default:
        return 3;
    }
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 6 && hour < 12) return tr.tGoodMorning5b4b;
    if (hour >= 12 && hour < 17) return tr.tGoodAfternoon2d6a;
    if (hour >= 17 && hour < 22) return tr.tGoodEvening0e65;
    return tr.tGoodNight1f0f;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final playerProvider = context.watch<PlayerProvider>();

    if (playerProvider.playerInitState != PlayerInitState.initialized) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar (Music Title & Greeting) - Shown only on Home tab (index 0)
            if (_currentIndex == 0)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Music',
                          style: AppTypography.outfit(
                            fontWeight: FontWeight.w900,
                            fontSize: 24,
                            color: context.appColors.textPrimaryColor,
                            letterSpacing: -0.5,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          _getGreeting(),
                          style: AppTypography.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: context.appColors.textSecondaryColor,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    // Search button in app bar
                    IconButton(
                      icon: AppIcon(
                        AppIcons.search,
                        color: context.appColors.textPrimaryColor,
                        size: 22,
                      ),
                      tooltip: tr.tSearchMusic,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => SearchPage(),
                        ),
                      ),
                    ),
                    SizedBox(width: 4),
                    IconButton(
                      icon: AppIcon(
                        AppIcons.settings,
                        color: context.appColors.textPrimaryColor,
                        size: 22,
                      ),
                      tooltip: tr.tMusicSettings,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => MusicSettingsPage(),
                        ),
                      ),
                    ),
                    SizedBox(width: 4),
                    // Now Playing Song Capsule (Art + Title + Visualizer)
                    StreamBuilder<MediaItem?>(
                      stream: context
                          .read<PlayerProvider>()
                          .aniplixPlayer
                          .mediaItem,
                      builder: (context, itemSnap) {
                        final mediaItem = itemSnap.data;
                        if (mediaItem == null) return const SizedBox.shrink();

                        return Tooltip(
                          message: tr.tNowPlaying,
                          child: InkWell(
                            onTap: () => Navigator.push(
                              context,
                              NowPlayingScreen.route(),
                            ),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Tiny album art
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: MusicAlbumArt(
                                        artUriStr:
                                            mediaItem.artUri?.toString() ?? '',
                                        quality: ImageQuality.low,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  // Tiny title
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 80,
                                    ),
                                    child: Text(
                                      mediaItem.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.outfit(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: context.appColors.textPrimaryColor,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 4),
                                  AppBarLikeButton(
                                    song: mediaItem2MediaItemModel(mediaItem),
                                  ),
                                  SizedBox(width: 4),
                                  // Animated Visualizer bars
                                  StreamBuilder<bool>(
                                    stream: context
                                        .read<PlayerProvider>()
                                        .aniplixPlayer
                                        .audioPlayer
                                        .playingStream,
                                    builder: (context, playSnap) {
                                      final isPlaying = playSnap.data ?? false;
                                      return isPlaying
                                          ? SizedBox(
                                              width: 10,
                                              height: 10,
                                              child: AppBarVisualizer(),
                                            )
                                          : AppIcon(
                                              AppIcons.pause,
                                              size: 10,
                                              color: context.appColors.primaryAccent,
                                            );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

            // Page View
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (pageIndex) {
                  setState(() => _currentIndex = _pageIndexToNavIndex(pageIndex));
                },
                physics: const BouncingScrollPhysics(),
                children: _tabs,
              ),
            ),

            // MiniPlayer attached directly above Bottom NavBar
            _buildMiniPlayer(context),

            // Custom Sleek & Compact Bottom Navigation Bar (Dynamic Shifting Pill style)
            Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: context.appColors.cardBgColor,
                border: Border(
                  top: BorderSide(
                    color: context.appColors.borderColorSubtle,
                    width: 0.8,
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(5, (index) {
                  final isSelected = _currentIndex == index;

                  // Unique highlighted design for the Reels button (Elevated capsule with drop shadow glow)
                  if (index == 2) {
                    return InkWell(
                      onTap: () {
                        UnifiedNotification.show(
                          context,
                          message: 'Music Reels are unavailable on desktop',
                        );
                      },
                      splashColor: Colors.transparent,
                      highlightColor: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(25),
                          gradient: LinearGradient(
                            colors: [
                              context.appColors.primaryAccent,
                              Color.lerp(context.appColors.primaryAccent, Colors.black, 0.25)!,
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                            width: 1.2,
                          ),
                          boxShadow: [
                            // 3D Top-left light reflection highlight
                            BoxShadow(
                              color: Colors.white.withValues(alpha: 0.25),
                              offset: const Offset(-2, -2),
                              blurRadius: 4,
                            ),
                            // 3D Bottom-right physical drop shadow
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.65),
                              offset: const Offset(2.5, 3.5),
                              blurRadius: 5,
                            ),
                          ],
                        ),
                        child: Text(
                          tr.tReels,
                          style: AppTypography.outfit(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            color: Colors.white,
                            shadows: [
                              // Engraved 3D text shadow
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.5),
                                offset: const Offset(0, 1.2),
                                blurRadius: 1.5,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  IconData iconData;

                  switch (index) {
                    case 0:
                      iconData = isSelected
                          ? AppIcons.navHome
                          : AppIcons.navHome;
                      break;
                    case 1:
                      iconData = AppIcons.navExplore;
                      break;
                    case 3:
                      iconData = isSelected
                          ? AppIcons.musicNote
                          : AppIcons.musicNote;
                      break;
                    case 4:
                    default:
                      iconData = isSelected
                          ? AppIcons.download
                          : AppIcons.download;
                      break;
                  }

                  return InkWell(
                    onTap: () {
                      final targetPage = _navIndexToPageIndex(index);
                      setState(() => _currentIndex = index);
                      _pageController.animateToPage(
                        targetPage,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOutCubic,
                      );
                    },
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: AppIcon(
                        iconData,
                        size: 22,
                        color: isSelected
                            ? context.appColors.primaryAccent
                            : context.appColors.textTertiaryColor,
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildMiniPlayer(BuildContext context) {
    return MiniPlayerWidget(
      onTap: () {
        Navigator.push(context, NowPlayingScreen.route());
      },
    );
  }
}

class AppBarVisualizer extends StatefulWidget {
  const AppBarVisualizer({super.key});

  @override
  State<AppBarVisualizer> createState() => _AppBarVisualizerState();
}

class _AppBarVisualizerState extends State<AppBarVisualizer>
    with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  static const _durations = [400, 500, 350];
  static const _minHeights = [3.0, 2.0, 4.0];
  static const _maxHeights = [14.0, 11.0, 16.0];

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
      Future.delayed(Duration(milliseconds: i * 100), () {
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
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(3, (i) {
        return AnimatedBuilder(
          animation: _animations[i],
          builder: (_, _) => Container(
            width: 2.5,
            height: _animations[i].value,
            decoration: BoxDecoration(
              color: context.appColors.primaryAccent,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        );
      }),
    );
  }
}

class AppBarLikeButton extends StatefulWidget {
  final MediaItemModel song;
  const AppBarLikeButton({super.key, required this.song});

  @override
  State<AppBarLikeButton> createState() => _AppBarLikeButtonState();
}

class _AppBarLikeButtonState extends State<AppBarLikeButton> {
  bool _isLiked = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkFavorite();
    MusicDBService.favoritesChangeNotifier.addListener(_checkFavorite);
  }

  @override
  void dispose() {
    MusicDBService.favoritesChangeNotifier.removeListener(_checkFavorite);
    super.dispose();
  }

  @override
  void didUpdateWidget(AppBarLikeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.id != widget.song.id) {
      _checkFavorite();
    }
  }

  Future<void> _checkFavorite() async {
    try {
      final isFav = await MusicDBService.isFavorite(widget.song.id);
      if (mounted) {
        setState(() {
          _isLiked = isFav;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _toggleFavorite() async {
    final nextLiked = !_isLiked;
    if (nextLiked) {
      HeartBurstEmitter.burst(context, showMainHeart: false);
    }
    setState(() => _isLiked = nextLiked); // Optimistic UI
    try {
      await MusicDBService.toggleFavorite(widget.song);
    } catch (_) {
      if (mounted) {
        setState(() => _isLiked = !_isLiked);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        width: 12,
        height: 12,
        child: CircularProgressIndicator(
          strokeWidth: 1.2,
          valueColor: AlwaysStoppedAnimation<Color>(Colors.redAccent),
        ),
      );
    }

    return InkWell(
      onTap: _toggleFavorite,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: AppIcon(
          AppIcons.favorite,
          style: _isLiked ? SolarIconStyle.bold : SolarIconStyle.linear,
          size: 15,
          color: _isLiked
              ? Colors.redAccent
              : context.appColors.textSecondaryColor,
        ),
      ),
    );
  }
}
