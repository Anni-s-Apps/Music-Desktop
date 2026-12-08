// ignore_for_file: constant_identifier_names, non_constant_identifier_names
import 'package:desktop_music_player/features/music/models/chart_model.dart';
import 'package:desktop_music_player/features/music/plugins/charts/chart_defines.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as parser;

import 'package:desktop_music_player/core/l10n/tr.dart';
const List<String> melonIMGs = [
  "https://cdnimg.melon.co.kr/resource/image/cds/musicstory/imgUrl20240311045333700.jpg",
  "https://cdnimg.melon.co.kr/resource/image/cds/musicstory/imgUrl20240311045344001.jpg",
  "https://cdnimg.melon.co.kr/resource/image/cds/musicstory/imgUrl20240311043032241.jpg",
  "https://cdnimg.melon.co.kr/cm2/artistcrop/images/030/55/146/3055146_20231013113531_org.jpg",
  "https://cdnimg.melon.co.kr/resource/image/cds/artist/img_melon_ch_500.jpg/melon/resize/500",
];
final RandomIMGs melonRandomIMGs = RandomIMGs(imgURLs: melonIMGs);

class MelonChartsLinks {
  static const String TOP_100 = 'https://www.melon.com/chart/index.htm';
  static const String HOT_100 = 'https://www.melon.com/chart/hot100/index.htm';
  static const String GENREOMICS_DAILY = 'https://www.melon.com/chart/day/index.htm?classCd=GN0000';
  static const String DOMESTIC_DAILY = 'https://www.melon.com/chart/day/index.htm?classCd=DM0000';
  static const String OVERSEAS_DAILY = 'https://www.melon.com/chart/day/index.htm?classCd=AB0000';
}

class MelonCharts {
  static final ChartURL TOP_100 = ChartURL(title: tr.tMelonTop100, url: MelonChartsLinks.TOP_100);
  static final ChartURL HOT_100 = ChartURL(title: tr.tMelonHot100, url: MelonChartsLinks.HOT_100);
  static final ChartURL GENREOMICS_DAILY = ChartURL(title: tr.tMelonGenremicsDaily, url: MelonChartsLinks.GENREOMICS_DAILY);
  static final ChartURL DOMESTIC_DAILY = ChartURL(title: tr.tMelonDomesticDaily, url: MelonChartsLinks.DOMESTIC_DAILY);
  static final ChartURL OVERSEAS_DAILY = ChartURL(title: tr.tMelonOverseasDaily, url: MelonChartsLinks.OVERSEAS_DAILY);
}

Future<ChartModel> getMelonChart(ChartURL url) async {
  final client = http.Client();
  try {
    final response = await client.get(Uri.parse(url.url), headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/58.0.3029.110 Safari/537.3'
    });
    if (response.statusCode == 200) {
      final document = parser.parse(response.body);
      final rankList = document.querySelector('#tb_list');
      final allItems50 = rankList!.querySelectorAll('tr.lst50');
      final allItems100 = rankList.querySelectorAll('tr.lst100');
      final allItems = allItems50.toList()..addAll(allItems100);
      List<ChartItemModel> chartItems = [];
      for (final item in allItems) {
        final div = item.querySelector('div.wrap_song_info');
        final title = div!.querySelector('div.ellipsis.rank01 a')?.text.trim();
        final label = div.querySelector('div.ellipsis.rank02 span')?.text.trim();
        final img = item.querySelector('a.image_typeAll img')!.attributes['src']!;
        chartItems.add(ChartItemModel(
          name: title,
          imageUrl: img.replaceAll(RegExp(r'resize/\d+'), 'resize/350'),
          subtitle: label,
        ));
      }
      return ChartModel(
          chartName: url.title,
          chartItems: chartItems,
          url: url.url,
          lastUpdated: DateTime.now());
    } else {
      throw Exception('Failed with status: ${response.statusCode}');
    }
  } catch (e) {
    rethrow;
  }
}
