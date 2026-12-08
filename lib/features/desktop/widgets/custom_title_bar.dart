import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:window_manager/window_manager.dart';

/// Universal desktop title bar / header tray for AniPlix.
///
/// Features:
/// - Sleek 42px dark glassmorphic styling matching the player header.
/// - Auto-detecting back button when pushed via Navigator (or explicitly configured).
/// - Brand logo and customizable Outfit typography.
/// - Extensible [actions] slot for page-specific buttons, badges, and controls.
/// - Window dragging and double-click maximize/restore.
/// - Reactive window control buttons (minimize, maximize/restore, close) with WindowListener.
/// - Implements [PreferredSizeWidget] so it can be used either as an `appBar` in a [Scaffold]
///   or directly inside a [Column].
class CustomTitleBar extends StatefulWidget implements PreferredSizeWidget {
  final String title;
  final Widget? titleWidget;
  final bool? showBackButton;
  final VoidCallback? onBack;
  final List<Widget>? actions;
  final Color? backgroundColor;
  final bool showLogo;
  final double height;

  const CustomTitleBar({
    super.key,
    this.title = 'AniPlix Music',
    this.titleWidget,
    this.showBackButton,
    this.onBack,
    this.actions,
    this.backgroundColor,
    this.showLogo = true,
    this.height = 42.0,
  });

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  State<CustomTitleBar> createState() => _CustomTitleBarState();
}

class _CustomTitleBarState extends State<CustomTitleBar> with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _checkMaximized();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _checkMaximized() async {
    try {
      final isMax = await windowManager.isMaximized();
      if (mounted) setState(() => _isMaximized = isMax);
    } catch (_) {}
  }

  @override
  void onWindowMaximize() {
    if (mounted) setState(() => _isMaximized = true);
  }

  @override
  void onWindowUnmaximize() {
    if (mounted) setState(() => _isMaximized = false);
  }

  @override
  void onWindowRestore() {
    if (mounted) setState(() => _isMaximized = false);
  }

  @override
  Widget build(BuildContext context) {
    final canPop = widget.showBackButton ?? Navigator.of(context).canPop();

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => windowManager.startDragging(),
      onDoubleTap: _toggleMaximize,
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: widget.backgroundColor ?? const Color(0xFF0A0A10).withValues(alpha: 0.95),
          border: Border(
            bottom: BorderSide(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1,
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            // Back Button (shown if page was pushed or explicitly requested)
            if (canPop) ...[
              TitleBarIconButton(
                icon: LucideIcons.arrowLeft,
                tooltip: 'Back (Esc)',
                onTap: widget.onBack ?? () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(width: 8),
            ],

            // App Logo
            if (widget.showLogo) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.asset(
                  'assets/logo.png',
                  width: 18,
                  height: 18,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 10),
            ],

            // Title or Custom Title Widget
            Expanded(
              child: widget.titleWidget ??
                  Text(
                    widget.title,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      shadows: const [
                        Shadow(color: Colors.black87, blurRadius: 4),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
            ),
            const SizedBox(width: 8),

            // Page-specific action icons/widgets
            if (widget.actions != null && widget.actions!.isNotEmpty) ...[
              ...widget.actions!,
              const SizedBox(width: 8),
            ],

            // Window Action Buttons (Minimize, Maximize/Restore, Close)
            _TitleBarWindowButton(
              icon: LucideIcons.minus,
              tooltip: 'Minimize',
              onTap: _minimize,
            ),
            _TitleBarWindowButton(
              icon: _isMaximized ? LucideIcons.copy : LucideIcons.square,
              tooltip: _isMaximized ? 'Restore Down' : 'Maximize',
              onTap: _toggleMaximize,
            ),
            _TitleBarWindowButton(
              icon: LucideIcons.x,
              tooltip: 'Close',
              isClose: true,
              onTap: _close,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _minimize() async {
    await windowManager.minimize();
  }

  Future<void> _toggleMaximize() async {
    try {
      final isMax = await windowManager.isMaximized();
      if (isMax) {
        await windowManager.unmaximize();
      } else {
        await windowManager.maximize();
      }
      if (mounted) setState(() => _isMaximized = !isMax);
    } catch (_) {}
  }

  Future<void> _close() async {
    await windowManager.close();
  }
}

/// Reusable icon button for title bar actions matching the player top bar style.
class TitleBarIconButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? iconColor;
  final double size;

  const TitleBarIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor,
    this.size = 17,
  });

  @override
  State<TitleBarIconButton> createState() => _TitleBarIconButtonState();
}

class _TitleBarIconButtonState extends State<TitleBarIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: _hovered ? Colors.white.withValues(alpha: 0.15) : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              widget.icon,
              color: widget.iconColor ?? Colors.white,
              size: widget.size,
            ),
          ),
        ),
      ),
    );
  }
}

/// Window action button (minimize, maximize/restore, close) matching player aesthetic.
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
    final hoverBg = widget.isClose
        ? const Color(0xFFE50914)
        : Colors.white.withValues(alpha: 0.15);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: 36,
            height: 30,
            decoration: BoxDecoration(
              color: _hovered ? hoverBg : Colors.transparent,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Center(
              child: Icon(
                widget.icon,
                color: _hovered && widget.isClose ? Colors.white : Colors.white70,
                size: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
