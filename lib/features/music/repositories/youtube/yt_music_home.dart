import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart';
import './ytmusic_format.dart';

String decodeEscapeSequences(String encodedString) {
  return encodedString.replaceAllMapped(RegExp(r'\\x([0-9a-fA-F]{2})'),
      (match) => String.fromCharCode(int.parse(match.group(1)!, radix: 16)));
}

Future<Map<String, List>> getMusicHome({String countryCode = "IN"}) async {
  final Uri link =
      Uri.https('www.youtube.com', '/music', {'hl': 'en', 'gl': countryCode});
  try {
    final Response response = await get(link);
    debugPrint(
        "[YTM] HTTP status: ${response.statusCode}, body length: ${response.body.length}");
    if (response.statusCode != 200) {
      return {};
    }
    final match =
        RegExp(r'ytInitialData = (\{[\s\S]*?\});\s*</script>', dotAll: true)
            .firstMatch(response.body);
    if (match == null) {
      debugPrint("[YTM] ERROR: ytInitialData regex did NOT match!");
      return {};
    }
    final String searchResults = match[1]!;
    final Map data = json.decode(searchResults) as Map;
    debugPrint("[YTM] Parsed data top keys: ${data.keys.toList()}");

    final contents = data['contents'];
    if (contents == null) {
      debugPrint("[YTM] ERROR: data['contents'] is null!");
      return {};
    }

    final twoCol = contents['twoColumnBrowseResultsRenderer'];
    if (twoCol == null) {
      debugPrint(
          "[YTM] ERROR: twoColumnBrowseResultsRenderer is null. Keys: ${contents.keys.toList()}");
      return {};
    }

    final List result = twoCol['tabs'][0]['tabRenderer']['content']
        ['richGridRenderer']['contents'] as List;
    debugPrint("[YTM] richGridRenderer contents: ${result.length} items");

    List finalHeadResult = [];
    try {
      final header = data['header'];
      final carousel = header?['carouselHeaderRenderer'];
      if (carousel != null) {
        final headResult = carousel['contents']?[0]?['carouselItemRenderer']
            ?['carouselItems'] as List?;
        if (headResult != null) {
          finalHeadResult = formatHeadItems(headResult);
        }
      }
      debugPrint("[YTM] Head items: ${finalHeadResult.length}");
    } catch (e) {
      debugPrint("[YTM] Header parsing skipped (structure changed): $e");
    }

    final List shelfRenderer = [];
    for (var element in result) {
      try {
        var shelf = element['richSectionRenderer']?['content']?['richShelfRenderer'];
        shelf ??= element['richSectionRenderer']?['content']?['musicCarouselShelfRenderer'];
        shelf ??= element['musicCarouselShelfRenderer'];
        shelf ??= element['musicImmersiveCarouselShelfRenderer'];
        shelf ??= element['musicShelfRenderer'];
        shelf ??= element['sectionListRenderer'];

        if (shelf != null) {
          shelfRenderer.add(shelf);
        }
      } catch (_) {}
    }
    debugPrint("[YTM] Total shelf sections found: ${shelfRenderer.length}");

    final List finalResult = [];
    for (Map element in shelfRenderer) {
      try {
        String title = "Unknown";
        if (element['title'] != null) {
          if (element['title']['runs'] != null &&
              (element['title']['runs'] as List).isNotEmpty) {
            title = element['title']['runs'][0]['text'].trim();
          } else if (element['title']['simpleText'] != null) {
            title = element['title']['simpleText'].trim();
          }
        }

        List playlistItems =
            await formatHomeSections(element['contents'] ?? []);

        if (playlistItems.isNotEmpty) {
          finalResult.add({
            'title': title,
            'items': playlistItems,
          });
          debugPrint("[YTM] Section '$title': ${playlistItems.length} items");
        } else {
          debugPrint("[YTM] Section '$title': EMPTY (0 items parsed)");
        }
      } catch (e) {
        debugPrint("[YTM] Error in shelf: $e");
      }
    }

    finalResult.removeWhere((element) => element == null);
    debugPrint(
        "[YTM] Final: ${finalResult.length} sections, ${finalHeadResult.length} head items");
    return {'body': finalResult, 'head': finalHeadResult};
  } catch (e, st) {
    debugPrint('[YTM] ERROR in getMusicHome: $e');
    debugPrint('[YTM] Stack: $st');
    return {};
  }
}
