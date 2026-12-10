import 'package:flutter_test/flutter_test.dart';

import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';

void main() {
  group('formatImgURL', () {
    test('empty, null and data URIs become empty string', () {
      expect(formatImgURL('', ImageQuality.high), '');
      expect(formatImgURL('null', ImageQuality.high), '');
      expect(formatImgURL('data:image/png;base64,abc', ImageQuality.low), '');
    });

    test('JioSaavn URLs are resized per quality', () {
      const url = 'https://c.saavncdn.com/editorial/500x500.jpg';
      expect(formatImgURL(url, ImageQuality.low),
          'https://c.saavncdn.com/editorial/150x150.jpg');
      expect(formatImgURL(url, ImageQuality.medium),
          'https://c.saavncdn.com/editorial/350x350.jpg');
      expect(
        formatImgURL(
            'https://c.saavncdn.com/editorial/150x150.jpg', ImageQuality.high),
        'https://c.saavncdn.com/editorial/500x500.jpg',
      );
    });

    test('Spotify URLs are returned unchanged', () {
      const url = 'https://i.scdn.co/spotify/image/abc123';
      expect(formatImgURL(url, ImageQuality.low), url);
      expect(formatImgURL(url, ImageQuality.high), url);
    });

    test('Billboard URLs are resized for low quality', () {
      expect(
        formatImgURL('https://www.billboard.com/344x344.jpg', ImageQuality.low),
        'https://www.billboard.com/180x180.jpg',
      );
    });

    test('unknown sources are returned unchanged', () {
      const url = 'https://example.com/cover/500x500.jpg';
      expect(formatImgURL(url, ImageQuality.low), url);
    });
  });

  group('formatYtImgURL', () {
    test('upgrades thumbnails to maxresdefault for high quality', () {
      expect(
        formatYtImgURL(
            'https://i.ytimg.com/vi/abc123/hqdefault.jpg', ImageQuality.high),
        'https://i.ytimg.com/vi/abc123/maxresdefault.jpg',
      );
      expect(
        formatYtImgURL(
            'https://i.ytimg.com/vi/abc123/mqdefault.jpg', ImageQuality.high),
        'https://i.ytimg.com/vi/abc123/maxresdefault.jpg',
      );
    });

    test('downgrades maxresdefault for low quality', () {
      expect(
        formatYtImgURL(
            'https://i.ytimg.com/vi/abc123/maxresdefault.jpg', ImageQuality.low),
        'https://i.ytimg.com/vi/abc123/mqdefault.jpg',
      );
    });

    test('signed YouTube URLs are never modified', () {
      const signed = 'https://i.ytimg.com/vi/abc123/hqdefault.jpg?sqp=xyz&rs=1';
      expect(formatYtImgURL(signed, ImageQuality.low), signed);
      expect(formatYtImgURL(signed, ImageQuality.high), signed);
    });

    test('googleusercontent size params are replaced', () {
      final result = formatYtImgURL(
        'https://lh3.googleusercontent.com/a/abc=w100-h100',
        ImageQuality.high,
      );
      expect(result, 'https://lh3.googleusercontent.com/a/abc=w600-h600');
    });
  });
}
