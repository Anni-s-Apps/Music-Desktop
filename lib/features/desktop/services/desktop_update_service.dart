import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:desktop_music_player/core/utils/safe_shared_preferences.dart';

/// Compiled release version passed by CI via `--dart-define=APP_VERSION=X.Y.Z`.
const String kAppVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.0.0',
);

const String _kGitHubRepo = 'Anni-s-Apps/Music-Desktop';
const String _kSkippedVersionPref = 'desktop_skipped_update_version';

@immutable
class DesktopUpdateInfo {
  final String tagName;
  final String version;
  final String releaseNotes;
  final String releaseUrl;
  final String? installerUrl;
  final String? installerName;
  final int installerSize;

  const DesktopUpdateInfo({
    required this.tagName,
    required this.version,
    required this.releaseNotes,
    required this.releaseUrl,
    this.installerUrl,
    this.installerName,
    this.installerSize = 0,
  });
}

enum UpdateCheckStatus { idle, checking, upToDate, available, error }

class DesktopUpdateService extends ChangeNotifier {
  DesktopUpdateService._();
  static final DesktopUpdateService instance = DesktopUpdateService._();

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(minutes: 5),
      headers: const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'AnRit-Music-Desktop/$kAppVersion',
      },
    ),
  );

  UpdateCheckStatus _status = UpdateCheckStatus.idle;
  DesktopUpdateInfo? _availableUpdate;
  String? _lastError;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  CancelToken? _downloadCancelToken;
  bool _startupChecked = false;

  UpdateCheckStatus get status => _status;
  DesktopUpdateInfo? get availableUpdate => _availableUpdate;
  String? get lastError => _lastError;
  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;
  int get receivedBytes => _receivedBytes;
  int get totalBytes => _totalBytes;
  bool get hasUpdate =>
      _status == UpdateCheckStatus.available && _availableUpdate != null;

  /// Compares two `X.Y.Z` versions (ignores leading `v` and build metadata `+N`).
  static bool isNewerVersion(String candidate, String current) {
    final c = _parseSemver(candidate);
    final cur = _parseSemver(current);
    for (int i = 0; i < 3; i++) {
      if (c[i] > cur[i]) return true;
      if (c[i] < cur[i]) return false;
    }
    return false;
  }

  static List<int> _parseSemver(String raw) {
    var s = raw.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    final plusIdx = s.indexOf('+');
    if (plusIdx >= 0) s = s.substring(0, plusIdx);
    final dashIdx = s.indexOf('-');
    if (dashIdx >= 0) s = s.substring(0, dashIdx);
    final parts = s.split('.');
    return List<int>.generate(
      3,
      (i) => i < parts.length ? (int.tryParse(parts[i].trim()) ?? 0) : 0,
    );
  }

  /// Checks GitHub Releases API for a newer version than [kAppVersion].
  /// Returns the [DesktopUpdateInfo] if a newer release is available.
  Future<DesktopUpdateInfo?> checkForUpdates({
    bool respectSkipped = false,
    bool startupOnly = false,
  }) async {
    if (!Platform.isWindows) return null;
    if (startupOnly && _startupChecked) return null;
    if (startupOnly) _startupChecked = true;
    if (_status == UpdateCheckStatus.checking) return _availableUpdate;

    _status = UpdateCheckStatus.checking;
    _lastError = null;
    notifyListeners();

    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.github.com/repos/$_kGitHubRepo/releases/latest',
      );
      final data = res.data;
      if (data == null) {
        _status = UpdateCheckStatus.error;
        _lastError = 'Empty response from GitHub Releases.';
        notifyListeners();
        return null;
      }

      final tagName = (data['tag_name'] as String? ?? '').trim();
      final version = tagName.startsWith('v') || tagName.startsWith('V')
          ? tagName.substring(1)
          : tagName;
      if (version.isEmpty || !isNewerVersion(version, kAppVersion)) {
        _availableUpdate = null;
        _status = UpdateCheckStatus.upToDate;
        notifyListeners();
        return null;
      }

      if (respectSkipped) {
        final prefs = await getSafeSharedPreferences();
        final skipped = prefs?.getString(_kSkippedVersionPref);
        if (skipped == version) {
          _availableUpdate = null;
          _status = UpdateCheckStatus.upToDate;
          notifyListeners();
          return null;
        }
      }

      String? installerUrl;
      String? installerName;
      int installerSize = 0;

      final assets = data['assets'];
      if (assets is List) {
        for (final raw in assets) {
          if (raw is! Map) continue;
          final name = (raw['name'] as String? ?? '').trim();
          final url = (raw['browser_download_url'] as String? ?? '').trim();
          if (name.toLowerCase().endsWith('.exe') && url.isNotEmpty) {
            installerName = name;
            installerUrl = url;
            installerSize = (raw['size'] as num?)?.toInt() ?? 0;
            break;
          }
        }
      }

      final info = DesktopUpdateInfo(
        tagName: tagName,
        version: version,
        releaseNotes: (data['body'] as String? ?? '').trim(),
        releaseUrl: (data['html_url'] as String? ??
                'https://github.com/$_kGitHubRepo/releases/latest')
            .trim(),
        installerUrl: installerUrl,
        installerName: installerName,
        installerSize: installerSize,
      );

      _availableUpdate = info;
      _status = UpdateCheckStatus.available;
      notifyListeners();
      return info;
    } catch (e) {
      debugPrint('[DesktopUpdate] Check failed: $e');
      _status = UpdateCheckStatus.error;
      _lastError = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<void> skipVersion(String version) async {
    try {
      final prefs = await getSafeSharedPreferences();
      await prefs?.setString(_kSkippedVersionPref, version);
    } catch (e) {
      debugPrint('[DesktopUpdate] Failed to save skipped version: $e');
    }
  }

  void cancelDownload() {
    _downloadCancelToken?.cancel('Cancelled by user');
  }

  /// Downloads the Inno Setup `.exe` installer into temp storage, verifies size,
  /// launches it in silent restart mode, and exits the current app process.
  Future<String?> downloadAndInstall(DesktopUpdateInfo info) async {
    final url = info.installerUrl;
    if (url == null || url.isEmpty) {
      return 'No Windows installer (.exe) found in this release.';
    }
    if (_isDownloading) return null;

    _isDownloading = true;
    _downloadProgress = 0.0;
    _receivedBytes = 0;
    _totalBytes = info.installerSize;
    _lastError = null;
    final token = CancelToken();
    _downloadCancelToken = token;
    notifyListeners();

    try {
      final tempDir = await getTemporaryDirectory();
      final updateDir = Directory(p.join(tempDir.path, 'AnRit_Music_Update'));
      if (!updateDir.existsSync()) {
        await updateDir.create(recursive: true);
      }

      final fileName = info.installerName?.isNotEmpty == true
          ? info.installerName!
          : 'AnRit_Music_Setup_v${info.version}.exe';
      final targetPath = p.join(updateDir.path, fileName);
      final targetFile = File(targetPath);
      if (targetFile.existsSync()) {
        await targetFile.delete();
      }

      await _dio.download(
        url,
        targetPath,
        cancelToken: token,
        onReceiveProgress: (received, total) {
          _receivedBytes = received;
          final effectiveTotal = total > 0 ? total : info.installerSize;
          _totalBytes = effectiveTotal;
          _downloadProgress = effectiveTotal > 0
              ? (received / effectiveTotal).clamp(0.0, 1.0)
              : 0.0;
          notifyListeners();
        },
      );

      if (!targetFile.existsSync()) {
        throw const FileSystemException('Downloaded installer not found.');
      }
      final downloadedSize = await targetFile.length();
      if (downloadedSize <= 0 ||
          (info.installerSize > 0 && downloadedSize != info.installerSize)) {
        await targetFile.delete();
        throw StateError(
          'Installer size mismatch ($downloadedSize vs ${info.installerSize}).',
        );
      }

      _isDownloading = false;
      _downloadProgress = 1.0;
      notifyListeners();

      // Launch Inno Setup detached so it can replace the running exe & relaunch.
      await Process.start(
        targetPath,
        const [
          '/SILENT',
          '/CLOSEAPPLICATIONS',
          '/RESTARTAPPLICATIONS',
          '/SUPPRESSMSGBOXES',
          '/NORESTART',
        ],
        mode: ProcessStartMode.detached,
      );

      // Give Windows a brief moment to spawn the installer before exiting.
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 450), () => exit(0)),
      );
      return null;
    } on DioException catch (e) {
      _isDownloading = false;
      _downloadCancelToken = null;
      if (CancelToken.isCancel(e)) {
        notifyListeners();
        return 'cancelled';
      }
      _lastError = 'Download failed: ${e.message ?? e.type.name}';
      notifyListeners();
      return _lastError;
    } catch (e) {
      _isDownloading = false;
      _downloadCancelToken = null;
      _lastError = 'Update failed: $e';
      notifyListeners();
      return _lastError;
    }
  }
}
