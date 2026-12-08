import 'dart:async';

import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/providers/search_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/models/source_engines.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';

import './widgets/search_bar_input.dart';
import './widgets/search_empty_view.dart';
import './widgets/search_result_tiles.dart';
import './widgets/source_selector_widget.dart';
import './widgets/search_suggestions_view.dart';
import 'package:desktop_music_player/features/music/widgets/player/song_recognition_sheet.dart';

import 'package:desktop_music_player/features/music/pages/details/artist_detail_page.dart';
import 'package:desktop_music_player/features/music/pages/details/album_detail_page.dart';
import 'package:desktop_music_player/features/music/pages/details/youtube_playlist_page.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _isSubmitted = false;
  bool _isFocused = false;
  SourceEngine _selectedEngine = SourceEngine.eng_YTM;
  Timer? _debounceTimer;
  List<Map<String, String>> _searchHistory = [];

  int _placeholderIndex = 0;
  final List<String> _placeholders = [
    'Search for songs...',
    tr.tSearchForArtists,
    tr.tSearchForAlbums,
    tr.tSearchForPlaylists,
  ];

  List<String> get _trendingTags => [
    'Lo-fi Beats',
    tr.tArijitSingh,
    tr.tHindiHits,
    tr.tSadSongs,
    tr.tTaylorSwift,
    tr.tRomanticMix,
    tr.tGymWorkout,
    tr.tPartyMashup,
    tr.tChillVibes,
    tr.tBollywoodTop,
  ];

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
    _startPlaceholderCycle();
    _loadSearchHistory();
  }

  Future<void> _loadSearchHistory() async {
    final history = await MusicDBService.getLastSearches(limit: 50);
    if (mounted) {
      setState(() {
        _searchHistory = history;
      });
    }
  }

  void _startPlaceholderCycle() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 3));
      if (mounted && !_isFocused) {
        setState(() {
          _placeholderIndex = (_placeholderIndex + 1) % _placeholders.length;
        });
      }
    }
  }

  void _onFocusChange() {
    setState(() {
      _isFocused = _focusNode.hasFocus;
    });
    if (_focusNode.hasFocus) {
      _loadSearchHistory();
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _submitSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _focusNode.unfocus();

    _controller.text = trimmed;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: _controller.text.length),
    );

    await MusicDBService.putSearchHistory(trimmed);
    _loadSearchHistory();

    if (!mounted) return;

    setState(() {
      _isSubmitted = true;
    });

    final searchProvider = context.read<SearchProvider>();
    searchProvider.search(
      trimmed,
      sourceEngine: _selectedEngine,
      resultType: ResultTypes.all,
    );
  }

  void _onFillSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    _controller.text = trimmed;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: _controller.text.length),
    );
    _focusNode.requestFocus();

    setState(() {
      _isSubmitted = false;
    });

    _debounceTimer?.cancel();
    context.read<SearchProvider>().fetchSuggestions(trimmed);
  }

  void _onSearchTextChanged(String text) {
    if (_isSubmitted) {
      _isSubmitted = false;
    }
    // Always trigger setState so AnimatedSwitcher / _buildCurrentBody rebuilds when text becomes non-empty
    setState(() {});
    
    _debounceTimer?.cancel();
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      context.read<SearchProvider>().clearSuggestions();
    } else {
      _debounceTimer = Timer(const Duration(milliseconds: 200), () {
        if (mounted && _controller.text.trim().isNotEmpty && !_isSubmitted) {
          context.read<SearchProvider>().fetchSuggestions(
            _controller.text.trim(),
          );
        }
      });
    }
  }

  void _playSongFromSuggestion(MediaItemModel song) async {
    await MusicDBService.putSearchHistory(song.title);
    _loadSearchHistory();
    if (!mounted) return;
    final playlist = MediaPlaylist(
      mediaItems: [song],
      playlistName: song.title,
    );
    context.read<PlayerProvider>().aniplixPlayer.loadPlaylist(
      playlist,
      idx: 0,
      doPlay: true,
    );
  }

  void _openArtistFromSuggestion(ArtistModel artist) async {
    await MusicDBService.putSearchHistory(artist.name);
    _loadSearchHistory();
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ArtistDetailPage(artist: artist)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPopDirectly = !_isSubmitted && _controller.text.trim().isEmpty && !_focusNode.hasFocus;

    return PopScope(
      canPop: canPopDirectly,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          // If search results are shown, reset back to normal search view
          if (_isSubmitted) {
            setState(() {
              _isSubmitted = false;
            });
            return;
          }
          // If text is present, clear text and clear suggestions
          if (_controller.text.trim().isNotEmpty) {
            _controller.clear();
            context.read<SearchProvider>().clearSuggestions();
            setState(() {});
            return;
          }
          // If keyboard/focus is active, unfocus
          if (_focusNode.hasFocus) {
            _focusNode.unfocus();
            return;
          }
        }
      },
      child: Scaffold(
        backgroundColor: context.appColors.pageBgColor,
        body: GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Search Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: SearchBarInput(
                  controller: _controller,
                  focusNode: _focusNode,
                  placeholderIndex: _placeholderIndex,
                  placeholders: _placeholders,
                  isFocused: _isFocused,
                  onChanged: _onSearchTextChanged,
                  onSubmitted: _submitSearch,
                  onClear: () {
                    _controller.clear();
                    context.read<SearchProvider>().clearSuggestions();
                    context.read<SearchProvider>().clearSearch();
                    setState(() => _isSubmitted = false);
                    _focusNode.requestFocus();
                  },
                  onRecognize: () {
                    SongRecognitionSheet.show(
                      context,
                      onSongFound: (query) {
                        _submitSearch(query);
                      },
                    );
                  },
                ),
              ),

              // Source Engine Selector (Shown only when results are visible)
              if (_isSubmitted) ...[
                SourceSelectorWidget(
                  selectedIndex: _selectedEngine == SourceEngine.eng_YTM
                      ? 0
                      : _selectedEngine == SourceEngine.eng_JIS
                      ? 1
                      : 2,
                  onChanged: (index) {
                    final newEngine = index == 0
                        ? SourceEngine.eng_YTM
                        : (index == 1
                              ? SourceEngine.eng_JIS
                              : SourceEngine.eng_YTV);
                    if (_selectedEngine != newEngine) {
                      setState(() => _selectedEngine = newEngine);
                      if (_controller.text.isNotEmpty) {
                        _submitSearch(_controller.text);
                      }
                    }
                  },
                ),
                SizedBox(height: 6),
              ],

              // Simple Body (Empty View, Focused History, Suggestions, or Results)
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  layoutBuilder: (currentChild, previousChildren) {
                    return Stack(
                      alignment: Alignment.topCenter,
                      children: <Widget>[
                        ...previousChildren,
                        currentChild ?? const SizedBox.shrink(),
                      ],
                    );
                  },
                  child: _buildCurrentBody(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildCurrentBody() {
    // 1. If search is submitted, show results view
    if (_isSubmitted) {
      return _buildInlineResultsView();
    }

    // 2. If user has typed in search bar, show live suggestions
    if (_controller.text.trim().isNotEmpty) {
      return Consumer<SearchProvider>(
        builder: (context, searchProvider, _) {
          return SearchSuggestionsView(
            key: const ValueKey('suggestions'),
            suggestions: searchProvider.suggestions,
            isLoading: searchProvider.isLoadingSuggestions,
            onSearch: _submitSearch,
            onFillSearch: _onFillSearch,
            onPlaySong: _playSongFromSuggestion,
            onOpenArtist: _openArtistFromSuggestion,
          );
        },
      );
    }

    // 3. When search bar is empty (whether focused or not), show clean horizontal wrap chips
    return SearchEmptyView(
      key: const ValueKey('empty'),
      searchHistory: _searchHistory,
      trendingTags: _trendingTags,
      onSearch: _submitSearch,
      onFillSearch: _onFillSearch,
      onDeleteHistoryItem: (query) async {
        // Optimistic UI update: remove immediately so UI updates instantly
        setState(() {
          _searchHistory.removeWhere((e) => e['query'] == query || e['id'] == query);
        });
        await MusicDBService.removeSearchHistoryByQuery(query);
        _loadSearchHistory();
      },
      onClearHistory: () async {
        setState(() {
          _searchHistory.clear();
        });
        await MusicDBService.clearAllSearchHistory();
        _loadSearchHistory();
      },
    );
  }

  Widget _buildInlineResultsView() {
    final theme = Theme.of(context);
    return Column(
      key: const ValueKey('results'),
      children: [
        // Filter Category Chips (ALL, SONGS, VIDEOS, ALBUMS, ARTISTS, PLAYLISTS)
        Consumer<SearchProvider>(
          builder: (context, search, _) {
            if (search.loadingState == LoadingState.initial) {
              return const SizedBox.shrink();
            }
            return SizedBox(
              height: 36,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: ResultTypes.values.length,
                itemBuilder: (context, index) {
                  final type = ResultTypes.values[index];
                  final isSelected = search.resultType == type;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Material(
                      color: Colors.transparent,
                      child: ChoiceChip(
                        selected: isSelected,
                        label: Text(
                          type.val,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? theme.appColors.onPrimary
                                : theme.appColors.onSurface.withValues(
                                    alpha: 0.75,
                                  ),
                          ),
                        ),
                        selectedColor: theme.appColors.primary,
                        backgroundColor: theme.appColors.onSurface.withValues(
                          alpha: 0.05,
                        ),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: isSelected
                                ? theme.appColors.primary
                                : theme.appColors.onSurface.withValues(
                                    alpha: 0.12,
                                  ),
                          ),
                        ),
                        onSelected: (selected) {
                          if (selected) {
                            context.read<SearchProvider>().search(
                              _controller.text.trim(),
                              sourceEngine: _selectedEngine,
                              resultType: type,
                            );
                          }
                        },
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),

        SizedBox(height: 4),

        // Results List View
        Expanded(
          child: Consumer<SearchProvider>(
            builder: (context, search, _) {
              if (search.loadingState == LoadingState.loading) {
                return const SearchResultsSkeleton();
              }

              if (search.loadingState == LoadingState.initial) {
                return const SizedBox.shrink();
              }

              // SuvMusic & Spotify style ALL Tab View (Horizontal Carousels + Songs + Videos)
              if (search.resultType == ResultTypes.all) {
                return ListView(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  children: [
                    // 1. Top Artists & Channels Carousel
                    if (search.artistItems.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              tr.tArtistsChannels,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (search.artistItems.length > 5)
                              MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () {
                                    context.read<SearchProvider>().search(
                                      _controller.text.trim(),
                                      sourceEngine: _selectedEngine,
                                      resultType: ResultTypes.artists,
                                    );
                                  },
                                  child: Text(
                                    tr.tSeeAll,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: theme.appColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 128,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: search.artistItems.length,
                          separatorBuilder: (_, index) =>
                              const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final artist = search.artistItems[index];
                            final subText =
                                artist.subscribers?.isNotEmpty == true
                                ? artist.subscribers!
                                : (artist.source == 'youtube'
                                      ? 'Channel'
                                      : 'Artist');
                            return ArtistSearchCard(
                              name: artist.name,
                              imageUrl: artist.imageUrl,
                              subtitle: subText,
                              onTap: () {
                                debugPrint(
                                  '=====================================================',
                                );
                                debugPrint(
                                  '▶️ [SearchPage] 👤 CLICKED ON ARTIST/CHANNEL CARD',
                                );
                                debugPrint('   - Name: "${artist.name}"');
                                debugPrint('   - Source: "${artist.source}"');
                                debugPrint(
                                  '   - Source ID: "${artist.sourceId}"',
                                );
                                debugPrint(
                                  '   - Source URL: "${artist.sourceURL}"',
                                );
                                debugPrint(
                                  '   - Subscribers: "${artist.subscribers}"',
                                );
                                debugPrint(
                                  '=====================================================',
                                );
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ArtistDetailPage(artist: artist),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // 2. Songs Section (Vertical List with Play All)
                    if (search.mediaItems.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Row(
                          children: [
                            const Text(
                              'Songs',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: () {
                                  final playlist = MediaPlaylist(
                                    mediaItems: search.mediaItems,
                                    playlistName: tr.tSearchResults32df,
                                  );
                                  context
                                      .read<PlayerProvider>()
                                      .aniplixPlayer
                                      .loadPlaylist(
                                        playlist,
                                        idx: 0,
                                        doPlay: true,
                                      );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.appColors.primary.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppIcon(
                                        AppIcons.play,
                                        size: 14,
                                        color: theme.appColors.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        tr.tPlayAll,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: theme.appColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: () async {
                                  final player = context
                                      .read<PlayerProvider>()
                                      .aniplixPlayer;
                                  await player.addQueueItems(
                                    search.mediaItems,
                                    queueName: tr.tSearchResults32df,
                                    atLast: true,
                                  );
                                  if (context.mounted) {
                                    UnifiedNotification.show(
                                      context,
                                      message: tr.tAddedToQueue,
                                      duration: const Duration(seconds: 1),
                                    );
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.appColors.onSurface.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppIcon(
                                        AppIcons.queue,
                                        size: 14,
                                        color: theme.appColors.onSurface,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        tr.tAddToQueue,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: theme.appColors.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ...search.mediaItems.map(
                        (item) => SongFullWidthRow(
                          title: item.title,
                          subtitle: item.artist ?? 'Unknown Artist',
                          imageUrl: item.artUri?.toString() ?? '',
                          songId: item.id,
                          onTap: () {
                            debugPrint(
                              '[SearchPage] 🎵 Playing song "${item.title}"',
                            );
                            final playlist = MediaPlaylist(
                              mediaItems: search.mediaItems,
                              playlistName: tr.tSearchResults32df,
                            );
                            final index = search.mediaItems.indexOf(item);
                            context
                                .read<PlayerProvider>()
                                .aniplixPlayer
                                .loadPlaylist(
                                  playlist,
                                  idx: index >= 0 ? index : 0,
                                  doPlay: true,
                                );
                          },
                          onMoreTap: () =>
                              showDefaultOptionsSheet(context, item),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // 3. Albums Horizontal Carousel
                    if (search.albumItems.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Albums',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (search.albumItems.length > 5)
                              MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () {
                                    context.read<SearchProvider>().search(
                                      _controller.text.trim(),
                                      sourceEngine: _selectedEngine,
                                      resultType: ResultTypes.albums,
                                    );
                                  },
                                  child: Text(
                                    tr.tSeeAll,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: theme.appColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 172,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: search.albumItems.length,
                          separatorBuilder: (_, index) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final album = search.albumItems[index];
                            return MediaSquareCard(
                              title: album.name,
                              subtitle: album.artists,
                              imageUrl: album.imageURL,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AlbumDetailPage(album: album),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // 4. Playlists Horizontal Carousel
                    if (search.playlistItems.isNotEmpty ||
                        search.featuredPlaylistItems.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Playlists',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if ((search.playlistItems.length +
                                    search.featuredPlaylistItems.length) >
                                5)
                              MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () {
                                    context.read<SearchProvider>().search(
                                      _controller.text.trim(),
                                      sourceEngine: _selectedEngine,
                                      resultType: ResultTypes.playlists,
                                    );
                                  },
                                  child: Text(
                                    tr.tSeeAll,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: theme.appColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      () {
                        final combinedPlaylists = [
                          ...search.playlistItems,
                          ...search.featuredPlaylistItems,
                        ];
                        final hasWidePlaylists = combinedPlaylists.any((p) {
                          final url = p.imageURL.toLowerCase();
                          return url.contains('/vi/') ||
                              url.contains('default.jpg') ||
                              url.contains('default.webp') ||
                              url.contains('hqdefault') ||
                              url.contains('mqdefault');
                        });
                        return SizedBox(
                          height: hasWidePlaylists ? 146 : 172,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: combinedPlaylists.length,
                            separatorBuilder: (_, index) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, index) {
                              final playlist = combinedPlaylists[index];
                              return MediaSquareCard(
                                title: playlist.name,
                                subtitle: playlist.artists.isNotEmpty
                                    ? playlist.artists
                                    : 'Playlist',
                                imageUrl: playlist.imageURL,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => YoutubePlaylistPage(
                                        imgPath: playlist.imageURL,
                                        title: playlist.name,
                                        subtitle: playlist.artists,
                                        type: 'playlist',
                                        id: playlist.sourceId,
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        );
                      }(),
                      const SizedBox(height: 12),
                    ],

                    // 5. Videos Section (Vertical List)
                    if (search.videoItems.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: const Text(
                          'Videos',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      ...search.videoItems.map(
                        (item) => SongFullWidthRow(
                          title: item.title,
                          subtitle: item.artist ?? 'Unknown Artist',
                          imageUrl: item.artUri?.toString() ?? '',
                          songId: item.id,
                          isWide: true,
                          onTap: () {
                            final playlist = MediaPlaylist(
                              mediaItems: search.videoItems,
                              playlistName: tr.tSearchResults32df,
                            );
                            final index = search.videoItems.indexOf(item);
                            context
                                .read<PlayerProvider>()
                                .aniplixPlayer
                                .loadPlaylist(
                                  playlist,
                                  idx: index >= 0 ? index : 0,
                                  doPlay: true,
                                );
                          },
                          onMoreTap: () =>
                              showDefaultOptionsSheet(context, item),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // 6. Podcasts Carousel
                    if (search.podcastItems.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                        child: Text(
                          tr.tPodcasts,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 172,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: search.podcastItems.length,
                          separatorBuilder: (_, index) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final podcast = search.podcastItems[index];
                            return MediaSquareCard(
                              title: podcast.name,
                              subtitle: podcast.artists.isNotEmpty
                                  ? podcast.artists
                                  : tr.tPodcast,
                              imageUrl: podcast.imageURL,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => YoutubePlaylistPage(
                                      imgPath: podcast.imageURL,
                                      title: podcast.name,
                                      subtitle: podcast.artists,
                                      type: 'podcast',
                                      id: podcast.sourceId,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                );
              }

              // Songs / Videos Specific Tab
              if (search.resultType == ResultTypes.songs ||
                  search.resultType == ResultTypes.videos) {
                if (search.mediaItems.isEmpty)
                  return _EmptyResults(message: tr.tNoItemsFound);
                final label = search.resultType == ResultTypes.videos
                    ? 'Videos'
                    : 'Songs';
                return Column(
                  children: [
                    _ResultsHeader(
                      count: search.mediaItems.length,
                      label: label,
                      onPlayAll: () {
                        final playlist = MediaPlaylist(
                          mediaItems: search.mediaItems,
                          playlistName: tr.tSearchResults32df,
                        );
                        context
                            .read<PlayerProvider>()
                            .aniplixPlayer
                            .loadPlaylist(playlist, idx: 0, doPlay: true);
                      },
                      onQueueAll: () async {
                        final player = context
                            .read<PlayerProvider>()
                            .aniplixPlayer;
                        await player.addQueueItems(
                          search.mediaItems,
                          queueName: tr.tSearchResults32df,
                          atLast: true,
                        );
                        if (context.mounted) {
                          UnifiedNotification.show(
                            context,
                            message: tr.tAddedToQueue,
                            duration: const Duration(seconds: 1),
                          );
                        }
                      },
                    ),
                    Expanded(
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (scrollInfo) {
                          final metrics = scrollInfo.metrics;
                          if (metrics.axis == Axis.vertical) {
                            if (metrics.extentAfter < 500 ||
                                (scrollInfo is OverscrollNotification &&
                                    scrollInfo.overscroll > 0)) {
                              context.read<SearchProvider>().loadMore();
                            }
                          }
                          return false;
                        },
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: search.mediaItems.length + 1,
                          itemBuilder: (context, index) {
                            if (index == search.mediaItems.length) {
                              return _buildPaginationFooter(
                                context: context,
                                isLoadingMore: search.isLoadingMore,
                                hasMore: search.hasMore,
                                count: search.mediaItems.length,
                                label: label,
                                onLoadMore: () =>
                                    context.read<SearchProvider>().loadMore(),
                              );
                            }
                            final item = search.mediaItems[index];
                            final isVideo =
                                search.resultType == ResultTypes.videos ||
                                item.extras?['type'] == 'video';
                            return SongFullWidthRow(
                              title: item.title,
                              subtitle: item.artist ?? 'Unknown Artist',
                              imageUrl: item.artUri?.toString() ?? '',
                              songId: item.id,
                              isWide: isVideo,
                              onTap: () {
                                final playlist = MediaPlaylist(
                                  mediaItems: search.mediaItems,
                                  playlistName: tr.tSearchResults32df,
                                );
                                context
                                    .read<PlayerProvider>()
                                    .aniplixPlayer
                                    .loadPlaylist(
                                      playlist,
                                      idx: index,
                                      doPlay: true,
                                    );
                              },
                              onMoreTap: () =>
                                  showDefaultOptionsSheet(context, item),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                );
              }

              // Albums
              if (search.resultType == ResultTypes.albums) {
                if (search.albumItems.isEmpty)
                  return _EmptyResults(message: tr.tNoAlbumsFound);
                return NotificationListener<ScrollNotification>(
                  onNotification: (scrollInfo) {
                    final metrics = scrollInfo.metrics;
                    if (metrics.axis == Axis.vertical) {
                      if (metrics.extentAfter < 500 ||
                          (scrollInfo is OverscrollNotification &&
                              scrollInfo.overscroll > 0)) {
                        context.read<SearchProvider>().loadMore();
                      }
                    }
                    return false;
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: search.albumItems.length + 1,
                    itemBuilder: (context, index) {
                      if (index == search.albumItems.length) {
                        return _buildPaginationFooter(
                          context: context,
                          isLoadingMore: search.isLoadingMore,
                          hasMore: search.hasMore,
                          count: search.albumItems.length,
                          label: 'Albums',
                          onLoadMore: () =>
                              context.read<SearchProvider>().loadMore(),
                        );
                      }
                      final album = search.albumItems[index];
                      return PlaylistFullWidthRow(
                        title: album.name,
                        subtitle: tr.tAlbum(album.artists),
                        imageUrl: album.imageURL,
                        onTap: () {
                          debugPrint(
                            '[SearchPage] 💿 Navigating to AlbumDetailPage for "${album.name}"',
                          );
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AlbumDetailPage(album: album),
                            ),
                          );
                        },
                      );
                    },
                  ),
                );
              }

              // Playlists / Featured Playlists / Podcasts
              if (search.resultType == ResultTypes.playlists ||
                  search.resultType == ResultTypes.featuredPlaylists ||
                  search.resultType == ResultTypes.podcasts) {
                if (search.playlistItems.isEmpty)
                  return _EmptyResults(message: tr.tNoPlaylistsFound);
                final label = search.resultType == ResultTypes.podcasts
                    ? 'Podcast'
                    : (search.resultType == ResultTypes.featuredPlaylists
                          ? tr.tFeaturedPlaylist
                          : 'Playlist');
                return NotificationListener<ScrollNotification>(
                  onNotification: (scrollInfo) {
                    final metrics = scrollInfo.metrics;
                    if (metrics.axis == Axis.vertical) {
                      if (metrics.extentAfter < 500 ||
                          (scrollInfo is OverscrollNotification &&
                              scrollInfo.overscroll > 0)) {
                        context.read<SearchProvider>().loadMore();
                      }
                    }
                    return false;
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: search.playlistItems.length + 1,
                    itemBuilder: (context, index) {
                      if (index == search.playlistItems.length) {
                        return _buildPaginationFooter(
                          context: context,
                          isLoadingMore: search.isLoadingMore,
                          hasMore: search.hasMore,
                          count: search.playlistItems.length,
                          label: label,
                          onLoadMore: () =>
                              context.read<SearchProvider>().loadMore(),
                        );
                      }
                      final playlist = search.playlistItems[index];
                      return PlaylistFullWidthRow(
                        title: playlist.name,
                        subtitle: '$label • ${playlist.artists}',
                        imageUrl: playlist.imageURL,
                        onTap: () {
                          debugPrint(
                            '[SearchPage] 📜 Navigating to YoutubePlaylistPage for "$label" "${playlist.name}" (id: ${playlist.sourceId})',
                          );
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => YoutubePlaylistPage(
                                imgPath: playlist.imageURL,
                                title: playlist.name,
                                subtitle: playlist.artists,
                                type: 'playlist',
                                id: playlist.sourceId,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                );
              }

              // Artists
              if (search.resultType == ResultTypes.artists) {
                if (search.artistItems.isEmpty)
                  return _EmptyResults(message: tr.tNoArtistsFound);
                return NotificationListener<ScrollNotification>(
                  onNotification: (scrollInfo) {
                    final metrics = scrollInfo.metrics;
                    if (metrics.axis == Axis.vertical) {
                      if (metrics.extentAfter < 500 ||
                          (scrollInfo is OverscrollNotification &&
                              scrollInfo.overscroll > 0)) {
                        context.read<SearchProvider>().loadMore();
                      }
                    }
                    return false;
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: search.artistItems.length + 1,
                    itemBuilder: (context, index) {
                      if (index == search.artistItems.length) {
                        return _buildPaginationFooter(
                          context: context,
                          isLoadingMore: search.isLoadingMore,
                          hasMore: search.hasMore,
                          count: search.artistItems.length,
                          label: 'Artists',
                          onLoadMore: () =>
                              context.read<SearchProvider>().loadMore(),
                        );
                      }
                      final artist = search.artistItems[index];
                      final subText = artist.subscribers?.isNotEmpty == true
                          ? artist.subscribers!
                          : (artist.source == 'youtube' ? 'Channel' : 'Artist');
                      return ArtistFullWidthRow(
                        name: artist.name,
                        imageUrl: artist.imageUrl,
                        subtitle: subText,
                        onTap: () {
                          debugPrint(
                            '=====================================================',
                          );
                          debugPrint(
                            '▶️ [SearchPage] 👤 CLICKED ON ARTIST/CHANNEL (Artists tab)',
                          );
                          debugPrint('   - Name: "${artist.name}"');
                          debugPrint('   - Source: "${artist.source}"');
                          debugPrint('   - Source ID: "${artist.sourceId}"');
                          debugPrint('   - Source URL: "${artist.sourceURL}"');
                          debugPrint(
                            '   - Subscribers: "${artist.subscribers}"',
                          );
                          debugPrint(
                            '=====================================================',
                          );
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ArtistDetailPage(artist: artist),
                            ),
                          );
                        },
                      );
                    },
                  ),
                );
              }

              return const SizedBox.shrink();
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPaginationFooter({
    required BuildContext context,
    required bool isLoadingMore,
    required bool hasMore,
    required int count,
    required String label,
    required VoidCallback onLoadMore,
  }) {
    final theme = Theme.of(context);
    if (isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20.0),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 32.0),
        child: Center(
          child: OutlinedButton.icon(
            onPressed: onLoadMore,
            icon: AppIcon(AppIcons.chevronDown, size: 18),
            label: Text(tr.tLoadMore(label)),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20.0),
      child: Center(
        child: Text(
          tr.tAllLoaded(label, '$count'),
          style: TextStyle(
            color: theme.appColors.onSurface.withValues(alpha: 0.5),
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _ResultsHeader extends StatelessWidget {
  final int count;
  final String label;
  final VoidCallback onPlayAll;
  final VoidCallback? onQueueAll;

  const _ResultsHeader({
    required this.count,
    required this.label,
    required this.onPlayAll,
    this.onQueueAll,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          Text(
            '$label ($count)',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: theme.appColors.onSurface.withValues(alpha: 0.75),
            ),
          ),
          const Spacer(),
          if (onQueueAll != null) ...[
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: onQueueAll,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: theme.appColors.onSurface.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(
                        AppIcons.queue,
                        size: 16,
                        color: theme.appColors.onSurface,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        tr.tAddToQueue,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.appColors.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onPlayAll,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.appColors.primary,
                      theme.appColors.primary.withValues(alpha: 0.85),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: theme.appColors.primary.withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(
                      AppIcons.play,
                      size: 18,
                      color: /* context.appColors.icons.primary */ const Color(
                        0xFFFFFFFF,
                      ),
                    ),
                    SizedBox(width: 4),
                    Text(
                      tr.tPlayAll,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: theme.appColors.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyResults extends StatelessWidget {
  final String message;
  const _EmptyResults({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        message,
        style: TextStyle(
          color: theme.appColors.onSurface.withValues(alpha: 0.45),
          fontSize: 14,
        ),
      ),
    );
  }
}
