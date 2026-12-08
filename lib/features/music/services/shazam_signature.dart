import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Shazam-compatible audio fingerprint generator (pure Dart port of
/// `ShazamSignature.kt` / vibra / SongRec).
class ShazamSignature {
  static const int sampleRate = 16000;

  static const int _fftSize = 2048;
  static const int _fftOutputSize = _fftSize ~/ 2 + 1; // 1025
  static const int _maxPeaks = 255;
  static const double _maxTimeSeconds = 12.0;
  static const int _ringBufSize = 256;

  static const int _band250_520 = 0;
  static const int _band520_1450 = 1;
  static const int _band1450_3500 = 2;
  static const int _band3500_5500 = 3;

  static final Float64List _hanning = Float64List.fromList(
    List<double>.generate(
      _fftSize,
      (i) => 0.5 * (1.0 - math.cos(2.0 * math.pi * (i + 1) / 2049.0)),
    ),
  );

  static final Uint32List _crc32Table = _buildCrc32Table();

  static Uint32List _buildCrc32Table() {
    final table = Uint32List(256);
    for (int i = 0; i < 256; i++) {
      int c = i;
      for (int k = 0; k < 8; k++) {
        c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
      }
      table[i] = c;
    }
    return table;
  }

  static int _crc32(Uint8List data, int offset, int length) {
    int crc = 0xFFFFFFFF;
    for (int i = offset; i < offset + length; i++) {
      crc = _crc32Table[(crc ^ data[i]) & 0xFF] ^ (crc >>> 8);
    }
    return crc ^ 0xFFFFFFFF;
  }

  /// [pcm] is mono 16-bit signed audio at [fromRate]; returns `data:audio/vnd.shazam.sig;base64,...`.
  static String fromPcm(Int16List pcm, int fromRate) {
    final samples = _resample(pcm, fromRate);
    if (samples.isEmpty) {
      throw ArgumentError('No audio to fingerprint');
    }
    return _SignatureGeneratorState().process(samples);
  }

  static Int16List _resample(Int16List input, int fromRate) {
    if (fromRate == sampleRate) return input;
    final ratio = sampleRate / fromRate;
    final outLen = (input.length * ratio).toInt();
    final out = Int16List(outLen);
    for (int i = 0; i < outLen; i++) {
      final srcPos = i / ratio;
      final srcIndex = srcPos.toInt();
      final fraction = srcPos - srcIndex;
      if (srcIndex + 1 < input.length) {
        out[i] = (input[srcIndex] * (1.0 - fraction) +
                input[srcIndex + 1] * fraction)
            .toInt();
      } else {
        out[i] = input[srcIndex];
      }
    }
    return out;
  }
}

class _FrequencyPeak {
  final int fftPassNumber;
  final int peakMagnitude;
  final int correctedPeakFrequencyBin;

  const _FrequencyPeak({
    required this.fftPassNumber,
    required this.peakMagnitude,
    required this.correctedPeakFrequencyBin,
  });
}

class _SignatureGeneratorState {
  final Int32List _samplesRing = Int32List(ShazamSignature._fftSize);
  int _samplesPos = 0;

  final List<Float64List> _fftOutputs = List<Float64List>.generate(
    ShazamSignature._ringBufSize,
    (_) => Float64List(ShazamSignature._fftOutputSize),
  );
  int _fftPos = 0;

  final List<Float64List> _spreadFfts = List<Float64List>.generate(
    ShazamSignature._ringBufSize,
    (_) => Float64List(ShazamSignature._fftOutputSize),
  );
  int _spreadPos = 0;
  int _spreadNumWritten = 0;

  int _numSamples = 0;

  final List<List<_FrequencyPeak>> _bandPeaks =
      List<List<_FrequencyPeak>>.generate(4, (_) => <_FrequencyPeak>[]);
  int _totalPeaks = 0;

  // Reusable FFT scratch buffers
  final Float64List _re = Float64List(ShazamSignature._fftSize);
  final Float64List _im = Float64List(ShazamSignature._fftSize);

  String process(Int16List pcm) {
    int offset = 0;
    while (offset + 128 <= pcm.length) {
      final elapsedSec = _numSamples / ShazamSignature.sampleRate;
      if (elapsedSec >= ShazamSignature._maxTimeSeconds &&
          _totalPeaks >= ShazamSignature._maxPeaks) {
        break;
      }

      _numSamples += 128;
      for (int k = offset; k < offset + 128; k++) {
        _samplesRing[_samplesPos] = pcm[k];
        _samplesPos = (_samplesPos + 1) % ShazamSignature._fftSize;
      }
      _doFft();
      _doPeakSpreading();
      if (_spreadNumWritten >= 47) _doPeakRecognition();
      offset += 128;
    }
    return _encodeSignature();
  }

  void _doFft() {
    for (int i = 0; i < ShazamSignature._fftSize; i++) {
      _re[i] = _samplesRing[(_samplesPos + i) % ShazamSignature._fftSize] *
          ShazamSignature._hanning[i];
      _im[i] = 0.0;
    }
    _computeRfftInto(_fftOutputs[_fftPos]);
    _fftPos = (_fftPos + 1) % ShazamSignature._ringBufSize;
  }

  void _computeRfftInto(Float64List out) {
    const n = ShazamSignature._fftSize;
    int j = 0;
    for (int i = 1; i < n; i++) {
      int bit = n >> 1;
      while ((j & bit) != 0) {
        j ^= bit;
        bit >>= 1;
      }
      j ^= bit;
      if (i < j) {
        final tmpRe = _re[i];
        _re[i] = _re[j];
        _re[j] = tmpRe;
        final tmpIm = _im[i];
        _im[i] = _im[j];
        _im[j] = tmpIm;
      }
    }

    int len = 2;
    while (len <= n) {
      final halfLen = len >> 1;
      final ang = -math.pi / halfLen;
      final wBaseRe = math.cos(ang);
      final wBaseIm = math.sin(ang);
      for (int i = 0; i < n; i += len) {
        double wRe = 1.0;
        double wIm = 0.0;
        for (int k = 0; k < halfLen; k++) {
          final u = i + k;
          final v = u + halfLen;
          final evenRe = _re[u];
          final evenIm = _im[u];
          final oddRe = _re[v] * wRe - _im[v] * wIm;
          final oddIm = _re[v] * wIm + _im[v] * wRe;
          _re[u] = evenRe + oddRe;
          _im[u] = evenIm + oddIm;
          _re[v] = evenRe - oddRe;
          _im[v] = evenIm - oddIm;
          final newWRe = wRe * wBaseRe - wIm * wBaseIm;
          wIm = wRe * wBaseIm + wIm * wBaseRe;
          wRe = newWRe;
        }
      }
      len <<= 1;
    }

    const scaleFactor = 1.0 / (1 << 17);
    for (int idx = 0; idx < ShazamSignature._fftOutputSize; idx++) {
      final mag = (_re[idx] * _re[idx] + _im[idx] * _im[idx]) * scaleFactor;
      out[idx] = mag < 1e-10 ? 1e-10 : mag;
    }
  }

  void _doPeakSpreading() {
    final lastFftIdx =
        (_fftPos - 1 + ShazamSignature._ringBufSize) % ShazamSignature._ringBufSize;
    final spread = Float64List.fromList(_fftOutputs[lastFftIdx]);

    for (int pos = 0; pos < ShazamSignature._fftOutputSize - 2; pos++) {
      double m = spread[pos];
      if (spread[pos + 1] > m) m = spread[pos + 1];
      if (spread[pos + 2] > m) m = spread[pos + 2];
      spread[pos] = m;
    }

    const offsets = [-1, -3, -6];
    for (int pos = 0; pos < ShazamSignature._fftOutputSize; pos++) {
      double maxVal = spread[pos];
      for (final off in offsets) {
        final idx =
            ((_spreadPos + off) % ShazamSignature._ringBufSize +
                    ShazamSignature._ringBufSize) %
                ShazamSignature._ringBufSize;
        final oldVal = _spreadFfts[idx][pos];
        if (oldVal > maxVal) maxVal = oldVal;
        _spreadFfts[idx][pos] = maxVal;
      }
    }

    _spreadFfts[_spreadPos].setAll(0, spread);
    _spreadPos = (_spreadPos + 1) % ShazamSignature._ringBufSize;
    _spreadNumWritten++;
  }

  void _doPeakRecognition() {
    final fftMinus46 = _fftOutputs[
        (_fftPos - 46 + ShazamSignature._ringBufSize * 2) %
            ShazamSignature._ringBufSize];
    final spreadMinus49 = _spreadFfts[
        (_spreadPos - 49 + ShazamSignature._ringBufSize * 2) %
            ShazamSignature._ringBufSize];

    const neighborOffsets = [-10, -7, -4, -3, 1, 2, 5, 8];
    const otherOffsets = [
      -53, -45, 165, 172, 179, 186, 193, 200, 214, 221, 228, 235, 242, 249,
    ];

    for (int binPos = 10; binPos < ShazamSignature._fftOutputSize - 8; binPos++) {
      final fftVal = fftMinus46[binPos];
      if (fftVal < 1.0 / 64.0 || fftVal < spreadMinus49[binPos]) continue;

      double maxNeighborSpread49 = 0.0;
      for (final no in neighborOffsets) {
        final v = spreadMinus49[binPos + no];
        if (v > maxNeighborSpread49) maxNeighborSpread49 = v;
      }
      if (fftVal <= maxNeighborSpread49) continue;

      double maxNeighborOther = maxNeighborSpread49;
      for (final oo in otherOffsets) {
        final spreadIdx =
            ((_spreadPos + oo) % ShazamSignature._ringBufSize +
                    ShazamSignature._ringBufSize) %
                ShazamSignature._ringBufSize;
        final v = _spreadFfts[spreadIdx][binPos - 1];
        if (v > maxNeighborOther) maxNeighborOther = v;
      }
      if (fftVal <= maxNeighborOther) continue;

      final fftNumber = _spreadNumWritten - 46;

      final peakMag =
          math.log(math.max(1.0 / 64.0, fftVal)) * 1477.3 + 6144;
      final peakMagBefore =
          math.log(math.max(1.0 / 64.0, fftMinus46[binPos - 1])) * 1477.3 +
              6144;
      final peakMagAfter =
          math.log(math.max(1.0 / 64.0, fftMinus46[binPos + 1])) * 1477.3 +
              6144;

      final peakVariation1 = peakMag * 2 - peakMagBefore - peakMagAfter;
      final peakVariation2 =
          (peakMagAfter - peakMagBefore) * 32 / peakVariation1;

      final correctedBin = binPos * 64.0 + peakVariation2;
      final frequencyHz = correctedBin * (16000.0 / 2.0 / 1024.0 / 64.0);

      final int band;
      if (frequencyHz < 250.0) {
        continue;
      } else if (frequencyHz < 520.0) {
        band = ShazamSignature._band250_520;
      } else if (frequencyHz < 1450.0) {
        band = ShazamSignature._band520_1450;
      } else if (frequencyHz < 3500.0) {
        band = ShazamSignature._band1450_3500;
      } else if (frequencyHz <= 5500.0) {
        band = ShazamSignature._band3500_5500;
      } else {
        continue;
      }

      _bandPeaks[band].add(
        _FrequencyPeak(
          fftPassNumber: fftNumber,
          peakMagnitude: peakMag.toInt(),
          correctedPeakFrequencyBin: correctedBin.toInt(),
        ),
      );
      _totalPeaks++;
    }
  }

  String _encodeSignature() {
    final contentsStream = BytesBuilder(copy: false);

    for (int bandId = 0; bandId <= 3; bandId++) {
      final peaks = _bandPeaks[bandId];
      if (peaks.isEmpty) continue;

      final peakBuf = BytesBuilder(copy: false);
      int prevFftPassNumber = 0;

      for (final peak in peaks) {
        if (peak.fftPassNumber - prevFftPassNumber >= 255) {
          peakBuf.addByte(0xFF);
          _writeLittleEndian32(peakBuf, peak.fftPassNumber);
          prevFftPassNumber = peak.fftPassNumber;
        }
        peakBuf.addByte(peak.fftPassNumber - prevFftPassNumber);
        _writeLittleEndian16(peakBuf, peak.peakMagnitude);
        _writeLittleEndian16(peakBuf, peak.correctedPeakFrequencyBin);
        prevFftPassNumber = peak.fftPassNumber;
      }

      final peakBytes = peakBuf.takeBytes();
      _writeLittleEndian32(contentsStream, 0x60030040 + bandId);
      _writeLittleEndian32(contentsStream, peakBytes.length);
      contentsStream.add(peakBytes);
      final pad = (4 - peakBytes.length % 4) % 4;
      for (int i = 0; i < pad; i++) {
        contentsStream.addByte(0);
      }
    }

    final contents = contentsStream.takeBytes();
    final header = ByteData(48)
      ..setUint32(0, 0xcafe2580, Endian.little)
      ..setUint32(4, 0, Endian.little)
      ..setUint32(8, contents.length + 8, Endian.little)
      ..setUint32(12, 0x94119c00, Endian.little)
      ..setUint32(16, 0, Endian.little)
      ..setUint32(20, 0, Endian.little)
      ..setUint32(24, 0, Endian.little)
      ..setUint32(28, 3 << 27, Endian.little)
      ..setUint32(32, 0, Endian.little)
      ..setUint32(36, 0, Endian.little)
      ..setUint32(
        40,
        (_numSamples + ShazamSignature.sampleRate * 0.24).toInt(),
        Endian.little,
      )
      ..setUint32(44, (15 << 19) + 0x40000, Endian.little);

    final full = BytesBuilder(copy: false)
      ..add(header.buffer.asUint8List())
      ..add(_le32Bytes(0x40000000))
      ..add(_le32Bytes(contents.length + 8))
      ..add(contents);
    final fullBytes = full.takeBytes();

    final crc32Value = ShazamSignature._crc32(fullBytes, 8, fullBytes.length - 8);
    fullBytes[4] = crc32Value & 0xFF;
    fullBytes[5] = (crc32Value >> 8) & 0xFF;
    fullBytes[6] = (crc32Value >> 16) & 0xFF;
    fullBytes[7] = (crc32Value >> 24) & 0xFF;

    return 'data:audio/vnd.shazam.sig;base64,${base64Encode(fullBytes)}';
  }

  static Uint8List _le32Bytes(int v) => Uint8List(4)
    ..[0] = v & 0xFF
    ..[1] = (v >> 8) & 0xFF
    ..[2] = (v >> 16) & 0xFF
    ..[3] = (v >> 24) & 0xFF;

  static void _writeLittleEndian32(BytesBuilder out, int value) {
    out.addByte(value & 0xFF);
    out.addByte((value >> 8) & 0xFF);
    out.addByte((value >> 16) & 0xFF);
    out.addByte((value >> 24) & 0xFF);
  }

  static void _writeLittleEndian16(BytesBuilder out, int value) {
    out.addByte(value & 0xFF);
    out.addByte((value >> 8) & 0xFF);
  }
}
