import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:http/http.dart' as http;

Widget loadImage(dynamic coverImageUrl) {
  return Builder(
    builder: (context) => Image.network(
      coverImageUrl?.toString() ?? '',
      fit: BoxFit.cover,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Center(child: CircularProgressIndicator(color: context.appColors.primaryAccent));
      },
      errorBuilder: (context, error, stackTrace) {
        return Container(
          color: context.appColors.cardBgColor,
          child: AppIcon(AppIcons.musicNote),
        );
      },
    ),
  );
}

Widget loadImageCached(dynamic coverImageURL, {BoxFit fit = BoxFit.cover}) {
  final urlStr = coverImageURL?.toString() ?? '';
  if (urlStr.isEmpty || urlStr == 'null') {
    return Builder(
      builder: (context) => Container(
        color: context.appColors.cardBgColor,
        child: AppIcon(AppIcons.musicNote),
      ),
    );
  }
  return CachedNetworkImage(
    imageUrl: urlStr,
    memCacheWidth: 500,
    placeholder: (context, url) =>
        Container(color: context.appColors.cardBgColor),
    errorWidget: (context, url, error) => Container(
      color: context.appColors.cardBgColor,
      child: AppIcon(AppIcons.musicNote),
    ),
    fadeInDuration: const Duration(milliseconds: 700),
    fit: fit,
  );
}

class LoadImageCached extends StatelessWidget {
  final String imageUrl;
  final String? fallbackUrl;
  final BoxFit fit;

  const LoadImageCached({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.fallbackUrl,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: context.appColors.cardBgColor,
      child: AppIcon(AppIcons.musicNote),
    );

    if (imageUrl.isEmpty || imageUrl == 'null') {
      return fallback;
    }
    return CachedNetworkImage(
      imageUrl: imageUrl,
      placeholder: (context, url) =>
          Container(color: context.appColors.cardBgColor),
      errorWidget: (context, url, error) => fallbackUrl == null
          ? fallback
          : CachedNetworkImage(
              imageUrl: fallbackUrl!,
              memCacheWidth: 500,
              placeholder: (context, url) =>
                  Container(color: context.appColors.cardBgColor),
              errorWidget: (context, url, error) => fallback,
              fadeInDuration: const Duration(milliseconds: 300),
              fit: fit,
            ),
      fadeInDuration: const Duration(milliseconds: 300),
      fit: fit,
    );
  }
}

Future<ImageProvider> getImageProvider(String imageUrl) async {
  if (imageUrl != "") {
    try {
      final response = await http.head(Uri.parse(imageUrl));
      if (response.statusCode == 200) {
        return CachedNetworkImageProvider(imageUrl);
      }
    } catch (_) {}
  }
  return const NetworkImage('https://placeholder.com/invalid'); // dummy fallback
}
