import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pure-Dart Windows Discord Rich Presence (RPC) IPC client over
/// `\\.\pipe\discord-ipc-0..9` (`kernel32.dll`), inspired by BloomeeTunes.
class DiscordRpcService extends ChangeNotifier {
  DiscordRpcService._();
  static final DiscordRpcService instance = DiscordRpcService._();

  static const _prefEnabled = 'desktop_discord_rpc_enabled';
  static const String _defaultClientId = '1577923791743361067';
  static const Duration _pauseGrace = Duration(minutes: 5);
  static const int _anchorSlackMs = 1500;
  static const Duration _rateWindow = Duration(seconds: 20);
  static const int _rateMax = 5;

  bool _enabled = true;
  bool get enabled => _enabled;
  bool _connected = false;
  bool get isConnected => _connected;
  String? _connectedUsername;
  String? get connectedUsername => _connectedUsername;

  int _pipeHandle = -1;
  int _nonce = 1;
  MediaItem? _lastItem;
  bool _lastPlaying = false;
  Duration _lastPos = Duration.zero;
  String? _lastKey;
  int? _lastAnchorMs;
  bool _stripImagesForTrack = false;
  String? _stripImagesTrackId;
  Timer? _reconnectTimer;
  Timer? _pauseTimer;
  final List<DateTime> _sentTimestamps = <DateTime>[];

  // Win32 kernel32 FFI bindings
  static final DynamicLibrary _kernel32 = DynamicLibrary.open('kernel32.dll');
  static final int Function(
    Pointer<Utf16> lpFileName,
    int dwDesiredAccess,
    int dwShareMode,
    Pointer<Void> lpSecurityAttributes,
    int dwCreationDisposition,
    int dwFlagsAndAttributes,
    int hTemplateFile,
  ) _createFileW = _kernel32.lookupFunction<
      IntPtr Function(
        Pointer<Utf16>,
        Uint32,
        Uint32,
        Pointer<Void>,
        Uint32,
        Uint32,
        IntPtr,
      ),
      int Function(
        Pointer<Utf16>,
        int,
        int,
        Pointer<Void>,
        int,
        int,
        int,
      )>('CreateFileW');

  static final int Function(
    int hFile,
    Pointer<Uint8> lpBuffer,
    int nNumberOfBytesToWrite,
    Pointer<Uint32> lpNumberOfBytesWritten,
    Pointer<Void> lpOverlapped,
  ) _writeFile = _kernel32.lookupFunction<
      Int32 Function(
        IntPtr,
        Pointer<Uint8>,
        Uint32,
        Pointer<Uint32>,
        Pointer<Void>,
      ),
      int Function(
        int,
        Pointer<Uint8>,
        int,
        Pointer<Uint32>,
        Pointer<Void>,
      )>('WriteFile');

  static final int Function(
    int hNamedPipe,
    Pointer<Void> lpBuffer,
    int nBufferSize,
    Pointer<Uint32> lpBytesRead,
    Pointer<Uint32> lpTotalBytesAvail,
    Pointer<Uint32> lpBytesLeftThisMessage,
  ) _peekNamedPipe = _kernel32.lookupFunction<
      Int32 Function(
        IntPtr,
        Pointer<Void>,
        Uint32,
        Pointer<Uint32>,
        Pointer<Uint32>,
        Pointer<Uint32>,
      ),
      int Function(
        int,
        Pointer<Void>,
        int,
        Pointer<Uint32>,
        Pointer<Uint32>,
        Pointer<Uint32>,
      )>('PeekNamedPipe');

  static final int Function(
    int hFile,
    Pointer<Uint8> lpBuffer,
    int nNumberOfBytesToRead,
    Pointer<Uint32> lpNumberOfBytesRead,
    Pointer<Void> lpOverlapped,
  ) _readFile = _kernel32.lookupFunction<
      Int32 Function(
        IntPtr,
        Pointer<Uint8>,
        Uint32,
        Pointer<Uint32>,
        Pointer<Void>,
      ),
      int Function(
        int,
        Pointer<Uint8>,
        int,
        Pointer<Uint32>,
        Pointer<Void>,
      )>('ReadFile');

  static final int Function(int hObject) _closeHandle = _kernel32
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>('CloseHandle');

  static const int _genericReadWrite = 0x80000000 | 0x40000000;
  static const int _openExisting = 3;
  static const int _invalidHandleValue = -1;

  Future<void> init() async {
    if (!Platform.isWindows) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_prefEnabled) ?? true;
    } catch (_) {}
    if (_enabled) {
      _tryConnect();
    }
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefEnabled, value);
    } catch (_) {}

    if (!value) {
      _pauseTimer?.cancel();
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      clearActivity();
      _disconnect();
    } else {
      _tryConnect();
      if (_lastItem != null) {
        updateActivity(
          _lastItem,
          isPlaying: _lastPlaying,
          position: _lastPos,
          force: true,
        );
      }
    }
  }

  Future<void> reconnect() async {
    _disconnect();
    if (_enabled) {
      _tryConnect();
      if (_lastItem != null) {
        updateActivity(
          _lastItem,
          isPlaying: _lastPlaying,
          position: _lastPos,
          force: true,
        );
      }
    }
  }

  bool _tryConnect() {
    if (!Platform.isWindows || !_enabled) return false;
    if (_connected && _pipeHandle != _invalidHandleValue) return true;

    for (int i = 0; i < 10; i++) {
      final pipePath = '${r'\\.\pipe\discord-ipc-'}$i';
      final ptr = pipePath.toNativeUtf16();
      try {
        final handle = _createFileW(
          ptr,
          _genericReadWrite,
          0,
          nullptr,
          _openExisting,
          0,
          0,
        );
        if (handle != _invalidHandleValue && handle != 0) {
          _pipeHandle = handle;
          _connected = true;
          final ok = _sendFrame(0, {
            'v': 1,
            'client_id': _defaultClientId,
          });
          if (ok) {
            _drainPipeResponses(waitMs: 80);
            debugPrint('[DiscordRPC] Connected to $pipePath');
            notifyListeners();
            return true;
          }
          _disconnect();
        }
      } finally {
        calloc.free(ptr);
      }
    }
    debugPrint('[DiscordRPC] No Discord IPC pipe found (is Discord Desktop running?)');
    return false;
  }

  void _scheduleReconnect() {
    if (_reconnectTimer != null || !_enabled || _connected) return;
    _reconnectTimer = Timer(const Duration(seconds: 10), () {
      _reconnectTimer = null;
      if (_enabled && !_connected && _lastItem != null) {
        updateActivity(
          _lastItem,
          isPlaying: _lastPlaying,
          position: _lastPos,
          force: true,
        );
      }
    });
  }

  void _disconnect() {
    if (_pipeHandle != _invalidHandleValue && _pipeHandle != 0) {
      try {
        _closeHandle(_pipeHandle);
      } catch (_) {}
    }
    _pipeHandle = _invalidHandleValue;
    _lastKey = null;
    _lastAnchorMs = null;
    if (_connected || _connectedUsername != null) {
      _connected = false;
      _connectedUsername = null;
      notifyListeners();
    }
  }

  bool _sendFrame(int opCode, Map<String, dynamic> payload) {
    if (_pipeHandle == _invalidHandleValue || _pipeHandle == 0) return false;
    try {
      final jsonBytes = utf8.encode(jsonEncode(payload));
      final header = ByteData(8)
        ..setUint32(0, opCode, Endian.little)
        ..setUint32(4, jsonBytes.length, Endian.little);

      final packet = Uint8List(8 + jsonBytes.length)
        ..setRange(0, 8, header.buffer.asUint8List())
        ..setRange(8, 8 + jsonBytes.length, jsonBytes);

      final buf = calloc<Uint8>(packet.length);
      final written = calloc<Uint32>();
      try {
        buf.asTypedList(packet.length).setAll(0, packet);
        final res = _writeFile(_pipeHandle, buf, packet.length, written, nullptr);
        if (res == 0) {
          _disconnect();
          return false;
        }
        if (opCode != 0) {
          _drainPipeResponses();
        }
        return true;
      } finally {
        calloc.free(buf);
        calloc.free(written);
      }
    } catch (_) {
      _disconnect();
      return false;
    }
  }

  void _drainPipeResponses({int waitMs = 0}) {
    if (_pipeHandle == _invalidHandleValue || _pipeHandle == 0) return;
    if (waitMs > 0) {
      sleep(Duration(milliseconds: waitMs));
    }
    final availPtr = calloc<Uint32>();
    final readPtr = calloc<Uint32>();
    try {
      for (int attempt = 0; attempt < 4; attempt++) {
        availPtr.value = 0;
        final peekOk = _peekNamedPipe(
          _pipeHandle,
          nullptr,
          0,
          nullptr,
          availPtr,
          nullptr,
        );
        if (peekOk == 0 || availPtr.value == 0) break;
        final toRead = availPtr.value.clamp(1, 8192);
        final buf = calloc<Uint8>(toRead);
        try {
          final readOk = _readFile(_pipeHandle, buf, toRead, readPtr, nullptr);
          if (readOk == 0 || readPtr.value <= 8) break;
          final raw = utf8.decode(
            buf.asTypedList(readPtr.value).sublist(8),
            allowMalformed: true,
          );
          try {
            final parsed = jsonDecode(raw);
            if (parsed is Map<String, dynamic>) {
              if (parsed['evt'] == 'READY') {
                final user = parsed['data']?['user'];
                if (user is Map<String, dynamic>) {
                  final name =
                      (user['global_name'] ?? user['username'])?.toString();
                  if (name != null && name.isNotEmpty) {
                    _connectedUsername = name;
                    notifyListeners();
                  }
                }
              } else if (parsed['evt'] == 'ERROR') {
                debugPrint('[DiscordRPC] IPC error: $raw');
                if (!_stripImagesForTrack && _lastItem != null) {
                  _stripImagesForTrack = true;
                  _stripImagesTrackId = _lastItem!.id;
                  _lastKey = null;
                }
              }
            }
          } catch (_) {}
        } finally {
          calloc.free(buf);
        }
      }
    } catch (_) {
    } finally {
      calloc.free(availPtr);
      calloc.free(readPtr);
    }
  }

  bool _canSendNow() {
    final now = DateTime.now();
    _sentTimestamps.removeWhere((t) => now.difference(t) > _rateWindow);
    return _sentTimestamps.length < _rateMax;
  }

  String _fitRpcText(String raw, String fallback) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return fallback;
    if (trimmed.length == 1) return '$trimmed ';
    if (trimmed.length > 128) return '${trimmed.substring(0, 125)}...';
    return trimmed;
  }

  void _armPauseTimer() {
    _pauseTimer?.cancel();
    if (_lastPlaying || _lastItem == null) return;
    _pauseTimer = Timer(_pauseGrace, () {
      if (!_lastPlaying) {
        clearActivity();
      }
    });
  }

  void updateActivity(
    MediaItem? item, {
    required bool isPlaying,
    Duration position = Duration.zero,
    bool force = false,
  }) {
    final trackChanged = item?.id != _lastItem?.id;
    if (trackChanged && item?.id != _stripImagesTrackId) {
      _stripImagesForTrack = false;
      _stripImagesTrackId = item?.id;
    }

    _lastItem = item;
    _lastPlaying = isPlaying;
    _lastPos = position;
    _armPauseTimer();

    if (!Platform.isWindows || !_enabled) return;
    if (item == null) {
      clearActivity();
      return;
    }

    if (!_tryConnect()) {
      _scheduleReconnect();
      return;
    }

    final durMs = item.duration?.inMilliseconds ?? 0;
    final posMs =
        position.inMilliseconds.clamp(0, durMs > 0 ? durMs : 86400000);
    final withBar = isPlaying && durMs > 0;
    final anchorMs =
        withBar ? DateTime.now().millisecondsSinceEpoch - posMs : null;

    final key = '${item.id}|$isPlaying|$durMs|$_stripImagesForTrack';
    final sameAnchor = anchorMs == null
        ? _lastAnchorMs == null
        : _lastAnchorMs != null &&
            (anchorMs - _lastAnchorMs!).abs() <= _anchorSlackMs;

    if (!force && key == _lastKey && sameAnchor) return;
    if (!_canSendNow() && !force) return;

    _lastKey = key;
    _lastAnchorMs = anchorMs;

    final artRaw = item.artUri?.toString() ?? '';
    final hasHttpArt = !_stripImagesForTrack &&
        artRaw.startsWith('https://') &&
        artRaw.length <= 256;

    final details = _fitRpcText(item.title, 'AnRit Music');
    final rawArtist = item.artist?.trim() ?? '';
    final state = _fitRpcText(
      rawArtist.isNotEmpty
          ? '${isPlaying ? '' : 'Paused • '}$rawArtist'
          : (isPlaying ? 'Listening on Desktop' : 'Paused'),
      'AnRit Music',
    );
    final largeText = _fitRpcText(item.album ?? '', 'AnRit Music');
    final songUrl = (item.id.isNotEmpty && !item.id.startsWith('local_'))
        ? 'https://music.youtube.com/watch?v=${Uri.encodeComponent(item.id)}'
        : null;

    final activity = <String, dynamic>{
      'type': 2, // Listening
      'status_display_type': 2, // Show song title in status pill
      'details': details,
      if (songUrl != null) 'details_url': songUrl,
      'state': state,
      if (hasHttpArt)
        'assets': {
          'large_image': artRaw,
          'large_text': largeText,
          'small_text': isPlaying ? 'Playing' : 'Paused',
        },
      if (withBar && anchorMs != null)
        'timestamps': {
          'start': anchorMs,
          'end': anchorMs + durMs,
        },
    };

    debugPrint('[DiscordRPC] Sending SET_ACTIVITY: $details - $state');
    _sentTimestamps.add(DateTime.now());
    _sendFrame(1, {
      'cmd': 'SET_ACTIVITY',
      'args': {
        'pid': pid,
        'activity': activity,
      },
      'nonce': '${_nonce++}',
    });
  }

  void clearActivity() {
    _lastKey = null;
    _lastAnchorMs = null;
    if (!Platform.isWindows || !_connected) return;
    _sendFrame(1, {
      'cmd': 'SET_ACTIVITY',
      'args': {'pid': pid},
      'nonce': '${_nonce++}',
    });
  }
}
