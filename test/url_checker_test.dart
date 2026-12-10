import 'package:flutter_test/flutter_test.dart';

import 'package:desktop_music_player/features/music/utils/url_checker.dart';

void main() {
  group('isYoutubeLink', () {
    test('detects youtube.com and youtu.be links', () {
      expect(isYoutubeLink('https://www.youtube.com/watch?v=abc'), isTrue);
      expect(isYoutubeLink('https://youtu.be/abc'), isTrue);
      expect(isYoutubeLink('https://open.spotify.com/track/xyz'), isFalse);
    });
  });

  group('extractVideoId', () {
    test('extracts id from watch and short URLs', () {
      expect(extractVideoId('https://www.youtube.com/watch?v=abc123'),
          'abc123');
      expect(extractVideoId('https://youtu.be/abc123'), 'abc123');
    });

    test('returns null for non-YouTube URLs', () {
      expect(extractVideoId('https://open.spotify.com/track/xyz'), isNull);
    });
  });

  group('isSpotifyUrl', () {
    test('classifies track, playlist and album URLs', () {
      expect(isSpotifyUrl('https://open.spotify.com/track/xyz')['type'],
          'track');
      expect(isSpotifyUrl('https://open.spotify.com/playlist/xyz')['type'],
          'playlist');
      expect(isSpotifyUrl('https://open.spotify.com/album/xyz')['type'],
          'album');
    });

    test('rejects other hosts and short paths', () {
      expect(isSpotifyUrl('https://example.com/track/xyz')['isSpotify'],
          isFalse);
      expect(isSpotifyUrl('https://open.spotify.com/track')['isSpotify'],
          isFalse);
    });
  });

  group('spotify id extractors', () {
    test('extract matching ids only', () {
      expect(extractSpotifyTrackId('https://open.spotify.com/track/xyz'),
          'xyz');
      expect(extractSpotifyTrackId('https://open.spotify.com/playlist/xyz'),
          isNull);
      expect(extractSpotifyPlaylistId('https://open.spotify.com/playlist/p1'),
          'p1');
      expect(extractSpotifyAlbumId('https://open.spotify.com/album/a1'), 'a1');
    });
  });

  group('getUrlType', () {
    test('classifies youtube and spotify links', () {
      expect(getUrlType('https://www.youtube.com/watch?v=abc'),
          UrlType.youtubeVideo);
      expect(getUrlType('https://www.youtube.com/playlist?list=abc'),
          UrlType.youtubePlaylist);
      expect(getUrlType('https://open.spotify.com/track/xyz'),
          UrlType.spotifyTrack);
      expect(
          getUrlType('https://open.spotify.com/playlist/xyz'),
          UrlType.spotifyPlaylist);
      expect(
          getUrlType('https://open.spotify.com/album/xyz'),
          UrlType.spotifyAlbum);
    });

    test('falls back to other for unknown links', () {
      expect(getUrlType('https://example.com/some/page'), UrlType.other);
    });
  });
}
