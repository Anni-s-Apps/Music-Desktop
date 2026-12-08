import 'dart:convert';
import 'package:html_unescape/html_unescape.dart';
import 'package:desktop_music_player/features/music/models/album_model.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/models/playlist_model.dart';

/// One tappable thing in an "About" shelf (similar artist, playlist, video...).
class ArtistExtraItem {
  final String title;
  final String subtitle;
  final String imageUrl;

  /// YouTube Music: browseId / videoId. Saavn: token/id.
  final String id;
  final String source; // 'ytm' | 'saavn'
  final String url;
  final ArtistModel? artist;
  final AlbumModel? album;
  final PlaylistOnlModel? playlist;

  const ArtistExtraItem({
    required this.title,
    this.subtitle = '',
    this.imageUrl = '',
    this.id = '',
    this.source = '',
    this.url = '',
    this.artist,
    this.album,
    this.playlist,
  });
}

class ArtistExtraSection {
  final String title;

  /// 'artist' | 'playlist' | 'album' | 'video'
  final String kind;
  final List<ArtistExtraItem> items;
  const ArtistExtraSection({required this.title, required this.kind, required this.items});
}

/// Everything real we could read about an artist beyond songs/albums. Fields
/// that the source did not return stay empty and the UI hides them.
class ArtistExtras {
  final String bio;
  final String subscribers; // YouTube: "65.6 lakh"
  final String monthlyListeners; // YouTube Music: "65.5 crore monthly audience"
  final String followers; // Saavn follower_count (formatted)
  final String listeners; // Saavn fan_count (formatted)
  final bool verified;
  final String language;
  final String type; // singer, composer ...
  final String born;
  final Map<String, String> links; // label -> url
  final List<ArtistExtraSection> sections;

  const ArtistExtras({
    this.bio = '',
    this.subscribers = '',
    this.monthlyListeners = '',
    this.followers = '',
    this.listeners = '',
    this.verified = false,
    this.language = '',
    this.type = '',
    this.born = '',
    this.links = const {},
    this.sections = const [],
  });

  static const empty = ArtistExtras();

  bool get isEmpty =>
      bio.isEmpty &&
      subscribers.isEmpty &&
      monthlyListeners.isEmpty &&
      followers.isEmpty &&
      listeners.isEmpty &&
      language.isEmpty &&
      type.isEmpty &&
      born.isEmpty &&
      links.isEmpty &&
      sections.isEmpty;

  static final HtmlUnescape _u = HtmlUnescape();

  static String _clean(dynamic v) => v == null ? '' : _u.convert(v.toString()).trim();

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// 1234567 -> "1.2M"
  static String compact(dynamic v) {
    final n = int.tryParse(v?.toString().replaceAll(',', '') ?? '');
    if (n == null || n <= 0) return '';
    String trim(double v) => v.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
    if (n >= 1000000) return '${trim(n / 1000000)}M';
    if (n >= 1000) return '${trim(n / 1000)}K';
    return '$n';
  }

  /// Saavn bio comes as a JSON string: [{"text": "...", "title": "...", "sequence": 1}, ...]
  static String parseSaavnBio(dynamic raw) {
    if (raw == null) return '';
    final s = raw.toString().trim();
    if (s.isEmpty) return '';
    try {
      final decoded = jsonDecode(s);
      if (decoded is List) {
        final parts = <String>[];
        for (final e in decoded) {
          if (e is Map) {
            final t = _clean(e['text']);
            if (t.isEmpty) continue;
            final head = _clean(e['title']);
            parts.add(head.isNotEmpty && head.toLowerCase() != 'bio' ? '$head\n$t' : t);
          }
        }
        return parts.join('\n\n').replaceAll(RegExp(r'<[^>]+>'), '').trim();
      }
    } catch (_) {}
    return _clean(s).replaceAll(RegExp(r'<[^>]+>'), '').trim();
  }

  // ───────────────────────── YouTube Music ─────────────────────────

  /// [res] = `YTMusic().getArtistFull(...)`.
  factory ArtistExtras.fromYtm(Map res) {
    final sections = <ArtistExtraSection>[];
    final raw = res['extraSections'];
    if (raw is List) {
      for (final sec in raw) {
        if (sec is! Map) continue;
        final kind = sec['kind']?.toString() ?? '';
        final items = <ArtistExtraItem>[];
        for (final it in (sec['items'] as List? ?? const [])) {
          if (it is! Map) continue;
          final title = _clean(it['title']);
          final image = it['thumbnail']?.toString() ?? '';
          final subtitle = _clean(it['subtitle']);
          if (kind == 'video') {
            items.add(ArtistExtraItem(title: title, subtitle: subtitle, imageUrl: image, id: it['videoId']?.toString() ?? '', source: 'ytm'));
          } else if (kind == 'artist') {
            final id = it['browseId']?.toString() ?? '';
            items.add(ArtistExtraItem(
              title: title,
              subtitle: subtitle,
              imageUrl: image,
              id: id,
              source: 'ytm',
              artist: ArtistModel(
                name: title,
                imageUrl: image,
                source: 'ytm',
                sourceId: id,
                sourceURL: 'https://music.youtube.com/channel/$id',
              ),
            ));
          } else if (kind == 'playlist') {
            items.add(ArtistExtraItem(title: title, subtitle: subtitle, imageUrl: image, id: it['browseId']?.toString() ?? '', source: 'ytm'));
          }
        }
        if (items.isNotEmpty) {
          sections.add(ArtistExtraSection(title: sec['title']?.toString() ?? '', kind: kind, items: items));
        }
      }
    }
    return ArtistExtras(
      bio: _clean(res['description']),
      subscribers: _clean(res['subscribers']),
      monthlyListeners: _clean(res['monthlyListeners']),
      sections: sections,
    );
  }

  // ───────────────────────── JioSaavn ─────────────────────────

  /// [res] = `SaavnAPI().fetchArtistDetails(...)`.
  factory ArtistExtras.fromSaavn(Map res) {
    final raw = res['raw'] is Map ? res['raw'] as Map : const {};
    final sections = <ArtistExtraSection>[];

    final singles = saavnMap2Albums({'Albums': res['singles'] ?? []});
    if (singles.isNotEmpty) {
      sections.add(ArtistExtraSection(
        title: 'Singles',
        kind: 'album',
        items: singles
            .map((a) => ArtistExtraItem(title: a.name, subtitle: a.artists, imageUrl: a.imageURL, id: a.sourceId, source: 'saavn', album: a))
            .toList(),
      ));
    }
    final latest = saavnMap2Albums({'Albums': res['latestRelease'] ?? []});
    if (latest.isNotEmpty) {
      sections.add(ArtistExtraSection(
        title: 'Latest releases',
        kind: 'album',
        items: latest
            .map((a) => ArtistExtraItem(title: a.name, subtitle: a.artists, imageUrl: a.imageURL, id: a.sourceId, source: 'saavn', album: a))
            .toList(),
      ));
    }
    final playlists = saavnMap2Playlists({'Playlists': res['playlists'] ?? []});
    if (playlists.isNotEmpty) {
      sections.add(ArtistExtraSection(
        title: 'Playlists',
        kind: 'playlist',
        items: playlists
            .map((p) => ArtistExtraItem(title: p.name, subtitle: p.artists, imageUrl: p.imageURL, id: p.sourceId, source: 'saavn', playlist: p))
            .toList(),
      ));
    }
    final similar = saavnMap2Artists({'Artists': res['similarArtists'] ?? []});
    if (similar.isNotEmpty) {
      sections.add(ArtistExtraSection(
        title: 'Similar artists',
        kind: 'artist',
        items: similar
            .map((a) => ArtistExtraItem(title: a.name, subtitle: a.description ?? '', imageUrl: a.imageUrl, id: a.sourceId, source: 'saavn', artist: a))
            .toList(),
      ));
    }

    final links = <String, String>{};
    void addLink(String label, dynamic v) {
      final s = v?.toString().trim() ?? '';
      if (s.isEmpty) return;
      links[label] = s.startsWith('http') ? s : 'https://$s';
    }

    addLink('Wikipedia', raw['wiki']);
    addLink('Facebook', raw['fb']);
    addLink('Twitter', raw['twitter']);

    final langRaw = _clean(raw['dominantLanguage']);
    return ArtistExtras(
      bio: parseSaavnBio(raw['bio']),
      followers: compact(raw['follower_count']),
      listeners: compact(raw['fan_count']),
      verified: raw['isVerified'] == true,
      language: langRaw.toLowerCase() == 'unknown' ? '' : _cap(langRaw),
      type: _cap(_clean(raw['dominantType'])),
      born: _clean(raw['dob']),
      links: links,
      sections: sections,
    );
  }
}
