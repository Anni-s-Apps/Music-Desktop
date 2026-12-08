import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_options_sheet.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class ReelsTopAppBar extends StatelessWidget {
  final MediaItemModel model;
  final Color paletteColor;

  const ReelsTopAppBar({
    super.key,
    required this.model,
    required this.paletteColor,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = paletteColor == Colors.black ? Colors.white : paletteColor;

    return Row(
        children: [
          if (Navigator.of(context).canPop()) ...[
            ReelsTopSquircleButton(
              icon: AppIcons.chevronDown,
              iconSize: 24,
              tooltip: tr.tBack0557,
              onTap: () => Navigator.of(context).pop(),
              paletteColor: activeColor,
            ),
            const SizedBox(width: 12),
          ],

          // 2. Center Song Title & Artist Details (Vertical text column)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  model.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  model.artist ?? 'Unknown Artist',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 12),

          // 3. More Options Menu Button (Moved from sidebar)
          ReelsTopSquircleButton(
            icon: AppIcons.moreVert,
            iconSize: 20,
            tooltip: tr.tMoreOptions,
            onTap: () => showDefaultOptionsSheet(context, model),
            paletteColor: activeColor,
          ),
        ],
      );
  }
}

class ReelsTopSquircleButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final double size;
  final double iconSize;
  final bool isPrimary;
  final Color paletteColor;

  const ReelsTopSquircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.tooltip,
    required this.paletteColor,
    this.size = 38.0,
    this.iconSize = 20.0,
    this.isPrimary = false,
  });

  @override
  State<ReelsTopSquircleButton> createState() => _ReelsTopSquircleButtonState();
}

class _ReelsTopSquircleButtonState extends State<ReelsTopSquircleButton> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed == value) return;
    setState(() => _isPressed = value);
  }

  Future<void> _handleTap() async {
    await HapticFeedback.selectionClick();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(16);

    return Tooltip(
      message: widget.tooltip,
      child: AnimatedScale(
        scale: _isPressed ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.isPrimary
                ? widget.paletteColor
                : Colors.black.withValues(alpha: 0.38),
            borderRadius: borderRadius,
            border: Border.all(
              color: widget.isPrimary
                  ? Colors.white.withValues(alpha: 0.35)
                  : Colors.white.withValues(alpha: 0.18),
              width: 1.2,
            ),
            boxShadow: widget.isPrimary
                ? [
                    BoxShadow(
                      color: widget.paletteColor.withValues(alpha: 0.40),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : [],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: borderRadius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              onTap: _handleTap,
              onTapDown: (_) => _setPressed(true),
              onTapUp: (_) => _setPressed(false),
              onTapCancel: () => _setPressed(false),
              child: Center(
                child: AppIcon(
                  widget.icon,
                  color: Colors.white,
                  size: widget.iconSize,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
