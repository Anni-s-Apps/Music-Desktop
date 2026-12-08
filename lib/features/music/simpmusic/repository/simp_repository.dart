import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/simp_models.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class SimpRepository {
  static const String _apiKey = "AIzaSyAO_FJ2SlqU8Q4Wv6x_T4j6j1h8m3n";
  static const String _baseUrl = "https://music.youtube.com/youtubei/v1/browse";

  static String? _visitorData;
  static bool _visitorLoaded = false;

  static Future<void> _ensureVisitorDataLoaded() async {
    if (_visitorLoaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _visitorData = prefs.getString("simpmusic_visitor_data");
      _visitorLoaded = true;
    } catch (_) {
      _visitorLoaded = true;
    }
  }

  static Future<void> _saveVisitorData(String? visitor) async {
    if (visitor == null || visitor.isEmpty || visitor == _visitorData) return;
    _visitorData = visitor;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString("simpmusic_visitor_data", visitor);
    } catch (_) {}
  }

  static Map<String, String> _getHeaders({bool omitVisitor = false}) {
    final map = <String, String>{
      "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36",
      "Content-Type": "application/json",
      "Origin": "https://music.youtube.com",
      "Referer": "https://music.youtube.com/",
      "X-YouTube-Client-Name": "67",
      "X-YouTube-Client-Version": "1.20240522.01.00",
    };
    if (!omitVisitor && _visitorData != null && _visitorData!.isNotEmpty) {
      map["X-Goog-Visitor-Id"] = _visitorData!;
    }
    return map;
  }

  static Map<String, dynamic> _makeContext({String countryCode = "IN", bool omitVisitor = false}) {
    final client = <String, dynamic>{
      "clientName": "WEB_REMIX",
      "clientVersion": "1.20240522.01.00",
      "hl": "en",
      "gl": countryCode,
    };
    if (!omitVisitor && _visitorData != null && _visitorData!.isNotEmpty) {
      client["visitorData"] = _visitorData;
    }
    return {
      "context": {
        "client": client,
      }
    };
  }

  static String _extractText(dynamic obj) {
    if (obj == null) return '';
    if (obj is String) return obj;
    if (obj is Map) {
      if (obj['runs'] != null && (obj['runs'] as List).isNotEmpty) {
        return (obj['runs'] as List).map((r) => r['text'] ?? '').join();
      }
      if (obj['simpleText'] != null) return obj['simpleText'].toString();
      if (obj['content'] != null) return obj['content'].toString();
    }
    return '';
  }

  static String _cleanImageUrl(String url) {
    if (url.isEmpty) return url;
    if (url.contains('-dcl')) {
      return url.replaceAll(RegExp(r'-dcl[A-Za-z0-9_-]+'), '');
    }
    return url;
  }

  /// Helper to parse section items into SimpHomeItem shelves
  List<SimpHomeItem> _parseSections(Map<String, dynamic> data) {
    final tabs = data["contents"]?["singleColumnBrowseResultsRenderer"]?["tabs"] as List? ??
        data["contents"]?["twoColumnBrowseResultsRenderer"]?["tabs"] as List? ?? [];

    if (tabs.isEmpty) return [];

    final sectionList = tabs[0]["tabRenderer"]?["content"]?["sectionListRenderer"]?["contents"] as List? ?? [];
    final List<SimpHomeItem> homeItems = [];

    for (int i = 0; i < sectionList.length; i++) {
      final Map sec = sectionList[i];
      final shelf = sec["musicCarouselShelfRenderer"] ??
          sec["musicShelfRenderer"] ??
          sec["musicImmersiveCarouselShelfRenderer"] ??
          sec["gridRenderer"] ??
          sec["musicGridRenderer"] ??
          sec["itemSectionRenderer"]?["contents"]?[0] ??
          sec["richSectionRenderer"]?["content"]?["musicCarouselShelfRenderer"] ??
          sec["richSectionRenderer"]?["content"]?["gridRenderer"] ??
          sec["richSectionRenderer"]?["content"]?["richShelfRenderer"];

      if (shelf is Map) {
        final header = shelf["header"]?["musicCarouselShelfBasicHeaderRenderer"] ??
            shelf["header"]?["musicCarouselShelfHeaderRenderer"] ??
            shelf["header"]?["musicShelfHeaderRenderer"] ??
            shelf["header"]?["gridHeaderRenderer"] ??
            shelf["header"]?["richShelfHeaderRenderer"];

        String extractedTitle = _extractText(header?["title"]);
        String title = extractedTitle.isNotEmpty ? extractedTitle : tr.tFeaturedMusic;
        String subtitle = _extractText(header?["strapline"]?["text"]);
        final int? numItemsPerColumn = int.tryParse(shelf["numItemsPerColumn"]?.toString() ?? '');

        final contentsList = shelf["contents"] as List? ??
            shelf["items"] as List? ??
            [];
        final List<SimpContent> items = [];

        for (var item in contentsList) {
          final Map mtr = item["musicTwoRowItemRenderer"] ??
              item["musicResponsiveListItemRenderer"] ??
              item["richItemRenderer"]?["content"]?["lockupViewModel"] ??
              item["lockupViewModel"] ??
              (item is Map ? item : {});

          String itemTitle = _extractText(mtr["title"]);
          if (itemTitle.isEmpty && mtr["metadata"] != null) {
            itemTitle = mtr["metadata"]?["lockupMetadataViewModel"]?["title"]?["content"]?.toString() ?? '';
          }
          if (itemTitle.isEmpty && mtr["flexColumns"] != null) {
            final flexCols = mtr["flexColumns"] as List? ?? [];
            if (flexCols.isNotEmpty) {
              itemTitle = _extractText(flexCols[0]?["musicResponsiveListItemFlexColumnRenderer"]?["text"]);
            }
          }
          if (itemTitle.isEmpty) continue;

          String itemSubtitle = _extractText(mtr["subtitle"]);
          if (itemSubtitle.isEmpty && mtr["flexColumns"] != null) {
            final flexCols = mtr["flexColumns"] as List? ?? [];
            if (flexCols.length > 1) {
              itemSubtitle = _extractText(flexCols[1]?["musicResponsiveListItemFlexColumnRenderer"]?["text"]);
            }
          }

          String videoId = mtr["navigationEndpoint"]?["watchEndpoint"]?["videoId"]?.toString() ?? '';
          String playlistId = mtr["navigationEndpoint"]?["watchEndpoint"]?["playlistId"]?.toString() ??
              mtr["navigationEndpoint"]?["watchPlaylistEndpoint"]?["playlistId"]?.toString() ?? '';
          String browseId = mtr["navigationEndpoint"]?["browseEndpoint"]?["browseId"]?.toString() ?? '';

          if (videoId.isEmpty && browseId.startsWith("MPED")) {
            videoId = browseId.replaceFirst("MPED", "");
            browseId = '';
          }
          if (videoId.isEmpty && playlistId.startsWith("MPED")) {
            videoId = playlistId.replaceFirst("MPED", "");
            playlistId = '';
          }

          List<SimpThumbnail> thumbnails = [];
          final thumbsList = mtr["thumbnailRenderer"]?["musicThumbnailRenderer"]?["thumbnail"]?["thumbnails"] as List? ??
              mtr["thumbnail"]?["musicThumbnailRenderer"]?["thumbnail"]?["thumbnails"] as List? ??
              mtr["thumbnail"]?["thumbnails"] as List? ??
              mtr["thumbnailRenderer"]?["croppedSquareThumbnailRenderer"]?["thumbnail"]?["thumbnails"] as List? ??
              mtr["thumbnail"]?["croppedSquareThumbnailRenderer"]?["thumbnail"]?["thumbnails"] as List? ??
              mtr["thumbnails"] as List? ??
              mtr["contentImage"]?["collectionThumbnailViewModel"]?["primaryThumbnail"]?["thumbnailViewModel"]?["image"]?["sources"] as List? ?? [];

          for (var t in thumbsList) {
            if (t is Map) {
              thumbnails.add(SimpThumbnail.fromJson(Map<String, dynamic>.from(t)));
            }
          }

          if (thumbnails.isEmpty && videoId.isNotEmpty) {
            thumbnails.add(SimpThumbnail(url: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg'));
          }

          items.add(SimpContent(
            title: itemTitle,
            subtitle: itemSubtitle,
            videoId: videoId.isNotEmpty ? videoId : null,
            playlistId: playlistId.isNotEmpty ? playlistId : null,
            browseId: browseId.isNotEmpty ? browseId : null,
            thumbnails: thumbnails,
          ));
        }

        if (items.isNotEmpty) {
          homeItems.add(SimpHomeItem(
            title: title,
            subtitle: subtitle.isNotEmpty ? subtitle : null,
            numItemsPerColumn: numItemsPerColumn,
            contents: items,
          ));
        }
      }
    }

    return homeItems;
  }

  /// 1. Fetch Home Feed (browseId: FEmusic_home)
  Future<List<SimpHomeItem>> getHomeData({String? params, bool isRefresh = false}) async {
    try {
      await _ensureVisitorDataLoaded();
      final Uri uri = Uri.parse("$_baseUrl?key=$_apiKey");
      final bodyMap = _makeContext(omitVisitor: isRefresh);
      bodyMap["browseId"] = "FEmusic_home";
      if (params != null && params.isNotEmpty) {
        bodyMap["params"] = params;
      }

      final response = await http.post(
        uri,
        headers: _getHeaders(omitVisitor: isRefresh),
        body: jsonEncode(bodyMap),
      );

      if (response.statusCode != 200) return [];

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final visitor = data["responseContext"]?["visitorData"]?.toString();
      if (visitor != null && visitor.isNotEmpty) {
        _saveVisitorData(visitor);
      }
      return _parseSections(data);
    } catch (e) {
      debugPrint("[SimpRepository] getHomeData error: $e");
      return [];
    }
  }

  /// 2. Fetch Moods & Moments + Genres Data (browseId: FEmusic_moods_and_genres)
  Future<SimpMoodAndGenres> getMoodAndMomentsData() async {
    try {
      await _ensureVisitorDataLoaded();
      final Uri uri = Uri.parse("$_baseUrl?key=$_apiKey");
      final bodyMap = _makeContext();
      bodyMap["browseId"] = "FEmusic_moods_and_genres";

      final response = await http.post(
        uri,
        headers: _getHeaders(),
        body: jsonEncode(bodyMap),
      );

      if (response.statusCode != 200) return const SimpMoodAndGenres();

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final visitor = data["responseContext"]?["visitorData"]?.toString();
      if (visitor != null && visitor.isNotEmpty) {
        _saveVisitorData(visitor);
      }
      final tabs = data["contents"]?["singleColumnBrowseResultsRenderer"]?["tabs"] as List? ?? [];
      if (tabs.isEmpty) return const SimpMoodAndGenres();

      final sections = tabs[0]["tabRenderer"]?["content"]?["sectionListRenderer"]?["contents"] as List? ?? [];
      final List<SimpMoodItem> moodsMoments = [];
      final List<SimpMoodItem> genres = [];

      for (int i = 0; i < sections.length; i++) {
        final sec = sections[i];
        final grid = sec["gridRenderer"] ?? sec["musicCarouselShelfRenderer"];
        final header = grid is Map ? (grid["header"]?["gridHeaderRenderer"] ?? grid["header"]?["musicCarouselShelfHeaderRenderer"]) : null;
        String headerTitle = _extractText(header?["title"]).toLowerCase();

        final items = (grid is Map) ? (grid["items"] as List? ?? grid["contents"] as List? ?? []) : [];
        final List<SimpMoodItem> parsedItems = [];

        for (var item in items) {
          final btn = item["musicNavigationButtonRenderer"];
          if (btn is Map) {
            final title = _extractText(btn["buttonText"]);
            final clickCmd = btn["clickCommand"]?["browseEndpoint"];
            final params = clickCmd?["params"]?.toString() ?? '';
            final browseId = clickCmd?["browseId"]?.toString();
            if (title.isNotEmpty) {
              parsedItems.add(SimpMoodItem(
                title: title,
                params: params,
                browseId: browseId,
              ));
            }
          }
        }

        if (headerTitle.contains("genre") || i == 1) {
          genres.addAll(parsedItems);
        } else {
          moodsMoments.addAll(parsedItems);
        }
      }

      return SimpMoodAndGenres(moodsMoments: moodsMoments, genres: genres);
    } catch (e) {
      debugPrint("[SimpRepository] getMoodAndMomentsData error: $e");
      return const SimpMoodAndGenres();
    }
  }

  /// Fetch category playlists by mood/genre params & optional browseId
  Future<List<SimpHomeItem>> getMoodCategoryData(String params, {String? browseId}) async {
    try {
      await _ensureVisitorDataLoaded();
      final Uri uri = Uri.parse("$_baseUrl?key=$_apiKey");
      
      final targetBrowseId = (browseId != null && browseId.isNotEmpty)
          ? browseId
          : "FEmusic_moods_and_genres_category";

      // 1. Try with targetBrowseId and params
      final bodyMap1 = _makeContext();
      bodyMap1["browseId"] = targetBrowseId;
      bodyMap1["params"] = params;

      var response = await http.post(
        uri,
        headers: _getHeaders(),
        body: jsonEncode(bodyMap1),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final visitor = data["responseContext"]?["visitorData"]?.toString();
        if (visitor != null && visitor.isNotEmpty) _saveVisitorData(visitor);
        final parsed = _parseSections(data);
        if (parsed.isNotEmpty) return parsed;
      }

      // 2. Try with FEmusic_moods_and_genres_category if targetBrowseId was different
      if (targetBrowseId != "FEmusic_moods_and_genres_category") {
        final bodyMap2 = _makeContext();
        bodyMap2["browseId"] = "FEmusic_moods_and_genres_category";
        bodyMap2["params"] = params;

        response = await http.post(
          uri,
          headers: _getHeaders(),
          body: jsonEncode(bodyMap2),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final visitor = data["responseContext"]?["visitorData"]?.toString();
          if (visitor != null && visitor.isNotEmpty) _saveVisitorData(visitor);
          final parsed = _parseSections(data);
          if (parsed.isNotEmpty) return parsed;
        }
      }

      // 3. Fallback without browseId (params only)
      final bodyMap3 = _makeContext();
      bodyMap3["params"] = params;
      response = await http.post(
        uri,
        headers: _getHeaders(),
        body: jsonEncode(bodyMap3),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final visitor = data["responseContext"]?["visitorData"]?.toString();
        if (visitor != null && visitor.isNotEmpty) _saveVisitorData(visitor);
        return _parseSections(data);
      }

      return [];
    } catch (e) {
      debugPrint("[SimpRepository] getMoodCategoryData error: $e");
      return [];
    }
  }



  /// Legacy helper for raw map categories
  Future<List<Map<String, String>>> getMoodCategories() async {
    final result = await getMoodAndMomentsData();
    return [
      ...result.moodsMoments.map((e) => {'title': e.title, 'params': e.params}),
      ...result.genres.map((e) => {'title': e.title, 'params': e.params}),
    ];
  }


  /// 3. Fetch Top Charts & Top Artists (browseId: FEmusic_charts)
  Future<SimpChart> getCharts({String countryCode = "IN"}) async {
    try {
      await _ensureVisitorDataLoaded();
      final Uri uri = Uri.parse("$_baseUrl?key=$_apiKey");
      final bodyMap = _makeContext(countryCode: countryCode);
      bodyMap["browseId"] = "FEmusic_charts";

      final response = await http.post(
        uri,
        headers: _getHeaders(),
        body: jsonEncode(bodyMap),
      );

      if (response.statusCode != 200) return const SimpChart();

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final visitor = data["responseContext"]?["visitorData"]?.toString();
      if (visitor != null && visitor.isNotEmpty) _saveVisitorData(visitor);

      final tabs = data["contents"]?["singleColumnBrowseResultsRenderer"]?["tabs"] as List? ?? [];
      if (tabs.isEmpty) return const SimpChart();

      final sections = tabs[0]["tabRenderer"]?["content"]?["sectionListRenderer"]?["contents"] as List? ?? [];
      final List<SimpItemArtist> topArtists = [];
      final List<SimpItemVideo> topVideos = [];

      for (var sec in sections) {
        final shelf = sec["musicCarouselShelfRenderer"] ?? sec["musicShelfRenderer"] ?? sec["gridRenderer"] ?? sec["musicGridRenderer"];
        if (shelf is Map) {
          final header = shelf["header"]?["musicCarouselShelfHeaderRenderer"] ??
              shelf["header"]?["musicCarouselShelfBasicHeaderRenderer"] ??
              shelf["header"]?["musicShelfHeaderRenderer"] ??
              shelf["header"]?["gridHeaderRenderer"];
          final headerTitle = _extractText(header?["title"]);
          final isArtistShelf = headerTitle.toLowerCase().contains("artist");

          final contentsList = shelf["contents"] as List? ?? shelf["items"] as List? ?? [];
          for (int idx = 0; idx < contentsList.length; idx++) {
            final item = contentsList[idx];
            final mtr = item["musicTwoRowItemRenderer"];
            final mrli = item["musicResponsiveListItemRenderer"];

            if (mtr is Map && !isArtistShelf) {
              final title = _extractText(mtr["title"]);
              final subtitle = _extractText(mtr["subtitle"]);
              final thumbs = mtr["thumbnailRenderer"]?["musicThumbnailRenderer"]?["thumbnail"]?["thumbnails"] as List? ??
                  mtr["thumbnail"]?["musicThumbnailRenderer"]?["thumbnail"]?["thumbnails"] as List? ??
                  mtr["thumbnail"]?["thumbnails"] as List? ?? [];
              String imgUrl = _cleanImageUrl(thumbs.isNotEmpty ? thumbs.last["url"]?.toString() ?? '' : '');
              final videoId = mtr["navigationEndpoint"]?["watchEndpoint"]?["videoId"]?.toString() ??
                  mtr["navigationEndpoint"]?["watchPlaylistEndpoint"]?["playlistId"]?.toString() ?? '';

              if (imgUrl.isEmpty && videoId.isNotEmpty) {
                imgUrl = 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';
              }

              if (title.isNotEmpty) {
                topVideos.add(SimpItemVideo(
                  rank: '${topVideos.length + 1}',
                  title: title,
                  artist: subtitle,
                  views: subtitle,
                  thumbnail: imgUrl,
                  videoId: videoId,
                ));
              }
            } else if (mrli is Map || isArtistShelf) {
              final target = mrli ?? mtr;
              if (target is Map) {
                final flexCols = target["flexColumns"] as List? ?? [];
                String title = _extractText(target["title"]);
                String subtitle = _extractText(target["subtitle"]);

                if (flexCols.isNotEmpty) {
                  final col0 = flexCols[0]?["musicResponsiveListItemFlexColumnRenderer"]?["text"];
                  if (col0 != null) title = _extractText(col0);
                  if (flexCols.length > 1) {
                    final col1 = flexCols[1]?["musicResponsiveListItemFlexColumnRenderer"]?["text"];
                    final String col1Str = _extractText(col1);
                    if (col1Str.isNotEmpty) subtitle = col1Str;
                  }
                }

                final customIndex = target["customIndexColumn"]?["musicCustomIndexColumnRenderer"]?["text"];
                final rankText = customIndex != null ? _extractText(customIndex) : '${topArtists.length + 1}';

                final thumbs = target["thumbnail"]?["musicThumbnailRenderer"]?["thumbnail"]?["thumbnails"] as List? ??
                    target["thumbnailRenderer"]?["musicThumbnailRenderer"]?["thumbnail"]?["thumbnails"] as List? ?? [];
                final imgUrl = _cleanImageUrl(thumbs.isNotEmpty ? thumbs.last["url"]?.toString() ?? '' : '');
                final browseId = target["navigationEndpoint"]?["browseEndpoint"]?["browseId"]?.toString() ?? '';

                if (title.isNotEmpty) {
                  topArtists.add(SimpItemArtist(
                    rank: rankText,
                    title: title,
                    subscribers: subtitle.isNotEmpty ? subtitle : tr.tTopArtist,
                    thumbnail: imgUrl,
                    browseId: browseId,
                  ));
                }
              }
            }
          }
        }
      }

      return SimpChart(topVideos: topVideos, topArtists: topArtists);
    } catch (e) {
      debugPrint("[SimpRepository] getCharts error: $e");
      return const SimpChart();
    }
  }

  /// 4. Fetch New Releases (browseId: FEmusic_new_releases)
  Future<List<SimpHomeItem>> getNewReleases() async {
    try {
      await _ensureVisitorDataLoaded();
      final Uri uri = Uri.parse("$_baseUrl?key=$_apiKey");
      final bodyMap = _makeContext();
      bodyMap["browseId"] = "FEmusic_new_releases";

      final response = await http.post(
        uri,
        headers: _getHeaders(),
        body: jsonEncode(bodyMap),
      );

      if (response.statusCode != 200) return [];

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final visitor = data["responseContext"]?["visitorData"]?.toString();
      if (visitor != null && visitor.isNotEmpty) _saveVisitorData(visitor);
      return _parseSections(data);
    } catch (e) {
      debugPrint("[SimpRepository] getNewReleases error: $e");
      return [];
    }
  }
}


