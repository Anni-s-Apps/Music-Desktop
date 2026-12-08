import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/providers/db_provider.dart';
import 'package:desktop_music_player/features/music/services/global_db.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
void showAddToPlaylistSheet(BuildContext context, MediaItemModel song) {
  showBulkAddToPlaylistSheet(context, [song]);
}

void showBulkAddToPlaylistSheet(
  BuildContext context,
  List<MediaItemModel> songs, {
  String? moveFromPlaylistName,
  VoidCallback? onDone,
}) {
  if (songs.isEmpty) return;
  final isMove = moveFromPlaylistName != null && moveFromPlaylistName.isNotEmpty;

  showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Container(
        decoration: BoxDecoration(
          color: context.appColors.cardBgColor,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: DraggableScrollableSheet(
          initialChildSize: 0.5,
          minChildSize: 0.3,
          maxChildSize: 0.85,
          expand: false,
          builder: (context, scrollController) {
            return Material(
              color: Colors.transparent,
              child: SafeArea(
                child: Column(
                  children: [
                  SizedBox(height: 12),
                  // Drag Handle
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.appColors.borderColorSubtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Text(
                          isMove
                              ? 'Move ${songs.length} songs to...'
                              : (songs.length > 1
                                  ? 'Add ${songs.length} songs to Playlist'
                                  : tr.tAddToPlaylist),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.appColors.textPrimaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 8),
                  Divider(height: 1, color: context.appColors.borderColorSubtle),
                  Expanded(
                    child: Consumer<DBProvider>(
                      builder: (context, db, _) {
                        return FutureBuilder<List<MediaPlaylist>>(
                          future: db.getListOfPlaylists2(),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData) {
                              return Center(
                                child: CircularProgressIndicator(color: context.appColors.primaryAccent),
                              );
                            }

                            // Filter to playlists only
                            final playlists = snapshot.data!.where((collection) {
                              final name = collection.playlistName;
                              if (name == "recently_played" || name == "_DOWNLOADS") {
                                return false;
                              }
                              if (collection.isAlbum) return false;
                              
                              final hasRemoteIdentity = (collection.source?.isNotEmpty ?? false) ||
                                  (collection.permaURL?.isNotEmpty ?? false);
                              final artistName = collection.artists?.trim().toLowerCase();
                              if (hasRemoteIdentity &&
                                  artistName != null &&
                                  artistName == collection.playlistName.trim().toLowerCase()) {
                                return false; // artist
                              }
                              return true;
                            }).toList();

                            // Ensure "Liked" playlist is included
                            final hasLiked = playlists.any((c) => c.playlistName == "Liked");
                            if (!hasLiked) {
                              playlists.insert(
                                0,
                                const MediaPlaylist(mediaItems: [], playlistName: "Liked"),
                              );
                            }

                            return ListView.builder(
                              controller: scrollController,
                              itemCount: playlists.length + 1,
                              itemBuilder: (context, index) {
                                if (index == 0) {
                                  // "Create New Playlist" Tile
                                  return ListTile(
                                    leading: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: context.appColors.primaryAccent.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: AppIcon(
                                        AppIcons.add,
                                        color: context.appColors.primaryAccent,
                                      ),
                                    ),
                                    title: Text(
                                      tr.tNewPlaylist,
                                      style: TextStyle(
                                        color: context.appColors.textPrimaryColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    onTap: () {
                                      _showCreatePlaylistDialog(
                                        context,
                                        songs,
                                        moveFromPlaylistName: moveFromPlaylistName,
                                        onDone: onDone,
                                      );
                                    },
                                  );
                                }

                                final playlist = playlists[index - 1];
                                final isLiked = playlist.playlistName == 'Liked';

                                return ListTile(
                                  leading: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: isLiked
                                          ? Colors.red.withValues(alpha: 0.1)
                                          : context.appColors.cardBgColor,
                                      borderRadius: BorderRadius.circular(8),
                                      border: isLiked
                                          ? null
                                          : Border.all(color: context.appColors.borderColorSubtle),
                                    ),
                                    child: AppIcon(
                                      isLiked ? AppIcons.favorite : AppIcons.queue,
                                      color: isLiked ? Colors.red.shade400 : context.appColors.primaryAccent,
                                    ),
                                  ),
                                  title: Text(
                                    isLiked ? tr.tLikedSongs : playlist.playlistName,
                                    style: TextStyle(
                                      color: context.appColors.textPrimaryColor,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  subtitle: Text(
                                    isLiked ? tr.tDefaultPlaylist : '${playlist.mediaItems.length} songs',
                                    style: TextStyle(
                                      color: context.appColors.textSecondaryColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                  onTap: () async {
                                    Navigator.pop(context); // Close the sheet
                                    if (isMove &&
                                        playlist.playlistName ==
                                            moveFromPlaylistName) {
                                      return;
                                    }

                                    if (isLiked) {
                                      for (final s in songs) {
                                        await db.setLike(s, isLiked: true);
                                      }
                                    } else {
                                      for (final s in songs) {
                                        await db.addMediaItemToPlaylist(
                                          s,
                                          MediaPlaylistDB(
                                              playlistName:
                                                  playlist.playlistName),
                                        );
                                      }
                                    }

                                    if (isMove) {
                                      final src = MediaPlaylistDB(
                                          playlistName: moveFromPlaylistName);
                                      for (final s in songs) {
                                        await db.removeMediaFromPlaylist(s, src);
                                      }
                                    }

                                    onDone?.call();

                                    if (context.mounted) {
                                      final targetLabel = isLiked
                                          ? tr.tLikedSongs
                                          : playlist.playlistName;
                                      UnifiedNotification.show(
                                        context,
                                        message: isMove
                                            ? 'Moved ${songs.length} songs to $targetLabel'
                                            : (songs.length > 1
                                                ? 'Added ${songs.length} songs to $targetLabel'
                                                : (isLiked
                                                    ? tr.tAddedToLikedSongs
                                                    : tr.tAddedTo(
                                                        playlist.playlistName))),
                                        duration: const Duration(seconds: 3),
                                      );
                                    }
                                  },
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
          },
        ),
      );
    },
  );
}

void _showCreatePlaylistDialog(
  BuildContext context,
  List<MediaItemModel> songs, {
  String? moveFromPlaylistName,
  VoidCallback? onDone,
}) {
  final controller = TextEditingController();

  void createPlaylist(BuildContext sheetContext) async {
    final name = controller.text.trim();
    if (name.isEmpty) return;

    Navigator.pop(sheetContext); // Close create playlist sheet
    Navigator.pop(context); // Close selection sheet

    final db = context.read<DBProvider>();
    await db.addNewPlaylistToDB(
      MediaPlaylistDB(playlistName: name, lastUpdated: DateTime.now()),
    );
    for (final s in songs) {
      await db.addMediaItemToPlaylist(
        s,
        MediaPlaylistDB(playlistName: name),
      );
    }
    if (moveFromPlaylistName != null &&
        moveFromPlaylistName.isNotEmpty &&
        moveFromPlaylistName != name) {
      final src = MediaPlaylistDB(playlistName: moveFromPlaylistName);
      for (final s in songs) {
        await db.removeMediaFromPlaylist(s, src);
      }
    }
    onDone?.call();

    if (context.mounted) {
      UnifiedNotification.show(
        context,
        message: tr.tCreatedPlaylistAddedTo(name),
        duration: const Duration(seconds: 4),
      );
    }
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
            color: sheetContext.appColors.cardBgColor,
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
                      color: sheetContext.appColors.borderColorSubtle,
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
                        color: sheetContext.appColors.primaryAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: AppIcon(
                        AppIcons.queue,
                        color: sheetContext.appColors.primaryAccent,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr.tNewPlaylistf123,
                        style: TextStyle(
                          color: sheetContext.appColors.textPrimaryColor,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: AppIcon(AppIcons.close, color: sheetContext.appColors.textPrimaryColor),
                      tooltip: tr.tClose,
                    ),
                  ],
                ),
                SizedBox(height: 18),
                TextField(
                  controller: controller,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  style: TextStyle(color: sheetContext.appColors.textPrimaryColor, fontSize: 14),
                  decoration: InputDecoration(
                    labelText: tr.tPlaylistNamefeb4,
                    labelStyle: TextStyle(color: sheetContext.appColors.textSecondaryColor, fontSize: 13),
                    hintText: tr.tMyFavorites,
                    hintStyle: TextStyle(color: sheetContext.appColors.text.tertiary, fontSize: 13),
                    prefixIcon: AppIcon(AppIcons.edit, color: sheetContext.appColors.textSecondaryColor),
                    filled: true,
                    fillColor: sheetContext.appColors.cardBgColor.withValues(alpha: 0.6),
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
                  style: FilledButton.styleFrom(
                    backgroundColor: sheetContext.appColors.primaryAccent,
                    foregroundColor: Colors.white,
                  ),
                  icon: AppIcon(AppIcons.add, color: Colors.white),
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
