import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';

/// An Instagram/TikTok-style animated heart burst overlay for Music Reels.
/// Pops a big bouncing heart accompanied by 8+ radiating floating mini hearts,
/// complete with multi-stage haptic heartbeat pulses.
class ReelsHeartBurstOverlay extends StatefulWidget {
  const ReelsHeartBurstOverlay({super.key});

  @override
  State<ReelsHeartBurstOverlay> createState() => ReelsHeartBurstOverlayState();
}

class _HeartParticle {
  final double angle;
  final double maxDistance;
  final double size;
  final double rotation;
  final Color color;
  final double floatOffset;

  _HeartParticle({
    required this.angle,
    required this.maxDistance,
    required this.size,
    required this.rotation,
    required this.color,
    required this.floatOffset,
  });
}

class _BurstInstance {
  final int id;
  final Offset position;
  final List<_HeartParticle> particles;
  final double randomRotation;
  final bool showMainHeart;

  _BurstInstance({
    required this.id,
    required this.position,
    required this.particles,
    required this.randomRotation,
    this.showMainHeart = true,
  });
}

class ReelsHeartBurstOverlayState extends State<ReelsHeartBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  final List<_BurstInstance> _bursts = [];
  int _nextId = 0;

  static const _particleColors = [
    Color(0xFFFF2D55), // Vibrant Neon Red
    Color(0xFFFF375F), // Hot Pink
    Color(0xFFFF5252), // Red Accent
    Color(0xFFFF4081), // Pink Accent
    Color(0xFFFF6584), // Coral Rose
    Colors.white,      // Pure Sparkle
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );

    _animController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) {
          setState(() {
            _bursts.clear();
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  /// Trigger the burst at the given position.
  /// [showMainHeart]: false generates only radiating floating particles without the big center heart (e.g. for sidebar clicks).
  void triggerBurst(Offset pos, {bool showMainHeart = true}) {
    // 1. Haptic feedback
    if (showMainHeart) {
      HapticFeedback.mediumImpact();
      Future.delayed(const Duration(milliseconds: 80), () {
        HapticFeedback.lightImpact();
      });
      Future.delayed(const Duration(milliseconds: 160), () {
        HapticFeedback.selectionClick();
      });
    } else {
      HapticFeedback.mediumImpact();
      Future.delayed(const Duration(milliseconds: 70), () {
        HapticFeedback.selectionClick();
      });
    }

    final random = math.Random();

    // 2. Generate 8-12 radial mini-heart particles
    final particleCount = showMainHeart ? (8 + random.nextInt(4)) : (10 + random.nextInt(4));
    final particles = <_HeartParticle>[];
    for (int i = 0; i < particleCount; i++) {
      final double angle;
      if (showMainHeart) {
        // 360 degree spread around tap
        final baseAngle = (i * 2 * math.pi) / particleCount;
        final jitter = (random.nextDouble() - 0.5) * 0.5;
        angle = baseAngle + jitter;
      } else {
        // Fountain burst angled towards the left & upwards (away from right screen edge)
        final baseAngle = (math.pi * 0.62) + ((i / (particleCount - 1)) * (math.pi * 0.95));
        final jitter = (random.nextDouble() - 0.5) * 0.35;
        angle = baseAngle + jitter;
      }

      final maxDistance = showMainHeart
          ? (70.0 + random.nextDouble() * 75.0)
          : (50.0 + random.nextDouble() * 70.0);
      final size = showMainHeart
          ? (16.0 + random.nextDouble() * 14.0)
          : (14.0 + random.nextDouble() * 12.0);
      final rotation = (random.nextDouble() - 0.5) * 0.8;
      final color = _particleColors[random.nextInt(_particleColors.length)];
      final floatOffset = showMainHeart
          ? (30.0 + random.nextDouble() * 40.0)
          : (25.0 + random.nextDouble() * 35.0);

      particles.add(
        _HeartParticle(
          angle: angle,
          maxDistance: maxDistance,
          size: size,
          rotation: rotation,
          color: color,
          floatOffset: floatOffset,
        ),
      );
    }

    final burst = _BurstInstance(
      id: _nextId++,
      position: pos,
      particles: particles,
      randomRotation: (random.nextDouble() - 0.5) * 0.35,
      showMainHeart: showMainHeart,
    );

    setState(() {
      _bursts
        ..clear()
        ..add(burst);
    });

    _animController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    if (_bursts.isEmpty) return const SizedBox.shrink();

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _animController,
        builder: (context, _) {
          final t = _animController.value;
          if (_bursts.isEmpty) return const SizedBox.shrink();

          return Stack(
            children: [
              for (final burst in _bursts)
                ..._buildBurstWidgets(burst, t),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildBurstWidgets(_BurstInstance burst, double t) {
    final widgets = <Widget>[];
    final center = burst.position;

    // ── 1. Big Center Heart Animation (Only when showMainHeart is true) ──────
    if (burst.showMainHeart) {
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
              angle: burst.randomRotation,
              child: Transform.scale(
                scale: mainScale.clamp(0.0, 2.0),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Soft dark drop shadow directly on heart (no background container/circle)
                    Positioned(
                      top: 4,
                      child: AppIcon(
                        AppIcons.favorite,
                        size: mainHeartSize,
                        color: Colors.black.withValues(alpha: 0.35 * mainOpacity),
                      ),
                    ),
                    // Foreground Shiny Red-Pink Heart (100% transparent background)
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

    // ── 2. Radiating Mini Particle Hearts ────────────────────────────────────
    // Particles explode quickly then float up gently while fading out
    final particleProgress = Curves.easeOutCubic.transform(t);
    final particleOpacity = t < 0.35 ? 1.0 : (1.0 - ((t - 0.35) / 0.65)).clamp(0.0, 1.0);

    for (final p in burst.particles) {
      final currentDist = p.maxDistance * particleProgress;
      // Radial explosion + upward float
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
                ),
              ),
            ),
          ),
        ),
      );
    }

    return widgets;
  }
}
