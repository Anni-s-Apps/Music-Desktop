import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// Pure (network-free) helpers for the Genius lyrics provider.
///
/// Genius song pages render the lyrics inside one or more
/// `<div data-lyrics-container="true">` blocks. Lines are separated by `<br>`,
/// annotated fragments are wrapped in `<a>`/`<span>` elements (their text is
/// real lyric text and is kept), and the block also carries non-lyric UI such
/// as the contributors/translations header (`data-exclude-from-selection`).
class GeniusLyricsParser {
  GeniusLyricsParser._();

  /// Extracts the plain lyric text from a Genius song page. Returns `null`
  /// when the page has no lyrics (blocked page, instrumental, layout change).
  static String? parseSongPage(String htmlSource) {
    if (htmlSource.isEmpty) return null;
    final dom.Document doc = html_parser.parse(htmlSource);
    final containers = doc.querySelectorAll('[data-lyrics-container="true"]');
    if (containers.isEmpty) return null;

    final StringBuffer buf = StringBuffer();
    for (final c in containers) {
      // Skip containers nested in another container (text would be doubled).
      dom.Element? p = c.parent;
      bool nested = false;
      while (p != null) {
        if (p.attributes['data-lyrics-container'] == 'true') {
          nested = true;
          break;
        }
        p = p.parent;
      }
      if (nested) continue;
      _collect(c, buf);
      buf.write('\n');
    }
    return cleanLyrics(buf.toString());
  }

  static void _collect(dom.Node node, StringBuffer out) {
    if (node is dom.Text) {
      out.write(node.text);
      return;
    }
    if (node is dom.Element) {
      if (node.attributes['data-exclude-from-selection'] == 'true') return;
      final tag = node.localName;
      if (tag == 'br') {
        out.write('\n');
        return;
      }
      if (tag == 'script' || tag == 'style' || tag == 'svg' || tag == 'button') {
        return;
      }
    }
    for (final child in node.nodes) {
      _collect(child, out);
    }
  }

  /// Normalises raw extracted text: trims lines, drops `[Verse 1]` style
  /// section headers, collapses runs of blank lines.
  static String? cleanLyrics(String raw) {
    final lines = raw.replaceAll('\r', '').split('\n').map((l) => l.replaceAll('\u00A0', ' ').trim());
    final List<String> out = [];
    final header = RegExp(r'^\[[^\]]{0,80}\]$');
    for (final line in lines) {
      if (header.hasMatch(line)) {
        // keep a paragraph break where a section header was
        if (out.isNotEmpty && out.last.isNotEmpty) out.add('');
        continue;
      }
      if (line.isEmpty) {
        if (out.isNotEmpty && out.last.isNotEmpty) out.add('');
        continue;
      }
      out.add(line);
    }
    while (out.isNotEmpty && out.last.isEmpty) {
      out.removeLast();
    }
    final text = out.join('\n').trim();
    if (text.length < 20) return null; // not real lyrics
    return text;
  }

  static String _norm(String s) {
    var v = s.toLowerCase();
    v = v.replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), ' '); // "(From "X")", "[Remix]"
    v = v.replaceAll(RegExp(r'[^a-z0-9\u0900-\u097F\u00C0-\uFFFF ]'), ' ');
    return v.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Picks the best *song* hit from a Genius `/api/search/multi` (or
  /// `/api/search/song`) response. Hits that are not songs (artists, albums,
  /// articles, lyric-line matches for other songs) are ignored, and a hit
  /// whose title does not resemble [title] is rejected so we never show the
  /// lyrics of a different song. Returns the result map (has `url`, `id`).
  static Map<String, dynamic>? pickSongHit(dynamic searchJson, String title, String artist) {
    if (searchJson is! Map) return null;
    final sections = searchJson['response']?['sections'];
    if (sections is! List) return null;
    final wantTitle = _norm(title);
    final wantArtist = _norm(artist);
    if (wantTitle.isEmpty) return null;

    Map<String, dynamic>? best;
    int bestScore = 0;
    for (final sec in sections) {
      final hits = sec is Map ? sec['hits'] : null;
      if (hits is! List) continue;
      for (final hit in hits) {
        if (hit is! Map) continue;
        final type = hit['type']?.toString() ?? (sec['type']?.toString() ?? '');
        if (type != 'song') continue;
        final result = hit['result'];
        if (result is! Map) continue;
        final url = result['url']?.toString();
        if (url == null || url.isEmpty || !url.contains('genius.com')) continue;
        if (result['lyrics_state'] != null && result['lyrics_state'] != 'complete') continue;

        final gTitle = _norm((result['title'] ?? result['full_title'] ?? '').toString());
        final gArtist = _norm((result['primary_artist']?['name'] ?? result['artist_names'] ?? '').toString());
        final gAllArtists = _norm((result['artist_names'] ?? '').toString());

        int score = 0;
        if (gTitle == wantTitle) {
          score += 100;
        } else if (gTitle.isNotEmpty && (gTitle.contains(wantTitle) || wantTitle.contains(gTitle))) {
          score += 60;
        } else {
          continue; // title does not match: different song
        }
        if (wantArtist.isNotEmpty) {
          final tokens = wantArtist.split(' ').where((t) => t.length > 2);
          final hay = '$gArtist $gAllArtists';
          if (gArtist == wantArtist || hay.contains(wantArtist)) {
            score += 50;
          } else if (tokens.any((t) => hay.contains(t))) {
            score += 25;
          }
        }
        if (score > bestScore) {
          bestScore = score;
          best = Map<String, dynamic>.from(result);
        }
      }
    }
    return best;
  }
}
