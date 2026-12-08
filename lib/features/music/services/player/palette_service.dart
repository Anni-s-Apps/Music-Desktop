import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:palette_generator/palette_generator.dart';

class ArtworkPaletteService {
  static final Map<String, Color> _paletteCache = {};

  /// Synchronous cache lookup (null when not computed yet) so cheap widgets can
  /// paint a card colour without a FutureBuilder.
  static Color? peek(String imageUrl, {bool isDark = true}) {
    if (imageUrl.isEmpty) return isDark ? Colors.black : Colors.white;
    return _paletteCache['${imageUrl}_${isDark ? "dark" : "light"}'];
  }

  static Future<Color> getColorFromArtwork(String imageUrl, {bool isDark = true}) async {
    if (imageUrl.isEmpty) return isDark ? Colors.black : Colors.white;
    final cacheKey = '${imageUrl}_${isDark ? "dark" : "light"}';
    if (_paletteCache.containsKey(cacheKey)) {
      return _paletteCache[cacheKey]!;
    }

    try {
      final imageProvider = CachedNetworkImageProvider(imageUrl);
      final palette = await PaletteGenerator.fromImageProvider(
        imageProvider,
        maximumColorCount: 16,
      );

      final rawColor = isDark
          ? (palette.darkVibrantColor?.color ??
              palette.darkMutedColor?.color ??
              palette.vibrantColor?.color ??
              palette.mutedColor?.color ??
              palette.lightVibrantColor?.color ??
              palette.lightMutedColor?.color ??
              Colors.black)
          : (palette.lightVibrantColor?.color ??
              palette.lightMutedColor?.color ??
              palette.vibrantColor?.color ??
              palette.mutedColor?.color ??
              palette.darkVibrantColor?.color ??
              palette.darkMutedColor?.color ??
              Colors.white);

      final color = _sanitizeForTheme(rawColor, isDark);

      _paletteCache[cacheKey] = color;
      return color;
    } catch (_) {
      return isDark ? Colors.black : Colors.white;
    }
  }

  /// Ensures theme color suitability:
  /// - In Dark Theme: Keeps background dark/rich (lightness capped at 0.28).
  ///   Prevents blinding white/bright backgrounds.
  /// - In Light Theme: Keeps background light/soft (lightness floored at 0.75).
  ///   Prevents dark mud backgrounds.
  static Color _sanitizeForTheme(Color color, bool isDark) {
    final HSLColor hsl = HSLColor.fromColor(color);
    if (isDark) {
      if (hsl.lightness > 0.30) {
        return hsl.withLightness(hsl.lightness.clamp(0.08, 0.28)).toColor();
      }
      return color;
    } else {
      if (hsl.lightness < 0.72) {
        return hsl.withLightness(hsl.lightness.clamp(0.75, 0.92)).toColor();
      }
      return color;
    }
  }
}
