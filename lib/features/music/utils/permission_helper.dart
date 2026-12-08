import 'dart:io';

/// Desktop file-system permissions are always granted for user-selected folders.
class PermissionHelper {
  static Future<bool> hasStoragePermissions() async => true;
  static Future<bool> requestStoragePermissions({bool showRationale = true}) async => true;

  static Future<bool> canWriteToDirectory(String path) async {
    try {
      return await Directory(path).exists();
    } catch (_) {
      return false;
    }
  }
}
