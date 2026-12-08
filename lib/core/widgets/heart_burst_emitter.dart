import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';

/// A universal, lightweight heart burst emitter that displays an Instagram/TikTok-style
/// explosion of floating mini-heart particles (and optional central bouncing heart)
/// above any like button in the app via an OverlayEntry.
class HeartBurstEmitter {
  static const _particleColors = [
    Color(0xFFFF2D55), // Vibrant Neon Red
    Color(0xFFFF375F), // Hot Pink
    Color(0xFFFF5252), // Red Accent
    Color(0xFFFF4081), // Pink Accent
    Color(0xFFFF6584), // Coral Rose
    Colors.white,      // Pure Sparkle
  ];

  /// Bursts radiating hearts around the widget of [context] (or at [position] if given).
  /// [showMainHeart]: if true, pops a large 110px bouncing central heart (e.g. for reels double-tap).
  /// [isScreenEdge]: if true, biases the particle fountain away from the right screen edge.
  static void burst(
    BuildContext context, {
    Offset? position,
    bool showMainHeart = false,
    bool isScreenEdge = false,
  }) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    Offset center = position ?? Offset.zero;
    if (position == null) {
      final box = context.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        center = box.localToGlobal(Offset(box.size.width / 2, box.size.height / 2));
      } else {
        final media = MediaQuery.maybeOf(context);
        center = media != null
            ? Offset(media.size.width / 2, media.size.height / 2)
            : const Offset(200, 300);
      }
    }

    // Multi-stage haptics mimicking a heartbeat
    HapticFeedback.mediumImpact();
    Future.delayed(const Duration(milliseconds: 70), () {
      HapticFeedback.lightImpact();
    });
    if (showMainHeart) {
      Future.delayed(const Duration(milliseconds: 140), () {
        HapticFeedback.selectionClick();
      });
    }

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _HeartBurstOverlayWidget(
        center: center,
        showMainHeart: showMainHeart,
        isScreenEdge: isScreenEdge,
        onComplete: () {
          try {
            entry.remove();
            entry.dispose();
          } catch (_) {}
        },
      ),
    );

    overlay.insert(entry);
  }
}

class _Particle {
  final double angle;
  final double maxDistance;
  final double size;
  final double rotation;
  final Color color;
  final double floatOffset;

  _Particle({
    required this.angle,
    required this.maxDistance,
    required this.size,
    required this.rotation,
    required this.color,
    required this.floatOffset,
  });
}

class _HeartBurstOverlayWidget extends StatefulWidget {
  final Offset center;
  final bool showMainHeart;
  final bool isScreenEdge;
  final VoidCallback onComplete;

  const _HeartBurstOverlayWidget({
    required this.center,
    required this.showMainHeart,
    required this.isScreenEdge,
    required this.onComplete,
  });

  @override
  State<_HeartBurstOverlayWidget> createState() => _HeartBurstOverlayWidgetState();
}

class _HeartBurstOverlayWidgetState extends State<_HeartBurstOverlayWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final List<_Particle> _particles;
  late final double _randomRotation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.showMainHeart ? 950 : 800),
    );

    final random = math.Random();
    _randomRotation = (random.nextDouble() - 0.5) * 0.35;

    // Generate 8-12 floating mini-heart particles
    final particleCount = widget.showMainHeart ? (8 + random.nextInt(4)) : (9 + random.nextInt(4));
    _particles = <_Particle>[];

    for (int i = 0; i < particleCount; i++) {
      final double angle;
      if (widget.isScreenEdge) {
        // Fountain burst angled leftwards and up into screen (away from right edge)
        final baseAngle = (math.pi * 0.60) + ((i / (particleCount - 1)) * (math.pi * 0.98));
        final jitter = (random.nextDouble() - 0.5) * 0.35;
        angle = baseAngle + jitter;
      } else {
        // Full 360 degree radial burst around the button
        final baseAngle = (i * 2 * math.pi) / particleCount;
        final jitter = (random.nextDouble() - 0.5) * 0.45;
        angle = baseAngle + jitter;
      }

      final maxDistance = widget.showMainHeart
          ? (70.0 + random.nextDouble() * 75.0)
          : (45.0 + random.nextDouble() * 65.0);
      final size = widget.showMainHeart
          ? (16.0 + random.nextDouble() * 14.0)
          : (13.0 + random.nextDouble() * 12.0);
      final rotation = (random.nextDouble() - 0.5) * 0.8;
      final color = HeartBurstEmitter._particleColors[random.nextInt(HeartBurstEmitter._particleColors.length)];
      final floatOffset = widget.showMainHeart
          ? (30.0 + random.nextDouble() * 40.0)
          : (20.0 + random.nextDouble() * 30.0);

      _particles.add(
        _Particle(
          angle: angle,
          maxDistance: maxDistance,
          size: size,
          rotation: rotation,
          color: color,
          floatOffset: floatOffset,
        ),
      );
    }

    _animController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onComplete();
      }
    });

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _animController,
        builder: (context, _) {
          final t = _animController.value;
          final center = widget.center;
          final widgets = <Widget>[];

          // ── 1. Big Center Heart (Only if showMainHeart is true) ─────────────
          if (widget.showMainHeart) {
            double mainScale;
            if (t < 0.22) {
              final subT = Curves.easeOutBack.transform(t / 0.22);
              mainScale = subT * 1.35;
            } else if (t < 0.38) {
              final subT = (t - 0.22) / 0.16;
              mainScale = 1.35 - (subT * 0.35);
            } else if (t < 0.65) {
              final subT = (t - 0.38) / 0.27;
              mainScale = 1.0 + math.sin(subT * math.pi) * 0.08;
            } else {
              final subT = (t - 0.65) / 0.35;
              mainScale = 1.0 + (subT * 0.25);
            }

            final double mainOpacity = t < 0.65 ? 1.0 : (1.0 - ((t - 0.65) / 0.35)).clamp(0.0, 1.0);
            final double mainFloatY = t < 0.65 ? 0.0 : -((t - 0.65) / 0.35) * 45.0;

            const mainHeartSize = 110.0;
            widgets.add(
              Positioned(
                left: center.dx - (mainHeartSize / 2),
                top: center.dy - (mainHeartSize / 2) + mainFloatY,
                child: Opacity(
                  opacity: mainOpacity,
                  child: Transform.rotate(
                    angle: _randomRotation,
                    child: Transform.scale(
                      scale: mainScale.clamp(0.0, 2.0),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            top: 4,
                            child: AppIcon(
                              AppIcons.favorite,
                              size: mainHeartSize,
                              color: Colors.black.withValues(alpha: 0.35 * mainOpacity),
                            ),
                          ),
                          ShaderMask(
                            shaderCallback: (bounds) => const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFFFF5277),
                                Color(0xFFFF2D55),
                                Color(0xFFE60039),
                              ],
                            ).createShader(bounds),
                            child: AppIcon(
                              AppIcons.favorite,
                              size: mainHeartSize,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          // ── 2. Radiating Mini Particle Hearts ──────────────────────────────
          final particleProgress = Curves.easeOutCubic.transform(t);
          final particleOpacity = t < 0.35 ? 1.0 : (1.0 - ((t - 0.35) / 0.65)).clamp(0.0, 1.0);

          for (final p in _particles) {
            final currentDist = p.maxDistance * particleProgress;
            final px = center.dx + (math.cos(p.angle) * currentDist) - (p.size / 2);
            final py = center.dy + (math.sin(p.angle) * currentDist) - (p.size / 2) - (p.floatOffset * particleProgress);

            final pScale = (t < 0.20)
                ? (t / 0.20)
                : (1.0 - (t * 0.25)).clamp(0.4, 1.0);

            widgets.add(
              Positioned(
                left: px,
                top: py,
                child: Opacity(
                  opacity: particleOpacity,
                  child: Transform.rotate(
                    angle: p.rotation * particleProgress * 4,
                    child: Transform.scale(
                      scale: pScale,
                      child: AppIcon(
                        AppIcons.favorite,
                        size: p.size,
                        color: p.color,
                        shadows: [
                          BoxShadow(
                            color: p.color.withValues(alpha: 0.45 * particleOpacity),
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.6 * particleOpacity),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return Stack(
            children: widgets,
          );
        },
      ),
    );
  }
}
