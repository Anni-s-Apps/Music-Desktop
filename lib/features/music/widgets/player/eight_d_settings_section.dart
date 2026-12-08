import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/features/music/models/eight_d_effect.dart';
import 'package:desktop_music_player/features/music/services/eight_d_audio_service.dart';

/// 8D Audio settings UI section:
/// - Master Enabled switch
/// - Direction selector chips (Left to Right / Right to Left)
/// - Period / Duration slider (3.0s - 30.0s, 0.5s step) with live seconds readout
/// - Interactive real-time 360° orbit visualization
class EightDAudioSettingsWidget extends StatelessWidget {
  final bool enabled;
  final EightDDirection direction;
  final double periodSeconds;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<EightDDirection> onDirectionChanged;
  final ValueChanged<double> onPeriodChanged;

  const EightDAudioSettingsWidget({
    super.key,
    required this.enabled,
    required this.direction,
    required this.periodSeconds,
    required this.onEnabledChanged,
    required this.onDirectionChanged,
    required this.onPeriodChanged,
  });

  String _formatSeconds(double sec) {
    if (sec % 1.0 == 0.0) {
      return '${sec.toInt()} s';
    }
    return '${sec.toStringAsFixed(1)} s';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Master Switch ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: AppIcon(
                  AppIcons.headphones,
                  size: 17,
                  color: c.iconPrimaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '8D Audio (Spatial Surround)',
                      style: AppTypography.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimaryColor,
                      ),
                    ),
                    Text(
                      'Dynamic 360° binaural rotation around your head',
                      style: AppTypography.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              Transform.scale(
                scale: 0.75,
                child: Switch.adaptive(
                  value: enabled,
                  onChanged: (val) {
                    HapticFeedback.lightImpact();
                    onEnabledChanged(val);
                  },
                  activeTrackColor: c.primaryAccent,
                ),
              ),
            ],
          ),
        ),

        // ── Expanded Controls when Enabled ──
        if (enabled) ...[
          const SizedBox(height: 8),

          // ── Direction Selector Chips ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Direction',
                  style: AppTypography.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.textSecondaryColor,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildDirectionChip(
                        context: context,
                        targetDirection: EightDDirection.leftToRight,
                        icon: AppIcons.sync,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildDirectionChip(
                        context: context,
                        targetDirection: EightDDirection.rightToLeft,
                        icon: AppIcons.rotate,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── Period Slider with Seconds Readout ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Rotation Period',
                      style: AppTypography.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondaryColor,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.primaryAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _formatSeconds(periodSeconds),
                        style: AppTypography.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: c.primaryAccent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3.0,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                    activeTrackColor: c.primaryAccent,
                    inactiveTrackColor: onSurface.withValues(alpha: 0.1),
                    thumbColor: c.primaryAccent,
                  ),
                  child: Slider(
                    value: periodSeconds.clamp(
                      EightDEffect.minPeriodSeconds,
                      EightDEffect.maxPeriodSeconds,
                    ),
                    min: EightDEffect.minPeriodSeconds,
                    max: EightDEffect.maxPeriodSeconds,
                    divisions: 54, // (30.0 - 3.0) / 0.5 = 54
                    onChanged: (val) {
                      final normalized = EightDEffect.normalizePeriod(val);
                      onPeriodChanged(normalized);
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${EightDEffect.minPeriodSeconds.toInt()} s (Faster)',
                        style: AppTypography.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: c.textTertiaryColor,
                        ),
                      ),
                      Text(
                        '${EightDEffect.maxPeriodSeconds.toInt()} s (Slower)',
                        style: AppTypography.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: c.textTertiaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ── Real-time 8D Orbit Visualizer Indicator ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _buildOrbitIndicator(context),
          ),
        ],
      ],
    );
  }

  Widget _buildDirectionChip({
    required BuildContext context,
    required EightDDirection targetDirection,
    required IconData icon,
  }) {
    final c = context.appColors;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final isSelected = direction == targetDirection;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          onDirectionChanged(targetDirection);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isSelected
                ? c.primaryAccent.withValues(alpha: 0.14)
                : onSurface.withValues(alpha: 0.05),
            border: Border.all(
              color: isSelected ? c.primaryAccent : onSurface.withValues(alpha: 0.1),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(
                icon,
                size: 15,
                color: isSelected ? c.primaryAccent : c.textSecondaryColor,
              ),
              const SizedBox(width: 8),
              Text(
                targetDirection.label,
                style: AppTypography.inter(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? c.primaryAccent : c.textPrimaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrbitIndicator(BuildContext context) {
    final c = context.appColors;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.cardBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.borderColorSubtle),
      ),
      child: Row(
        children: [
          // Live Azimuth Dot Visualizer
          SizedBox(
            width: 38,
            height: 38,
            child: ValueListenableBuilder<EightDSnapshot>(
              valueListenable: EightDAudioService.instance.snapshotNotifier,
              builder: (context, snapshot, _) {
                return CustomPaint(
                  painter: _OrbitPainter(
                    phaseRadians: snapshot.phaseRadians,
                    accentColor: c.primaryAccent,
                    trackColor: onSurface.withValues(alpha: 0.12),
                    isEnabled: snapshot.isEnabled,
                    isPlaying: snapshot.isPlaying,
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ValueListenableBuilder<EightDSnapshot>(
              valueListenable: EightDAudioService.instance.snapshotNotifier,
              builder: (context, snapshot, _) {
                final statusText = !snapshot.isEnabled
                    ? '8D effect is turned off'
                    : snapshot.isPlaying
                        ? 'Orbit active • Azimuth ${(snapshot.phaseRadians * 180 / math.pi).round()}°'
                        : 'Ready • Play track to hear rotation';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Spatial Orbit Monitor',
                      style: AppTypography.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimaryColor,
                      ),
                    ),
                    Text(
                      statusText,
                      style: AppTypography.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: snapshot.isPlaying && snapshot.isEnabled
                            ? c.primaryAccent
                            : c.textTertiaryColor,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  final double phaseRadians;
  final Color accentColor;
  final Color trackColor;
  final bool isEnabled;
  final bool isPlaying;

  _OrbitPainter({
    required this.phaseRadians,
    required this.accentColor,
    required this.trackColor,
    required this.isEnabled,
    required this.isPlaying,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;

    // Orbit ellipse/track
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, trackPaint);

    // Center listener head marker
    final headPaint = Paint()
      ..color = trackColor.withValues(alpha: 0.6)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 3.5, headPaint);

    // Orbiting sound source dot
    // Phase 0 = front (top: -y), π/2 = right (+x), π = back (+y), 3π/2 = left (-x)
    final dotX = center.dx + radius * math.sin(phaseRadians);
    final dotY = center.dy - radius * math.cos(phaseRadians);

    final dotGlow = Paint()
      ..color = (isEnabled && isPlaying)
          ? accentColor.withValues(alpha: 0.4)
          : trackColor.withValues(alpha: 0.2)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(dotX, dotY), 5.5, dotGlow);

    final dotPaint = Paint()
      ..color = (isEnabled && isPlaying) ? accentColor : trackColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(dotX, dotY), 3.0, dotPaint);
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) {
    return oldDelegate.phaseRadians != phaseRadians ||
        oldDelegate.isEnabled != isEnabled ||
        oldDelegate.isPlaying != isPlaying;
  }
}
