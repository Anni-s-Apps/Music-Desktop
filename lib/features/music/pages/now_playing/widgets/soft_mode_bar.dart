import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/services/player/aniplix_player.dart';
import 'package:desktop_music_player/features/music/widgets/audio_output_panel.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
/// Now Playing action row: [Soft Mode] [Audio output].
/// When Soft Mode is on, a wave-style volume strip sits right above the row.
class SoftModeBar extends StatelessWidget {
  final AniplixMusicPlayer player;
  final bool vertical;
  const SoftModeBar({
    super.key,
    required this.player,
    this.vertical = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return StreamBuilder<bool>(
      stream: player.softMode,
      initialData: player.softMode.value,
      builder: (context, onSnap) {
        final on = onSnap.data ?? false;
        return StreamBuilder<double>(
          stream: player.softPercent,
          initialData: player.softPercent.value,
          builder: (context, pctSnap) {
            final pct = (pctSnap.data ?? 0.3).clamp(0.05, 1.0);
            return Padding(
              padding: EdgeInsets.symmetric(
                horizontal: vertical ? 0 : 16,
                vertical: 4,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: on
                        ? Padding(
                            padding: const EdgeInsets.only(top: 10, bottom: 12),
                            child: _SoftWave(
                              value: pct,
                              color: colors.primaryAccent,
                              track: context.isDark
                                  ? const Color(0xFF333338)
                                  : const Color(0xFFDCDCE2),
                              bgColor: colors.cardBgColor,
                              borderColor: colors.borderColorSubtle,
                              textColor: colors.textPrimaryColor,
                              onChanged: (v) =>
                                  player.setSoftPercent(v, persist: false),
                              onEnd: () => player.setSoftPercent(pct),
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _ActionChip(
                        icon: on ? AppIcons.volumeMute : AppIcons.volumeUp,
                        label: on
                            ? tr.tSoft('${(pct * 100).round()}')
                            : tr.tSoftMode,
                        active: on,
                        expand: false,
                        onTap: () => player.setSoftMode(!on),
                      ),
                      const SizedBox(width: 8),
                      _ActionChip(
                        icon: AppIcons.headphones,
                        label: tr.tOutput,
                        active: false,
                        expand: false,
                        onTap: () => showAudioOutputSheet(context),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final bool expand;
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final fg = active ? Colors.white : colors.textPrimaryColor;
    final chip = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: active ? colors.primaryAccent : colors.cardBgColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? colors.primaryAccent : colors.borderColorSubtle,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(icon, size: 13.5, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return expand ? Expanded(child: chip) : chip;
  }
}

/// Exact Pulse post card soundwave bars (ThreadAudioSoundwave) with static colors.
class _SoftWave extends StatelessWidget {
  final double value;
  final Color color;
  final Color track;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;
  final ValueChanged<double> onChanged;
  final VoidCallback onEnd;
  const _SoftWave({
    required this.value,
    required this.color,
    required this.track,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
    required this.onChanged,
    required this.onEnd,
  });

  static const int _bars = 28;
  static const double _maxHeight = 20.0;
  static const List<double> _baseHeights = [
    0.25, 0.45, 0.75, 0.95, 0.60, 0.35, 0.80, 0.90, 0.65, 0.40,
    0.75, 1.00, 0.85, 0.50, 0.30, 0.65, 0.95, 0.70, 0.45, 0.60,
    0.85, 0.55, 0.35, 0.25, 0.40, 0.60, 0.80, 0.50, 0.30, 0.20,
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: LayoutBuilder(
      builder: (context, box) {
        const labelW = 42.0;
        final w = (box.maxWidth - labelW).clamp(1.0, double.infinity);
        void update(double dx) => onChanged((dx / w).clamp(0.05, 1.0));
        return Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => update(d.localPosition.dx),
                onTapUp: (_) => onEnd(),
                onHorizontalDragUpdate: (d) => update(d.localPosition.dx),
                onHorizontalDragEnd: (_) => onEnd(),
                child: SizedBox(
                  height: _maxHeight,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List.generate(_bars, (index) {
                      final baseH = _baseHeights[index % _baseHeights.length];
                      final barHeight =
                          (baseH * _maxHeight).clamp(3.0, _maxHeight);
                      final barNormalizedPos = index / (_bars - 1);
                      final isActive = barNormalizedPos <= value;
                      return Expanded(
                        child: Center(
                          child: Container(
                            width: 2.2,
                            height: barHeight,
                            decoration: BoxDecoration(
                              color: isActive ? color : track,
                              borderRadius: BorderRadius.circular(1.5),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: labelW,
              child: Text(
                '${(value * 100).round()}%',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
          ],
        );
      },
      ),
    );
  }
}
