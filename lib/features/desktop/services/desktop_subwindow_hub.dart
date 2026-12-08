import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';
import 'package:desktop_music_player/features/music/services/player/aniplix_player.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';

/// Loopback WebSocket hub that keeps spawned secondary Windows sub-windows
/// (Landscape Canvas Window & Dynamic Island) synced with the main player.
class DesktopSubWindowHub extends ChangeNotifier {
  DesktopSubWindowHub._();
  static final DesktopSubWindowHub instance = DesktopSubWindowHub._();

  HttpServer? _server;
  int _port = 0;
  final Set<WebSocket> _clients = {};
  AniplixMusicPlayer? _player;
  MusicLyricsProvider? _lyrics;
  Timer? _tickTimer;

  Process? _canvasProc;
  Process? _islandProc;
  bool get isIslandRunning => _islandProc != null;

  Future<void> attach(
    AniplixMusicPlayer player,
    MusicLyricsProvider lyrics,
  ) async {
    _player = player;
    _lyrics = lyrics;
    await _ensureServer();

    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 350), (_) {
      if (_clients.isNotEmpty) _broadcastState();
    });
  }

  Future<void> _ensureServer() async {
    if (_server != null) return;
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _port = _server!.port;
    _server!.listen((req) async {
      if (WebSocketTransformer.isUpgradeRequest(req)) {
        final ws = await WebSocketTransformer.upgrade(req);
        _clients.add(ws);
        ws.add(jsonEncode(_snapshot()));
        ws.listen(
          (data) => _handleCommand(data.toString()),
          onDone: () => _clients.remove(ws),
          onError: (_) => _clients.remove(ws),
        );
      } else {
        req.response
          ..statusCode = HttpStatus.ok
          ..write('AnRit SubWindow Hub')
          ..close();
      }
    });
  }

  Map<String, dynamic> _snapshot() {
    final item = _player?.mediaItem.value;
    final playing = _player?.audioPlayer.playing ?? false;
    final posMs = _player?.audioPlayer.position.inMilliseconds ?? 0;
    final durMs = (_player?.audioPlayer.duration ?? item?.duration)?.inMilliseconds ?? 0;
    final parsed = _lyrics?.lyrics.parsedLyrics?.lyrics ?? const [];

    return {
      'title': item?.title ?? 'Nothing Playing',
      'artist': item?.artist ?? 'AnRit Music',
      'artUrl': item?.artUri?.toString() ?? '',
      'isPlaying': playing,
      'posMs': posMs,
      'durMs': durMs,
      'lyrics': [
        for (final l in parsed)
          {'startMs': l.start.inMilliseconds, 'text': l.text},
      ],
    };
  }

  void _broadcastState() {
    if (_clients.isEmpty) return;
    final payload = jsonEncode(_snapshot());
    for (final ws in _clients.toList()) {
      try {
        ws.add(payload);
      } catch (_) {
        _clients.remove(ws);
      }
    }
  }

  void _handleCommand(String raw) {
    try {
      final msg = jsonDecode(raw) as Map<String, dynamic>;
      final cmd = msg['cmd']?.toString();
      final p = _player;
      if (p == null || cmd == null) return;
      switch (cmd) {
        case 'playPause':
          if (p.audioPlayer.playing) {
            p.pause();
          } else {
            p.play();
          }
          break;
        case 'next':
          p.skipToNext();
          break;
        case 'prev':
          p.skipToPrevious();
          break;
        case 'seek':
          final ms = (msg['posMs'] as num?)?.toInt() ?? 0;
          p.seek(Duration(milliseconds: ms));
          break;
        case 'restore':
          windowManager.show();
          windowManager.focus();
          break;
      }
    } catch (_) {}
  }

  Future<void> openCanvasWindow() async {
    if (!Platform.isWindows) return;
    await _ensureServer();
    if (_canvasProc != null) {
      _canvasProc?.kill();
      _canvasProc = null;
    }
    _canvasProc = await Process.start(
      Platform.resolvedExecutable,
      ['--canvas-window', '--port=$_port'],
    );
    _canvasProc!.exitCode.then((_) => _canvasProc = null);
  }

  Future<void> toggleDynamicIsland(bool enable) async {
    if (!Platform.isWindows) return;
    if (!enable) {
      _islandProc?.kill();
      _islandProc = null;
      notifyListeners();
      return;
    }
    await _ensureServer();
    if (_islandProc != null) return;
    _islandProc = await Process.start(
      Platform.resolvedExecutable,
      ['--dynamic-island', '--port=$_port'],
    );
    notifyListeners();
    _islandProc!.exitCode.then((_) {
      _islandProc = null;
      notifyListeners();
    });
  }

  void shutdownAll() {
    _tickTimer?.cancel();
    _canvasProc?.kill();
    _canvasProc = null;
    _islandProc?.kill();
    _islandProc = null;
    for (final ws in _clients.toList()) {
      try {
        ws.close();
      } catch (_) {}
    }
    _clients.clear();
    _server?.close(force: true);
    _server = null;
  }
}
