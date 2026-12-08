import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/saavn_api.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class ArtistInfo {
  final String authorName;
  final String logoUrl;
  final String subscriberCount;
  final String channelId;

  ArtistInfo({
    required this.authorName,
    required this.logoUrl,
    required this.subscriberCount,
    required this.channelId,
  });
}

class SongDetails {
  final String uploadDate;
  final String viewCount;
  final String likeCount;
  final String description;
  final String videoUrl;

  SongDetails({
    required this.uploadDate,
    required this.viewCount,
    required this.likeCount,
    required this.description,
    required this.videoUrl,
  });
}

class ArtistInfoService {
  static final Map<String, ArtistInfo> _cache = {};
  static final Map<String, SongDetails> _detailsCache = {};

  static String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    if (month >= 1 && month <= 12) return months[month - 1];
    return '';
  }

  static String _formatNumberCommas(int number) {
    final str = number.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  static String _formatNumberShort(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    }
    return '$number';
  }

  /// Upgrades YouTube avatar image resolution to HD 800px
  static String _upgradeImageResolution(String url) {
    if (url.isEmpty) return url;
    final regex = RegExp(r'=s\d+-');
    if (regex.hasMatch(url)) {
      return url.replaceAll(regex, '=s800-');
    }
    return url;
  }

  /// Direct YouTube HTML search to extract Official Artist Channel ID
  static Future<String?> _searchOfficialChannelId(String candidate) async {
    try {
      // 1. Try to search using YTMusic API (much faster and highly reliable)
      try {
        final searchResults = await YTMusic().search(candidate, filter: 'artists');
        final artistsList = searchResults['artists'] as List?;
        if (artistsList != null && artistsList.isNotEmpty) {
          final firstArtist = Map<String, dynamic>.from(artistsList.first as Map);
          final browseId = firstArtist['browseId']?.toString();
          if (browseId != null && browseId.isNotEmpty) {
            return browseId;
          }
        }
      } catch (e) {
        debugPrint('[ArtistInfoService] ⚠️ YTMusic search failed for "$candidate": $e');
      }

      // 2. Fallback to HTML search
      final url = Uri.parse(
        'https://www.youtube.com/results?search_query=${Uri.encodeComponent('$candidate official channel')}',
      );
      final res = await http
          .get(
            url,
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
            },
          )
          .timeout(const Duration(seconds: 5));

      if (res.statusCode == 200) {
        final html = res.body;
        final matches = RegExp(
          r'"channelRenderer":\{"channelId":"(UC[^"]+)"',
        ).allMatches(html);
        for (final m in matches) {
          final chId = m.group(1);
          if (chId != null && chId.isNotEmpty) {
            return chId;
          }
        }
      }
    } catch (e) {
      debugPrint(
        '[ArtistInfoService] ⚠️ HTML channel search error for "$candidate": $e',
      );
    }
    return null;
  }

  /// Direct YouTube Channel HTML fetch for real Subscriber Count Text
  static Future<String> _fetchSubscriberText(String channelId) async {
    if (channelId.isEmpty) return '';
    try {
      final url = Uri.parse('https://www.youtube.com/channel/$channelId');
      final res = await http
          .get(
            url,
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
            },
          )
          .timeout(const Duration(seconds: 5));

      if (res.statusCode == 200) {
        final html = res.body;
        final m1 = RegExp(
          r'"subscriberCountText":\{"accessibility":\{"accessibilityData":\{"label":"([^"]+)"',
          caseSensitive: false,
        ).firstMatch(html);
        if (m1 != null && m1.group(1) != null) return m1.group(1)!;

        final m2 = RegExp(
          r'"subscriberCountText":\{"simpleText":"([^"]+)"',
          caseSensitive: false,
        ).firstMatch(html);
        if (m2 != null && m2.group(1) != null) return m2.group(1)!;

        final m3 = RegExp(
          r'"metadataParts":\[\{"text":\{"content":"([^"]*subscriber[^"]*)"',
          caseSensitive: false,
        ).firstMatch(html);
        if (m3 != null && m3.group(1) != null) return m3.group(1)!;
      }
    } catch (e) {
      debugPrint(
        '[ArtistInfoService] ⚠️ Error fetching subscriber text for "$channelId": $e',
      );
    }
    return '';
  }

  /// Fetches single artist info with direct subscriber count & Saavn + YTMusic fallback parsing
  static Future<ArtistInfo?> _getSingleArtistInfo(
    String videoId,
    String artistName,
  ) async {
    final cleanArtist = artistName
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .trim();
    if (cleanArtist.isEmpty) return null;
    final cacheKey = '$videoId-$cleanArtist';

    if (_cache.containsKey(cacheKey) &&
        _cache[cacheKey]!.subscriberCount.isNotEmpty) {
      return _cache[cacheKey];
    }

    // 1. Try Saavn API first for logo & info (fast, reliable for Indian & Global artists)
    try {
      final saavnRes = await SaavnAPI().fetchArtistResults(cleanArtist);
      if (saavnRes.isNotEmpty) {
        final first = saavnRes.first;
        final name = first['name']?.toString() ?? cleanArtist;
        final image = first['image']?.toString() ?? first['primaryImage']?.toString() ?? '';
        final subCount = first['followerCount']?.toString() ?? first['subscribers']?.toString() ?? 'Artist';

        final info = ArtistInfo(
          authorName: name,
          logoUrl: image.isNotEmpty ? formatImgURL(image, ImageQuality.high) : '',
          subscriberCount: subCount.endsWith('subscribers') || subCount.endsWith('followers') || subCount == 'Artist'
              ? subCount
              : '$subCount followers',
          channelId: first['artistId']?.toString() ?? first['id']?.toString() ?? cleanArtist,
        );
        _cache[cacheKey] = info;
        debugPrint('[ArtistInfoService] 🎉 Saavn resolved artist: "${info.authorName}" -> Logo: "${info.logoUrl}"');
        return info;
      }
    } catch (e) {
      debugPrint('[ArtistInfoService] ⚠️ Saavn artist lookup error for "$cleanArtist": $e');
    }

    // 2. Try YouTube / YTMusic lookup
    YoutubeExplode? yt;
    try {
      yt = YoutubeExplode();
      String? channelId = await _searchOfficialChannelId(cleanArtist);

      final isRawYtId = videoId.isNotEmpty &&
          !videoId.startsWith('jiosaavn_') &&
          !videoId.startsWith('file://') &&
          !videoId.contains('/');

      if ((channelId == null || channelId.isEmpty) && isRawYtId) {
        try {
          final video = await yt.videos
              .get(videoId)
              .timeout(const Duration(seconds: 5));
          channelId = video.channelId.value;
        } catch (_) {}
      }

      if (channelId != null && channelId.isNotEmpty) {
        final channel = await yt.channels
            .get(channelId)
            .timeout(const Duration(seconds: 5));
        String subText = await _fetchSubscriberText(channelId);

        if (subText.isEmpty &&
            channel.subscribersCount != null &&
            channel.subscribersCount! > 0) {
          final count = channel.subscribersCount!;
          if (count >= 1000000) {
            subText = '${(count / 1000000).toStringAsFixed(2)}M subscribers';
          } else if (count >= 1000) {
            subText = '${(count / 1000).toStringAsFixed(1)}K subscribers';
          } else {
            subText = '$count subscribers';
          }
        }

        final hdLogoUrl = _upgradeImageResolution(channel.logoUrl);
        final cleanTitle = channel.title
            .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
            .trim();

        final info = ArtistInfo(
          authorName: cleanTitle.isNotEmpty ? cleanTitle : cleanArtist,
          logoUrl: hdLogoUrl,
          subscriberCount: subText,
          channelId: channelId,
        );

        _cache[cacheKey] = info;
        debugPrint(
          '[ArtistInfoService] 🎉 Resolved Single Artist -> Name: "${info.authorName}", Subs: "${info.subscriberCount}", Logo: "${info.logoUrl}"',
        );
        yt.close();
        return info;
      }
    } catch (e) {
      yt?.close();
      debugPrint(
        '[ArtistInfoService] ⚠️ Error resolving single artist "$cleanArtist": $e',
      );
    }

    // 3. Fallback: Always return clean ArtistInfo object so UI never hangs or shows empty
    final fallbackInfo = ArtistInfo(
      authorName: cleanArtist,
      logoUrl: '',
      subscriberCount: tr.tArtistProfile,
      channelId: cleanArtist,
    );
    _cache[cacheKey] = fallbackInfo;
    return fallbackInfo;
  }

  /// Fetches real YouTube Artist Logo & Subscriber count for all artists in a track (Multi-artist support)
  static Future<List<ArtistInfo>> getMultiArtistInfo(
    String videoId,
    String artistName,
  ) async {
    final cleanArtist = artistName
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .trim();
    if (cleanArtist.isEmpty) return [];

    debugPrint(
      '[ArtistInfoService] 🔍 Requesting Multi-Artist Info for: "$cleanArtist"',
    );

    final splitList = cleanArtist
        .split(
          RegExp(r'[,&]|\s+ft\.?|\s+feat\.?|\s+x\s+', caseSensitive: false),
        )
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e.toLowerCase() != 'unknown artist')
        .toList();

    if (splitList.isEmpty) {
      splitList.add(cleanArtist);
    }

    final results = <ArtistInfo>[];

    for (final artist in splitList) {
      final info = await _getSingleArtistInfo(videoId, artist);
      if (info != null) {
        results.add(info);
      }
    }

    if (results.isEmpty) {
      final fallback = await _getSingleArtistInfo(videoId, cleanArtist);
      if (fallback != null) results.add(fallback);
    }

    debugPrint(
      '[ArtistInfoService] 🎉 Multi-Artist Fetch Complete -> Total Artists: ${results.length}',
    );
    return results;
  }

  /// Fetches single artist info (logo, subscriber count, channelId) by artist name
  static Future<ArtistInfo?> fetchArtistInfo(String artistName) async {
    final list = await getMultiArtistInfo('', artistName);
    if (list.isNotEmpty) return list.first;
    return null;
  }

  /// Fetches complete YouTube Song Details (Published Date, Views, Likes, Description) matching SimpMusic
  static Future<SongDetails?> getSongDetails(String videoId) async {
    if (videoId.isEmpty) return null;
    if (_detailsCache.containsKey(videoId)) {
      return _detailsCache[videoId];
    }

    YoutubeExplode? yt;
    try {
      yt = YoutubeExplode();
      final video = await yt.videos
          .get(videoId)
          .timeout(const Duration(seconds: 6));

      final uploadDt = video.uploadDate ?? video.publishDate;
      final dateStr = uploadDt != null
          ? tr.tPublishedOn(_monthName(uploadDt.month), '${uploadDt.day}', '${uploadDt.year}')
          : '';

      final viewsFormatted =
          '${_formatNumberCommas(video.engagement.viewCount)} views';
      final likesCount = video.engagement.likeCount;
      final dislikesCount = video.engagement.dislikeCount ?? 0;

      String likesText = '';
      if (likesCount != null && likesCount > 0) {
        likesText = '${_formatNumberShort(likesCount)} Likes';
        if (dislikesCount > 0) {
          likesText += ' • ${_formatNumberShort(dislikesCount)} Dislikes';
        }
      }

      final details = SongDetails(
        uploadDate: dateStr,
        viewCount: viewsFormatted,
        likeCount: likesText,
        description: video.description,
        videoUrl: 'https://youtu.be/$videoId',
      );

      _detailsCache[videoId] = details;
      debugPrint(
        '[ArtistInfoService] ✅ SongDetails Loaded for $videoId: Date="${details.uploadDate}", Views="${details.viewCount}", Likes="${details.likeCount}"',
      );
      yt.close();
      return details;
    } catch (e) {
      yt?.close();
      debugPrint(
        '[ArtistInfoService] ⚠️ Failed fetching song details for "$videoId": $e',
      );
    }
    return null;
  }
}
