import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class LyricsSyncControls extends StatelessWidget {
  final Duration offset;
  final VoidCallback onDecreaseStart;
  final VoidCallback onIncreaseStart;
  final VoidCallback onStop;
  final VoidCallback onReset;
  final VoidCallback onDone;

  const LyricsSyncControls({
    super.key,
    required this.offset,
    required this.onDecreaseStart,
    required this.onIncreaseStart,
    required this.onStop,
    required this.onReset,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final pillBase = isDark ? Colors.white : Colors.black;
    final primaryInk = context.appTextPrimaryColor;
    final secondaryInk = context.appTextSecondaryColor;

    return Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(40),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: pillBase.withValues(alpha: isDark ? 0.1 : 0.08),
              borderRadius: BorderRadius.circular(40),
              border: Border.all(color: pillBase.withValues(alpha: 0.15)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _HoldIconButton(
                  icon: AppIcons.close,
                  onStart: onDecreaseStart,
                  onStop: onStop,
                ),
                InkWell(
                  onTap: onReset,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${offset.inMilliseconds > 0 ? '+' : ''}${offset.inMilliseconds}ms',
                          style: TextStyle(
                            color: primaryInk,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          tr.tTapToReset,
                          style: TextStyle(
                            color: secondaryInk,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _HoldIconButton(
                  icon: AppIcons.add,
                  onStart: onIncreaseStart,
                  onStop: onStop,
                ),
                Container(
                  width: 1,
                  height: 22,
                  color: pillBase.withValues(alpha: 0.2),
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Done',
                  onPressed: onDone,
                  icon: AppIcon(AppIcons.close,
                    color: primaryInk,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HoldIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onStart;
  final VoidCallback onStop;

  const _HoldIconButton({
    required this.icon,
    required this.onStart,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onStart(),
      onTapUp: (_) => onStop(),
      onTapCancel: onStop,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AppIcon(icon, color: context.appColors.icons.primary, size: 22),
      ),
    );
  }
}
