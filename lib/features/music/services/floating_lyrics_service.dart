import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FloatingLyricsService {
  static const MethodChannel _channel = MethodChannel('com.devstudio.aniplix/floating_lyrics');

  // Singleton instance
  static final FloatingLyricsService instance = FloatingLyricsService._internal();
  FloatingLyricsService._internal();

  // Callback for overlay unlock events
  Function? onOverlayUnlocked;

  void initialize() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onOverlayUnlocked') {
        onOverlayUnlocked?.call();
      }
    });
  }

  // Keys for SharedPreferences
  static const String _keyEnabled = 'floating_lyrics_enabled';
  static const String _keyFontSize = 'floating_lyrics_font_size';
  static const String _keyTextColor = 'floating_lyrics_text_color';
  static const String _keyIconColor = 'floating_lyrics_icon_color';
  static const String _keyBgColor = 'floating_lyrics_bg_color';

  Future<bool> checkPermission() async {
    try {
      final bool? result = await _channel.invokeMethod<bool>('checkOverlayPermission');
      return result ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<void> requestPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (e) {
      // Ignored
    }
  }

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyEnabled) ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyEnabled, enabled);
    if (enabled) {
      // Sync style settings before showing
      await syncStyle();
      await _channel.invokeMethod('showFloatingLyrics');
    } else {
      await _channel.invokeMethod('hideFloatingLyrics');
    }
  }

  Future<void> updateLyrics(
    String currentLine, {
    String older2 = '',
    String older1 = '',
    String upcoming1 = '',
    String upcoming2 = '',
  }) async {
    try {
      if (await isEnabled()) {
        await _channel.invokeMethod('updateFloatingLyrics', {
          'older2': older2,
          'older1': older1,
          'current': currentLine,
          'upcoming1': upcoming1,
          'upcoming2': upcoming2,
        });
      }
    } catch (e) {
      // Ignored
    }
  }

  Future<void> syncStyle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final fontSize = prefs.getDouble(_keyFontSize) ?? 16.0;
      final textColor = prefs.getString(_keyTextColor) ?? '#FFFFFF';
      final iconColor = prefs.getString(_keyIconColor) ?? '#FFFFFF';
      final bgColor = prefs.getString(_keyBgColor) ?? '#99000000';

      await _channel.invokeMethod('configureFloatingLyrics', {
        'fontSize': fontSize,
        'textColor': textColor,
        'iconColor': iconColor,
        'bgColor': bgColor,
      });
    } catch (e) {
      // Ignored
    }
  }

  Future<void> updateStyle({double? fontSize, String? textColor, String? iconColor, String? bgColor}) async {
    final prefs = await SharedPreferences.getInstance();
    if (fontSize != null) await prefs.setDouble(_keyFontSize, fontSize);
    if (textColor != null) await prefs.setString(_keyTextColor, textColor);
    if (iconColor != null) await prefs.setString(_keyIconColor, iconColor);
    if (bgColor != null) await prefs.setString(_keyBgColor, bgColor);
    await syncStyle();
  }

  Future<String> getBgColor() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyBgColor) ?? '#99000000';
  }

  Future<double> getFontSize() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_keyFontSize) ?? 16.0;
  }

  Future<String> getTextColor() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyTextColor) ?? '#FFFFFF';
  }

  Future<String> getIconColor() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyIconColor) ?? '#FFFFFF';
  }

  Future<void> savePosition(int x, int y) async {
    try {
      await _channel.invokeMethod('saveFloatingLyricsPosition', {'x': x, 'y': y});
    } catch (e) {
      // Ignored
    }
  }

  Future<Map<String, int>> getPosition() async {
    try {
      final result = await _channel.invokeMethod<Map>('getFloatingLyricsPosition');
      if (result != null) {
        return {
          'x': result['x'] as int? ?? 0,
          'y': result['y'] as int? ?? 100,
        };
      }
    } catch (e) {
      // Ignored
    }
    return {'x': 0, 'y': 100};
  }
}
