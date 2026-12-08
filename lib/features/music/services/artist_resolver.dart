import 'package:flutter/material.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/pages/details/artist_detail_page.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/saavn_api.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';

/// ONE place that turns "something that points at an artist" (a name from the
/// Now Playing title, a song's artist string, a YouTube channel id, a Saavn
/// token, a YouTube Music browseId, a library entry...) into an [ArtistModel]
/// whose `source` / `sourceId` the artist page can actually load.
///
/// Root cause of bug #2 (artist opens from Search but not from Now Playing, the
/// 3-dot menu, the artists card, ...): every entry point built the
/// [ArtistModel] by hand with different rules. Search results carry real ids
/// (Saavn token / YouTube channel id) so they worked; the others passed only a
/// NAME as `sourceId` and often the WRONG `source` (Now Playing hard-coded
/// `saavn` even for YouTube songs). The page then had to guess the artist from
/// the name, and its YouTube-Music name lookup was broken
/// (`YTMusic().search(..)['artists']` is always null because `search` returns
/// `{sections, continuation}`; only `searchYtm(type:'artists')` returns
/// `artists`), so nothing was ever resolved and the page stayed empty.
class ArtistResolver {
  ArtistResolver._();

  /// Overridable in tests. Each returns the raw result list of an artist search.
  @visibleForTesting
  static Future<List<Map>> Function(String query) saavnArtistSearch = (q) async {
    final res = await SaavnAPI().fetchArtistResults(q);
    return res.whereType<Map>().toList();
  };

  @visibleForTesting
  static Future<List<Map>> Function(String query) ytmArtistSearch = (q) async {
    final res = await YTMusic().searchYtm(q, type: 'artists');
    final list = res?['artists'];
    if (list is List) return list.whereType<Map>().toList();
    return <Map>[];
  };

  static final Map<String, ArtistModel> _cache = {};

  @visibleForTesting
  static void clearCache() => _cache.clear();

  // ───────────────────────── id helpers ─────────────────────────

  static final RegExp _ytmIdRe = RegExp(r'(UC[\w-]{20,}|MPLA[\w-]{6,}|FEmusic_[\w]+)');

  /// A YouTube channel id / YouTube Music artist browseId found in [s]
  /// (plain id, `youtube<id>` or a channel URL), else null.
  static String? extractYtId(String? s) {
    if (s == null || s.isEmpty) return null;
    final m = _ytmIdRe.firstMatch(s.replaceAll('youtube', ''));
    return m?.group(1);
  }

  static String normalizeName(String s) {
    var v = s.toLowerCase();
    v = v.replaceAll(RegExp(r'\s*-\s*topic$'), '');
    v = v.replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), ' ');
    v = v.replaceAll(RegExp(r'[^a-z0-9\u00C0-\uFFFF ]'), ' ');
    return v.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// A Saavn artist token/id looks like `LlRWpHzy3Hk_` or `459320`; it must not
  /// be the artist's own name.
  static bool looksLikeSaavnToken(String id, String name) {
    final t = id.trim();
    if (t.isEmpty || t.contains(' ')) return false;
    if (normalizeName(t) == normalizeName(name)) return false;
    return RegExp(r'^\d{3,}$').hasMatch(t) || RegExp(r'^[A-Za-z0-9_\-]{8,14}$').hasMatch(t) && !t.contains('.');
  }

  static Map? _bestByName(List<Map> results, String name, String nameKey) {
    final want = normalizeName(name);
    if (want.isEmpty || results.isEmpty) return null;
    Map? contains;
    for (final r in results) {
      final got = normalizeName((r[nameKey] ?? r['title'] ?? r['name'] ?? '').toString());
      if (got.isEmpty) continue;
      if (got == want) return r; // exact
      if (contains == null && (got.contains(want) || want.contains(got))) contains = r;
    }
    return contains;
  }

  /// Browse id of the artist called [name] in the song's own `artists_map`
  /// / `artistsID` extras (YouTube Music songs carry them), if any.
  static String? _idFromSongExtras(MediaItemModel? song, String name) {
    final extras = song?.extras;
    if (extras == null) return null;
    final want = normalizeName(name);
    final map = extras['artists_map'];
    if (map is List) {
      for (final a in map) {
        if (a is Map) {
          final n = normalizeName((a['name'] ?? '').toString());
          final id = extractYtId((a['browseId'] ?? a['id'] ?? (a['endpoint'] is Map ? a['endpoint']['browseId'] : null))?.toString());
          if (id != null && n == want) return id;
        }
      }
    }
    final ids = extras['artistsID'];
    final names = (song?.artist ?? '').split(RegExp(r'[,&]')).map((e) => normalizeName(e)).toList();
    if (ids is List && ids.length == names.length) {
      final i = names.indexOf(want);
      if (i >= 0) return extractYtId(ids[i]?.toString());
    }
    return null;
  }

  // ───────────────────────── resolver ─────────────────────────

  /// Resolves [seed] to a loadable artist. Never throws; on failure returns
  /// [seed] unchanged (the page then shows its normal error / retry state).
  ///
  /// [song] (optional) = the song the artist was opened from; its source and
  /// ids are the best hint when only a name is known. [hintId] = any extra id
  /// the caller has (e.g. a channel id from the artist-info card).
  static Future<ArtistModel> resolve(ArtistModel seed, {MediaItemModel? song, String? hintId}) async {
    try {
      // Already carries content (library collections): nothing to resolve.
      if (seed.songs.isNotEmpty && seed.albums.isNotEmpty) return seed;

      final src = seed.source.toLowerCase();
      final songSrc = (song?.extras?['source']?.toString() ?? '').toLowerCase();

      // 1. real ids win ---------------------------------------------------
      final ytId = extractYtId(seed.sourceId) ?? extractYtId(seed.sourceURL) ?? extractYtId(hintId);
      if (src == 'saavn' && looksLikeSaavnToken(seed.sourceId, seed.name)) return seed;
      if (src == 'saavn' && seed.sourceURL.isNotEmpty && seed.sourceURL.contains('jiosaavn.com')) return seed;
      if (src == 'ytm' && ytId != null) return seed.copyWith(sourceId: ytId);
      if (src == 'youtube' && ytId != null && (extractYtId(seed.sourceId) != null)) return seed; // explicit channel from a search
      final idFromSong = _idFromSongExtras(song, seed.name);
      if (idFromSong != null) {
        return seed.copyWith(source: 'ytm', sourceId: idFromSong, sourceURL: 'https://music.youtube.com/channel/$idFromSong');
      }

      // 2. name only: look the artist up in the right engine ----------------
      final name = seed.name.replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '').trim();
      if (name.isEmpty) return seed;
      final prefersSaavn = songSrc == 'saavn' || (songSrc.isEmpty && (src == 'saavn' || src == 'local'));
      final cacheKey = '${prefersSaavn ? 's' : 'y'}|${normalizeName(name)}';
      final cached = _cache[cacheKey];
      if (cached != null) {
        return seed.copyWith(
          source: cached.source,
          sourceId: cached.sourceId,
          sourceURL: cached.sourceURL,
          imageUrl: seed.imageUrl.isNotEmpty ? seed.imageUrl : cached.imageUrl,
        );
      }

      final order = prefersSaavn ? const ['saavn', 'ytm'] : const ['ytm', 'saavn'];
      for (final engine in order) {
        final found = engine == 'saavn' ? await lookupSaavn(name) : await lookupYtm(name);
        if (found != null) {
          _cache[cacheKey] = found;
          return seed.copyWith(
            source: found.source,
            sourceId: found.sourceId,
            sourceURL: found.sourceURL,
            imageUrl: seed.imageUrl.isNotEmpty ? seed.imageUrl : found.imageUrl,
          );
        }
      }
      // 3. a YouTube channel id handed in by the caller is the last resort.
      if (ytId != null) {
        return seed.copyWith(source: 'youtube', sourceId: ytId, sourceURL: 'https://www.youtube.com/channel/$ytId');
      }
    } catch (e) {
      debugPrint('[ArtistResolver] resolve failed for "${seed.name}": $e');
    }
    return seed;
  }

  static Future<ArtistModel?> lookupSaavn(String name) async {
    try {
      final res = await saavnArtistSearch(name);
      final best = _bestByName(res, name, 'title');
      if (best == null) return null;
      final token = (best['artistId'] ?? best['artistToken'] ?? best['id'])?.toString() ?? '';
      if (token.isEmpty) return null;
      return ArtistModel(
        name: (best['title'] ?? name).toString(),
        imageUrl: (best['image'] ?? '').toString(),
        source: 'saavn',
        sourceId: token,
        sourceURL: (best['perma_url'] ?? '').toString(),
      );
    } catch (e) {
      debugPrint('[ArtistResolver] Saavn lookup failed: $e');
      return null;
    }
  }

  static Future<ArtistModel?> lookupYtm(String name) async {
    try {
      final res = await ytmArtistSearch(name);
      final best = _bestByName(res, name, 'title');
      if (best == null) return null;
      final id = extractYtId((best['browseId'] ?? '').toString());
      if (id == null) return null;
      return ArtistModel(
        name: (best['title'] ?? name).toString(),
        imageUrl: (best['thumbnail'] ?? '').toString(),
        source: 'ytm',
        sourceId: id,
        sourceURL: 'https://music.youtube.com/channel/$id',
      );
    } catch (e) {
      debugPrint('[ArtistResolver] YouTube Music lookup failed: $e');
      return null;
    }
  }
}

/// The single way every screen opens an artist profile.
class ArtistNavigator {
  ArtistNavigator._();

  /// From a song (Now Playing title, options sheet, queue...). [artistName]
  /// overrides `song.artist` (used when a song has several artists).
  static Future<void> openForSong(
    BuildContext context,
    MediaItemModel song, {
    String? artistName,
    String imageUrl = '',
    String? hintId,
  }) {
    final raw = (artistName ?? song.artist ?? '').trim();
    final songSource = song.extras?['source']?.toString() ?? '';
    return _push(
      context,
      ArtistModel(
        name: raw,
        imageUrl: imageUrl.isNotEmpty ? imageUrl : '',
        source: songSource.isEmpty ? 'youtube' : songSource,
        sourceId: raw,
        sourceURL: '',
      ),
      song: song,
      hintId: hintId,
    );
  }

  /// From an already-built model (search result, chart card, library chip...).
  static Future<void> openModel(BuildContext context, ArtistModel artist, {MediaItemModel? song}) =>
      _push(context, artist, song: song);

  static Future<void> _push(BuildContext context, ArtistModel seed, {MediaItemModel? song, String? hintId}) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ArtistDetailPage(artist: seed, song: song, hintId: hintId),
      ),
    );
  }
}
