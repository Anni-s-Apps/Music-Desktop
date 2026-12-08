import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/providers/explore_provider.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/services/global_db.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class RecentlyPlayedPage extends StatefulWidget {
  const RecentlyPlayedPage({super.key});

  @override
  State<RecentlyPlayedPage> createState() => _RecentlyPlayedPageState();
}

class _RecentlyPlayedPageState extends State<RecentlyPlayedPage> {
  List<MediaItemModel> _songs = [];
  bool _isLoading = true;

  static List<MediaItemModel> _dummyItems() => List.generate(
        10,
        (i) => MediaItemModel(
          id: 'dummy_$i',
          title: tr.tSongTitleLoading,
          artist: tr.tArtistName,
          artUri: Uri.parse(''),
        ),
      );

  @override
  void initState() {
    super.initState();
    debugPrint('[RecentlyPlayedPage] 🟢 initState');
    _songs = _dummyItems();
    _fetchHistory();
  }

  Future<void> _fetchHistory() async {
    debugPrint('[RecentlyPlayedPage] ⏳ Fetching recently played...');
    try {
      final playlist = await MusicDBService.getRecentlyPlayed();
      debugPrint('[RecentlyPlayedPage] ✅ Got ${playlist.mediaItems.length} songs');
      if (mounted) {
        setState(() {
          _songs = playlist.mediaItems;
          _isLoading = false;
        });
      }
    } catch (e, st) {
      debugPrint('[RecentlyPlayedPage] ❌ Error: $e');
      debugPrint('[RecentlyPlayedPage] ❌ StackTrace: $st');
      if (mounted) {
        setState(() {
          _songs = [];
          _isLoading = false;
        });
      }
    }
  }

  // Swipe-to-remove a single item
  Future<void> _removeItem(int index) async {
    final song = _songs[index];
    debugPrint('[RecentlyPlayedPage] 🗑 Removing "${song.title}" from history');
    setState(() => _songs.removeAt(index));
    try {
      await MusicDBService.removeMediaItemFromPlaylist(
        MediaItem2MediaItemDB(song),
        MediaPlaylistDB(playlistName: MusicDBService.recentlyPlayedPlaylist),
      );
      if (mounted) {
        context.read<ExploreProvider>().getRecentlyPlayed();
      }
    } catch (e) {
      debugPrint('[RecentlyPlayedPage] ❌ Remove error: $e');
    }
  }

  // Clear all
  Future<void> _clearAll(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr.tClearHistory),
        content: Text(tr.tPooriRecentlyPlayedHistory),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr.tCancelea47),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr.tClearAll),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    debugPrint('[RecentlyPlayedPage] 🗑 Clearing all history');
    try {
      await MusicDBService.clearAllRecentlyPlayed();
      debugPrint('[RecentlyPlayedPage] ✅ History cleared');
      if (mounted) {
        setState(() => _songs = []);
        context.read<ExploreProvider>().getRecentlyPlayed();
        UnifiedNotification.show(
          context,
          message: tr.tHistoryCleared,
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      debugPrint('[RecentlyPlayedPage] ❌ Clear error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: theme.scaffoldBackgroundColor,
        foregroundColor: context.appColors.textPrimaryColor,
        elevation: 0,
        leading: IconButton(
          icon: AppIcon(AppIcons.back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          tr.tHistory,
          style: TextStyle(
            color: context.appColors.textPrimaryColor,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (!_isLoading && _songs.isNotEmpty)
            IconButton(
              tooltip: tr.tClearAll,
              icon: AppIcon(AppIcons.delete,
                  color: context.appColors.textPrimaryColor),
              onPressed: () => _clearAll(context),
            ),
          SizedBox(width: 4),
        ],
      ),
      body: Skeletonizer(
        enabled: _isLoading,
        child: _isLoading
            ? _buildList(context, theme, _songs)
            : _songs.isEmpty
                ? _buildEmptyState(context, theme)
                : _buildList(context, theme, _songs),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            AppIcons.history,
            size: 80,
            color: context.appColors.borderColorSubtle,
          ),
          SizedBox(height: 16),
          Text(
            tr.tNoHistoryYet6f70,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.appColors.textSecondaryColor,
            ),
          ),
          SizedBox(height: 6),
          Text(
            tr.tKoiBhiGaanaSunna,
            style: TextStyle(
              fontSize: 13,
              color: context.appColors.textTertiaryColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
      BuildContext context, ThemeData theme, List<MediaItemModel> songs) {
    return ListView.builder(
      itemCount: songs.length,
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 100),
      itemBuilder: (context, index) {
        final song = songs[index];
        return _isLoading
            ? SongTile(
                song: song,
                onTap: null,
              )
            : Dismissible(
                key: Key('${song.id}_$index'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20.0),
                  color: Colors.red.shade700,
                  child: AppIcon(
                    AppIcons.delete,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                onDismissed: (direction) => _removeItem(index),
                child: SongTile(
                  song: song,
                  onTap: () {
                    debugPrint(
                        '[RecentlyPlayedPage] 🎵 Tapped index=$index title="${song.title}"');
                    final pl = MediaPlaylist(
                      mediaItems: songs,
                      playlistName: tr.tRecentlyPlayed,
                    );
                    context
                        .read<PlayerProvider>()
                        .aniplixPlayer
                        .loadPlaylist(pl, idx: index, doPlay: true);
                  },
                ),
              );
      },
    );
  }
}
