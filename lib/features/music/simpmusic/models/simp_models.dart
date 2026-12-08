class SimpThumbnail {
  final String url;
  final int? width;
  final int? height;

  const SimpThumbnail({required this.url, this.width, this.height});

  factory SimpThumbnail.fromJson(Map<String, dynamic> json) {
    String rawUrl = json['url']?.toString() ?? '';
    if (rawUrl.contains('-dcl')) {
      rawUrl = rawUrl.replaceAll(RegExp(r'-dcl[A-Za-z0-9_-]+'), '');
    }
    return SimpThumbnail(
      url: rawUrl,
      width: json['width'] is int ? json['width'] : null,
      height: json['height'] is int ? json['height'] : null,
    );
  }
}

class SimpArtist {
  final String name;
  final String? id;

  const SimpArtist({required this.name, this.id});
}

class SimpAlbum {
  final String name;
  final String? id;

  const SimpAlbum({required this.name, this.id});
}

class SimpContent {
  final String title;
  final String? videoId;
  final String? playlistId;
  final String? browseId;
  final String subtitle;
  final List<SimpThumbnail> thumbnails;
  final bool isExplicit;

  const SimpContent({
    required this.title,
    this.videoId,
    this.playlistId,
    this.browseId,
    this.subtitle = '',
    this.thumbnails = const [],
    this.isExplicit = false,
  });

  String get primaryImage {
    if (thumbnails.isNotEmpty) return thumbnails.last.url;
    if (videoId != null && videoId!.isNotEmpty) {
      return 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';
    }
    return '';
  }
}

class SimpHomeItem {
  final String title;
  final String? subtitle;
  final String? channelId;
  final int? numItemsPerColumn;
  final List<SimpThumbnail> thumbnails;
  final List<SimpContent> contents;

  const SimpHomeItem({
    required this.title,
    this.subtitle,
    this.channelId,
    this.numItemsPerColumn,
    this.thumbnails = const [],
    this.contents = const [],
  });

  bool get isColumnGrid {
    if (numItemsPerColumn != null && numItemsPerColumn! > 1) return true;
    final lower = title.toLowerCase();
    return lower.contains("quick picks") ||
        lower.contains("start radio") ||
        lower.contains("song mixes") ||
        lower.contains("mixed for you") ||
        lower.contains("speed dial");
  }
}

class SimpItemArtist {
  final String rank;
  final String title;
  final String subscribers;
  final String thumbnail;
  final String? browseId;

  const SimpItemArtist({
    required this.rank,
    required this.title,
    required this.subscribers,
    required this.thumbnail,
    this.browseId,
  });
}

class SimpItemVideo {
  final String rank;
  final String title;
  final String views;
  final String artist;
  final String thumbnail;
  final String videoId;

  const SimpItemVideo({
    required this.rank,
    required this.title,
    required this.views,
    required this.artist,
    required this.thumbnail,
    required this.videoId,
  });
}

class SimpChart {
  final List<SimpItemVideo> topVideos;
  final List<SimpItemArtist> topArtists;

  const SimpChart({
    this.topVideos = const [],
    this.topArtists = const [],
  });
}

class SimpMoodItem {
  final String title;
  final String params;
  final String? browseId;

  const SimpMoodItem({
    required this.title,
    required this.params,
    this.browseId,
  });
}

class SimpMoodAndGenres {
  final List<SimpMoodItem> moodsMoments;
  final List<SimpMoodItem> genres;

  const SimpMoodAndGenres({
    this.moodsMoments = const [],
    this.genres = const [],
  });

  bool get isEmpty => moodsMoments.isEmpty && genres.isEmpty;
  bool get isNotEmpty => !isEmpty;
}

