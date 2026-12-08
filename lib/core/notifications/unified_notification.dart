import 'package:flutter/material.dart';

enum NotificationStyle { toast, pill, banner }

class UnifiedNotification {
  UnifiedNotification._();

  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static void show(
    BuildContext? context, {
    required String message,
    String? title,
    IconData? icon,
    Color? accentColor,
    Color? backgroundColor,
    Duration duration = const Duration(seconds: 2),
    VoidCallback? onTap,
    NotificationStyle? style,
  }) {
    final text = title != null && title.isNotEmpty ? '$title: $message' : message;
    final messenger = (context != null ? ScaffoldMessenger.maybeOf(context) : null) ??
        messengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: accentColor ?? Colors.white),
                const SizedBox(width: 10),
              ],
              Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis)),
            ],
          ),
          backgroundColor: backgroundColor,
          duration: duration,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  static void clearAll() => messengerKey.currentState?.clearSnackBars();
}
