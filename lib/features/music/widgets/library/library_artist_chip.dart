import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/pages/details/artist_detail_page.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

class LibraryArtistChip extends StatelessWidget {
  final MediaPlaylist collection;
  final VoidCallback? onDelete;
  final VoidCallback? onPin;
  final bool isPinned;

  const LibraryArtistChip({
    super.key,
    required this.collection,
    this.onDelete,
    this.onPin,
    this.isPinned = false,
  });

  String get _coverArtUrl {
    final savedArt = collection.imgUrl;
    if (savedArt != null && savedArt.isNotEmpty) return savedArt;
    if (collection.mediaItems.isNotEmpty) {
      final firstArt = collection.mediaItems.first.artUri?.toString() ?? '';
      if (firstArt.isNotEmpty && firstArt != 'null') return firstArt;
    }
    return '';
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

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ArtistDetailPage(
          artist: ArtistModel(
            name: collection.playlistName,
            imageUrl: artUrl,
            source: collection.source ?? 'local',
            sourceId: sourceId,
            sourceURL: collection.permaURL ?? '',
            description: collection.description,
            songs: collection.mediaItems,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final artUrl = _coverArtUrl;
    final src = (collection.source ?? 'saavn').trim().toLowerCase();
    final isSaavn = src == 'saavn';
    final appColors = context.appColors;
    final cs = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final sourceColor = isSaavn
        ? const Color(0xFF00C853)
        : const Color(0xFFFF0000);
    final sourceLabel = isSaavn ? 'Jiosaavn' : 'YT Music';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
      onTap: () => _open(context),
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: appColors.surfaces.surface1,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isPinned
                ? cs.primary.withValues(alpha: 0.25)
                : appColors.borders.subtle,
            width: isPinned ? 1.2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.3)
                  : Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            // ── Avatar with source ring ──
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    sourceColor.withValues(alpha: 0.6),
                    sourceColor.withValues(alpha: 0.15),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.all(2),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: appColors.surfaces.surface1,
                ),
                padding: const EdgeInsets.all(2),
                child: ClipOval(
                  child: artUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: formatImgURL(artUrl, ImageQuality.low),
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => AppIcon(
                            AppIcons.person,
                            color: appColors.text.tertiary,
                            size: 20,
                          ),
                        )
                      : AppIcon(
                          AppIcons.person,
                          color: appColors.text.tertiary,
                          size: 20,
                        ),
                ),
              ),
            ),
            SizedBox(width: 10),

            // ── Name + Source ──
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    collection.playlistName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: appColors.text.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  SizedBox(height: 3),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: sourceColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      SizedBox(width: 5),
                      Text(
                        sourceLabel,
                        style: TextStyle(
                          color: appColors.text.tertiary,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ── Separator ──
            Container(
              width: 1,
              height: 32,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: appColors.borders.subtle,
                borderRadius: BorderRadius.circular(0.5),
              ),
            ),

            // ── Action buttons (vertical) ──
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (onPin != null)
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: onPin,
                      child: AppIcon(
                        isPinned ? AppIcons.pin : AppIcons.pin,
                        color: isPinned ? cs.primary : appColors.text.tertiary,
                        size: 16,
                      ),
                    ),
                  ),
                if (onPin != null && onDelete != null)
                  Container(
                    width: 14,
                    height: 1,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: appColors.borders.subtle,
                      borderRadius: BorderRadius.circular(0.5),
                    ),
                  ),
                if (onDelete != null)
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: onDelete,
                      child: AppIcon(
                        AppIcons.delete,
                        color: appColors.text.tertiary,
                        size: 16,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
    );
  }
}
