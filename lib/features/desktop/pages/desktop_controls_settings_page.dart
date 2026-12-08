import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/features/desktop/services/desktop_keybindings_service.dart';

/// Game-style Keybindings & Desktop Controls settings page.
class DesktopControlsSettingsPage extends StatefulWidget {
  const DesktopControlsSettingsPage({super.key});

  @override
  State<DesktopControlsSettingsPage> createState() =>
      _DesktopControlsSettingsPageState();
}

class _DesktopControlsSettingsPageState
    extends State<DesktopControlsSettingsPage> {
  DesktopAction? _recordingAction;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_captureKey);
  }

  @override
  void dispose() {
    DesktopKeybindingsService.instance.isCapturing = false;
    HardwareKeyboard.instance.removeHandler(_captureKey);
    super.dispose();
  }

  static bool _isModifierOnly(LogicalKeyboardKey k) {
    return k == LogicalKeyboardKey.controlLeft ||
        k == LogicalKeyboardKey.controlRight ||
        k == LogicalKeyboardKey.shiftLeft ||
        k == LogicalKeyboardKey.shiftRight ||
        k == LogicalKeyboardKey.altLeft ||
        k == LogicalKeyboardKey.altRight ||
        k == LogicalKeyboardKey.metaLeft ||
        k == LogicalKeyboardKey.metaRight;
  }

  bool _captureKey(KeyEvent event) {
    final target = _recordingAction;
    if (target == null) return false;
    if (event is! KeyDownEvent) return true;
    if (_isModifierOnly(event.logicalKey)) return true;

    final hw = HardwareKeyboard.instance;
    final next = KeyBinding.fromKey(
      event.logicalKey,
      ctrl: hw.isControlPressed,
      shift: hw.isShiftPressed,
      alt: hw.isAltPressed,
    );

    setState(() => _recordingAction = null);
    DesktopKeybindingsService.instance.isCapturing = false;

    DesktopKeybindingsService.instance.setBinding(target, next).then((swapped) {
      if (!mounted) return;
      final msg = swapped != null
          ? '${target.label} -> ${next.displayLabel} (swapped with ${swapped.label})'
          : '${target.label} -> ${next.displayLabel}';
      UnifiedNotification.show(
        context,
        message: msg,
        icon: AppIcons.checkCircle,
      );
    });
    return true;
  }

  void _startRecording(DesktopAction action) {
    setState(() {
      if (_recordingAction == action) {
        _recordingAction = null;
        DesktopKeybindingsService.instance.isCapturing = false;
      } else {
        _recordingAction = action;
        DesktopKeybindingsService.instance.isCapturing = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final categories = ['Playback', 'Audio & Volume', 'Navigation'];

    return Scaffold(
      backgroundColor: colors.pageBgColor,
      appBar: AppBar(
        backgroundColor: colors.pageBgColor,
        elevation: 0,
        leading: IconButton(
          icon: AppIcon(AppIcons.back, color: colors.textPrimaryColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Keyboard & Controls',
          style: AppTypography.outfit(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: colors.textPrimaryColor,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              setState(() => _recordingAction = null);
              DesktopKeybindingsService.instance.isCapturing = false;
              await DesktopKeybindingsService.instance.resetDefaults();
              if (!context.mounted) return;
              UnifiedNotification.show(
                context,
                message: 'Keybindings reset to defaults',
                icon: AppIcons.refresh,
              );
            },
            icon: AppIcon(AppIcons.refresh, size: 16, color: colors.primaryAccent),
            label: Text(
              'Reset',
              style: TextStyle(
                color: colors.primaryAccent,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListenableBuilder(
        listenable: DesktopKeybindingsService.instance,
        builder: (context, _) {
          final svc = DesktopKeybindingsService.instance;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: colors.cardBgColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.borderColorSubtle),
                ),
                child: Row(
                  children: [
                    AppIcon(
                      AppIcons.info,
                      size: 18,
                      color: colors.primaryAccent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Click any key badge below, then press your desired key (supports Ctrl / Shift / Alt combos). Touchpad scroll & vertical swipe on Now Playing artwork adjust volume.',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textSecondaryColor,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              for (final cat in categories) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                  child: Text(
                    cat.toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: colors.textSecondaryColor,
                    ),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: colors.cardBgColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.borderColorSubtle),
                  ),
                  child: Column(
                    children: [
                      for (final action in DesktopAction.values
                          .where((a) => a.category == cat))
                        _KeybindingRow(
                          action: action,
                          binding: svc.bindingFor(action),
                          isRecording: _recordingAction == action,
                          onTap: () => _startRecording(action),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _KeybindingRow extends StatelessWidget {
  final DesktopAction action;
  final KeyBinding binding;
  final bool isRecording;
  final VoidCallback onTap;

  const _KeybindingRow({
    required this.action,
    required this.binding,
    required this.isRecording,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Text(
                action.label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimaryColor,
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isRecording
                    ? colors.primaryAccent
                    : colors.pageBgColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isRecording
                      ? colors.primaryAccent
                      : colors.borderColorSubtle,
                ),
              ),
              child: Text(
                isRecording ? 'Press any key...' : binding.displayLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isRecording ? Colors.white : colors.textPrimaryColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
