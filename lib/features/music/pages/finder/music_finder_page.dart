import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yte;

import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';
import 'package:desktop_music_player/features/music/utils/url_checker.dart';
import 'package:desktop_music_player/features/music/widgets/library/add_to_playlist_sheet.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';

enum _DetectedMusicSource {
  youtube,
  youtubeMusic,
  spotify,
  appleMusic,
  jiosaavn,
  textSearch,
}

class _FinderHistoryItem {
  final String query;
  final String title;
  final String subtitle;
  final String imageUrl;
  final String kind; // 'track' | 'playlist'
  final int timestampMs;

  const _FinderHistoryItem({
    required this.query,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.kind,
    required this.timestampMs,
  });

  Map<String, dynamic> toJson() => {
        'query': query,
        'title': title,
        'subtitle': subtitle,
        'imageUrl': imageUrl,
        'kind': kind,
        'timestampMs': timestampMs,
      };

  factory _FinderHistoryItem.fromJson(Map<String, dynamic> j) =>
      _FinderHistoryItem(
        query: j['query']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        subtitle: j['subtitle']?.toString() ?? '',
        imageUrl: j['imageUrl']?.toString() ?? '',
        kind: j['kind']?.toString() ?? 'track',
        timestampMs: (j['timestampMs'] as num?)?.toInt() ?? 0,
      );
}

class MusicFinderPage extends StatefulWidget {
  const MusicFinderPage({super.key});

  @override
  State<MusicFinderPage> createState() => MusicFinderPageState();
}

class MusicFinderPageState extends State<MusicFinderPage> {
  static const _historyPrefKey = 'desktop_music_finder_history_v1';

  void resolveExternal(String query) {
    _ctrl.text = query;
    _resolve(query);
  }

  final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _loading = false;
  bool _showAllTracks = false;
  String? _error;
  String _resolvedTitle = '';
  String _resolvedSubtitle = '';
  String _resolvedCover = '';
  String _resolvedKind = 'track';
  _DetectedMusicSource? _detectedSource;
  List<MediaItemModel> _tracks = const [];
  List<_FinderHistoryItem> _history = const [];

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onInputChanged);
    _loadHistory();
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onInputChanged);
    _ctrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      if (_detectedSource != null) setState(() => _detectedSource = null);
      return;
    }
    final lower = text.toLowerCase();
    _DetectedMusicSource? next;
    if (lower.contains('music.youtube.com')) {
      next = _DetectedMusicSource.youtubeMusic;
    } else if (isYoutubeLink(text) ||
        lower.contains('youtube.com') ||
        lower.contains('youtu.be')) {
      next = _DetectedMusicSource.youtube;
    } else if (isSpotifyUrl(text)['isSpotify'] == true) {
      next = _DetectedMusicSource.spotify;
    } else if (lower.contains('music.apple.com') || lower.contains('apple.com/')) {
      next = _DetectedMusicSource.appleMusic;
    } else if (lower.contains('saavn') || lower.contains('jiosaavn')) {
      next = _DetectedMusicSource.jiosaavn;
    } else if (text.length > 2) {
      next = _DetectedMusicSource.textSearch;
    }
    if (next != _detectedSource) {
      setState(() => _detectedSource = next);
    }
  }

  Color _detectedColor(Color primary, _DetectedMusicSource? s) {
    switch (s) {
      case _DetectedMusicSource.youtubeMusic:
        return const Color(0xFFE22D30);
      case _DetectedMusicSource.youtube:
        return const Color(0xFFFF0000);
      case _DetectedMusicSource.spotify:
        return const Color(0xFF1DB954);
      case _DetectedMusicSource.appleMusic:
        return const Color(0xFFFC3C44);
      case _DetectedMusicSource.jiosaavn:
        return const Color(0xFF00B5B5);
      case _DetectedMusicSource.textSearch:
      case null:
        return primary;
    }
  }

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_historyPrefKey);
      if (raw == null || raw.isEmpty) return;
      final list = (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((e) => _FinderHistoryItem.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.query.isNotEmpty)
          .toList();
      if (mounted) setState(() => _history = list);
    } catch (_) {}
  }

  Future<void> _saveHistoryItem(_FinderHistoryItem item) async {
    final next = [
      item,
      ..._history.where((h) => h.query != item.query),
    ].take(25).toList();
    if (mounted) setState(() => _history = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _historyPrefKey,
        jsonEncode(next.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _resolve(String rawInput) async {
    final input = rawInput.trim();
    if (input.isEmpty) return;
    debugPrint('[MusicFinder] _resolve start: "$input"');

    setState(() {
      _loading = true;
      _showAllTracks = false;
      _error = null;
      _tracks = const [];
      _resolvedTitle = '';
      _resolvedSubtitle = '';
      _resolvedCover = '';
    });

    try {
      // 0. Apple Music URL -> scrape ld+json + serialized-server-data -> YTMusic match
      final lowerInput = input.toLowerCase();
      if (lowerInput.contains('music.apple.com') || lowerInput.contains('apple.com/')) {
        debugPrint('[MusicFinder] Detected Apple Music URL');
        final apple = await _fetchAppleMusicDetails(input);
        debugPrint('[MusicFinder] Apple Music result: ${apple == null ? 'null' : 'title=${apple['title']}, rawTracks=${(apple['tracks'] as List?)?.length}'}');
        if (apple != null) {
          final title = apple['title']?.toString() ?? 'Apple Music';
          final thumb = apple['imageUrl']?.toString() ?? '';
          final rawTracks = (apple['tracks'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
          final matched = await _matchTracksOnYTMusic(
            rawTracks,
            fallbackAlbum: title,
            onBatchProgress: (soFar) {
              if (!mounted) return;
              setState(() {
                _resolvedTitle = title;
                _resolvedSubtitle =
                    'Apple Music • ${soFar.length}/${rawTracks.length} tracks matched';
                _resolvedCover = thumb.isNotEmpty
                    ? thumb
                    : (soFar.isNotEmpty
                        ? (soFar.first.artUri?.toString() ?? '')
                        : '');
                _resolvedKind =
                    lowerInput.contains('/playlist/') || lowerInput.contains('/album/')
                        ? 'playlist'
                        : 'track';
                _tracks = List<MediaItemModel>.from(soFar);
              });
            },
          );
          debugPrint('[MusicFinder] Apple Music YTM matched: ${matched.length}/${rawTracks.length}');
          if (mounted) {
            setState(() {
              _resolvedTitle = title;
              _resolvedSubtitle = 'Apple Music • ${matched.length} tracks matched';
              _resolvedCover = thumb.isNotEmpty
                  ? thumb
                  : (matched.isNotEmpty
                      ? (matched.first.artUri?.toString() ?? '')
                      : '');
              _resolvedKind = lowerInput.contains('/playlist/') || lowerInput.contains('/album/')
                  ? 'playlist'
                  : 'track';
              _tracks = matched;
              _loading = false;
              if (matched.isEmpty) _error = 'Could not extract tracks from Apple Music link.';
            });
            if (matched.isNotEmpty) {
              await _saveHistoryItem(_FinderHistoryItem(
                query: input,
                title: title,
                subtitle: 'Apple Music (${matched.length} tracks)',
                imageUrl: thumb,
                kind: _resolvedKind,
                timestampMs: DateTime.now().millisecondsSinceEpoch,
              ));
            }
          }
          return;
        }
      }

      // 1. Spotify URL -> embed tracklist (or oEmbed fallback) -> YTMusic match
      final sp = isSpotifyUrl(input);
      if (sp['isSpotify'] == true) {
        debugPrint('[MusicFinder] Detected Spotify URL type=${sp['type']}');
        final embed = await _fetchSpotifyEmbedDetails(input);
        debugPrint('[MusicFinder] Spotify embed: ${embed == null ? 'null' : 'title=${embed['title']}, tracks=${(embed['tracks'] as List?)?.length}'}');
        if (embed != null) {
          final title = embed['title']?.toString() ?? 'Spotify';
          final thumb = embed['imageUrl']?.toString() ?? '';
          final rawTracks = (embed['tracks'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
          final matched = await _matchTracksOnYTMusic(
            rawTracks,
            fallbackAlbum: title,
            onBatchProgress: (soFar) {
              if (!mounted) return;
              setState(() {
                _resolvedTitle = title;
                _resolvedSubtitle =
                    'Spotify • ${soFar.length}/${rawTracks.length} tracks matched';
                _resolvedCover = thumb.isNotEmpty
                    ? thumb
                    : (soFar.isNotEmpty
                        ? (soFar.first.artUri?.toString() ?? '')
                        : '');
                _resolvedKind =
                    sp['type'] == 'playlist' || sp['type'] == 'album'
                        ? 'playlist'
                        : 'track';
                _tracks = List<MediaItemModel>.from(soFar);
              });
            },
          );
          if (mounted) {
            setState(() {
              _resolvedTitle = title;
              _resolvedSubtitle = 'Spotify • ${matched.length} tracks matched';
              _resolvedCover = thumb;
              _resolvedKind = sp['type'] == 'playlist' || sp['type'] == 'album'
                  ? 'playlist'
                  : 'track';
              _tracks = matched;
              _loading = false;
            });
            if (matched.isNotEmpty) {
              await _saveHistoryItem(_FinderHistoryItem(
                query: input,
                title: title,
                subtitle: 'Spotify (${matched.length} tracks)',
                imageUrl: thumb,
                kind: _resolvedKind,
                timestampMs: DateTime.now().millisecondsSinceEpoch,
              ));
            }
          }
          return;
        }

        final oembedUrl = Uri.parse(
          'https://open.spotify.com/oembed?url=${Uri.encodeComponent(input)}',
        );
        final res = await http.get(oembedUrl).timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final title = data['title']?.toString() ?? 'Spotify Track';
          final thumb = data['thumbnail_url']?.toString() ?? '';
          final ytm = YTMusic();
          final results = await ytm.searchYtm(title, type: 'songs') ?? const {};
          final items = _ytmSongsToMediaItems(results);
          if (mounted) {
            setState(() {
              _resolvedTitle = title;
              _resolvedSubtitle = 'Spotify -> YouTube Music Match';
              _resolvedCover = thumb;
              _resolvedKind = sp['type'] == 'playlist' ? 'playlist' : 'track';
              _tracks = items;
              _loading = false;
            });
            await _saveHistoryItem(_FinderHistoryItem(
              query: input,
              title: title,
              subtitle: 'Spotify Match',
              imageUrl: thumb,
              kind: _resolvedKind,
              timestampMs: DateTime.now().millisecondsSinceEpoch,
            ));
          }
          return;
        }
      }

      // 2. YouTube / YouTube Music Playlist URL
      if (isYoutubeLink(input) && input.contains('list=')) {
        final uri = Uri.tryParse(input);
        final listId = uri?.queryParameters['list'] ?? '';
        if (listId.isNotEmpty) {
          final yt = yte.YoutubeExplode();
          try {
            final pl = await yt.playlists
                .get(listId)
                .timeout(const Duration(seconds: 10));
            final videos = await yt.playlists
                .getVideos(listId)
                .take(40)
                .toList()
                .timeout(const Duration(seconds: 15));
            final items = videos.map((v) {
              return MediaItemModel(
                id: 'youtube${v.id.value}',
                title: v.title,
                artist: v.author,
                album: pl.title,
                duration: v.duration,
                artUri: Uri.tryParse(v.thumbnails.highResUrl),
                extras: {
                  'url': 'https://www.youtube.com/watch?v=${v.id.value}',
                  'source': 'youtube',
                  'perma_url': 'https://www.youtube.com/watch?v=${v.id.value}',
                },
              );
            }).toList();
            if (mounted) {
              setState(() {
                _resolvedTitle = pl.title;
                _resolvedSubtitle = '${pl.author} • ${items.length} tracks';
                _resolvedCover = items.isNotEmpty
                    ? (items.first.artUri?.toString() ?? '')
                    : '';
                _resolvedKind = 'playlist';
                _tracks = items;
                _loading = false;
              });
              await _saveHistoryItem(_FinderHistoryItem(
                query: input,
                title: pl.title,
                subtitle: 'YouTube Playlist (${items.length} tracks)',
                imageUrl: _resolvedCover,
                kind: 'playlist',
                timestampMs: DateTime.now().millisecondsSinceEpoch,
              ));
            }
            return;
          } finally {
            yt.close();
          }
        }
      }

      // 3. YouTube / YouTube Music single video URL
      final vidId = extractVideoId(input) ?? extractYTMusicId(input);
      if (vidId != null && vidId.isNotEmpty) {
        final yt = yte.YoutubeExplode();
        try {
          final v = await yt.videos
              .get(vidId)
              .timeout(const Duration(seconds: 10));
          final item = MediaItemModel(
            id: 'youtube${v.id.value}',
            title: v.title,
            artist: v.author,
            album: 'YouTube',
            duration: v.duration,
            artUri: Uri.tryParse(v.thumbnails.highResUrl),
            extras: {
              'url': 'https://www.youtube.com/watch?v=${v.id.value}',
              'source': 'youtube',
              'perma_url': 'https://www.youtube.com/watch?v=${v.id.value}',
            },
          );
          if (mounted) {
            setState(() {
              _resolvedTitle = v.title;
              _resolvedSubtitle = v.author;
              _resolvedCover = v.thumbnails.highResUrl;
              _resolvedKind = 'track';
              _tracks = [item];
              _loading = false;
            });
            await _saveHistoryItem(_FinderHistoryItem(
              query: input,
              title: v.title,
              subtitle: v.author,
              imageUrl: v.thumbnails.highResUrl,
              kind: 'track',
              timestampMs: DateTime.now().millisecondsSinceEpoch,
            ));
          }
          return;
        } finally {
          yt.close();
        }
      }

      // 4. Text / Song Query Fallback -> YTMusic
      final ytm = YTMusic();
      final results = await ytm.searchYtm(input, type: 'songs') ?? const {};
      final items = _ytmSongsToMediaItems(results);
      if (mounted) {
        setState(() {
          _resolvedTitle = 'Results for "$input"';
          _resolvedSubtitle = '${items.length} tracks found';
          _resolvedCover =
              items.isNotEmpty ? (items.first.artUri?.toString() ?? '') : '';
          _resolvedKind = 'track';
          _tracks = items;
          _loading = false;
          if (items.isEmpty) _error = 'No music matches found.';
        });
        if (items.isNotEmpty) {
          await _saveHistoryItem(_FinderHistoryItem(
            query: input,
            title: items.first.title,
            subtitle: items.first.artist ?? 'Music Search',
            imageUrl: items.first.artUri?.toString() ?? '',
            kind: 'track',
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }
      }
    } catch (e, st) {
      debugPrint('[MusicFinder] _resolve ERROR: $e\n$st');
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not resolve link or query: $e';
        });
      }
    }
  }

  Future<List<MediaItemModel>> _matchTracksOnYTMusic(
    List<Map<String, dynamic>> rawTracks, {
    String fallbackAlbum = 'Music Finder',
    void Function(List<MediaItemModel> soFar)? onBatchProgress,
  }) async {
    final ytm = YTMusic();
    final matched = <MediaItemModel>[];

    for (var i = 0; i < rawTracks.length; i += 8) {
      final batch = rawTracks.skip(i).take(8).toList();
      final results = await Future.wait(batch.map((t) async {
        final name = t['name']?.toString().trim() ?? '';
        final artist = (t['artist'] ?? t['artists'])?.toString().trim() ?? '';
        if (name.isEmpty) return null;
        final cleanName = name.replaceAll(RegExp(r'\s*\(From\s+[^)]+\)', caseSensitive: false), '').trim();
        final primaryArtist = artist.split(',').first.split('&').first.trim();
        final q = primaryArtist.isNotEmpty && primaryArtist != 'Unknown Artist'
            ? '$cleanName $primaryArtist'
            : cleanName;
        try {
          final res = await ytm.searchYtm(q, type: 'songs').timeout(const Duration(seconds: 6)) ?? const {};
          final items = _ytmSongsToMediaItems(res);
          debugPrint('[MusicFinder] YTM match "$q" -> ${items.length} hits');
          if (items.isNotEmpty) return items.first;
        } catch (e) {
          debugPrint('[MusicFinder] YTM match error for "$q": $e');
        }
        return null;
      }));
      matched.addAll(results.whereType<MediaItemModel>());
      onBatchProgress?.call(matched);
    }
    return matched;
  }

  Future<Map<String, dynamic>?> _fetchSpotifyEmbedDetails(String url) async {
    try {
      final embedUrl = url.replaceAll('open.spotify.com/', 'open.spotify.com/embed/');
      final response = await http.get(
        Uri.parse(embedUrl),
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        },
      ).timeout(const Duration(seconds: 10));
      debugPrint('[MusicFinder] Spotify embed HTTP ${response.statusCode}, len=${response.body.length}');
      if (response.statusCode != 200) return null;

      final nextDataMatch = RegExp(
        r'<script id="__NEXT_DATA__" type="application/json">({.*?})</script>',
      ).firstMatch(response.body);
      if (nextDataMatch == null) return null;

      final data = jsonDecode(nextDataMatch.group(1)!);
      final entity = data['props']?['pageProps']?['state']?['data']?['entity'];
      if (entity == null) return null;

      final title = entity['name']?.toString() ?? entity['title']?.toString() ?? 'Spotify Item';
      String imageUrl = '';
      final coverArtSources = entity['coverArt']?['sources'] as List?;
      if (coverArtSources != null && coverArtSources.isNotEmpty) {
        imageUrl = coverArtSources.first['url']?.toString() ?? '';
      }
      if (imageUrl.isEmpty) {
        final visualImages = entity['visualIdentity']?['image'] as List?;
        if (visualImages != null && visualImages.isNotEmpty) {
          imageUrl = visualImages.first['url']?.toString() ?? '';
        }
      }

      final tracks = <Map<String, dynamic>>[];
      final rawTrackList = entity['trackList'] as List?;
      if (rawTrackList != null) {
        for (final t in rawTrackList) {
          final trackTitle = t['title']?.toString() ?? t['name']?.toString() ?? '';
          final trackSubtitle = t['subtitle']?.toString() ?? '';
          if (trackTitle.isNotEmpty) {
            tracks.add({'name': trackTitle, 'artists': trackSubtitle});
          }
        }
      }
      if (tracks.isEmpty && title.isNotEmpty) {
        tracks.add({'name': title, 'artists': entity['subtitle']?.toString() ?? ''});
      }
      return {'title': title, 'imageUrl': imageUrl, 'tracks': tracks};
    } catch (e, st) {
      debugPrint('[MusicFinder] _fetchSpotifyEmbedDetails ERROR: $e\n$st');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _fetchAppleMusicDetails(String url) async {
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        },
      ).timeout(const Duration(seconds: 12));
      debugPrint('[MusicFinder] Apple Music HTTP ${response.statusCode}, len=${response.body.length}');
      if (response.statusCode != 200) return null;

      final html = response.body;
      String title = 'Apple Music';
      String imageUrl = '';

      final ldJsonMatch = RegExp(
        r'<script[^>]*type="application/ld\+json"[^>]*>([\s\S]*?)</script>',
      ).firstMatch(html);
      if (ldJsonMatch != null) {
        try {
          final ldData = jsonDecode(ldJsonMatch.group(1)!.trim());
          title = ldData['name']?.toString() ?? title;
          final rawImg = ldData['image'];
          if (rawImg is String) {
            imageUrl = rawImg;
          } else if (rawImg is Map) {
            imageUrl = rawImg['url']?.toString() ?? '';
          } else if (rawImg is List && rawImg.isNotEmpty) {
            imageUrl = rawImg.first.toString();
          }
          debugPrint('[MusicFinder] Apple ld+json parsed: title=$title, img=${imageUrl.isNotEmpty}');
        } catch (e) {
          debugPrint('[MusicFinder] Apple ld+json parse error: $e');
        }
      } else {
        debugPrint('[MusicFinder] Apple ld+json script tag NOT found');
      }

      final tracks = <Map<String, dynamic>>[];
      final serverDataMatch = RegExp(
        r'<script[^>]*id="serialized-server-data"[^>]*>([\s\S]*?)</script>',
      ).firstMatch(html);
      if (serverDataMatch != null) {
        try {
          final serverData = jsonDecode(serverDataMatch.group(1)!.trim());
          final dataList = serverData['data'] as List?;
          debugPrint('[MusicFinder] Apple serialized-server-data dataList=${dataList?.length}');
          if (dataList != null && dataList.isNotEmpty) {
            final sections = dataList.first['data']?['sections'] as List?;
            debugPrint('[MusicFinder] Apple sections=${sections?.length}');
            if (sections != null) {
              // Extract true square 1:1 artwork from header section (or first item artwork)
              if (imageUrl.isEmpty) {
                for (final sec in sections) {
                  final items = sec['items'] as List?;
                  if (items != null && items.isNotEmpty && items.first is Map) {
                    final rawArt =
                        items.first['artwork']?['dictionary']?['url']?.toString() ??
                            '';
                    if (rawArt.isNotEmpty) {
                      imageUrl = rawArt;
                      break;
                    }
                  }
                }
              }
              for (final sec in sections) {
                final items = sec['items'] as List?;
                if (items == null) continue;
                for (final item in items) {
                  if (item is! Map) continue;
                  final tTitle = item['title']?.toString() ?? '';
                  final tArtist = item['artistName']?.toString() ?? '';
                  if (tTitle.isNotEmpty && tArtist.isNotEmpty) {
                    tracks.add({'name': tTitle, 'artist': tArtist});
                  }
                }
              }
            }
          }
        } catch (e) {
          debugPrint('[MusicFinder] Apple serialized-server-data parse error: $e');
        }
      } else {
        debugPrint('[MusicFinder] Apple serialized-server-data script tag NOT found');
      }

      if (imageUrl.isEmpty) {
        final ogMatch = RegExp(
          r'<meta[^>]+(?:property|name)=["\x27](?:og:image|twitter:image)["\x27][^>]+content=["\x27]([^"\x27]+)["\x27]',
          caseSensitive: false,
        ).firstMatch(html);
        if (ogMatch != null) {
          final ogUrl = ogMatch.group(1)?.trim() ?? '';
          // Skip Apple's 1200x630 padded social card; let matched track artUri fill cleanly
          if (!ogUrl.contains('1200x630')) {
            imageUrl = ogUrl;
          }
        }
      }

      if (imageUrl.isNotEmpty) {
        imageUrl = imageUrl
            .replaceAll('{w}', '600')
            .replaceAll('{h}', '600')
            .replaceAll('{f}', 'jpg');
      }

      return {'title': title, 'imageUrl': imageUrl, 'tracks': tracks};
    } catch (e, st) {
      debugPrint('[MusicFinder] _fetchAppleMusicDetails ERROR: $e\n$st');
      return null;
    }
  }

  List<MediaItemModel> _ytmSongsToMediaItems(Map<dynamic, dynamic> res) {
    final songs = (res['songs'] as List?) ?? const [];
    return songs.whereType<Map>().map((s) {
      final id = s['videoId']?.toString() ?? '';
      final title = s['title']?.toString() ?? 'Unknown';
      final artist = s['artist']?.toString() ??
          ((s['artists'] is List && (s['artists'] as List).isNotEmpty)
              ? (s['artists'] as List)
                  .map((a) => a is Map ? a['name']?.toString() ?? '' : '')
                  .where((n) => n.isNotEmpty)
                  .join(', ')
              : 'YouTube Music');
      final thumb = s['thumbnail']?.toString() ??
          (s['thumbnails'] is List && (s['thumbnails'] as List).isNotEmpty
              ? ((s['thumbnails'] as List).last['url']?.toString() ?? '')
              : '');
      return MediaItemModel(
        id: id.startsWith('youtube') ? id : 'youtube$id',
        title: title,
        artist: artist,
        album: 'YouTube Music',
        artUri: Uri.tryParse(thumb),
        extras: {
          'url': 'https://www.youtube.com/watch?v=$id',
          'source': 'youtube',
          'perma_url': 'https://www.youtube.com/watch?v=$id',
        },
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final primary = colors.primaryAccent;
    final badgeColor = _detectedColor(primary, _detectedSource);

    return Scaffold(
      backgroundColor: colors.pageBgColor,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 100),
          children: [
            // ── Compact Finder Input Card ──
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.cardBgColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: primary.withValues(alpha: 0.2),
                  width: 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          focusNode: _focusNode,
                          cursorColor: primary,
                          onSubmitted: _resolve,
                          style: AppTypography.inter(
                            fontSize: 13,
                            color: colors.textPrimaryColor,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Paste YouTube, Spotify, Apple Music URL or song...',
                            hintStyle: AppTypography.inter(
                              fontSize: 12,
                              color: colors.textSecondaryColor
                                  .withValues(alpha: 0.7),
                            ),
                            filled: true,
                            fillColor: colors.pageBgColor.withValues(alpha: 0.7),
                            prefixIcon: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: AppIcon(AppIcons.link,
                                  size: 16, color: primary),
                            ),
                            prefixIconConstraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            suffixIcon: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_ctrl.text.isNotEmpty)
                                  IconButton(
                                    tooltip: 'Clear',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      _ctrl.clear();
                                      setState(() {});
                                    },
                                    icon: AppIcon(
                                      AppIcons.close,
                                      size: 15,
                                      color: colors.textSecondaryColor,
                                    ),
                                  ),
                                IconButton(
                                  tooltip: 'Paste & Find',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () async {
                                    final data = await Clipboard.getData(
                                        Clipboard.kTextPlain);
                                    final text = data?.text?.trim();
                                    if (text != null && text.isNotEmpty) {
                                      _ctrl.text = text;
                                      _resolve(text);
                                    }
                                  },
                                  icon: AppIcon(AppIcons.copy,
                                      size: 16, color: primary),
                                ),
                              ],
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(11),
                              borderSide:
                                  BorderSide(color: colors.borderColorSubtle),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(11),
                              borderSide:
                                  BorderSide(color: colors.borderColorSubtle),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(11),
                              borderSide: BorderSide(color: primary, width: 1.4),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 38,
                        child: ElevatedButton.icon(
                          onPressed: _loading ? null : () => _resolve(_ctrl.text),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                            elevation: 0,
                          ),
                          icon: _loading
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : AppIcon(AppIcons.search,
                                  size: 15, color: Colors.white),
                          label: Text(
                            _loading ? '...' : 'Find',
                            style: AppTypography.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // ── Single-Row Compact Auto-Detect Strip ──
                  Row(
                    children: [
                      Expanded(
                        child: _buildDetectorChip(
                          colors: colors,
                          label: 'YT',
                          icon: AppIcons.playCircle,
                          activeColor: const Color(0xFFFF0000),
                          isSelected:
                              _detectedSource == _DetectedMusicSource.youtube,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _buildDetectorChip(
                          colors: colors,
                          label: 'YTM',
                          icon: AppIcons.play,
                          activeColor: const Color(0xFFE22D30),
                          isSelected: _detectedSource ==
                              _DetectedMusicSource.youtubeMusic,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _buildDetectorChip(
                          colors: colors,
                          label: 'Spotify',
                          icon: AppIcons.album,
                          activeColor: const Color(0xFF1DB954),
                          isSelected:
                              _detectedSource == _DetectedMusicSource.spotify,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _buildDetectorChip(
                          colors: colors,
                          label: 'Apple',
                          icon: AppIcons.musicNote,
                          activeColor: const Color(0xFFFC3C44),
                          isSelected: _detectedSource ==
                              _DetectedMusicSource.appleMusic,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _buildDetectorChip(
                          colors: colors,
                          label: 'Saavn',
                          icon: AppIcons.headphones,
                          activeColor: const Color(0xFF00B5B5),
                          isSelected:
                              _detectedSource == _DetectedMusicSource.jiosaavn,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.redAccent.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    AppIcon(AppIcons.error, size: 18, color: Colors.redAccent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // ── Compact Resolved Preview Card ──
            if (_tracks.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.cardBgColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.borderColorSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: _resolvedCover.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: _resolvedCover,
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => Container(
                                    width: 48,
                                    height: 48,
                                    color: colors.pageBgColor,
                                    child: AppIcon(AppIcons.musicNote, size: 20),
                                  ),
                                )
                              : Container(
                                  width: 48,
                                  height: 48,
                                  color: colors.pageBgColor,
                                  child: AppIcon(AppIcons.musicNote, size: 20),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (_detectedSource != null
                                              ? badgeColor
                                              : primary)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _resolvedKind == 'playlist'
                                          ? 'PLAYLIST'
                                          : 'TRACK',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: _detectedSource != null
                                            ? badgeColor
                                            : primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _resolvedSubtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: colors.textSecondaryColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _resolvedTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.outfit(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: colors.textPrimaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 34,
                            child: FilledButton.icon(
                              onPressed: () {
                                context
                                    .read<PlayerProvider>()
                                    .aniplixPlayer
                                    .loadPlaylist(
                                      MediaPlaylist(
                                        mediaItems: _tracks,
                                        playlistName: _resolvedTitle,
                                      ),
                                      idx: 0,
                                      doPlay: true,
                                    );
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: primary,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: AppIcon(AppIcons.play,
                                  size: 15, color: Colors.white),
                              label: const Text('Play All',
                                  style: TextStyle(fontSize: 12.5)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 34,
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  showBulkAddToPlaylistSheet(context, _tracks),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colors.textPrimaryColor,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                side: BorderSide(color: colors.borderColorSubtle),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: AppIcon(AppIcons.playlist,
                                  size: 15, color: colors.textPrimaryColor),
                              label: const Text('Import All',
                                  style: TextStyle(fontSize: 12.5)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              for (int i = 0;
                  i < (_showAllTracks ? _tracks.length : _tracks.length.clamp(0, 6));
                  i++)
                SongTile(
                  song: _tracks[i],
                  onTap: () {
                    context.read<PlayerProvider>().aniplixPlayer.loadPlaylist(
                          MediaPlaylist(
                            mediaItems: _tracks,
                            playlistName: _resolvedTitle,
                          ),
                          idx: i,
                          doPlay: true,
                        );
                  },
                ),
              if (_tracks.length > 6)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Center(
                    child: TextButton.icon(
                      onPressed: () =>
                          setState(() => _showAllTracks = !_showAllTracks),
                      icon: AppIcon(
                        _showAllTracks
                            ? AppIcons.chevronUp
                            : AppIcons.chevronDown,
                        size: 16,
                        color: primary,
                      ),
                      label: Text(
                        _showAllTracks
                            ? 'Show Less'
                            : 'Show All (${_tracks.length} tracks)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: primary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetectorChip({
    required AppColors colors,
    required String label,
    required IconData icon,
    required Color activeColor,
    required bool isSelected,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
      decoration: BoxDecoration(
        color: isSelected
            ? activeColor.withValues(alpha: 0.14)
            : colors.pageBgColor.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSelected ? activeColor : colors.borderColorSubtle,
          width: isSelected ? 1.4 : 1,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            icon,
            size: 15,
            color: isSelected ? activeColor : colors.textSecondaryColor,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: AppTypography.inter(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? activeColor : colors.textSecondaryColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
