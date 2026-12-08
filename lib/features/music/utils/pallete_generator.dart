import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';

Future<PaletteGenerator> getPalleteFromImage(String? url) async {
  ImageProvider<Object> placeHolder =
      const AssetImage("assets/images/logo/logo.png");
  try {
    if (url == null || url.isEmpty || url == 'null') {
      return await PaletteGenerator.fromImageProvider(placeHolder);
    }
    return await PaletteGenerator.fromImageProvider(
        CachedNetworkImageProvider(url));
  } catch (e) {
    return await PaletteGenerator.fromImageProvider(placeHolder);
  }
}
