import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/db_provider.dart';
import 'package:desktop_music_player/features/music/services/global_db.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
// ─── All Songs Bottom Sheet ─────────────────────────────────────────────────
class AllSongsBottomSheet extends StatefulWidget {
  final List<MediaItemModel> songs;
  final bool canOpenMusic;
  final ValueChanged<MediaItemModel> onPlay;
  final VoidCallback onOpenFullMusic;

  const AllSongsBottomSheet({
    super.key,
    required this.songs,
    required this.canOpenMusic,
    required this.onPlay,
    required this.onOpenFullMusic,
  });

  @override
  State<AllSongsBottomSheet> createState() => _AllSongsBottomSheetState();
}

class _AllSongsBottomSheetState extends State<AllSongsBottomSheet> {
  late Future<List<_PickerTab>> _tabsFuture;

  @override
  void initState() {
    super.initState();
    _tabsFuture = _loadTabs();
  }

  /// Order: Recently Played, Downloads, Your Liked. "Your Liked" is left out
  /// completely when there are no liked songs.
  Future<List<_PickerTab>> _loadTabs() async {
    final recent = await _loadPlaylistSongs('recently_played');
    final downloads = await _loadPlaylistSongs('_DOWNLOADS');
    final liked = await _loadPlaylistSongs('Liked');
    return [
      _PickerTab(tr.tRecentlyPlayed, recent, tr.tNoRecentlyPlayedSongs),
      _PickerTab('Downloads', downloads, tr.tNoDownloadedSongs),
      if (liked.isNotEmpty)
        _PickerTab(tr.tYourLiked, liked, tr.tNoLikedSongsYet),
    ];
  }

  Future<List<MediaItemModel>> _loadPlaylistSongs(String playlistName) async {
    final playlist = await context.read<DBProvider>().getPlaylistItems(
      MediaPlaylistDB(playlistName: playlistName),
    );
    return List<MediaItemModel>.from(playlist.mediaItems);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return FutureBuilder<List<_PickerTab>>(
      future: _tabsFuture,
      builder: (context, tabsSnap) {
        final tabs = tabsSnap.data;
        return DefaultTabController(
          key: ValueKey<int>(tabs?.length ?? 0),
          length: tabs?.length ?? 1,
          initialIndex: 0,
          child: _buildSheet(context, theme, isDark, tabs),
        );
      },
    );
  }

  Widget _buildSheet(
    BuildContext context,
    ThemeData theme,
    bool isDark,
    List<_PickerTab>? tabs,
  ) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.85,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark
                ? theme.appColors.surfaceContainerHigh
                : theme.appColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.appColors.onSurface.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    AppIcon(
                      AppIcons.queue,
                      size: 20,
                      color: context.appColors.icons.primary,
                    ),
                    SizedBox(width: 8),
                    Text(
                      tr.tSongPicker,
                      style: AppTypography.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: theme.appColors.onSurface,
                      ),
                    ),
                    Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.appColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${widget.songs.length} songs',
                        style: AppTypography.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: theme.appColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 12),
              if (tabs != null)
                TabBar(tabs: [for (final t in tabs) Tab(text: t.title)]),
              SizedBox(height: 8),
              if (!widget.canOpenMusic)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: widget.onOpenFullMusic,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            theme.appColors.primary,
                            theme.appColors.primary.withValues(alpha: 0.8),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          AppIcon(
                            AppIcons.lockOpen,
                            size: 18,
                            color: /* context.appColors.icons.primary */ Color(
                              0xFFFFFFFF,
                            ),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              tr.tUnlock3mSongsWith,
                              style: AppTypography.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: theme.appColors.onPrimary,
                              ),
                            ),
                          ),
                          AppIcon(
                            AppIcons.chevronRight,
                            size: 14,
                            color: /* context.appColors.icons.primary */ Color(
                              0xFFFFFFFF,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ),
                  ),
                ),
              SizedBox(height: 8),
              Expanded(
                child: tabs == null
                    ? Center(child: CircularProgressIndicator())
                    : TabBarView(
                        children: [
                          for (final t in tabs)
                            t.songs.isEmpty
                                ? Center(child: Text(t.emptyText))
                                : _buildSongList(t.songs, widget.onPlay),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSongList(
    List<MediaItemModel> items,
    ValueChanged<MediaItemModel> onPlay,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final song = items[index];
        // Same song card the rest of the music section uses.
        return SongTile(song: song, onTap: () => onPlay(song));
      },
    );
  }
}

class _PickerTab {
  const _PickerTab(this.title, this.songs, this.emptyText);
  final String title;
  final List<MediaItemModel> songs;
  final String emptyText;
}
