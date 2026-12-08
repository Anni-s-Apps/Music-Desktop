import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:http/http.dart' as http;
import 'package:desktop_music_player/features/music/pages/player/lyrics_background.dart';

/// Full-bleed live GPU backdrop that renders album artwork + glass raindrops
/// & water-streak trails via `assets/shaders/rain_glass.frag`.
class RainGlassBackdrop extends StatefulWidget {
  final String? artworkUrl;
  final Color accentColor;
  final CanvasRainIntensity rainIntensity;
  final double backdropDim;
  final double blurSigma;

  const RainGlassBackdrop({
    super.key,
    required this.artworkUrl,
    required this.accentColor,
    required this.rainIntensity,
    required this.backdropDim,
    this.blurSigma = 20.0,
  });

  @override
  State<RainGlassBackdrop> createState() => _RainGlassBackdropState();
}

class _RainGlassBackdropState extends State<RainGlassBackdrop>
    with SingleTickerProviderStateMixin {
  ui.FragmentProgram? _program;
  ui.FragmentShader? _shader;
  ui.Image? _bakedBackdrop;
  late final Ticker _ticker;
  double _elapsedSec = 0.0;
  String? _loadedKey;
  Size _viewportSize = const Size(640, 360);

  @override
  void initState() {
    super.initState();
    _loadShader();
    _ticker = createTicker((elapsed) {
      if (!mounted) return;
      if (widget.rainIntensity == CanvasRainIntensity.off) return;
      setState(() {
        _elapsedSec = elapsed.inMicroseconds / 1000000.0;
      });
    });
    _ticker.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _viewportSize = MediaQuery.sizeOf(context);
    _bakeBackdropImage();
  }

  @override
  void didUpdateWidget(RainGlassBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artworkUrl != widget.artworkUrl ||
        oldWidget.accentColor != widget.accentColor ||
        oldWidget.blurSigma != widget.blurSigma) {
      _bakeBackdropImage();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    _bakedBackdrop?.dispose();
    super.dispose();
  }

  Future<void> _loadShader() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'assets/shaders/rain_glass.frag',
      );
      if (!mounted) return;
      setState(() {
        _program = program;
        _shader = program.fragmentShader();
      });
    } catch (e) {
      debugPrint('⚠️ [RainGlassBackdrop] Shader load error: $e');
    }
  }

  Future<void> _bakeBackdropImage() async {
    final isPortrait = _viewportSize.height > _viewportSize.width;
    final aspect = (_viewportSize.width > 0 && _viewportSize.height > 0)
        ? (_viewportSize.width / _viewportSize.height)
        : (isPortrait ? 9.0 / 16.0 : 16.0 / 9.0);
    final int w = isPortrait ? (640 * aspect).round().clamp(240, 640) : 640;
    final int h = isPortrait ? 640 : (640 / aspect).round().clamp(240, 640);

    final key =
        '${widget.artworkUrl ?? ''}_${widget.accentColor.toARGB32()}_${widget.blurSigma.round()}_${w}x$h';
    if (_loadedKey == key && _bakedBackdrop != null) return;
    _loadedKey = key;

    ui.Image? artImage;
    final rawUrl = widget.artworkUrl?.trim() ?? '';
    if (rawUrl.isNotEmpty && rawUrl != 'null' && rawUrl.startsWith('http')) {
      try {
        final res = await http
            .get(Uri.parse(rawUrl))
            .timeout(const Duration(seconds: 6));
        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          artImage = await _decodeUiImage(res.bodyBytes);
        }
      } catch (_) {}
    }

    if (!mounted) {
      artImage?.dispose();
      return;
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    );

    final bgGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(const Color(0xFF0A0D18), widget.accentColor, 0.28)!,
        const Color(0xFF06070D),
        Color.lerp(const Color(0xFF0B1220), widget.accentColor, 0.18)!,
      ],
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()
        ..shader = bgGradient.createShader(
          Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        ),
    );

    if (artImage != null) {
      final src = Rect.fromLTWH(
        0,
        0,
        artImage.width.toDouble(),
        artImage.height.toDouble(),
      );
      final fitted = applyBoxFit(
        BoxFit.cover,
        src.size,
        Size(w.toDouble(), h.toDouble()),
      );
      final dst = Alignment.center.inscribe(
        fitted.destination,
        Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      );
      final srcFitted = Alignment.center.inscribe(fitted.source, src);

      canvas.save();
      final paint = Paint()..filterQuality = FilterQuality.medium;
      if (widget.blurSigma > 0.2) {
        paint.imageFilter = ui.ImageFilter.blur(
          sigmaX: widget.blurSigma,
          sigmaY: widget.blurSigma,
        );
      }
      canvas.drawImageRect(artImage, srcFitted, dst, paint);
      canvas.restore();
      artImage.dispose();
    }

    final glowCenter = Offset(w * 0.72, h * 0.35);
    canvas.drawCircle(
      glowCenter,
      w * 0.42,
      Paint()
        ..shader = RadialGradient(
          colors: [
            widget.accentColor.withValues(alpha: 0.25),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: glowCenter, radius: w * 0.42),
        ),
    );

    final picture = recorder.endRecording();
    final baked = await picture.toImage(w, h);
    picture.dispose();

    if (!mounted) {
      baked.dispose();
      return;
    }

    final old = _bakedBackdrop;
    setState(() => _bakedBackdrop = baked);
    old?.dispose();
  }

  Future<ui.Image> _decodeUiImage(Uint8List bytes) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, (img) => completer.complete(img));
    return completer.future;
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader ?? _program?.fragmentShader();
    final texture = _bakedBackdrop;

    if (shader != null && texture != null) {
      return RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _RainShaderPainter(
            shader: shader,
            texture: texture,
            time: _elapsedSec,
            intensity: widget.rainIntensity.strength,
            dim: widget.backdropDim,
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF07080E)),
        if ((widget.artworkUrl ?? '').startsWith('http'))
          Opacity(
            opacity: 0.55,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 26, sigmaY: 26),
              child: CachedNetworkImage(
                imageUrl: widget.artworkUrl!,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ColoredBox(color: Colors.black.withValues(alpha: widget.backdropDim)),
      ],
    );
  }
}

class _RainShaderPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final ui.Image texture;
  final double time;
  final double intensity;
  final double dim;

  _RainShaderPainter({
    required this.shader,
    required this.texture,
    required this.time,
    required this.intensity,
    required this.dim,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setFloat(2, time);
    shader.setFloat(3, intensity);
    shader.setFloat(4, dim);
    shader.setImageSampler(0, texture);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _RainShaderPainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.intensity != intensity ||
        oldDelegate.dim != dim ||
        oldDelegate.texture != texture;
  }
}
