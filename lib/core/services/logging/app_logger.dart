import 'package:flutter/foundation.dart';

class AppLogger {
  AppLogger._();
  static final AppLogger instance = AppLogger._();

  void init() {}

  void log(String message, {String? tag, String? level}) {
    final prefix = tag != null ? '[$tag] ' : '';
    debugPrint('$prefix$message');
  }
}
