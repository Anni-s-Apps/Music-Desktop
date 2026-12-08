import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/features/music/services/music_backup_service.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/widgets/global_pull_refresh.dart';
import 'package:desktop_music_player/features/music/providers/db_provider.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/services/global_db.dart';
import 'package:desktop_music_player/features/music/services/music_cloud_sync.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import '../../widgets/library/library_collection_card.dart';
import '../../widgets/library/library_artist_chip.dart';
import 'package:desktop_music_player/core/providers/app_ui_settings_provider.dart';
import 'package:desktop_music_player/features/music/pages/library/music_downloads_screen.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _playlistSearchController =
      TextEditingController();

  bool _isSearchingPlaylists = false;
  bool _isReorderingPlaylists = false;

  String _playlistSearchQuery = '';

  List<String> _pinnedPlaylists = [];
  List<String> _playlistOrder = [];

  @override
  void initState() {
    super.initState();
    _loadPlaylistOrderAndPins();
    final isOffline = context.read<AppUiSettingsProvider>().isOfflineMode;
    _playlistSearchController.addListener(() {
      setState(() {
        _playlistSearchQuery = _playlistSearchController.text
            .trim()
            .toLowerCase();
      });
    });
    // Sync artists & cloud playlists from Supabase → local
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (isOffline) return;
      final artistCount = await MusicCloudSync.syncArtistsFromCloud();
      final playlistCount = await MusicCloudSync.syncPlaylistsFromCloud();
      if ((artistCount > 0 || playlistCount > 0) && mounted) {
        context.read<DBProvider>().refresh();
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _playlistSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadPlaylistOrderAndPins() async {
    final pins = await MusicDBService.getSettingStr('pinnedPlaylists');
    final order = await MusicDBService.getSettingStr('playlistOrder');
    if (mounted) {
      setState(() {
        _pinnedPlaylists = pins?.split(',').where((s) => s.isNotEmpty).toList() ?? [];
        _playlistOrder = order?.split(',').where((s) => s.isNotEmpty).toList() ?? [];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOffline = context.watch<AppUiSettingsProvider>().isOfflineMode;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: isOffline
            ? MusicDownloadsScreen()
            : GlobalPullRefresh(
                onRefresh: () async {
                  final artistCount = await MusicCloudSync.syncArtistsFromCloud();
                  final playlistCount = await MusicCloudSync.syncPlaylistsFromCloud();
                  if ((artistCount > 0 || playlistCount > 0) && mounted) {
                    context.read<DBProvider>().refresh();
                    setState(() {});
                  }
                },
                child: _buildLibraryTab(context),
              ),
      ),
    );
  }

  Widget _buildLibraryTab(BuildContext context) {
    return Consumer<DBProvider>(
      builder: (context, db, _) {
        final theme = Theme.of(context);
        return FutureBuilder<List<MediaPlaylist>>(
          future: db.getListOfPlaylists2(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return Center(child: CircularProgressIndicator());
            }

            final collections = snapshot.data!.where((collection) {
              final name = collection.playlistName;
              if (name == "recently_played" || name == "_DOWNLOADS") {
                return false;
              }
              if (_playlistSearchQuery.isNotEmpty) {
                return _matchesCollection(collection, _playlistSearchQuery);
              }
              return true;
            }).toList();

            final hasLiked = collections.any(
              (collection) => collection.playlistName == "Liked",
            );
            if (!hasLiked &&
                (_playlistSearchQuery.isEmpty ||
                    "liked songs".contains(_playlistSearchQuery))) {
              collections.add(
                const MediaPlaylist(mediaItems: [], playlistName: "Liked"),
              );
            }

            // Sort collections based on pins and custom order
            collections.sort((a, b) {
              final aPinned = _pinnedPlaylists.contains(a.playlistName);
              final bPinned = _pinnedPlaylists.contains(b.playlistName);
              if (aPinned && !bPinned) return -1;
              if (!aPinned && bPinned) return 1;
              if (aPinned && bPinned) {
                return _pinnedPlaylists.indexOf(a.playlistName).compareTo(_pinnedPlaylists.indexOf(b.playlistName));
              }

              final aIdx = _playlistOrder.indexOf(a.playlistName);
              final bIdx = _playlistOrder.indexOf(b.playlistName);
              if (aIdx != -1 && bIdx != -1) return aIdx.compareTo(bIdx);
              if (aIdx != -1) return -1;
              if (bIdx != -1) return 1;

              return a.playlistName.toLowerCase().compareTo(b.playlistName.toLowerCase());
            });

            final playlists = <MediaPlaylist>[];
            final albums = <MediaPlaylist>[];
            final artists = <MediaPlaylist>[];

            for (final collection in collections) {
              switch (_collectionType(collection)) {
                case LibraryCollectionType.album:
                  albums.add(collection);
                  break;
                case LibraryCollectionType.artist:
                  artists.add(collection);
                  break;
                case LibraryCollectionType.playlist:
                  playlists.add(collection);
                  break;
              }
            }

            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        if (_isSearchingPlaylists)
                          Expanded(
                            child: TextField(
                              controller: _playlistSearchController,
                              autofocus: true,
                              decoration: InputDecoration(
                                hintText: tr.tSearchPlaylists,
                                border: InputBorder.none,
                                suffixIcon: IconButton(
                                  icon: AppIcon(AppIcons.close),
                                  onPressed: () {
                                    setState(() {
                                      _isSearchingPlaylists = false;
                                      _playlistSearchController.clear();
                                      _playlistSearchQuery = '';
                                    });
                                  },
                                ),
                              ),
                            ),
                          )
                        else ...[
                          IconButton(
                            icon: AppIcon(AppIcons.search),
                            onPressed: () {
                              setState(() {
                                _isSearchingPlaylists = true;
                              });
                            },
                          ),
                          const Spacer(),
                          IconButton(
                            icon: AppIcon(
                              _isReorderingPlaylists ? AppIcons.check : AppIcons.edit,
                              color: _isReorderingPlaylists ? theme.appColors.primary : null,
                            ),
                            tooltip: _isReorderingPlaylists ? 'Done' : tr.tReorder,
                            onPressed: () {
                              setState(() {
                                _isReorderingPlaylists = !_isReorderingPlaylists;
                              });
                            },
                          ),
                          TextButton.icon(
                            onPressed: () => _showCreatePlaylistDialog(context),
                            icon: AppIcon(AppIcons.add),
                            label: Text(tr.tNew),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                if (playlists.isEmpty && albums.isEmpty && artists.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(24.0),
                        child: Text(
                          tr.tNoLibraryItemsYet,
                          style: TextStyle(color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                else ...[
                  if (_isReorderingPlaylists)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: Text(
                          'Drag any playlist card onto another to reorder',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: theme.appColors.primary,
                          ),
                        ),
                      ),
                    ),
                  _buildCollectionSection(
                    context,
                    title: 'Playlists',
                    collections: playlists,
                    type: LibraryCollectionType.playlist,
                  ),
                  _buildCollectionSection(
                    context,
                    title: 'Albums',
                    collections: albums,
                    type: LibraryCollectionType.album,
                  ),
                  _buildCollectionSection(
                    context,
                    title: 'Artists',
                    collections: artists,
                    type: LibraryCollectionType.artist,
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 92)),
                ],
              ],
            );
          },
        );
      },
    );
  }

  bool _matchesCollection(MediaPlaylist collection, String query) {
    return collection.playlistName.toLowerCase().contains(query) ||
        (collection.artists?.toLowerCase().contains(query) ?? false) ||
        (_collectionLabel(collection).toLowerCase().contains(query));
  }

  Future<void> _toggleArtistPin(String name) async {
    setState(() {
      if (_pinnedPlaylists.contains(name)) {
        _pinnedPlaylists.remove(name);
      } else {
        _pinnedPlaylists.add(name);
      }
    });
    await MusicDBService.putSettingStr('pinnedPlaylists', _pinnedPlaylists.join(','));
  }

  Future<void> _confirmDeleteArtist(BuildContext context, MediaPlaylist collection) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr.tRemoveArtist),
        content: Text(tr.tThisWillRemoveFrom(collection.playlistName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr.tCancelea47),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.appColors.error,
              foregroundColor: context.appColors.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr.tRemove),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<DBProvider>().removePlaylistLocally(
        MediaPlaylistDB(playlistName: collection.playlistName),
      );
      MusicCloudSync.removeArtist(collection.playlistName);
      if (context.mounted) {
        setState(() {});
        UnifiedNotification.show(
          context,
          message: tr.tRemoved(collection.playlistName),
          duration: const Duration(seconds: 4),
        );
      }
    }
  }

  LibraryCollectionType _collectionType(MediaPlaylist collection) {
    if (collection.isAlbum) return LibraryCollectionType.album;

    final hasRemoteIdentity =
        (collection.source?.isNotEmpty ?? false) ||
        (collection.permaURL?.isNotEmpty ?? false);
    final artistName = collection.artists?.trim().toLowerCase();
    if (hasRemoteIdentity &&
        artistName != null &&
        artistName == collection.playlistName.trim().toLowerCase()) {
      return LibraryCollectionType.artist;
    }
    return LibraryCollectionType.playlist;
  }

  String _collectionLabel(MediaPlaylist collection) {
    switch (_collectionType(collection)) {
      case LibraryCollectionType.album:
        return 'Album';
      case LibraryCollectionType.artist:
        return 'Artist';
      case LibraryCollectionType.playlist:
        return collection.playlistName == "Liked" ? 'Liked' : 'Playlist';
    }
  }

  Widget _buildCollectionSection(
    BuildContext context, {
    required String title,
    required List<MediaPlaylist> collections,
    required LibraryCollectionType type,
  }) {
    if (collections.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final isArtist = type == LibraryCollectionType.artist;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Text(
              '$title (${collections.length})',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: context.appColors.onSurface.withValues(alpha: 0.74),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isArtist ? 2 : 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: isArtist ? 3.1 : 0.72,
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              final collection = collections[index];
              if (isArtist) {
                final isPinned = _pinnedPlaylists.contains(collection.playlistName);
                return LibraryArtistChip(
                  collection: collection,
                  isPinned: isPinned,
                  onPin: collection.playlistName == "Liked"
                      ? null
                      : () => _toggleArtistPin(collection.playlistName),
                  onDelete: collection.playlistName == "Liked"
                      ? null
                      : () => _confirmDeleteArtist(context, collection),
                );
              }
              final card = LibraryCollectionCard(
                collection: collection,
                type: type,
                isPinned: _pinnedPlaylists.contains(collection.playlistName),
                onDelete: collection.playlistName == "Liked"
                    ? null
                    : () => _showRemoveCollectionSheet(context, collection),
              );
              if (type == LibraryCollectionType.playlist && _isReorderingPlaylists) {
                return DragTarget<int>(
                  onWillAcceptWithDetails: (details) => details.data != index,
                  onAcceptWithDetails: (details) async {
                    final from = details.data;
                    setState(() {
                      final moved = collections.removeAt(from);
                      collections.insert(index, moved);
                      _playlistOrder =
                          collections.map((p) => p.playlistName).toList();
                    });
                    await MusicDBService.putSettingStr(
                        'playlistOrder', _playlistOrder.join(','));
                  },
                  builder: (ctx, candidateData, _) {
                    final isHovered = candidateData.isNotEmpty;
                    return Draggable<int>(
                      data: index,
                      feedback: Material(
                        color: Colors.transparent,
                        child: Opacity(
                          opacity: 0.9,
                          child: SizedBox(
                            width: 136,
                            height: 185,
                            child: card,
                          ),
                        ),
                      ),
                      childWhenDragging: Opacity(opacity: 0.35, child: card),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isHovered
                                ? context.appColors.primaryAccent
                                : context.appColors.primaryAccent
                                    .withValues(alpha: 0.35),
                            width: isHovered ? 2.0 : 1.2,
                          ),
                        ),
                        child: card,
                      ),
                    );
                  },
                );
              }
              return card;
            }, childCount: collections.length),
          ),
        ),
      ],
    );
  }

  // Downloads tab code moved to MusicDownloadsScreen

  void _showCreatePlaylistDialog(BuildContext context) {
    final controller = TextEditingController();
    final theme = Theme.of(context);

    Future<void> createPlaylist(BuildContext sheetContext) async {
      final name = controller.text.trim();
      if (name.isEmpty) return;
      await context.read<DBProvider>().addNewPlaylistToDB(
        MediaPlaylistDB(playlistName: name, lastUpdated: DateTime.now()),
      );
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      // Auto-sync new playlist to cloud in background if user has access
      MusicCloudSync.uploadPlaylistToCloud(name);
    }

    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final bottomInset = MediaQuery.of(sheetContext).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Container(
            decoration: BoxDecoration(
              color: theme.appColors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.appColors.onSurface.withValues(
                          alpha: 0.22,
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: theme.appColors.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: AppIcon(
                          AppIcons.queue,
                          color: theme.appColors.onPrimaryContainer,
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr.tNewPlaylistf123,
                          style: TextStyle(
                            color: theme.appColors.onSurface,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: AppIcon(AppIcons.close),
                        tooltip: tr.tClose,
                      ),
                    ],
                  ),
                  SizedBox(height: 18),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: tr.tPlaylistNamefeb4,
                      hintText: tr.tMyFavorites,
                      prefixIcon: AppIcon(AppIcons.edit),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onSubmitted: (_) => createPlaylist(sheetContext),
                  ),
                  SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () => createPlaylist(sheetContext),
                    icon: AppIcon(AppIcons.add),
                    label: Text(tr.tCreatePlaylist),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showShareCollectionSheet(
    BuildContext context,
    MediaPlaylist collection,
    String label,
  ) async {
    final sourceUrl = (collection.permaURL ?? '').trim();
    final hasUrl = sourceUrl.isNotEmpty;
    final canExportJson =
        !hasUrl && _collectionType(collection) == LibraryCollectionType.playlist;
    final songs = collection.mediaItems;
    final colors = context.appColors;

    await showModalBottomSheet<void>(
      sheetAnimationStyle: kAnniSheetAnimationStyle,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          decoration: BoxDecoration(
            color: colors.cardBgColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border.all(color: colors.borderColorSubtle),
          ),
          child: Material(
            color: Colors.transparent,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.borderColorSubtle,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Share $label',
                      style: AppTypography.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (hasUrl) ...[
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: AppIcon(AppIcons.share, color: colors.primaryAccent),
                        title: Text(
                          'Share $label Link',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimaryColor,
                          ),
                        ),
                        subtitle: Text(
                          sourceUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: colors.textSecondaryColor,
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(sheetCtx);
                          Share.share(
                            '${collection.playlistName}\n$sourceUrl',
                            subject: collection.playlistName,
                          );
                        },
                      ),
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: AppIcon(AppIcons.copy, color: colors.primaryAccent),
                        title: Text(
                          'Copy $label Link',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimaryColor,
                          ),
                        ),
                        onTap: () async {
                          await Clipboard.setData(ClipboardData(text: sourceUrl));
                          if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                          if (context.mounted) {
                            UnifiedNotification.show(
                              context,
                              message: '$label link copied',
                              icon: AppIcons.check,
                            );
                          }
                        },
                      ),
                    ],
                    if (canExportJson)
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: AppIcon(
                          AppIcons.downloadDone,
                          color: colors.primaryAccent,
                        ),
                        title: Text(
                          'Share as JSON File',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimaryColor,
                          ),
                        ),
                        subtitle: Text(
                          'Export "${collection.playlistName}" for import in AnRit Music',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: colors.textSecondaryColor,
                          ),
                        ),
                        onTap: () async {
                          Navigator.pop(sheetCtx);
                          final ok = await MusicBackupService
                              .shareSinglePlaylistJson(collection.playlistName);
                          if (!ok && context.mounted) {
                            UnifiedNotification.show(
                              context,
                              message: 'Could not export playlist JSON',
                              icon: AppIcons.warning,
                            );
                          }
                        },
                      ),
                    if (songs.isNotEmpty)
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: AppIcon(
                          AppIcons.playlist,
                          color: colors.textSecondaryColor,
                        ),
                        title: Text(
                          'Copy Tracklist (${songs.length} songs)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimaryColor,
                          ),
                        ),
                        onTap: () async {
                          final buffer = StringBuffer('${collection.playlistName}\n');
                          for (int i = 0; i < songs.length; i++) {
                            final s = songs[i];
                            final artist = s.artist ?? 'Unknown Artist';
                            buffer.writeln('${i + 1}. ${s.title} - $artist');
                          }
                          await Clipboard.setData(
                            ClipboardData(text: buffer.toString().trim()),
                          );
                          if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                          if (context.mounted) {
                            UnifiedNotification.show(
                              context,
                              message: 'Tracklist copied',
                              icon: AppIcons.check,
                            );
                          }
                        },
                      ),
                    if (!hasUrl && !canExportJson && songs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Nothing to share yet — add some songs first.',
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.textSecondaryColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showRemoveCollectionSheet(BuildContext context, MediaPlaylist collection) {
    final theme = Theme.of(context);
    final type = _collectionType(collection);
    final label = type == LibraryCollectionType.album ? 'Album'
        : type == LibraryCollectionType.artist ? 'Artist' : 'Playlist';

    IconData typeIcon;
    switch (type) {
      case LibraryCollectionType.album:
        typeIcon = AppIcons.album;
        break;
      case LibraryCollectionType.artist:
        typeIcon = AppIcons.person;
        break;
      case LibraryCollectionType.playlist:
        typeIcon = AppIcons.queue;
        break;
    }

    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: theme.appColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SafeArea(
          top: false,
          child: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.appColors.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: theme.appColors.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: AppIcon(typeIcon, color: context.appColors.icons.primary, size: 20),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            collection.playlistName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: theme.appColors.onSurface,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.appColors.onSurface.withValues(alpha: 0.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16),
                const Divider(height: 1),
                SizedBox(height: 4),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: AppIcon(
                    _pinnedPlaylists.contains(collection.playlistName)
                        ? AppIcons.pin
                        : AppIcons.pin,
                    color: theme.appColors.primary,
                  ),
                  title: Text(
                    _pinnedPlaylists.contains(collection.playlistName)
                        ? tr.tUnpinFromTop
                        : tr.tPinToTop,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final isPinned = _pinnedPlaylists.contains(collection.playlistName);
                    setState(() {
                      if (isPinned) {
                        _pinnedPlaylists.remove(collection.playlistName);
                      } else {
                        _pinnedPlaylists.add(collection.playlistName);
                      }
                    });
                    await MusicDBService.putSettingStr('pinnedPlaylists', _pinnedPlaylists.join(','));
                    if (context.mounted) {
                      UnifiedNotification.show(
                        context,
                        message: isPinned
                            ? tr.tUnpinned(collection.playlistName)
                            : tr.tPinnedToTop(collection.playlistName),
                        duration: const Duration(seconds: 4),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: AppIcon(AppIcons.share, color: theme.appColors.primary),
                  title: Text(
                    'Share $label',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showShareCollectionSheet(context, collection, label);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: AppIcon(AppIcons.delete, color: context.appColors.icons.primary),
                  title: Text(
                    tr.tRemoveFromLibrary,
                    style: TextStyle(color: context.appTextColor, fontWeight: FontWeight.w600),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: Text(tr.tRemove4ec5(label)),
                        content: Text(tr.tThisWillRemoveFrom(collection.playlistName)),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, false),
                            child: Text(tr.tCancelea47),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: theme.appColors.error,
                              foregroundColor: theme.appColors.onError,
                            ),
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: Text(tr.tRemove),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true && context.mounted) {
                      final colType = _collectionType(collection);
                      await context.read<DBProvider>().removePlaylistLocally(
                        MediaPlaylistDB(playlistName: collection.playlistName),
                      );
                      // Also remove artist or user playlist from Supabase
                      if (colType == LibraryCollectionType.artist) {
                        MusicCloudSync.removeArtist(collection.playlistName);
                      } else if (colType == LibraryCollectionType.playlist) {
                        MusicCloudSync.deleteCloudPlaylist(collection.playlistName);
                      }
                      if (context.mounted) {
                        setState(() {});
                        UnifiedNotification.show(
                          context,
                          message: tr.tRemoved(collection.playlistName),
                          duration: const Duration(seconds: 4),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
