import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:desktop_music_player/features/music/models/chart_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/yt_charts_home.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/yt_music_home.dart';
import 'package:desktop_music_player/features/music/repositories/country_info.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class ExploreProvider extends ChangeNotifier {
  List<ChartModel> _ytCharts = [];
  MediaPlaylist _recentlyPlayed = const MediaPlaylist(playlistName: "", mediaItems: []);
  Map<String, List<dynamic>> _ytmData = {};
  StreamSubscription<void>? _recentWatcher;

  List<ChartModel> get ytCharts => _ytCharts;
  MediaPlaylist get recentlyPlayed => _recentlyPlayed;
  Map<String, List<dynamic>> get ytmData => _ytmData;

  ExploreProvider() {
    getTrendingVideosFromDB();
    getTrendingVideos();
    getRecentlyPlayed();
    _watchRecentlyPlayed();
    fetchYTMusicDB();
    fetchYTMusic();
  }

  Future<void> _watchRecentlyPlayed() async {
    try {
      _recentWatcher = (await MusicDBService.watchRecentlyPlayed()).listen((_) {
        getRecentlyPlayed();
      });
    } catch (_) {}
  }

  void getTrendingVideos() async {
    try {
      List<ChartModel> ytCharts = await fetchTrendingVideos();
      if (ytCharts.isNotEmpty) {
        ChartModel chart = ytCharts[0]
          ..chartItems = _getFirstElements(ytCharts[0].chartItems!, 16);
        _ytCharts = [chart];
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Error fetching trending: $e");
    }
  }

  List<ChartItemModel> _getFirstElements(List<ChartItemModel> list, int count) {
    return list.length > count ? list.sublist(0, count) : list;
  }

  void getTrendingVideosFromDB() async {
    ChartModel? ytChart = await MusicDBService.getChart(tr.tTrendingVideos);
    if (ytChart != null && (ytChart.chartItems?.isNotEmpty ?? false)) {
      ChartModel chart = ytChart
        ..chartItems = _getFirstElements(ytChart.chartItems!, 16);
      _ytCharts = [chart];
      notifyListeners();
    }
  }

  void getRecentlyPlayed() async {
    _recentlyPlayed = await MusicDBService.getRecentlyPlayed(limit: 15);
    notifyListeners();
  }

  void fetchYTMusicDB() async {
    final data = await MusicDBService.getAPICache("YTMusic");
    if (data != null) {
      final ytmData = await compute(_parseYTMusicData, data);
      if (ytmData.isNotEmpty) {
        _ytmData = ytmData;
        notifyListeners();
      }
    }
  }

  Future<void> fetchYTMusic() async {
    try {
      String countryCode = await getCountry();
      final ytCharts = await Isolate.run(() => getMusicHome(countryCode: countryCode));
      if (ytCharts.isNotEmpty) {
        _ytmData = Map<String, List<dynamic>>.from(ytCharts);
        notifyListeners();
        final ytChartsJson = await compute(jsonEncode, ytCharts);
        MusicDBService.putAPICache("YTMusic", ytChartsJson);
      }
    } catch (e) {
      debugPrint("Error fetching YTMusic: $e");
    }
  }

  static Map<String, List<dynamic>> _parseYTMusicData(String source) {
    final dynamicMap = jsonDecode(source);
    if (dynamicMap is Map) {
      return dynamicMap.map((key, value) {
        List<dynamic> list = value is List ? value : [];
        return MapEntry(key, list);
      });
    }
    return {};
  }

  @override
  void dispose() {
    _recentWatcher?.cancel();
    super.dispose();
  }
}
