import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:window_manager/window_manager.dart';

import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';

class DesktopTitleBar extends StatelessWidget {
  const DesktopTitleBar({super.key});

  static final ValueNotifier<String?> pageTitleNotifier =
      ValueNotifier<String?>(null);
  static final ValueNotifier<List<Widget>> actionsNotifier =
      ValueNotifier<List<Widget>>(const []);

  static void setPageTitle(String? title) {
    final clean = title?.trim();
    if (pageTitleNotifier.value != clean) {
      pageTitleNotifier.value = (clean == null || clean.isEmpty) ? null : clean;
    }
  }

  static void setActions(List<Widget> actions) {
    actionsNotifier.value = List<Widget>.unmodifiable(actions);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: colors.pageBgColor,
        border: Border(
          bottom: BorderSide(color: colors.borderColorSubtle, width: 0.8),
        ),
      ),
      padding: const EdgeInsets.only(left: 12, right: 6),
      child: Row(
        children: [
          Expanded(
            child: DragToMoveArea(
              child: Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: colors.primaryAccent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Center(
                      child: AppIcon(
                        AppIcons.musicNote,
                        color: colors.primaryAccent,
                        size: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ValueListenableBuilder<String?>(
                      valueListenable: pageTitleNotifier,
                      builder: (context, pageTitle, _) {
                        return Text(
                          pageTitle == null
                              ? 'AnRit Music'
                              : 'AnRit Music  •  $pageTitle',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.outfit(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimaryColor,
                            letterSpacing: -0.2,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          ValueListenableBuilder<List<Widget>>(
            valueListenable: actionsNotifier,
            builder: (context, actions, _) {
              if (actions.isEmpty) return const SizedBox.shrink();
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...actions,
                  const SizedBox(width: 6),
                ],
              );
            },
          ),
          _TitleBarWindowButton(
            icon: LucideIcons.minus,
            tooltip: 'Minimize',
            onTap: () => windowManager.minimize(),
          ),
          _TitleBarWindowButton(
            icon: LucideIcons.x,
            tooltip: 'Close',
            isClose: true,
            onTap: () => windowManager.close(),
          ),
        ],
      ),
    );
  }
}

/// Reusable action icon button for the desktop title bar (matches desktop-app).
class DesktopTitleBarActionButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? iconColor;
  final double size;

  const DesktopTitleBarActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor,
    this.size = 16,
  });

  @override
  State<DesktopTitleBarActionButton> createState() =>
      _DesktopTitleBarActionButtonState();
}

class _DesktopTitleBarActionButtonState
    extends State<DesktopTitleBarActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _hovered
                ? colors.textPrimaryColor.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: AppIcon(
            widget.icon,
            color: widget.iconColor ?? colors.textPrimaryColor,
            size: widget.size,
          ),
        ),
      ),
    );
  }
}

/// Window control button (minimize, close) matching desktop-app's exact hover & cursor effects.
class _TitleBarWindowButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final bool isClose;
  final VoidCallback onTap;

  const _TitleBarWindowButton({
    required this.icon,
    required this.tooltip,
    this.isClose = false,
    required this.onTap,
  });

  @override
  State<_TitleBarWindowButton> createState() => _TitleBarWindowButtonState();
}

class _TitleBarWindowButtonState extends State<_TitleBarWindowButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final hoverBg = widget.isClose
        ? const Color(0xFFE50914)
        : colors.textPrimaryColor.withValues(alpha: 0.12);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 36,
          height: 30,
          decoration: BoxDecoration(
            color: _hovered ? hoverBg : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Center(
            child: Icon(
              widget.icon,
              color: _hovered && widget.isClose
                  ? Colors.white
                  : colors.textSecondaryColor,
              size: 13,
            ),
          ),
        ),
      ),
    );
  }
}
