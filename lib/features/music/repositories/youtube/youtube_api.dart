import 'dart:convert';
import 'dart:developer';
import 'package:flutter/foundation.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:html_unescape/html_unescape_small.dart';
import 'package:http/http.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class YouTubeServices {
  static final YouTubeServices _instance = YouTubeServices._internal();
  late String appDocPath;
  late String appSuppPath;
  VideoSearchList? _activeVideoSearchList;
  SearchList? _activePlaylistSearchList;

  YouTubeServices._internal();

  YouTubeServices get instance => _instance;

  factory YouTubeServices({String? appDocPath, String? appSuppPath}) {
    if (appDocPath != null) {
      _instance.appDocPath = appDocPath;
    }
    if (appSuppPath != null) {
      _instance.appSuppPath = appSuppPath;
    }
    if (appDocPath != null && appSuppPath != null) {
      {
        MusicDBService(
          appDocPath: appDocPath,
          appSuppPath: appSuppPath,
        );
      }
    }
    return _instance;
  }

  static const String searchAuthority = 'www.youtube.com';
  static const Map paths = {
    'search': '/results',
    'channel': '/channel',
    'music': '/music',
    'playlist': '/playlist'
  };
  static const Map<String, String> headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; rv:96.0) Gecko/20100101 Firefox/96.0'
  };
  final YoutubeExplode yt = YoutubeExplode();

  Future<List<Video>> getPlaylistSongs(String id) async {
    try {
      final List<Video> results = await yt.playlists.getVideos(id).toList()
          .timeout(const Duration(seconds: 10));
      return results;
    } catch (e) {
      log('Error while getting playlist videos: $e', name: "YoutubeAPI");
      return [];
    }
  }

  Future<Video?> getVideoFromId(String id) async {
    try {
      final Video result = await yt.videos.get(id)
          .timeout(const Duration(seconds: 10));
      return result;
    } catch (e) {
      log('Error while getting video from id ${e.toString()}',
          name: "YoutubeAPI");
      return null;
    }
  }

  Future<Map?> formatVideoFromId({
    required String id,
    Map? data,
    bool? getUrl,
  }) async {
    final Video? vid = await getVideoFromId(id);
    if (vid == null) {
      return null;
    }
    final Map? response = await formatVideo(
      video: vid,
      quality: await MusicDBService.getSettingStr(
            'ytQuality',
            defaultValue: 'Low',
          ) ??
          'Low',
      data: data,
      getUrl: getUrl ?? true,
    );
    return response;
  }

  Future<Map?> refreshLink(String id, {String quality = 'Low'}) async {
    try {
      final StreamManifest manifest =
          await yt.videos.streamsClient.getManifest(id)
              .timeout(const Duration(seconds: 10));
      final List<AudioOnlyStreamInfo> sortedStreamInfo =
          manifest.audioOnly.sortByBitrate();

      Map<String, dynamic> data = {
        'id': id,
        'qurls': [
          true,
          sortedStreamInfo.first.url.toString(),
          sortedStreamInfo.last.url.toString(),
        ],
      };

      return data;
    } catch (e) {
      log('Error in refreshLink: $e', name: "YoutubeAPI");
    }
    return {
      'id': id,
      'qurls': [false, '', ''],
    };
  }

  Future<Playlist> getPlaylistDetails(String id) async {
    final Playlist metadata = await yt.playlists.get(id);
    return metadata;
  }

  Future<Map<String, List>> getMusicHome() async {
    final Uri link = Uri.https(
      searchAuthority,
      paths['music'].toString(),
    );
    try {
      final Response response = await get(link);
      if (response.statusCode != 200) {
        return {};
      }
      final String searchResults =
          RegExp(r'(\"contents\":{.*?}),\"metadata\"', dotAll: true)
              .firstMatch(response.body)![1]!;
      final Map data = json.decode('{$searchResults}') as Map;

      final List result = data['contents']['twoColumnBrowseResultsRenderer']
              ['tabs'][0]['tabRenderer']['content']['sectionListRenderer']
          ['contents'] as List;

      final List headResult = data['header']['carouselHeaderRenderer']
          ['contents'][0]['carouselItemRenderer']['carouselItems'] as List;

      final List shelfRenderer = result.map((element) {
        return element['itemSectionRenderer']['contents'][0]['shelfRenderer'];
      }).toList();

      final List finalResult = shelfRenderer.map((element) {
        final playlistItems = element['title']['runs'][0]['text'].trim() ==
                    'Charts' ||
                element['title']['runs'][0]['text'].trim() == 'Classements'
            ? formatChartItems(
                element['content']['horizontalListRenderer']['items'] as List,
              )
            : element['title']['runs'][0]['text']
                        .toString()
                        .contains('Music Videos') ||
                    element['title']['runs'][0]['text']
                        .toString()
                        .contains('Nouveaux clips') ||
                    element['title']['runs'][0]['text']
                        .toString()
                        .contains('En Musique Avec Moi') ||
                    element['title']['runs'][0]['text']
                        .toString()
                        .contains('Performances Uniques')
                ? formatVideoItems(
                    element['content']['horizontalListRenderer']['items']
                        as List,
                  )
                : formatItems(
                    element['content']['horizontalListRenderer']['items']
                        as List,
                  );
        if (playlistItems.isNotEmpty) {
          return {
            'title': element['title']['runs'][0]['text'],
            'playlists': playlistItems,
          };
        } else {
          log("got null in getMusicHome for '${element['title']['runs'][0]['text']}'",
              name: "YoutubeAPI");
          return null;
        }
      }).toList();

      final List finalHeadResult = formatHeadItems(headResult);
      finalResult.removeWhere((element) => element == null);

      return {'body': finalResult, 'head': finalHeadResult};
    } catch (e) {
      log('Error in getMusicHome: $e', name: "YoutubeAPI");
      return {};
    }
  }

  Future<List> getSearchSuggestions({required String query}) async {
    const baseUrl =
        'https://suggestqueries.google.com/complete/search?client=firefox&ds=yt&q=';
    final Uri link = Uri.parse(baseUrl + query);
    try {
      final Response response = await get(link, headers: headers);
      if (response.statusCode != 200) {
        return [];
      }
      final unescape = HtmlUnescape();
      final List res = (jsonDecode(response.body) as List)[1] as List;
      return res.map((e) => unescape.convert(e.toString())).toList();
    } catch (e) {
      log('Error in getSearchSuggestions: $e', name: "YoutubeAPI");
      return [];
    }
  }

  List formatVideoItems(List itemsList) {
    try {
      final List result = itemsList.map((e) {
        return {
          'title': e['gridVideoRenderer']['title']['simpleText'],
          'type': 'video',
          'description': e['gridVideoRenderer']['shortBylineText']['runs'][0]
              ['text'],
          'count': e['gridVideoRenderer']['shortViewCountText']['simpleText'],
          'videoId': e['gridVideoRenderer']['videoId'],
          'firstItemId': e['gridVideoRenderer']['videoId'],
          'image':
              e['gridVideoRenderer']['thumbnail']['thumbnails'].last['url'],
          'imageMin': e['gridVideoRenderer']['thumbnail']['thumbnails'][0]
              ['url'],
          'imageMedium': e['gridVideoRenderer']['thumbnail']['thumbnails'][1]
              ['url'],
          'imageStandard': e['gridVideoRenderer']['thumbnail']['thumbnails'][2]
              ['url'],
          'imageMax':
              e['gridVideoRenderer']['thumbnail']['thumbnails'].last['url'],
        };
      }).toList();

      return result;
    } catch (e) {
      log('Error in formatVideoItems: $e', name: "YoutubeAPI");
      return List.empty();
    }
  }

  List formatChartItems(List itemsList) {
    try {
      final List result = itemsList.map((e) {
        return {
          'title': e['gridPlaylistRenderer']['title']['runs'][0]['text'],
          'type': 'chart',
          'description': e['gridPlaylistRenderer']['shortBylineText']['runs'][0]
              ['text'],
          'count': e['gridPlaylistRenderer']['videoCountText']['runs'][0]
              ['text'],
          'playlistId': e['gridPlaylistRenderer']['navigationEndpoint']
              ['watchEndpoint']['playlistId'],
          'firstItemId': e['gridPlaylistRenderer']['navigationEndpoint']
              ['watchEndpoint']['videoId'],
          'image': e['gridPlaylistRenderer']['thumbnail']['thumbnails'][0]
              ['url'],
          'imageMedium': e['gridPlaylistRenderer']['thumbnail']['thumbnails'][0]
              ['url'],
          'imageStandard': e['gridPlaylistRenderer']['thumbnail']['thumbnails']
              [0]['url'],
          'imageMax': e['gridPlaylistRenderer']['thumbnail']['thumbnails'][0]
              ['url'],
        };
      }).toList();

      return result;
    } catch (e) {
      log('Error in formatChartItems: $e', name: "YoutubeAPI");
      return List.empty();
    }
  }

  List formatItems(List itemsList) {
    try {
      final List result = itemsList.map((e) {
        return {
          'title': e['compactStationRenderer']['title']['simpleText'],
          'type': 'playlist',
          'description': e['compactStationRenderer']['description']
              ['simpleText'],
          'count': e['compactStationRenderer']['videoCountText']['runs'][0]
              ['text'],
          'playlistId': e['compactStationRenderer']['navigationEndpoint']
              ['watchEndpoint']['playlistId'],
          'firstItemId': e['compactStationRenderer']['navigationEndpoint']
              ['watchEndpoint']['videoId'],
          'image': e['compactStationRenderer']['thumbnail']['thumbnails'][0]
              ['url'],
          'imageMedium': e['compactStationRenderer']['thumbnail']['thumbnails']
              [0]['url'],
          'imageStandard': e['compactStationRenderer']['thumbnail']
              ['thumbnails'][1]['url'],
          'imageMax': e['compactStationRenderer']['thumbnail']['thumbnails'][2]
              ['url'],
        };
      }).toList();

      return result;
    } catch (e) {
      log('Error in formatItems: $e', name: "YoutubeAPI");
      return List.empty();
    }
  }

  List formatHeadItems(List itemsList) {
    try {
      final List result = itemsList.map((e) {
        return {
          'title': e['defaultPromoPanelRenderer']['title']['runs'][0]['text'],
          'type': 'video',
          'description':
              (e['defaultPromoPanelRenderer']['description']['runs'] as List)
                  .map((e) => e['text'])
                  .toList()
                  .join(),
          'videoId': e['defaultPromoPanelRenderer']['navigationEndpoint']
              ['watchEndpoint']['videoId'],
          'firstItemId': e['defaultPromoPanelRenderer']['navigationEndpoint']
              ['watchEndpoint']['videoId'],
          'image': e['defaultPromoPanelRenderer']
                          ['largeFormFactorBackgroundThumbnail']
                      ['thumbnailLandscapePortraitRenderer']['landscape']
                  ['thumbnails']
              .last['url'],
          'imageMedium': e['defaultPromoPanelRenderer']
                      ['largeFormFactorBackgroundThumbnail']
                  ['thumbnailLandscapePortraitRenderer']['landscape']
              ['thumbnails'][1]['url'],
          'imageStandard': e['defaultPromoPanelRenderer']
                      ['largeFormFactorBackgroundThumbnail']
                  ['thumbnailLandscapePortraitRenderer']['landscape']
              ['thumbnails'][2]['url'],
          'imageMax': e['defaultPromoPanelRenderer']
                          ['largeFormFactorBackgroundThumbnail']
                      ['thumbnailLandscapePortraitRenderer']['landscape']
                  ['thumbnails']
              .last['url'],
        };
      }).toList();

      return result;
    } catch (e) {
      log('Error in formatHeadItems: $e', name: "YoutubeAPI");
      return List.empty();
    }
  }

  Future<Map?> formatVideo({
    required Video video,
    required String quality,
    Map? data,
    bool getUrl = true,
    bool checkCache = true,
  }) async {
    if (video.duration?.inSeconds == null) return null;
    List<String> urls = [];
    String finalUrl = '';
    String expireAt = '0';
    if (getUrl) {
      if (checkCache) {
        final ytCache = await MusicDBService.getYtLinkCache(video.id.value);
        if (ytCache != null) {
          if ((DateTime.now().millisecondsSinceEpoch ~/ 1000) + 350 >
              ytCache.expireAt) {
            urls = await getUri(video);
          } else {
            log('cache found for ${video.id.value}', name: "YoutubeAPI");
            urls = [
              quality == 'High'
                  ? ytCache.highQURL
                  : (ytCache.lowQURL ?? ytCache.highQURL)
            ];
          }
        } else {
          urls = await getUri(video);
        }
      } else {
        urls = await getUri(video);
        return {
          'id': video.id.value,
          'perma_url': video.url,
          'url': ((quality == 'High') ? urls.last : urls.first),
        };
      }

      finalUrl = ((quality == 'High') ? urls.last : urls.first);
      expireAt = RegExp('expire=(.*?)&').firstMatch(finalUrl)!.group(1) ??
          (DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600 * 5.5)
              .toString();

      try {
        MusicDBService.putYtLinkCache(
          video.id.value,
          urls.first,
          urls.last,
          int.parse(expireAt),
        );
      } catch (e) {
        log('DB Error in formatVideo,\nError:', error: e, name: "YoutubeAPI");
      }
    }
    return {
      'id': video.id.value,
      'album': (data?['album'] ?? '') != ''
          ? data!['album']
          : video.author.replaceAll('- Topic', '').trim(),
      'duration': video.duration?.inSeconds.toString(),
      'title':
          (data?['title'] ?? '') != '' ? data!['title'] : video.title.trim(),
      'artist': (data?['artist'] ?? '') != ''
          ? data!['artist']
          : video.author.replaceAll('- Topic', '').trim(),
      'image': video.thumbnails.maxResUrl,
      'secondImage': video.thumbnails.highResUrl,
      'language': 'YouTube',
      'genre': 'YouTube',
      'expire_at': expireAt,
      'url': finalUrl,
      'lowUrl': urls.isNotEmpty ? urls.first : '',
      'highUrl': urls.isNotEmpty ? urls.last : '',
      'year': video.uploadDate?.year.toString(),
      '320kbps': 'false',
      'has_lyrics': 'false',
      'release_date': video.publishDate.toString(),
      'album_id': video.channelId.value,
      'subtitle':
          (data?['subtitle'] ?? '') != '' ? data!['subtitle'] : video.author,
      'perma_url': video.url,
    };
  }

  Future<List<Map>> fetchSearchResults(String query,
      {bool playlist = false}) async {
    if (playlist) {
      final SearchList searchResults =
          await yt.search.searchContent(query, filter: TypeFilters.playlist);
      _activePlaylistSearchList = searchResults;
      List<Map> finRes = List.empty(growable: true);
      for (var plt in searchResults) {
        if (plt is SearchPlaylist) {
          finRes.add({
            'title': plt.title,
            'image': plt.thumbnails.isNotEmpty ? plt.thumbnails.first.url.toString() : '',
            'id': plt.id.toString(),
            'subtitle': '${plt.videoCount} Videos',
          });
        }
      }
      return [
        {
          'title': 'Playlists',
          'items': finRes,
        }
      ];
    } else {
      final VideoSearchList searchResults = await yt.search.search(query);
      _activeVideoSearchList = searchResults;
      final List<Map> videoResult = [];
      for (final Video vid in searchResults) {
        final res =
            await formatVideo(video: vid, quality: 'High', getUrl: false);
        if (res != null) videoResult.add(res);
      }
      return [
        {
          'title': 'Videos',
          'items': videoResult,
        }
      ];
    }
  }

  Future<List<Map>> fetchNextVideoSearchResults() async {
    if (_activeVideoSearchList == null) return [];
    try {
      final VideoSearchList? nextBatch = await _activeVideoSearchList!.nextPage();
      _activeVideoSearchList = nextBatch;
      if (nextBatch == null || nextBatch.isEmpty) return [];
      final List<Map> videoResult = [];
      for (final Video vid in nextBatch) {
        final res =
            await formatVideo(video: vid, quality: 'High', getUrl: false);
        if (res != null) videoResult.add(res);
      }
      return videoResult;
    } catch (e) {
      log('Error in fetchNextVideoSearchResults: $e');
      return [];
    }
  }

  Future<List<Map>> fetchNextPlaylistSearchResults() async {
    if (_activePlaylistSearchList == null) return [];
    try {
      final SearchList? nextBatch = await _activePlaylistSearchList!.nextPage();
      _activePlaylistSearchList = nextBatch;
      if (nextBatch == null || nextBatch.isEmpty) return [];
      final List<Map> finRes = [];
      for (var plt in nextBatch) {
        if (plt is SearchPlaylist) {
          finRes.add({
            'title': plt.title,
            'image': plt.thumbnails.isNotEmpty ? plt.thumbnails.first.url.toString() : '',
            'id': plt.id.toString(),
            'subtitle': '${plt.videoCount} Videos',
          });
        }
      }
      return finRes;
    } catch (e) {
      log('Error in fetchNextPlaylistSearchResults: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> searchChannels(String query) async {
    try {
      final url = Uri.parse(
          'https://www.youtube.com/results?search_query=${Uri.encodeComponent(query)}&sp=EgIQAg%253D%253D');
      final res = await get(url, headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Accept-Language': 'en-US,en;q=0.9',
      }).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        const startMarker = 'var ytInitialData = ';
        final startIdx = res.body.indexOf(startMarker);
        if (startIdx != -1) {
          final jsonStart = startIdx + startMarker.length;
          final endIdx = res.body.indexOf(';</script>', jsonStart);
          if (endIdx != -1) {
            final rawJson = res.body.substring(jsonStart, endIdx);
            final data = json.decode(rawJson);
            final List<Map<String, dynamic>> channelResults = [];

            void findChannelRenderers(dynamic obj) {
              if (channelResults.length >= 15) return;
              if (obj is Map) {
                if (obj.containsKey('channelRenderer')) {
                  final cr = obj['channelRenderer'];
                  final title = cr['title']?['simpleText'] ??
                      (cr['title']?['runs'] is List && (cr['title']['runs'] as List).isNotEmpty
                          ? cr['title']['runs'][0]['text']
                          : null);
                  final channelId = cr['channelId'] as String?;
                  if (title != null && channelId != null) {
                    final subSimple = cr['videoCountText']?['simpleText'] as String?;
                    final subLabel = cr['videoCountText']?['accessibility']?['accessibilityData']?['label'] as String?;
                    final handle = cr['subscriberCountText']?['simpleText'] as String?;
                    final subscribers = subSimple ?? subLabel ?? handle ?? 'Channel';

                    final thumbs = cr['thumbnail']?['thumbnails'] as List?;
                    String thumb = '';
                    if (thumbs != null && thumbs.isNotEmpty) {
                      thumb = thumbs.last['url']?.toString() ?? '';
                      if (thumb.startsWith('//')) {
                        thumb = 'https:$thumb';
                      }
                    }

                    channelResults.add({
                      'name': title.toString(),
                      'channelId': channelId,
                      'thumbnail': thumb,
                      'description': handle ?? '',
                      'subscribers': subscribers,
                    });
                  }
                } else {
                  for (final v in obj.values) {
                    findChannelRenderers(v);
                  }
                }
              } else if (obj is List) {
                for (final item in obj) {
                  findChannelRenderers(item);
                }
              }
            }

            findChannelRenderers(data);
            if (channelResults.isNotEmpty) {
              return channelResults;
            }
          }
        }
      }
      return [];
    } catch (e) {
      log('Error in searchChannels: $e', name: "YoutubeAPI");
      return [];
    }
  }

  Future<Map<String, dynamic>> fetchChannelUploadsWithToken(
    String channelId, {
    String? continuationToken,
    int limit = 30,
  }) async {
    final List<Map> videoResult = [];
    String? nextContinuation;

    void parseVideos(dynamic data) {
      void walk(dynamic o) {
        if (o is Map) {
          if (o.containsKey('lockupViewModel')) {
            final lvm = o['lockupViewModel'];
            if (lvm['contentType'] == 'LOCKUP_CONTENT_TYPE_VIDEO') {
              final vid = lvm['contentId']?.toString();
              final title = lvm['metadata']?['lockupMetadataViewModel']?['title']?['content']?.toString();
              if (vid != null && title != null && videoResult.length < limit) {
                videoResult.add({
                  'id': vid,
                  'title': title,
                  'artist': '',
                  'album': '',
                  'image': 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
                  'duration': '0',
                  'url': 'https://www.youtube.com/watch?v=$vid',
                  'type': 'video',
                });
              }
            }
          } else if (o.containsKey('videoRenderer')) {
            final vr = o['videoRenderer'];
            final vid = vr['videoId']?.toString();
            final title = vr['title']?['runs']?[0]?['text'] ?? vr['title']?['simpleText'];
            if (vid != null && title != null && videoResult.length < limit) {
              videoResult.add({
                'id': vid,
                'title': title.toString(),
                'artist': '',
                'album': '',
                'image': 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
                'duration': '0',
                'url': 'https://www.youtube.com/watch?v=$vid',
                'type': 'video',
              });
            }
          } else if (o.containsKey('continuationItemRenderer')) {
            final cr = o['continuationItemRenderer'];
            final token = cr['continuationEndpoint']?['continuationCommand']?['token']?.toString();
            if (token != null && token.isNotEmpty && nextContinuation == null) {
              nextContinuation = token;
            }
          }
          if (o.containsKey('engagementPanel') || o.containsKey('showEngagementPanelEndpoint')) {
            return;
          }
          for (final v in o.values) {
            walk(v);
          }
        } else if (o is List) {
          for (final item in o) {
            walk(item);
          }
        }
      }
      walk(data);
    }

    try {
      if (continuationToken != null && continuationToken.isNotEmpty) {
        final browseUrl = Uri.parse('https://www.youtube.com/youtubei/v1/browse?prettyPrint=false');
        final body = json.encode({
          "context": {
            "client": {
              "clientName": "WEB",
              "clientVersion": "2.20240101.00.00",
              "hl": "en",
              "gl": "US"
            }
          },
          "continuation": continuationToken
        });
        debugPrint('🌐 [YouTubeServices] fetchChannelUploads: sending POST to browse endpoint with continuation token (${continuationToken.substring(0, 25)}...)...');
        final bRes = await post(
          browseUrl,
          headers: {
            'Content-Type': 'application/json',
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
            'Accept-Language': 'en-US,en;q=0.9',
          },
          body: body,
        ).timeout(const Duration(seconds: 8));

        debugPrint('🌐 [YouTubeServices] fetchChannelUploads: browse POST status=${bRes.statusCode}, bodyLength=${bRes.body.length}');
        if (bRes.statusCode == 200) {
          final data = json.decode(bRes.body);
          parseVideos(data);
          debugPrint('🌐 [YouTubeServices] fetchChannelUploads (continuation): parsed ${videoResult.length} videos, nextToken=${nextContinuation != null}');
          return {
            'videos': videoResult,
            'continuation': nextContinuation,
          };
        } else {
          debugPrint('⚠️ [YouTubeServices] fetchChannelUploads browse POST failed: status=${bRes.statusCode}, body=${bRes.body.substring(0, bRes.body.length > 200 ? 200 : bRes.body.length)}');
        }
      } else {
        final cleanId = channelId.startsWith('UC') ? channelId : 'UC$channelId';
        final url = Uri.parse('https://www.youtube.com/channel/$cleanId/videos');
        debugPrint('🌐 [YouTubeServices] fetchChannelUploads -> GET $url');
        final res = await get(url, headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          'Accept-Language': 'en-US,en;q=0.9',
        }).timeout(const Duration(seconds: 8));

        if (res.statusCode == 200) {
          const startMarker = 'var ytInitialData = ';
          final startIdx = res.body.indexOf(startMarker);
          if (startIdx != -1) {
            final jsonStart = startIdx + startMarker.length;
            final endIdx = res.body.indexOf(';</script>', jsonStart);
            if (endIdx != -1) {
              final data = json.decode(res.body.substring(jsonStart, endIdx));
              parseVideos(data);
              debugPrint('🌐 [YouTubeServices] fetchChannelUploads (initial): parsed ${videoResult.length} videos, nextToken=${nextContinuation != null}');
              if (videoResult.isNotEmpty) {
                return {
                  'videos': videoResult,
                  'continuation': nextContinuation,
                };
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ [YouTubeServices] Error in fetchChannelUploadsWithToken: $e');
    }

    // Fallback using yt.channels.getUploads if initial web scrape was empty
    if (videoResult.isEmpty && (continuationToken == null || continuationToken.isEmpty)) {
      try {
        List<Video> videos = [];
        try {
          final uploadsStream = yt.channels.getUploads(channelId);
          videos = await uploadsStream
              .take(limit)
              .toList()
              .timeout(const Duration(seconds: 8));
        } catch (_) {}

        if (videos.isEmpty && channelId.startsWith('UC') && channelId.length > 2) {
          final uploadsPlaylistId = 'UU${channelId.substring(2)}';
          try {
            videos = await yt.playlists.getVideos(uploadsPlaylistId)
                .take(limit)
                .toList()
                .timeout(const Duration(seconds: 8));
          } catch (_) {}
        }

        for (final Video vid in videos) {
          final formatted = await formatVideo(video: vid, quality: 'High', getUrl: false);
          if (formatted != null) videoResult.add(formatted);
        }
      } catch (e) {
        debugPrint('⚠️ [YouTubeServices] Error in uploads fallback: $e');
      }
    }

    return {
      'videos': videoResult,
      'continuation': nextContinuation,
    };
  }

  Future<List<Map>> fetchChannelUploads(String channelId, {int limit = 30}) async {
    final res = await fetchChannelUploadsWithToken(channelId, limit: limit);
    return List<Map>.from(res['videos'] ?? []);
  }

  Future<Map<String, dynamic>> fetchChannelPlaylistsWithToken(
    String channelId, {
    String? continuationToken,
    int limit = 30,
  }) async {
    final List<Map<String, dynamic>> playlists = [];
    String? nextContinuation;

    void parsePlaylists(dynamic data) {
      void walk(dynamic o) {
        if (o is Map) {
          if (o.containsKey('lockupViewModel')) {
            final lvm = o['lockupViewModel'];
            final pid = lvm['contentId']?.toString() ??
                lvm['rendererContext']?['commandContext']?['onTap']?['innertubeCommand']?['watchEndpoint']?['playlistId']?.toString() ??
                lvm['rendererContext']?['commandContext']?['onTap']?['innertubeCommand']?['browseEndpoint']?['browseId']?.toString() ??
                lvm['playlistId']?.toString();
            final title = lvm['metadata']?['lockupMetadataViewModel']?['title']?['content']?.toString() ??
                lvm['title']?['simpleText']?.toString();

            String thumb = '';
            void findThumb(dynamic x) {
              if (thumb.isNotEmpty) return;
              if (x is Map) {
                if (x.containsKey('sources') && x['sources'] is List) {
                  final s = x['sources'] as List;
                  if (s.isNotEmpty) thumb = s.last['url']?.toString() ?? '';
                } else if (x.containsKey('url') && x['url'].toString().startsWith('http')) {
                  thumb = x['url'].toString();
                }
                for (var v in x.values) findThumb(v);
              } else if (x is List) {
                for (var item in x) findThumb(item);
              }
            }
            findThumb(lvm['contentImage']);
            if (thumb.isEmpty) findThumb(lvm['thumbnail']);

            if (pid != null && title != null && playlists.length < limit) {
              playlists.add({
                'id': pid,
                'title': title,
                'thumbnail': thumb,
              });
            }
          } else if (o.containsKey('gridPlaylistRenderer') || o.containsKey('playlistRenderer')) {
            final pr = (o['gridPlaylistRenderer'] ?? o['playlistRenderer']) as Map;
            final pid = pr['playlistId']?.toString();
            final title = pr['title']?['runs']?[0]?['text'] ?? pr['title']?['simpleText'];
            String thumb = '';
            try {
              final thumbs = pr['thumbnail']?['thumbnails'] as List?;
              if (thumbs != null && thumbs.isNotEmpty) thumb = thumbs.last['url']?.toString() ?? '';
            } catch (_) {}
            if (pid != null && title != null && playlists.length < limit) {
              playlists.add({
                'id': pid,
                'title': title.toString(),
                'thumbnail': thumb,
              });
            }
          } else if (o.containsKey('continuationItemRenderer')) {
            final cr = o['continuationItemRenderer'];
            final token = cr['continuationEndpoint']?['continuationCommand']?['token']?.toString();
            if (token != null && token.isNotEmpty && nextContinuation == null) {
              nextContinuation = token;
            }
          }
          if (o.containsKey('engagementPanel') || o.containsKey('showEngagementPanelEndpoint')) {
            return;
          }
          for (final v in o.values) {
            walk(v);
          }
        } else if (o is List) {
          for (final item in o) {
            walk(item);
          }
        }
      }
      walk(data);
    }

    try {
      if (continuationToken != null && continuationToken.isNotEmpty) {
        final browseUrl = Uri.parse('https://www.youtube.com/youtubei/v1/browse?prettyPrint=false');
        final body = json.encode({
          "context": {
            "client": {
              "clientName": "WEB",
              "clientVersion": "2.20240101.00.00",
              "hl": "en",
              "gl": "US"
            }
          },
          "continuation": continuationToken
        });
        debugPrint('🌐 [YouTubeServices] fetchChannelPlaylists: sending POST to browse endpoint with continuation token (${continuationToken.substring(0, 25)}...)...');
        final bRes = await post(
          browseUrl,
          headers: {
            'Content-Type': 'application/json',
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
            'Accept-Language': 'en-US,en;q=0.9',
          },
          body: body,
        ).timeout(const Duration(seconds: 8));

        debugPrint('🌐 [YouTubeServices] fetchChannelPlaylists: browse POST status=${bRes.statusCode}, bodyLength=${bRes.body.length}');
        if (bRes.statusCode == 200) {
          final data = json.decode(bRes.body);
          parsePlaylists(data);
          debugPrint('🌐 [YouTubeServices] fetchChannelPlaylists (continuation): parsed ${playlists.length} playlists, nextToken=${nextContinuation != null}');
          return {
            'playlists': playlists,
            'continuation': nextContinuation,
          };
        } else {
          debugPrint('⚠️ [YouTubeServices] fetchChannelPlaylists browse POST failed: status=${bRes.statusCode}, body=${bRes.body.substring(0, bRes.body.length > 200 ? 200 : bRes.body.length)}');
        }
      } else {
        final cleanId = channelId.startsWith('UC') ? channelId : 'UC$channelId';
        final url = Uri.parse('https://www.youtube.com/channel/$cleanId/playlists');
        debugPrint('🌐 [YouTubeServices] fetchChannelPlaylists -> GET $url');
        final res = await get(url, headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          'Accept-Language': 'en-US,en;q=0.9',
        }).timeout(const Duration(seconds: 8));

        if (res.statusCode == 200) {
          const startMarker = 'var ytInitialData = ';
          final startIdx = res.body.indexOf(startMarker);
          if (startIdx != -1) {
            final jsonStart = startIdx + startMarker.length;
            final endIdx = res.body.indexOf(';</script>', jsonStart);
            if (endIdx != -1) {
              final data = json.decode(res.body.substring(jsonStart, endIdx));
              parsePlaylists(data);
              debugPrint('🌐 [YouTubeServices] fetchChannelPlaylists (initial): parsed ${playlists.length} playlists, nextToken=${nextContinuation != null}');
              return {
                'playlists': playlists,
                'continuation': nextContinuation,
              };
            }
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ [YouTubeServices] Error in fetchChannelPlaylistsWithToken: $e');
    }

    return {
      'playlists': playlists,
      'continuation': nextContinuation,
    };
  }

  Future<List<Map<String, dynamic>>> fetchChannelPlaylists(String channelId, {int limit = 30}) async {
    final res = await fetchChannelPlaylistsWithToken(channelId, limit: limit);
    return List<Map<String, dynamic>>.from(res['playlists'] ?? []);
  }

  Future<List<Map>> fetchPlaylistItems(String id) async {
    final vidItems = await getPlaylistSongs(id);
    final vidDetails = await getPlaylistDetails(id);
    final List<Map> videoResult = [];

    for (final Video vid in vidItems) {
      final res = await formatVideo(video: vid, quality: 'High', getUrl: false);
      if (res != null) videoResult.add(res);
    }
    return [
      {
        'title': 'Playlist',
        'metadata': vidDetails,
        'items': videoResult,
      }
    ];
  }

  Future<List<String>> getUri(
    Video video,
  ) async {
    try {
      final StreamManifest manifest =
          await yt.videos.streamsClient.getManifest(video.id)
              .timeout(const Duration(seconds: 10));
      final List<AudioOnlyStreamInfo> sortedStreamInfo =
          manifest.audioOnly.sortByBitrate();
      return [
        sortedStreamInfo.first.url.toString(),
        sortedStreamInfo.last.url.toString(),
      ];
    } catch (e) {
      log('Error while getting stream manifest: $e', name: "YoutubeAPI");
      return ['', ''];
    }
  }
}
