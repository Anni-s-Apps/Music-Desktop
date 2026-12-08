import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'dart:io';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
class MusicAlbumArt extends StatelessWidget {
  final String artUriStr;
  final double? width;
  final double? height;
  final BoxFit fit;
  final ImageQuality quality;

  /// Decode width in physical pixels (null = decode at full source size).
  /// Small thumbnails (mini player, list tiles) should always pass this so a
  /// 1280x720 YouTube thumbnail is not decoded to 3.5 MB for a 36 px circle.
  final int? cacheWidth;

  const MusicAlbumArt({
    super.key,
    required this.artUriStr,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.quality = ImageQuality.high,
    this.cacheWidth,
  });

  Widget _buildFallback(BuildContext context, List<String> urls, int index, Widget fallback) {
    if (index >= urls.length) {
      return fallback;
    }
    final theme = Theme.of(context);
    return CachedNetworkImage(
      imageUrl: urls[index],
        width: width,
        height: height,
        fit: fit,
        memCacheWidth: cacheWidth,
        placeholder: (context, url) =>
            Container(color: theme.appColors.surfaceContainerHighest),
        errorWidget: (context, url, error) =>
            _buildFallback(context, urls, index + 1, fallback),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fallback = Container(
      width: width,
      height: height,
      color: theme.appColors.surfaceContainerHighest,
      child: AppIcon(
        AppIcons.musicNote,
        size: width != null ? width! * 0.5 : 30,
        color: theme.appColors.onSurfaceVariant,
      ),
    );

    if (artUriStr.isEmpty || artUriStr == 'null') {
      return fallback;
    }
    if (artUriStr.startsWith('data:')) {
      try {
        return Image.memory(
          Uri.parse(artUriStr).data!.contentAsBytes(),
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (context, error, stackTrace) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    }

    final isLocalFile = artUriStr.startsWith('/') ||
        artUriStr.startsWith('file://') ||
        artUriStr.contains('app_flutter') ||
        !artUriStr.startsWith('http');

    if (isLocalFile) {
      try {
        final path = artUriStr.startsWith('file://')
            ? Uri.parse(artUriStr).toFilePath()
            : artUriStr;
        final file = File(path);
        if (file.existsSync()) {
          return Image.file(
            file,
            width: width,
            height: height,
            fit: fit,
            cacheWidth: cacheWidth,
            errorBuilder: (context, error, stackTrace) => fallback,
          );
        }
      } catch (_) {}
      return fallback;
    }

    // Check if it's a YouTube video thumbnail with /vi/ or /vi_webp/ pattern
    if (artUriStr.contains('/vi/') || artUriStr.contains('/vi_webp/')) {
      final regExp = RegExp(r'/vi(?:_webp)?/([^/]+)/');
      final match = regExp.firstMatch(artUriStr);
      if (match != null) {
        final videoId = match.group(1);
        final fallbacks = [
          'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
          'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
          'https://i.ytimg.com/vi/$videoId/maxresdefault.jpg',
          'https://i.ytimg.com/vi/$videoId/sddefault.jpg',
          'https://i.ytimg.com/vi/$videoId/default.jpg',
        ];
        return _buildFallback(context, fallbacks, 0, fallback);
      }
    }

    return _buildFallback(context, [
      formatImgURL(artUriStr, quality),
      artUriStr,
    ], 0, fallback);
  }
}
