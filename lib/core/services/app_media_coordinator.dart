import 'package:flutter/foundation.dart';

class AppMediaCoordinator {
  AppMediaCoordinator._();
  static final AppMediaCoordinator instance = AppMediaCoordinator._();

  void claimFocus({required Object owner, VoidCallback? onPause}) {}
  void releaseFocus(Object owner) {}
}
