import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Validates `<appSupportDir>/shared_preferences.json` on desktop platforms
/// and replaces it with `{}` if it was corrupted (e.g. filled with null bytes
/// after a crash or force-kill during a non-atomic write on Windows).
Future<void> repairCorruptSharedPreferences() async {
  try {
    final dir = await getApplicationSupportDirectory();
    final file = File(p.join(dir.path, 'shared_preferences.json'));
    if (!file.existsSync()) return;

    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      await _writeEmptyJsonAtomic(file);
      return;
    }

    // Fast reject if any null byte exists (common NTFS crash-corruption signature).
    if (bytes.contains(0)) {
      debugPrint('[SafePrefs] Null-byte corruption detected in ${file.path}; resetting.');
      await _writeEmptyJsonAtomic(file);
      return;
    }

    final raw = utf8.decode(bytes);
    if (raw.trim().isEmpty) {
      await _writeEmptyJsonAtomic(file);
      return;
    }

    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      debugPrint('[SafePrefs] Invalid root JSON type in ${file.path}; resetting.');
      await _writeEmptyJsonAtomic(file);
    }
  } catch (e) {
    debugPrint('[SafePrefs] Corrupt shared_preferences.json detected ($e); resetting.');
    try {
      final dir = await getApplicationSupportDirectory();
      final file = File(p.join(dir.path, 'shared_preferences.json'));
      await _writeEmptyJsonAtomic(file);
    } catch (inner) {
      debugPrint('[SafePrefs] Failed to reset shared_preferences.json: $inner');
    }
  }
}

/// Returns [SharedPreferences], automatically repairing a corrupt backing JSON
/// file and retrying once if the first load fails.
Future<SharedPreferences?> getSafeSharedPreferences() async {
  try {
    return await SharedPreferences.getInstance();
  } catch (e) {
    debugPrint('[SafePrefs] SharedPreferences.getInstance failed: $e');
    await repairCorruptSharedPreferences();
    try {
      return await SharedPreferences.getInstance();
    } catch (retryErr) {
      debugPrint('[SafePrefs] Retry failed: $retryErr');
      return null;
    }
  }
}

Future<void> _writeEmptyJsonAtomic(File target) async {
  final tmp = File('${target.path}.tmp');
  await tmp.writeAsString('{}', flush: true);
  if (target.existsSync()) {
    await target.delete();
  }
  await tmp.rename(target.path);
}
