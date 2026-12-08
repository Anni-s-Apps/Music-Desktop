import 'dart:developer';
import 'dart:io';
import 'package:flutter/foundation.dart';

Future<String> getSongUrl(
  String id,
) async {
  String quality = 'Medium';

  id = id.replaceFirst('youtube', '');
  return 'http://${InternetAddress.loopbackIPv4.host}:8080?id=$id&q=$quality';
}

List formatChartItems(List itemsList) {
  try {
    final List result = itemsList.map((e) {
      return {
        'title': e['gridPlaylistRenderer']['title']['runs'][0]['text'],
        'type': 'chart',
        'subtitle': e['gridPlaylistRenderer']['shortBylineText']['runs'][0]
            ['text'],
        'count': e['gridPlaylistRenderer']['videoCountText']['runs'][0]['text'],
        'id':
            'youtube${e['gridPlaylistRenderer']['navigationEndpoint']['watchEndpoint']['playlistId']}',
        'firstItemId':
            'youtube${e['gridPlaylistRenderer']['navigationEndpoint']['watchEndpoint']['videoId']}',
        'image': e['gridPlaylistRenderer']['thumbnail']['thumbnails'][0]['url'],
        'images': e['gridPlaylistRenderer']['thumbnail']['thumbnails']
            .map((e) => e['url'])
            .toList(),
        'provider': 'youtube',
      };
    }).toList();

    return result;
  } catch (e) {
    log('Error in formatChartItems: $e');
    return List.empty();
  }
}

List formatItems(List itemsList) {
  try {
    final List result = itemsList.map((e) {
      return {
        'title': e['compactStationRenderer']['title']['simpleText'],
        'type': 'playlist',
        'subtitle': e['compactStationRenderer']['description']['simpleText'],
        'count': e['compactStationRenderer']['videoCountText']['runs'][0]
            ['text'],
        'id':
            'youtube${e['compactStationRenderer']['navigationEndpoint']['watchEndpoint']['playlistId']}',
        'firstItemId':
            'youtube${e['compactStationRenderer']['navigationEndpoint']['watchEndpoint']['videoId']}',
        'image': e['compactStationRenderer']['thumbnail']['thumbnails'][0]
            ['url'],
        'images': [
          e['compactStationRenderer']['thumbnail']['thumbnails'][0]['url'],
          e['compactStationRenderer']['thumbnail']['thumbnails'][1]['url'],
          e['compactStationRenderer']['thumbnail']['thumbnails'][2]['url'],
        ],
        'provider': 'youtube'
      };
    }).toList();

    return result;
  } catch (e) {
    log('Error in formatItems: $e');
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
        'id':
            'youtube${e['defaultPromoPanelRenderer']['navigationEndpoint']['watchEndpoint']['videoId']}',
        'firstItemId':
            'youtube${e['defaultPromoPanelRenderer']['navigationEndpoint']['watchEndpoint']['videoId']}',
        'image': e['defaultPromoPanelRenderer']
                        ['largeFormFactorBackgroundThumbnail']
                    ['thumbnailLandscapePortraitRenderer']['landscape']
                ['thumbnails']
            .last['url'],
        'images': e['defaultPromoPanelRenderer']
                        ['largeFormFactorBackgroundThumbnail']
                    ['thumbnailLandscapePortraitRenderer']['landscape']
                ['thumbnails']
            .map((e) => e['url'])
            .toList(),
        'provider': 'youtube'
      };
    }).toList();

    return result;
  } catch (e) {
    log('Error in formatHeadItems: $e');
    return List.empty();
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
        'id': 'youtube${e['gridVideoRenderer']['videoId']}',
        'firstItemId': 'youtube${e['gridVideoRenderer']['videoId']}',
        'image': e['gridVideoRenderer']['thumbnail']['thumbnails'].last['url'],
        'images': e['gridVideoRenderer']['thumbnail']['thumbnails']
            .map((e) => e['url'])
            .toList(),
        'provider': 'youtube'
      };
    }).toList();

    return result;
  } catch (e) {
    log('Error in formatVideoItems: $e');
    return List.empty();
  }
}

String _getText(dynamic node) {
  if (node == null) return '';
  if (node is String) return node;
  if (node is Map) {
    if (node['content'] != null) return node['content'].toString();
    if (node['simpleText'] != null) return node['simpleText'].toString();
    if (node['runs'] != null && (node['runs'] as List).isNotEmpty) {
      return (node['runs'] as List).map((e) => e['text'] ?? '').join();
    }
  }
  return '';
}

Future<List> formatHomeSections(List items) async {
  List result = [];
  for (int i = 0; i < items.length; i++) {
    try {
      final Map v = items[i];
      final Map e = v['richItemRenderer']?['content'] ?? (v['musicTwoRowItemRenderer'] != null ? v : (v['content'] ?? v));

      if (e['musicTwoRowItemRenderer'] != null) {
        final mtr = e['musicTwoRowItemRenderer'];
        final title = _getText(mtr['title']);
        if (title.isNotEmpty) {
          final subtitle = _getText(mtr['subtitle']);
          final nav = mtr['navigationEndpoint'];
          String id = '';
          if (nav?['browseEndpoint'] != null) {
            id = nav['browseEndpoint']['browseId'] ?? '';
          } else if (nav?['watchEndpoint'] != null) {
            id = nav['watchEndpoint']['playlistId'] ?? nav['watchEndpoint']['videoId'] ?? '';
          }
          final thumbnails = mtr['thumbnailRenderer']?['musicThumbnailRenderer']?['thumbnail']?['thumbnails'] as List?;
          String image = thumbnails?.last?['url'] ?? thumbnails?.first?['url'] ?? '';

          result.add({
            'title': title,
            'type': id.startsWith('MPRE') || id.startsWith('OLAK') ? 'album' : 'playlist',
            'subtitle': subtitle,
            'count': '',
            'id': id.startsWith('youtube') ? id : 'youtube$id',
            'image': image,
            'isWide': false,
            'images': thumbnails?.map((item) => item['url']).toList() ?? [],
            'provider': 'youtube'
          });
        }
      } else if (e['lockupViewModel'] != null) {
        final lockup = e['lockupViewModel'];
        final metadata = lockup['metadata']?['lockupMetadataViewModel'];

        String title = _getText(metadata?['title']);
        if (title.isEmpty) continue;

        String subtitle = '';
        try {
          final rows = metadata?['metadata']?['contentMetadataViewModel']
              ?['metadataRows'];
          if (rows != null && (rows as List).isNotEmpty) {
            subtitle = _getText(rows[0]?['metadataParts']?[0]?['text']);
          }
          if (subtitle.isEmpty) {
            subtitle = _getText(
                lockup['attributedBylineText']?['textViewModel']?['text']);
          }
          if (subtitle.isEmpty) {
            subtitle = _getText(lockup['subtitle']);
          }
        } catch (_) {}

        String count = '';
        try {
          final badges = lockup['contentImage']?['collectionThumbnailViewModel']
                  ?['primaryThumbnail']?['thumbnailViewModel']?['overlays']?[0]
              ?['thumbnailOverlayBadgeViewModel']?['thumbnailBadges'];
          if (badges != null && (badges as List).isNotEmpty) {
            count = _getText(badges[0]?['thumbnailBadgeViewModel']?['text']);
          }
        } catch (_) {}

        String image = '';
        List images = [];
        bool isWide = false;
        try {
          // Support both collectionThumbnailViewModel (playlists/albums) and thumbnailViewModel (videos)
          final thumbVm = lockup['contentImage']?['thumbnailViewModel'] ??
              lockup['contentImage']?['collectionThumbnailViewModel']?['primaryThumbnail']?['thumbnailViewModel'];
          final sources = thumbVm?['image']?['sources'];
          if (sources is List && sources.isNotEmpty) {
            image = sources.last?['url'] ?? sources[0]['url'] ?? '';
            images = sources.map((item) => item['url']).toList();
            // Check if aspect ratio is wide (video)
            final w = sources[0]['width'];
            final h = sources[0]['height'];
            if (w != null && h != null && (w as num) / (h as num) > 1.3) {
              isWide = true;
            }
          }
        } catch (_) {}

        String id = lockup['contentId'] ?? '';
        String itemType = 'playlist';
        try {
          final onTapCmd = lockup['rendererContext']?['commandContext']?['onTap']?['innertubeCommand'];
          if (onTapCmd?['watchEndpoint'] != null) {
            id = onTapCmd['watchEndpoint']['videoId'] ?? id;
            itemType = 'video';
            isWide = true;
          }
        } catch (_) {}

        if (id.isEmpty) {
          id = lockup['navigationEndpoint']?['watchPlaylistEndpoint']
                  ?['playlistId'] ??
              '';
        }

        result.add({
          'title': title,
          'type': itemType,
          'subtitle': subtitle,
          'count': count,
          'id': id.startsWith('youtube') ? id : 'youtube$id',
          'image': image,
          'isWide': isWide,
          'images': images,
          'provider': 'youtube'
        });
      } else if (e['gridPlaylistRenderer'] != null) {
        final gpr = e['gridPlaylistRenderer'];
        result.add({
          'title': _getText(gpr['title']),
          'type': 'chart',
          'subtitle': _getText(gpr['shortBylineText']),
          'count': _getText(gpr['videoCountText']),
          'id':
              'youtube${gpr['navigationEndpoint']?['watchEndpoint']?['playlistId'] ?? ''}',
          'firstItemId':
              'youtube${gpr['navigationEndpoint']?['watchEndpoint']?['videoId'] ?? ''}',
          'image': gpr['thumbnail']?['thumbnails']?[0]?['url'] ?? '',
          'isWide': true,
          'images': (gpr['thumbnail']?['thumbnails'] as List?)
                  ?.map((item) => item['url'])
                  .toList() ??
              [],
          'provider': 'youtube',
        });
      } else if (e['gridVideoRenderer'] != null) {
        final gvr = e['gridVideoRenderer'];
        result.add({
          'title': _getText(gvr['title']),
          'type': 'video',
          'isWide': true,
          'subtitle': _getText(gvr['shortBylineText']),
          'artist': _getText(gvr['shortBylineText']),
          'count': _getText(gvr['shortViewCountText']),
          'id': 'youtube${gvr['videoId'] ?? ''}',
          'firstItemId': 'youtube${gvr['videoId'] ?? ''}',
          'image':
              (gvr['thumbnail']?['thumbnails'] as List?)?.last?['url'] ?? '',
          'images': (gvr['thumbnail']?['thumbnails'] as List?)
                  ?.map((item) => item['url'])
                  .toList() ??
              [],
          'url': await getSongUrl('youtube${gvr['videoId'] ?? ''}'),
          'provider': 'youtube'
        });
      }
    } catch (err) {
      debugPrint('[YTM] Error formatting item $i: $err');
    }
  }
  return result;
}

String decodeHexEscapeSequences(String input) {
  return input.replaceAllMapped(RegExp(r'\\x([0-9A-Fa-f]{2})'), (match) {
    String hexCode = match.group(1)!;
    int charCode = int.parse(hexCode, radix: 16);
    return String.fromCharCode(charCode);
  });
}

String decodeUnicode(String input) {
  return input.replaceAllMapped(RegExp(r'\\u([0-9a-fA-F]{4})'), (match) {
    var hexCode = match.group(1);
    return String.fromCharCode(int.parse(hexCode!, radix: 16));
  });
}
