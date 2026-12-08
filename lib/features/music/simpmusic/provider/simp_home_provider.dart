import 'package:flutter/foundation.dart';
import '../models/simp_models.dart';
import '../repository/simp_repository.dart';

enum SimpListState { idle, loading, error }

class SimpHomeProvider extends ChangeNotifier {
  final SimpRepository _repository = SimpRepository();

  List<SimpHomeItem> _homeItemList = [];
  SimpMoodAndGenres? _moodAndGenres;
  List<SimpHomeItem> _newReleases = [];
  SimpChart? _chart;
  String _selectedCountryCode = "IN";
  bool _isChartLoading = false;

  SimpListState _state = SimpListState.idle;
  bool _isLoading = true;

  List<SimpHomeItem> get homeItemList => _homeItemList;
  SimpMoodAndGenres? get moodAndGenres => _moodAndGenres;
  List<SimpHomeItem> get newReleases => _newReleases;
  SimpChart? get chart => _chart;
  String get selectedCountryCode => _selectedCountryCode;
  bool get isChartLoading => _isChartLoading;
  SimpListState get state => _state;
  bool get isLoading => _isLoading;

  SimpHomeProvider() {
    loadAllHomeData();
  }

  Future<void> loadAllHomeData({bool isRefresh = false}) async {
    if (!isRefresh && _homeItemList.isNotEmpty) {
      // Already has cached data, serve instantly without blocking UI
      _isLoading = false;
      _state = SimpListState.idle;
      notifyListeners();
      return;
    }

    if (isRefresh) {
      // Pull to refresh: DO NOT set _isLoading or clear data to prevent any blinking/blanking
    } else {
      if (_homeItemList.isEmpty) {
        _isLoading = true;
      }
      _state = SimpListState.loading;
      notifyListeners();
    }

    try {
      final results = await Future.wait([
        _repository.getHomeData(isRefresh: isRefresh),
        _repository.getMoodAndMomentsData(),
        _repository.getNewReleases(),
        _repository.getCharts(countryCode: _selectedCountryCode),
      ]);

      final newHome = results[0] as List<SimpHomeItem>;
      final newMood = results[1] as SimpMoodAndGenres;
      final newRel = results[2] as List<SimpHomeItem>;
      final newChart = results[3] as SimpChart;

      if (newHome.isNotEmpty) {
        _homeItemList = newHome;
      }
      if (newMood.isNotEmpty) {
        _moodAndGenres = newMood;
      }
      if (newRel.isNotEmpty) {
        _newReleases = newRel;
      }
      _chart = newChart;

      _state = SimpListState.idle;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      debugPrint("[SimpHomeProvider] Error loading home data: $e");
      _state = SimpListState.error;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> changeChartCountry(String countryCode) async {
    if (_selectedCountryCode == countryCode && _chart != null) return;
    _selectedCountryCode = countryCode;
    _isChartLoading = true;
    notifyListeners();

    try {
      _chart = await _repository.getCharts(countryCode: countryCode);
    } catch (e) {
      debugPrint("[SimpHomeProvider] Error changing chart country: $e");
    } finally {
      _isChartLoading = false;
      notifyListeners();
    }
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }
}

