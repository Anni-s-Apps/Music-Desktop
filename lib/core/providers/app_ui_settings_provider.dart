import 'package:flutter/material.dart';

class AppUiSettingsProvider extends ChangeNotifier {
  bool get initialized => true;
  bool get isOfflineMode => false;
  bool get musicDockAutoCollapseEnabled => false;
  int get musicDockCollapseSeconds => 8;
}
