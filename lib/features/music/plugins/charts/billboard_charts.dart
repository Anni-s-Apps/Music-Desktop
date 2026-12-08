// ignore_for_file: constant_identifier_names, non_constant_identifier_names
import 'dart:developer';
import 'package:desktop_music_player/features/music/models/chart_model.dart';
import 'package:desktop_music_player/features/music/plugins/charts/chart_defines.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' show parse;

import 'package:desktop_music_player/core/l10n/tr.dart';
const List<String> billboardIMGs = [
  "https://www.billboard.com/wp-content/themes/vip/pmc-billboard-2021/assets/app/icons/icon-512x512.png",
  "https://i1.sndcdn.com/avatars-000221247168-sc2fzp-t500x500.jpg",
  "https://i1.sndcdn.com/artworks-000162525636-tvam2d-t500x500.jpg",
  "https://rocknyc.live/wp-content/uploads/2020/12/billboard-charts-logo-2018-billboard-1548-compressed.jpg"
];
RandomIMGs billboardRandomIMGs = RandomIMGs(imgURLs: billboardIMGs);

class BillboardChartLinks {
  static const String HOT_100 = 'https://www.billboard.com/charts/hot-100/';
  static const String BILLBOARD_200 = 'https://www.billboard.com/charts/billboard-200/';
  static const String SOCIAL_50 = 'https://www.billboard.com/charts/social-50/';
  static const String STREAMING_SONGS = 'https://www.billboard.com/charts/streaming-songs/';
  static const String DIGITAL_SONG_SALES = 'https://www.billboard.com/charts/digital-song-sales/';
  static const String RADIO_SONGS = 'https://www.billboard.com/charts/radio-songs/';
  static const String TOP_ALBUM_SALES = 'https://www.billboard.com/charts/top-album-sales/';
  static const String CURRENT_ALBUMS = 'https://www.billboard.com/charts/current-albums/';
  static const String INDEPENDENT_ALBUMS = 'https://www.billboard.com/charts/independent-albums/';
  static const String CATALOG_ALBUMS = 'https://www.billboard.com/charts/catalog-albums/';
  static const String SOUNDTRACKS = 'https://www.billboard.com/charts/soundtracks/';
  static const String VINYL_ALBUMS = 'https://www.billboard.com/charts/vinyl-albums/';
  static const String HEATSEEKERS_ALBUMS = 'https://www.billboard.com/charts/heatseekers-albums/';
  static const String WORLD_ALBUMS = 'https://www.billboard.com/charts/world-albums/';
  static const String CANADIAN_HOT_100 = 'https://www.billboard.com/charts/canadian-hot-100/';
  static const String JAPAN_HOT_100 = 'https://www.billboard.com/charts/japan-hot-100/';
  static const String KOREA_100 = 'https://www.billboard.com/charts/billboard-korea-100/';
  static const String INDIA_SONGS = 'https://www.billboard.com/charts/india-songs-hotw/';
  static const String BILLBOARD_GLOBAL_200 = 'https://www.billboard.com/charts/billboard-global-200/';
}

class BillboardCharts {
  static final ChartURL HOT_100 = ChartURL(title: tr.tBillboardHot100, url: BillboardChartLinks.HOT_100);
  static final ChartURL BILLBOARD_200 = ChartURL(title: tr.tBillboard200, url: BillboardChartLinks.BILLBOARD_200);
  static final ChartURL SOCIAL_50 = ChartURL(title: tr.tBillboardSocial50, url: BillboardChartLinks.SOCIAL_50);
  static final ChartURL STREAMING_SONGS = ChartURL(title: tr.tBillboardStreamingSongs, url: BillboardChartLinks.STREAMING_SONGS);
  static final ChartURL DIGITAL_SONG_SALES = ChartURL(title: tr.tBillboardDigitalSongSales, url: BillboardChartLinks.DIGITAL_SONG_SALES);
  static final ChartURL RADIO_SONGS = ChartURL(title: tr.tBillboardRadioSongs, url: BillboardChartLinks.RADIO_SONGS);
  static final ChartURL TOP_ALBUM_SALES = ChartURL(title: tr.tBillboardTopAlbumSales, url: BillboardChartLinks.TOP_ALBUM_SALES);
  static final ChartURL CURRENT_ALBUMS = ChartURL(title: tr.tBillboardCurrentAlbums, url: BillboardChartLinks.CURRENT_ALBUMS);
  static final ChartURL INDEPENDENT_ALBUMS = ChartURL(title: tr.tBillboardIndependentAlbums, url: BillboardChartLinks.INDEPENDENT_ALBUMS);
  static final ChartURL CATALOG_ALBUMS = ChartURL(title: tr.tBillboardCatalogAlbums, url: BillboardChartLinks.CATALOG_ALBUMS);
  static final ChartURL SOUNDTRACKS = ChartURL(title: tr.tBillboardSoundtracks, url: BillboardChartLinks.SOUNDTRACKS);
  static final ChartURL VINYL_ALBUMS = ChartURL(title: tr.tBillboardVinylAlbums, url: BillboardChartLinks.VINYL_ALBUMS);
  static final ChartURL HEATSEEKERS_ALBUMS = ChartURL(title: tr.tBillboardHeatseekersAlbums, url: BillboardChartLinks.HEATSEEKERS_ALBUMS);
  static final ChartURL WORLD_ALBUMS = ChartURL(title: tr.tBillboardWorldAlbums, url: BillboardChartLinks.WORLD_ALBUMS);
  static final ChartURL CANADIAN_HOT_100 = ChartURL(title: tr.tBillboardCanadianHot100, url: BillboardChartLinks.CANADIAN_HOT_100);
  static final ChartURL JAPAN_HOT_100 = ChartURL(title: tr.tBillboardJapanHot100, url: BillboardChartLinks.JAPAN_HOT_100);
  static final ChartURL KOREA_100 = ChartURL(title: tr.tBillboardKorea100, url: BillboardChartLinks.KOREA_100);
  static final ChartURL INDIA_SONGS = ChartURL(title: tr.tBillboardIndiaSongs, url: BillboardChartLinks.INDIA_SONGS);
  static final ChartURL BILLBOARD_GLOBAL_200 = ChartURL(title: tr.tBillboardGlobal200, url: BillboardChartLinks.BILLBOARD_GLOBAL_200);
}

Future<ChartModel> getBillboardChart(ChartURL url) async {
  var client = http.Client();
  try {
    var response = await client.get(Uri.parse(url.url), headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/58.0.3029.110 Safari/537.3'
    });
    if (response.statusCode == 200) {
      var document = parse(response.body);
      var songs = document.querySelectorAll('.o-chart-results-list-row-container');
      String imgURL;
      List<ChartItemModel> chartItems = [];
      for (var item in songs) {
        var row = item.querySelector('ul.o-chart-results-list-row');
        var attributes = row!.querySelectorAll('li');
        var img = attributes[1].querySelector('img');
        var title = attributes[3].querySelector('h3.c-title');
        var label = attributes[3].querySelector('span.c-label');
        var ttl = title?.text.trim();
        var lbl = label?.text.trim();
        imgURL = img!.attributes['data-lazy-src'].toString();
        if (imgURL.contains("lazyload-fallback.gif")) {
          imgURL = "https://www.billboard.com/wp-content/themes/vip/pmc-billboard-2021/assets/app/icons/icon-512x512.png";
        } else {
          imgURL = imgURL.replaceAll(RegExp(r'(\d+x\d+)\.jpg$'), '344x344.jpg');
        }
        chartItems.add(ChartItemModel(name: ttl, imageUrl: imgURL, subtitle: lbl));
      }
      return ChartModel(
          chartName: url.title,
          chartItems: chartItems,
          url: url.url,
          lastUpdated: DateTime.now());
    } else {
      throw Exception("Failed to load page");
    }
  } catch (e) {
    log('Error getting Billboard data: ${url.url}', name: "Billboard");
    rethrow;
  }
}
