import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/desktop/desktop_window_controller.dart';
import 'package:desktop_music_player/features/desktop/services/desktop_subwindow_hub.dart';
import 'package:desktop_music_player/features/desktop/services/desktop_update_service.dart';
import 'package:desktop_music_player/features/desktop/widgets/desktop_sidebar.dart';
import 'package:desktop_music_player/features/desktop/widgets/desktop_title_bar.dart';
import 'package:desktop_music_player/features/desktop/widgets/desktop_update_dialog.dart';
import 'package:desktop_music_player/features/music/pages/explore/explore_screen.dart';
import 'package:desktop_music_player/features/music/pages/explore/simpmusic_home_page.dart';
import 'package:desktop_music_player/features/music_reels/music_reels_screen.dart';
import 'package:desktop_music_player/features/music/pages/finder/finder_history_page.dart';
import 'package:desktop_music_player/features/music/pages/finder/music_finder_page.dart';
import 'package:desktop_music_player/features/music/pages/library/library_screen.dart';
import 'package:desktop_music_player/features/music/pages/library/local_songs_page.dart';
import 'package:desktop_music_player/features/music/pages/library/music_downloads_screen.dart';
import 'package:desktop_music_player/features/music/pages/now_playing/now_playing_screen.dart';
import 'package:desktop_music_player/features/music/pages/search/search_page.dart';
import 'package:desktop_music_player/features/music/pages/settings/music_settings_page.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/widgets/player/mini_player_widget.dart';

class AdaptiveMusicShell extends StatefulWidget {
  const AdaptiveMusicShell({super.key});

  static GlobalKey<NavigatorState>? activeContentNavKey;
  static bool isNowPlayingOpen = false;

  static void openNowPlaying() {
    final nav = activeContentNavKey?.currentState;
    if (nav == null || isNowPlayingOpen) return;
    isNowPlayingOpen = true;
    nav.push(NowPlayingScreen.route()).whenComplete(() {
      isNowPlayingOpen = false;
    });
  }

  static bool popContentIfPossible() {
    final nav = activeContentNavKey?.currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
      return true;
    }
    return false;
  }

  @override
  State<AdaptiveMusicShell> createState() => _AdaptiveMusicShellState();
}

class _AdaptiveMusicShellState extends State<AdaptiveMusicShell> {
  final ValueNotifier<DesktopTab> _tabNotifier =
      ValueNotifier(DesktopTab.explore);
  final GlobalKey<NavigatorState> _contentNavKey = GlobalKey<NavigatorState>();
  final GlobalKey<MusicFinderPageState> _finderKey =
      GlobalKey<MusicFinderPageState>();
  bool _manualCompact = false;
  final Set<DesktopTab> _visited = {DesktopTab.explore};
  late final _ShellTitleObserver _navObserver =
      _ShellTitleObserver(() => _tabTitle(_tabNotifier.value));

  String _tabTitle(DesktopTab tab) {
    switch (tab) {
      case DesktopTab.explore:
        return 'Explore';
      case DesktopTab.simpHome:
        return 'For You';
      case DesktopTab.reels:
        return 'Music Reels';
      case DesktopTab.search:
        return 'Search Music';
      case DesktopTab.finder:
        return 'Content Finder';
      case DesktopTab.library:
        return 'Library';
      case DesktopTab.localMusic:
        return 'Local Music';
      case DesktopTab.downloads:
        return 'Downloads';
      case DesktopTab.settings:
        return 'Settings';
    }
  }

  @override
  void initState() {
    super.initState();
    AdaptiveMusicShell.activeContentNavKey = _contentNavKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      DesktopTitleBar.setPageTitle(_tabTitle(_tabNotifier.value));
      Future<void>.delayed(const Duration(seconds: 4), () async {
        if (!mounted) return;
        final info = await DesktopUpdateService.instance.checkForUpdates(
          respectSkipped: true,
          startupOnly: true,
        );
        if (info != null && mounted) {
          await DesktopUpdateDialog.show(context, info);
        }
      });
    });
  }

  @override
  void dispose() {
    if (AdaptiveMusicShell.activeContentNavKey == _contentNavKey) {
      AdaptiveMusicShell.activeContentNavKey = null;
    }
    DesktopSubWindowHub.instance.shutdownAll();
    _tabNotifier.dispose();
    super.dispose();
  }

  void _syncTitleBarForTab(DesktopTab tab) {
    DesktopTitleBar.setPageTitle(_tabTitle(tab));
    if (tab == DesktopTab.finder) {
      DesktopTitleBar.setActions([
        DesktopTitleBarActionButton(
          icon: AppIcons.history,
          tooltip: 'Finder History',
          onTap: _openFinderHistory,
        ),
      ]);
    } else {
      DesktopTitleBar.setActions(const []);
    }
  }

  Future<void> _openFinderHistory() async {
    final nav = _contentNavKey.currentState;
    if (nav == null) return;
    DesktopTitleBar.setActions(const []);
    final picked = await nav.push<String>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'Finder History'),
        builder: (_) => const FinderHistoryPage(),
      ),
    );
    if (mounted) {
      _syncTitleBarForTab(_tabNotifier.value);
      if (picked != null && picked.isNotEmpty) {
        _finderKey.currentState?.resolveExternal(picked);
      }
    }
  }

  void _selectTab(DesktopTab tab) {
    _contentNavKey.currentState?.popUntil((route) => route.isFirst);
    setState(() {
      _visited.add(tab);
      _tabNotifier.value = tab;
    });
    _syncTitleBarForTab(tab);
  }

  Widget _buildTab(DesktopTab tab) {
    if (!_visited.contains(tab)) return const SizedBox.shrink();
    switch (tab) {
      case DesktopTab.explore:
        return ExploreScreen();
      case DesktopTab.simpHome:
        return SimpMusicHomePage();
      case DesktopTab.reels:
        return const MusicReelsScreen();
      case DesktopTab.search:
        return SearchPage();
      case DesktopTab.finder:
        return MusicFinderPage(key: _finderKey);
      case DesktopTab.library:
        return LibraryScreen();
      case DesktopTab.localMusic:
        return const LocalSongsPage();
      case DesktopTab.downloads:
        return MusicDownloadsScreen();
      case DesktopTab.settings:
        return MusicSettingsPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = DesktopWindowController.instance;
    final theme = Theme.of(context);
    final playerProvider = context.watch<PlayerProvider>();

    if (playerProvider.playerInitState != PlayerInitState.initialized) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    DesktopSubWindowHub.instance.attach(
      playerProvider.aniplixPlayer,
      context.read<MusicLyricsProvider>(),
    );

    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final useSidebar = ctrl.mode == DesktopNavMode.sidebar;
        final sidebarTargetWidth =
            useSidebar ? (_manualCompact ? 68.0 : 210.0) : 0.0;

        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          body: Row(
            children: [
              // Animated Sidebar: smoothly slides in/out in real-time
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                width: sidebarTargetWidth,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.centerLeft,
                    minWidth: 0,
                    maxWidth: 210,
                    child: ValueListenableBuilder<DesktopTab>(
                      valueListenable: _tabNotifier,
                      builder: (context, activeTab, _) {
                        return DesktopSidebar(
                          selectedTab: activeTab,
                          compact: _manualCompact,
                          onSelectTab: _selectTab,
                          onToggleCompact: () =>
                              setState(() => _manualCompact = !_manualCompact),
                          onOpenNowPlaying: AdaptiveMusicShell.openNowPlaying,
                        );
                      },
                    ),
                  ),
                ),
              ),
              // Persistent nested Navigator: keeps Sidebar ALWAYS visible
              // across every pushed page, detail screen, NowPlaying, and sheet.
              Expanded(
                child: HeroControllerScope.none(
                  child: Navigator(
                    key: _contentNavKey,
                    observers: [_navObserver],
                    onGenerateRoute: (_) => MaterialPageRoute(
                      builder: (innerContext) => Column(
                        children: [
                          Expanded(
                            child: ValueListenableBuilder<DesktopTab>(
                              valueListenable: _tabNotifier,
                              builder: (context, activeTab, _) {
                                return IndexedStack(
                                  index: activeTab.index,
                                  children: DesktopTab.values
                                      .map(_buildTab)
                                      .toList(growable: false),
                                );
                              },
                            ),
                          ),
                          ValueListenableBuilder<DesktopTab>(
                            valueListenable: _tabNotifier,
                            builder: (context, activeTab, _) {
                              if (activeTab == DesktopTab.reels) {
                                return const SizedBox.shrink();
                              }
                              return MiniPlayerWidget(
                                onTap: AdaptiveMusicShell.openNowPlaying,
                              );
                            },
                          ),
                          ListenableBuilder(
                            listenable: ctrl,
                            builder: (context, _) {
                              final showNav =
                                  ctrl.mode == DesktopNavMode.navbar;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                height: showNav ? 54.0 : 0.0,
                                child: ClipRect(
                                  child: showNav
                                      ? ValueListenableBuilder<DesktopTab>(
                                          valueListenable: _tabNotifier,
                                          builder: (context, activeTab, _) {
                                            return _DesktopBottomNavBar(
                                              selectedTab: activeTab,
                                              onSelectTab: _selectTab,
                                            );
                                          },
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DesktopBottomNavBar extends StatelessWidget {
  const _DesktopBottomNavBar({
    required this.selectedTab,
    required this.onSelectTab,
  });

  final DesktopTab selectedTab;
  final ValueChanged<DesktopTab> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final items = [
      (DesktopTab.explore, AppIcons.navExplore, 'Explore'),
      (DesktopTab.simpHome, AppIcons.navHome, 'For You'),
      (DesktopTab.reels, AppIcons.playCircle, 'Reels'),
      (DesktopTab.search, AppIcons.search, 'Search'),
      (DesktopTab.finder, AppIcons.aiSparkle, 'Finder'),
      (DesktopTab.library, AppIcons.musicNote, 'Library'),
      (DesktopTab.localMusic, AppIcons.folder, 'Local Music'),
      (DesktopTab.downloads, AppIcons.download, 'Downloads'),
      (DesktopTab.settings, AppIcons.settings, 'Settings'),
    ];

    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: colors.cardBgColor,
        border: Border(
          top: BorderSide(color: colors.borderColorSubtle, width: 0.8),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: items.map((entry) {
          final tab = entry.$1;
          final icon = entry.$2;
          final label = entry.$3;
          final selected = selectedTab == tab;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Tooltip(
              message: label,
              child: InkWell(
                onTap: () => onSelectTab(tab),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  child: AppIcon(
                    icon,
                    size: 20,
                    color: selected
                        ? colors.primaryAccent
                        : colors.textTertiaryColor,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ShellTitleObserver extends NavigatorObserver {
  final String Function() rootTitle;
  _ShellTitleObserver(this.rootTitle);

  void _sync(Route<dynamic>? route) {
    if (route == null || route.isFirst) {
      DesktopTitleBar.setPageTitle(rootTitle());
      return;
    }
    if (route is ModalRoute) {
      final settingsName = route.settings.name;
      if (settingsName != null && settingsName.isNotEmpty && settingsName != '/') {
        DesktopTitleBar.setPageTitle(settingsName);
        return;
      }
      final dynamic dyn = route;
      try {
        // Best-effort readable name from route type
        final raw = dyn.runtimeType.toString();
        if (raw.contains('Popup') || raw.contains('Dialog')) return;
      } catch (_) {}
      // Inspect built child if PageRoute
      if (route is MaterialPageRoute) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = route.subtreeContext;
          if (ctx != null) {
            final widgetName = ctx.widget.runtimeType.toString();
            DesktopTitleBar.setPageTitle(_prettifyType(widgetName));
          }
        });
      } else {
        DesktopTitleBar.setPageTitle('Now Playing');
      }
    }
  }

  static String _prettifyType(String type) {
    if (type.contains('NowPlaying')) return 'Now Playing';
    if (type.contains('PlaylistDetail')) return 'Playlist';
    if (type.contains('AlbumDetail')) return 'Album';
    if (type.contains('ArtistDetail')) return 'Artist';
    if (type.contains('RecentlyPlayed')) return 'Recently Played';
    if (type.contains('LyricsFullscreen')) return 'Lyrics';
    if (type.contains('SongInfo')) return 'Track Metadata';
    if (type.contains('DesktopControlsSettings')) return 'Keybindings';
    if (type.contains('MusicSettings')) return 'Settings';
    if (type.contains('SimpMood')) return 'Moods';
    return type
        .replaceAll('Page', '')
        .replaceAll('Screen', '')
        .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .trim();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _sync(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _sync(previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _sync(newRoute);
}
