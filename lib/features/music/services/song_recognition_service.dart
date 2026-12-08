import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'shazam_signature.dart';

enum RecognitionStatus { idle, listening, identifying, found, noMatch, error }

class RecognizedSong {
  final String title;
  final String artist;
  final String? coverArt;

  const RecognizedSong({
    required this.title,
    required this.artist,
    this.coverArt,
  });

  String get searchPrompt => '$title $artist'.trim();
}

@Packed(1)
base class _WaveFormatEx extends Struct {
  @Uint16()
  external int wFormatTag;
  @Uint16()
  external int nChannels;
  @Uint32()
  external int nSamplesPerSec;
  @Uint32()
  external int nAvgBytesPerSec;
  @Uint16()
  external int nBlockAlign;
  @Uint16()
  external int wBitsPerSample;
  @Uint16()
  external int cbSize;
}

base class _WaveHdr extends Struct {
  external Pointer<Uint8> lpData;
  @Uint32()
  external int dwBufferLength;
  @Uint32()
  external int dwBytesRecorded;
  @IntPtr()
  external int dwUser;
  @Uint32()
  external int dwFlags;
  @Uint32()
  external int dwLoops;
  external Pointer<Void> lpNext;
  @IntPtr()
  external int reserved;
}

class SongRecognitionService {
  SongRecognitionService._();
  static final SongRecognitionService instance = SongRecognitionService._();

  static const MethodChannel _channel =
      MethodChannel('com.devstudio.aniplix/song_recognition');

  static const int _sampleRate = 44100;
  static const int _recordSeconds = 8;
  static const int _minSeconds = 3;
  static const int _waveMapper = 0xFFFFFFFF;
  static const int _whdrDone = 0x00000001;

  static const List<String> _userAgents = [
    'Dalvik/2.1.0 (Linux; U; Android 10; SM-G973F Build/QP1A.190711.020)',
    'Dalvik/2.1.0 (Linux; U; Android 11; Pixel 5 Build/RD1A.201105.003)',
    'Dalvik/2.1.0 (Linux; U; Android 12; SM-G998B Build/SP1A.210812.016)',
    'Dalvik/2.1.0 (Linux; U; Android 13; Pixel 7 Build/TQ1A.221205.011)',
  ];

  static const List<String> _timezones = [
    'Asia/Kolkata',
    'America/New_York',
    'Europe/London',
    'Asia/Tokyo',
  ];

  final ValueNotifier<RecognitionStatus> statusNotifier =
      ValueNotifier<RecognitionStatus>(RecognitionStatus.idle);

  RecognizedSong? _lastFound;
  RecognizedSong? get lastFound => _lastFound;

  bool _isInitialized = false;
  bool _cancelled = false;

  // Lazy-loaded winmm.dll bindings for Windows mic capture
  static DynamicLibrary? _winmm;
  static int Function()? _waveInGetNumDevs;
  static int Function(
    Pointer<IntPtr> phwi,
    int uDeviceId,
    Pointer<_WaveFormatEx> pwfx,
    int dwCallback,
    int dwInstance,
    int fdwOpen,
  )? _waveInOpen;
  static int Function(int hwi, Pointer<_WaveHdr> pwh, int cbwh)?
      _waveInPrepareHeader;
  static int Function(int hwi, Pointer<_WaveHdr> pwh, int cbwh)?
      _waveInUnprepareHeader;
  static int Function(int hwi, Pointer<_WaveHdr> pwh, int cbwh)?
      _waveInAddBuffer;
  static int Function(int hwi)? _waveInStart;
  static int Function(int hwi)? _waveInStop;
  static int Function(int hwi)? _waveInReset;
  static int Function(int hwi)? _waveInClose;

  static void _ensureWinmm() {
    if (_winmm != null) return;
    final lib = DynamicLibrary.open('winmm.dll');
    _winmm = lib;
    _waveInGetNumDevs = lib.lookupFunction<Uint32 Function(), int Function()>(
      'waveInGetNumDevs',
    );
    _waveInOpen = lib.lookupFunction<
        Uint32 Function(
          Pointer<IntPtr>,
          Uint32,
          Pointer<_WaveFormatEx>,
          IntPtr,
          IntPtr,
          Uint32,
        ),
        int Function(
          Pointer<IntPtr>,
          int,
          Pointer<_WaveFormatEx>,
          int,
          int,
          int,
        )>('waveInOpen');
    _waveInPrepareHeader = lib.lookupFunction<
        Uint32 Function(IntPtr, Pointer<_WaveHdr>, Uint32),
        int Function(int, Pointer<_WaveHdr>, int)>('waveInPrepareHeader');
    _waveInUnprepareHeader = lib.lookupFunction<
        Uint32 Function(IntPtr, Pointer<_WaveHdr>, Uint32),
        int Function(int, Pointer<_WaveHdr>, int)>('waveInUnprepareHeader');
    _waveInAddBuffer = lib.lookupFunction<
        Uint32 Function(IntPtr, Pointer<_WaveHdr>, Uint32),
        int Function(int, Pointer<_WaveHdr>, int)>('waveInAddBuffer');
    _waveInStart = lib.lookupFunction<Uint32 Function(IntPtr), int Function(int)>(
      'waveInStart',
    );
    _waveInStop = lib.lookupFunction<Uint32 Function(IntPtr), int Function(int)>(
      'waveInStop',
    );
    _waveInReset = lib.lookupFunction<Uint32 Function(IntPtr), int Function(int)>(
      'waveInReset',
    );
    _waveInClose = lib.lookupFunction<Uint32 Function(IntPtr), int Function(int)>(
      'waveInClose',
    );
  }

  void init() {
    if (_isInitialized) return;
    _isInitialized = true;
    if (!Platform.isWindows) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onStatusUpdate') {
          final status = call.arguments?.toString();
          if (status == 'listening') {
            statusNotifier.value = RecognitionStatus.listening;
          } else if (status == 'identifying') {
            statusNotifier.value = RecognitionStatus.identifying;
          }
        }
      });
    }
  }

  Future<RecognizedSong?> startRecognition() async {
    init();
    _cancelled = false;
    statusNotifier.value = RecognitionStatus.listening;
    _lastFound = null;

    if (Platform.isWindows) {
      return _startWindowsRecognition();
    }

    try {
      final result =
          await _channel.invokeMethod<Map<dynamic, dynamic>>('startRecognition');
      if (result != null) {
        final song = RecognizedSong(
          title: result['title']?.toString() ?? '',
          artist: result['artist']?.toString() ?? '',
          coverArt: result['coverArt']?.toString(),
        );
        _lastFound = song;
        statusNotifier.value = RecognitionStatus.found;
        return song;
      } else {
        statusNotifier.value = RecognitionStatus.noMatch;
        return null;
      }
    } on PlatformException {
      statusNotifier.value = RecognitionStatus.error;
      return null;
    } catch (_) {
      statusNotifier.value = RecognitionStatus.error;
      return null;
    }
  }

  Future<RecognizedSong?> _startWindowsRecognition() async {
    debugPrint('[ShazamDesktop] Starting Windows recognition...');
    try {
      final pcm = await _recordWindowsMicPcm();
      if (_cancelled || pcm == null) {
        debugPrint('[ShazamDesktop] Aborted or null PCM (cancelled=$_cancelled)');
        if (!_cancelled && statusNotifier.value == RecognitionStatus.listening) {
          statusNotifier.value = RecognitionStatus.error;
        }
        return null;
      }
      int maxAbs = 0;
      for (int i = 0; i < pcm.length; i++) {
        final v = pcm[i].abs();
        if (v > maxAbs) maxAbs = v;
      }
      debugPrint(
        '[ShazamDesktop] Recorded ${pcm.length} samples (${(pcm.length / _sampleRate).toStringAsFixed(2)}s), peakAmp=$maxAbs/32767',
      );
      if (pcm.length < _sampleRate * _minSeconds) {
        debugPrint('[ShazamDesktop] Too few samples (< $_minSeconds s) -> noMatch');
        statusNotifier.value = RecognitionStatus.noMatch;
        return null;
      }
      if (maxAbs < 20) {
        debugPrint('[ShazamDesktop] WARNING: Microphone audio is near-silent (peakAmp=$maxAbs). Check Windows mic permissions/mute.');
      }

      statusNotifier.value = RecognitionStatus.identifying;
      final signature = await Isolate.run(
        () => ShazamSignature.fromPcm(pcm, _sampleRate),
      );
      debugPrint('[ShazamDesktop] Signature generated (len=${signature.length})');
      if (_cancelled) return null;

      final sampleMs = (pcm.length * 1000) ~/ _sampleRate;
      final song = await _askShazam(signature, sampleMs);
      if (_cancelled) return null;

      if (song != null) {
        debugPrint('[ShazamDesktop] Match found: ${song.title} - ${song.artist}');
        _lastFound = song;
        statusNotifier.value = RecognitionStatus.found;
        return song;
      } else {
        debugPrint('[ShazamDesktop] Shazam returned no match');
        statusNotifier.value = RecognitionStatus.noMatch;
        return null;
      }
    } catch (e, st) {
      debugPrint('[ShazamDesktop] Recognition error: $e\n$st');
      if (!_cancelled) {
        statusNotifier.value = RecognitionStatus.error;
      }
      return null;
    }
  }

  Future<Int16List?> _recordWindowsMicPcm() async {
    _ensureWinmm();
    final numDevs = _waveInGetNumDevs!();
    debugPrint('[ShazamDesktop] waveInGetNumDevs=$numDevs');
    if (numDevs == 0) {
      debugPrint('[ShazamDesktop] No microphone device found');
      return null;
    }

    final hwiPtr = calloc<IntPtr>();
    final wfxPtr = calloc<_WaveFormatEx>();
    wfxPtr.ref
      ..wFormatTag = 1 // WAVE_FORMAT_PCM
      ..nChannels = 1
      ..nSamplesPerSec = _sampleRate
      ..wBitsPerSample = 16
      ..nBlockAlign = 2
      ..nAvgBytesPerSec = _sampleRate * 2
      ..cbSize = 0;

    final openRes = _waveInOpen!(hwiPtr, _waveMapper, wfxPtr, 0, 0, 0);
    if (openRes != 0) {
      calloc.free(hwiPtr);
      calloc.free(wfxPtr);
      debugPrint('[ShazamDesktop] waveInOpen failed: $openRes');
      return null;
    }

    final hwi = hwiPtr.value;
    const chunkBytes = (_sampleRate ~/ 2) * 2; // 0.5s mono 16-bit = 44100 bytes
    const numBuffers = 4;
    final hdrSize = sizeOf<_WaveHdr>();
    final headers = <Pointer<_WaveHdr>>[];
    final dataPtrs = <Pointer<Uint8>>[];
    final recorded = BytesBuilder(copy: false);
    const targetBytes = _sampleRate * _recordSeconds * 2;

    try {
      for (int i = 0; i < numBuffers; i++) {
        final hdr = calloc<_WaveHdr>();
        final data = calloc<Uint8>(chunkBytes);
        hdr.ref
          ..lpData = data
          ..dwBufferLength = chunkBytes
          ..dwBytesRecorded = 0
          ..dwUser = 0
          ..dwFlags = 0
          ..dwLoops = 0
          ..lpNext = nullptr
          ..reserved = 0;
        _waveInPrepareHeader!(hwi, hdr, hdrSize);
        _waveInAddBuffer!(hwi, hdr, hdrSize);
        headers.add(hdr);
        dataPtrs.add(data);
      }

      final startRes = _waveInStart!(hwi);
      if (startRes != 0) {
        debugPrint('[ShazamDesktop] waveInStart failed: $startRes');
        return null;
      }

      while (!_cancelled && recorded.length < targetBytes) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (_cancelled) break;

        for (int i = 0; i < numBuffers; i++) {
          final hdr = headers[i];
          if ((hdr.ref.dwFlags & _whdrDone) != 0) {
            final bytesRead = hdr.ref.dwBytesRecorded;
            if (bytesRead > 0) {
              recorded.add(
                Uint8List.fromList(
                  hdr.ref.lpData.asTypedList(bytesRead),
                ),
              );
            }
            _waveInUnprepareHeader!(hwi, hdr, hdrSize);
            if (!_cancelled && recorded.length < targetBytes) {
              hdr.ref.dwFlags = 0;
              hdr.ref.dwBytesRecorded = 0;
              _waveInPrepareHeader!(hwi, hdr, hdrSize);
              _waveInAddBuffer!(hwi, hdr, hdrSize);
            }
          }
        }
      }

      _waveInStop!(hwi);
      _waveInReset!(hwi);

      final rawBytes = recorded.takeBytes();
      final sampleCount = math.min(rawBytes.length ~/ 2, _sampleRate * _recordSeconds);
      if (sampleCount == 0) return null;
      final byteData = ByteData.sublistView(rawBytes, 0, sampleCount * 2);
      final pcm = Int16List(sampleCount);
      for (int i = 0; i < sampleCount; i++) {
        pcm[i] = byteData.getInt16(i * 2, Endian.little);
      }
      return pcm;
    } finally {
      try {
        _waveInStop!(hwi);
        _waveInReset!(hwi);
      } catch (_) {}
      for (final hdr in headers) {
        try {
          _waveInUnprepareHeader!(hwi, hdr, hdrSize);
        } catch (_) {}
        calloc.free(hdr);
      }
      for (final ptr in dataPtrs) {
        calloc.free(ptr);
      }
      try {
        _waveInClose!(hwi);
      } catch (_) {}
      calloc.free(hwiPtr);
      calloc.free(wfxPtr);
    }
  }

  Future<RecognizedSong?> _askShazam(String signature, int sampleMs) async {
    final rng = math.Random();
    final uuid1 = _randomUuid(rng).toUpperCase();
    final uuid2 = _randomUuid(rng);
    final url = Uri.parse(
      'https://amp.shazam.com/discovery/v5/en/US/android/-/tag/$uuid1/$uuid2'
      '?sync=true&webv3=true&sampling=true&connected=&shazamapiversion=v3&sharehub=true&video=v3',
    );

    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final body = jsonEncode({
      'geolocation': {
        'altitude': rng.nextDouble() * 400 + 100,
        'latitude': rng.nextDouble() * 180 - 90,
        'longitude': rng.nextDouble() * 360 - 180,
      },
      'signature': {
        'samplems': sampleMs,
        'timestamp': nowSec,
        'uri': signature,
      },
      'timestamp': nowSec,
      'timezone': _timezones[rng.nextInt(_timezones.length)],
    });

    final resp = await http
        .post(
          url,
          headers: {
            'User-Agent': _userAgents[rng.nextInt(_userAgents.length)],
            'Content-Type': 'application/json',
            'Content-Language': 'en_US',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 15));

    debugPrint('[ShazamDesktop] Shazam HTTP ${resp.statusCode} (bodyLen=${resp.body.length})');
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final track = json['track'] as Map<String, dynamic>?;
      if (track != null) {
        final title = track['title']?.toString() ?? '';
        final artist = track['subtitle']?.toString() ?? '';
        String? coverArt;
        final images = track['images'] as Map<String, dynamic>?;
        if (images != null) {
          coverArt = (images['coverarthq'] ?? images['coverart'])?.toString();
        }
        if (title.isNotEmpty) {
          return RecognizedSong(
            title: title,
            artist: artist,
            coverArt: coverArt,
          );
        }
      } else {
        final preview = resp.body.length > 240 ? resp.body.substring(0, 240) : resp.body;
        debugPrint('[ShazamDesktop] No track in response: $preview');
      }
    } else {
      final preview = resp.body.length > 240 ? resp.body.substring(0, 240) : resp.body;
      debugPrint('[ShazamDesktop] Shazam HTTP error body: $preview');
    }
    return null;
  }

  static String _randomUuid(math.Random rng) {
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    return '${hex(bytes[0])}${hex(bytes[1])}${hex(bytes[2])}${hex(bytes[3])}-'
        '${hex(bytes[4])}${hex(bytes[5])}-'
        '${hex(bytes[6])}${hex(bytes[7])}-'
        '${hex(bytes[8])}${hex(bytes[9])}-'
        '${hex(bytes[10])}${hex(bytes[11])}${hex(bytes[12])}${hex(bytes[13])}${hex(bytes[14])}${hex(bytes[15])}';
  }

  Future<void> cancel() async {
    _cancelled = true;
    statusNotifier.value = RecognitionStatus.idle;
    if (!Platform.isWindows) {
      try {
        await _channel.invokeMethod('cancelRecognition');
      } catch (_) {}
    }
  }
}
