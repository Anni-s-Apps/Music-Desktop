import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/features/music/models/album_model.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/playlist_model.dart';
import 'package:desktop_music_player/features/music/pages/details/album_detail_page.dart';
import 'package:desktop_music_player/features/music/pages/details/artist_detail_page.dart';
import 'package:desktop_music_player/features/music/pages/library/local_playlist_page.dart';
import 'package:desktop_music_player/features/music/pages/library/playlist_detail_page.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/providers/downloader_provider.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
enum LibraryCollectionType { playlist, album, artist }

/// Compact card widget for Albums and Playlists in the Music Library.
/// Matches the dark, sharp aesthetic of artist_swipe_card:
///   - Dark base (#121216), thin white border, subtle shadow
///   - Full-bleed cover art in upper section
///   - Dark footer bar with bold uppercase title + subtitle
///   - Small 12px corner radius for consistency
class LibraryCollectionCard extends StatelessWidget {
  final MediaPlaylist collection;
  final LibraryCollectionType type;
  final VoidCallback? onDelete;
  final bool isPinned;

  const LibraryCollectionCard({
    super.key,
    required this.collection,
    required this.type,
    this.onDelete,
    this.isPinned = false,
  });

  bool get _isLiked => collection.playlistName == "Liked";

  bool get _isRemote =>
      (collection.source?.isNotEmpty ?? false) ||
      (collection.permaURL?.isNotEmpty ?? false);

  String get _title => _isLiked ? tr.tLikedSongs : collection.playlistName;

  String get _subtitle {
    if (type == LibraryCollectionType.album) {
      return collection.artists?.isNotEmpty == true
          ? collection.artists!
          : 'Album';
    }
    if (_isLiked) return 'Liked';
    return '${collection.mediaItems.length} songs';
  }

  String get _coverArtUrl {
    final savedArt = collection.imgUrl;
    if (savedArt != null && savedArt.isNotEmpty) return savedArt;
    if (collection.mediaItems.isNotEmpty) {
      final firstArt = collection.mediaItems.first.artUri?.toString() ?? '';
      if (firstArt.isNotEmpty && firstArt != 'null') return firstArt;
    }
    return '';
  }

  IconData get _fallbackIcon {
    if (_isLiked) return AppIcons.favorite;
    switch (type) {
      case LibraryCollectionType.album:
        return AppIcons.album;
      case LibraryCollectionType.artist:
        return AppIcons.person;
      case LibraryCollectionType.playlist:
        return AppIcons.queue;
    }
  }

  String _sourceIdFrom(MediaPlaylist collection) {
    final permaURL = collection.permaURL ?? '';
    if (permaURL.isNotEmpty) {
      final uri = Uri.tryParse(permaURL);
      final listId = uri?.queryParameters['list'];
      if (listId != null && listId.isNotEmpty) return listId;
      if (uri != null && uri.pathSegments.isNotEmpty) {
        return uri.pathSegments.last;
      }
    }
    return collection.playlistName;
  }

  void _open(BuildContext context) {
    final sourceId = _sourceIdFrom(collection);
    final artUrl = _coverArtUrl;
    
    debugPrint('=====================================================');
    debugPrint('▶️ [LibraryCollectionCard] CLICKED ON COLLECTION CARD');
    debugPrint('   - Title: $_title');
    debugPrint('   - Playlist Name: ${collection.playlistName}');
    debugPrint('   - Type: $type (isAlbum: ${type == LibraryCollectionType.album})');
    debugPrint('   - Source: ${collection.source}');
    debugPrint('   - Source ID: $sourceId');
    debugPrint('   - Perma URL: ${collection.permaURL}');
    debugPrint('   - Is Remote: $_isRemote');
    debugPrint('   - Cover Art URL: "$artUrl"');
    debugPrint('   - Tracks Count in DB: ${collection.mediaItems.length}');
    for (int i = 0; i < collection.mediaItems.length && i < 3; i++) {
      debugPrint('     * Track $i: "${collection.mediaItems[i].title}" by "${collection.mediaItems[i].artist}" (ID: ${collection.mediaItems[i].id})');
    }
    if (collection.mediaItems.length > 3) {
      debugPrint('     * ... and ${collection.mediaItems.length - 3} more tracks');
    }
    debugPrint('=====================================================');

    Widget page;
    switch (type) {
      case LibraryCollectionType.album:
        debugPrint('▶️ [LibraryCollectionCard] Navigating to AlbumDetailPage');
        page = AlbumDetailPage(
          album: AlbumModel(
            name: collection.playlistName,
            imageURL: artUrl,
            source: collection.source ?? 'local',
            sourceId: sourceId,
            artists: collection.artists ?? '',
            sourceURL: collection.permaURL ?? '',
            description: collection.description,
            extra: {'token': sourceId},
            songs: collection.mediaItems,
          ),
        );
        break;
      case LibraryCollectionType.artist:
        debugPrint('▶️ [LibraryCollectionCard] Navigating to ArtistDetailPage');
        page = ArtistDetailPage(
          artist: ArtistModel(
            name: collection.playlistName,
            imageUrl: artUrl,
            source: collection.source ?? 'local',
            sourceId: sourceId,
            sourceURL: collection.permaURL ?? '',
            description: collection.description,
            songs: collection.mediaItems,
          ),
        );
        break;
      case LibraryCollectionType.playlist:
        final src = collection.source?.toLowerCase() ?? '';
        final isUnsupportedRemote = src.contains('spotify') || src.contains('apple');
        if (_isRemote && !isUnsupportedRemote) {
          debugPrint('▶️ [LibraryCollectionCard] Navigating to PlaylistDetailPage (Remote)');
          page = PlaylistDetailPage(
            playlist: PlaylistOnlModel(
              source: collection.source ?? 'local',
              sourceId: sourceId,
              name: collection.playlistName,
              imageURL: artUrl,
              artists: collection.artists ?? tr.tVariousArtists,
              sourceURL: collection.permaURL ?? '',
              description: collection.description,
              songs: collection.mediaItems,
            ),
          );
        } else {
          debugPrint('▶️ [LibraryCollectionCard] Navigating to LocalPlaylistDetailPage (isUnsupportedRemote: $isUnsupportedRemote)');
          page = LocalPlaylistDetailPage(playlistName: collection.playlistName);
        }
        break;
    }

    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final artUrl = _coverArtUrl;
    final isAlbum = type == LibraryCollectionType.album;
    final isLikedCard = _isLiked;
    final appColors = context.appColors;

    final downloader = context.watch<DownloaderProvider>();
    final isFullyDownloaded = collection.mediaItems.isNotEmpty &&
        collection.mediaItems.every((ps) => downloader.downloaded.any((ds) => ds.id == ps.id));

    // Liked Songs: pink-purple gradient; Albums: dark slate; Playlists: dark indigo
    final Color accentColor = isLikedCard
        ? const Color(0xFFFF3366)
        : isAlbum
            ? const Color(0xFF6C63FF)
            : const Color(0xFF00B4FF);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
      onTap: () => _open(context),
      child: Container(
        decoration: BoxDecoration(
          color: appColors.surfaces.surface1,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: appColors.borders.subtle,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withValues(alpha: 0.45)
                  : Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Cover Art ──
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Background
                    artUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: formatImgURL(artUrl, ImageQuality.medium),
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            memCacheWidth: 400,
                            errorWidget: (_, _, _) =>
                                _buildGradientPlaceholder(accentColor),
                          )
                        : _buildGradientPlaceholder(accentColor),

                    // Subtle bottom-fade so footer blends in
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 30,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.7),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Type badge (top-left)
                    Positioned(
                      top: 7,
                      left: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isLikedCard
                              ? tr.tLiked
                              : isAlbum
                                  ? 'ALBUM'
                                  : 'PLAYLIST',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 7,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    if (isPinned)
                      Positioned(
                        top: 7,
                        right: 7,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            shape: BoxShape.circle,
                          ),
                          child: AppIcon(
                            AppIcons.pin,
                            color: accentColor,
                            size: 11,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // ── Footer ──
              Container(
                padding: const EdgeInsets.fromLTRB(8, 7, 8, 6),
                color: appColors.surfaces.surface2,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _title.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: appColors.text.primary,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 11,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                              if (isFullyDownloaded) ...[
                                SizedBox(width: 4),
                                AppIcon(
                                  AppIcons.downloadDone,
                                  color: appColors.status.success,
                                  size: 13,
                                ),
                              ],
                            ],
                          ),
                          SizedBox(height: 2),
                          Text(
                            _subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9,
                              color: appColors.text.tertiary,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onDelete != null)
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: onDelete,
                          child: RotatedBox(
                            quarterTurns: 1,
                            child: AppIcon(
                              AppIcons.moreVert,
                              color: appColors.text.disabled,
                              size: 16,
                            ),
                          ),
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

  Widget _buildGradientPlaceholder(Color accentColor) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accentColor.withValues(alpha: 0.5),
            accentColor.withValues(alpha: 0.15),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              _fallbackIcon,
              color: Colors.white.withValues(alpha: 0.35),
              size: 32,
            ),
            if (!_isLiked) ...[
              SizedBox(height: 6),
              Text(
                _title.toUpperCase(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.3),
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
