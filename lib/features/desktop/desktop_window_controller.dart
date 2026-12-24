import 'package:flutter/material.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

import 'package:desktop_music_player/core/utils/safe_shared_preferences.dart';

enum DesktopNavMode { navbar, sidebar }

class DesktopWindowController extends ChangeNotifier {
  DesktopWindowController._();
  static final DesktopWindowController instance = DesktopWindowController._();

  static const _prefNavMode = 'desktop_view_mode';
  static const _prefThemeMode = 'desktop_theme_mode';
  static const double expandedSidebarWidth = 210.0;

  DesktopNavMode _mode = DesktopNavMode.navbar;
  DesktopNavMode get mode => _mode;

  ThemeMode _themeMode = ThemeMode.dark;
  ThemeMode get themeMode => _themeMode;

  Size _displaySize = const Size(1920, 1080);
  double _displayScale = 1.0;
  Size _currentWindowSize = const Size(400, 760);

  Size get displaySize => _displaySize;
  Size get currentWindowSize => _currentWindowSize;

  Future<Size> initWindow() async {
    try {
      await repairCorruptSharedPreferences();
      final prefs = await getSafeSharedPreferences();
      if (prefs != null) {
        final savedMode = prefs.getString(_prefNavMode);
        if (savedMode == DesktopNavMode.sidebar.name || savedMode == 'tablet') {
          _mode = DesktopNavMode.sidebar;
        }
        final savedTheme = prefs.getString(_prefThemeMode);
        if (savedTheme == 'light') {
          _themeMode = ThemeMode.light;
        }
      }
    } catch (e) {
      debugPrint('[WindowSizer] Failed to read saved preferences: $e');
    }

    try {
      final display = await screenRetriever.getPrimaryDisplay();
      _displaySize = display.size;
      _displayScale = (display.scaleFactor ?? 1.0).toDouble();
    } catch (e) {
      debugPrint('[WindowSizer] Failed to read display size, using 1920x1080: $e');
    }

    _currentWindowSize = _computeSizeFor(_mode);
    _logDimensions('init');
    return _currentWindowSize;
  }

  Size _computeSizeFor(DesktopNavMode mode) {
    final maxSafeH = (_displaySize.height - 40.0).clamp(620.0, 960.0);
    final h = 800.0.clamp(620.0, maxSafeH).roundToDouble();
    final maxSafeMobileW = mode == DesktopNavMode.sidebar
        ? (_displaySize.width - expandedSidebarWidth - 24.0).clamp(400.0, 560.0)
        : (_displaySize.width - 24.0).clamp(400.0, 560.0);
    final mobileW = 500.0.clamp(400.0, maxSafeMobileW).roundToDouble();

    if (mode == DesktopNavMode.navbar) {
      return Size(mobileW, h);
    } else {
      // Main music area stays mobileW (500); sidebar (210) -> 710 x 800.
      return Size(mobileW + expandedSidebarWidth, h);
    }
  }

  Future<void> setMode(DesktopNavMode next) async {
    if (_mode == next) return;
    _mode = next;
    _currentWindowSize = _computeSizeFor(next);
    notifyListeners();

    try {
      final prefs = await getSafeSharedPreferences();
      await prefs?.setString(_prefNavMode, next.name);
    } catch (e) {
      debugPrint('[WindowSizer] Failed to save nav mode: $e');
    }

    await windowManager.setMinimumSize(_currentWindowSize);
    await windowManager.setMaximumSize(_currentWindowSize);
    await windowManager.setSize(_currentWindowSize, animate: true);
    await windowManager.center(animate: true);
    _logDimensions('switch');
  }

  Future<void> setThemeMode(ThemeMode next) async {
    if (_themeMode == next) return;
    _themeMode = next;
    notifyListeners();

    try {
      final prefs = await getSafeSharedPreferences();
      await prefs?.setString(
        _prefThemeMode,
        next == ThemeMode.light ? 'light' : 'dark',
      );
    } catch (e) {
      debugPrint('[WindowSizer] Failed to save theme mode: $e');
    }
  }

  void _logDimensions(String reason) {
    final sw = _displaySize.width.toInt();
    final sh = _displaySize.height.toInt();
    final ww = _currentWindowSize.width.toInt();
    final wh = _currentWindowSize.height.toInt();
    final wPct = ((_currentWindowSize.width / _displaySize.width) * 100).toStringAsFixed(1);
    final hPct = ((_currentWindowSize.height / _displaySize.height) * 100).toStringAsFixed(1);
    debugPrint(
      '[WindowSizer][$reason] Display: ${sw}x$sh (scale=$_displayScale) | '
      'NavMode: ${_mode.name} -> Window: ${ww}x$wh ($wPct% W, $hPct% H)',
    );
  }
}
