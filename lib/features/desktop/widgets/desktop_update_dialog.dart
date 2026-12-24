import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/desktop/services/desktop_update_service.dart';

class DesktopUpdateDialog extends StatefulWidget {
  final DesktopUpdateInfo info;

  const DesktopUpdateDialog({super.key, required this.info});

  static bool _isOpen = false;

  static Future<void> show(BuildContext context, DesktopUpdateInfo info) async {
    if (_isOpen) return;
    _isOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => DesktopUpdateDialog(info: info),
      );
    } finally {
      _isOpen = false;
    }
  }

  @override
  State<DesktopUpdateDialog> createState() => _DesktopUpdateDialogState();
}

class _DesktopUpdateDialogState extends State<DesktopUpdateDialog> {
  String? _error;

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _startUpdate() async {
    setState(() => _error = null);
    final err =
        await DesktopUpdateService.instance.downloadAndInstall(widget.info);
    if (!mounted) return;
    if (err == 'cancelled') {
      setState(() => _error = null);
    } else if (err != null) {
      setState(() => _error = err);
    }
  }

  Future<void> _openReleasePage() async {
    final uri = Uri.tryParse(widget.info.releaseUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final colors = context.appColors;
    final svc = DesktopUpdateService.instance;
    final info = widget.info;

    return ListenableBuilder(
      listenable: svc,
      builder: (context, _) {
        final downloading = svc.isDownloading;
        final progress = svc.downloadProgress;
        final hasInstaller =
            info.installerUrl != null && info.installerUrl!.isNotEmpty;

        return Dialog(
          backgroundColor: colors.cardBgColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: colors.borderColorSubtle.withValues(alpha: 0.7),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: cs.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: AppIcon(
                            AppIcons.download,
                            size: 20,
                            color: cs.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Update Available',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colors.textPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'v$kAppVersion  →  v${info.version}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: cs.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!downloading)
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: AppIcon(
                            AppIcons.close,
                            size: 18,
                            color: colors.textSecondaryColor,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (info.releaseNotes.isNotEmpty) ...[
                    Text(
                      "What's New",
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textSecondaryColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxHeight: 160),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.pageBgColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colors.borderColorSubtle
                              .withValues(alpha: 0.55),
                        ),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          info.releaseNotes,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color:
                                colors.textPrimaryColor.withValues(alpha: 0.9),
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (downloading) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress > 0 ? progress : null,
                        minHeight: 7,
                        backgroundColor:
                            colors.borderColorSubtle.withValues(alpha: 0.4),
                        valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Downloading installer…',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.textSecondaryColor,
                          ),
                        ),
                        Text(
                          svc.totalBytes > 0
                              ? '${_formatBytes(svc.receivedBytes)} / ${_formatBytes(svc.totalBytes)} (${(progress * 100).round()}%)'
                              : _formatBytes(svc.receivedBytes),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimaryColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_error != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _error!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      if (!downloading)
                        TextButton(
                          onPressed: () async {
                            await svc.skipVersion(info.version);
                            if (context.mounted) Navigator.of(context).pop();
                          },
                          child: Text(
                            'Skip v${info.version}',
                            style: TextStyle(color: colors.textSecondaryColor),
                          ),
                        )
                      else
                        TextButton(
                          onPressed: svc.cancelDownload,
                          child: Text(
                            'Cancel',
                            style: TextStyle(color: cs.error),
                          ),
                        ),
                      const Spacer(),
                      if (!downloading) ...[
                        TextButton(
                          onPressed: _openReleasePage,
                          child: Text(
                            'GitHub',
                            style: TextStyle(color: colors.textSecondaryColor),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed:
                              hasInstaller ? _startUpdate : _openReleasePage,
                          icon: AppIcon(
                            AppIcons.download,
                            size: 16,
                            color: cs.onPrimary,
                          ),
                          label: Text(
                            hasInstaller
                                ? (_error != null ? 'Retry' : 'Update Now')
                                : 'Open Release',
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
