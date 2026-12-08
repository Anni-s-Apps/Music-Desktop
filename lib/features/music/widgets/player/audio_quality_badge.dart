import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/features/music/models/music_str_consts.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/core/transitions/app_transitions.dart';

class AudioQualityBadge extends StatefulWidget {
  const AudioQualityBadge({super.key});

  @override
  State<AudioQualityBadge> createState() => _AudioQualityBadgeState();
}

class _AudioQualityBadgeState extends State<AudioQualityBadge> {
  String _qualityKey = 'high';

  @override
  void initState() {
    super.initState();
    _loadQuality();
  }

  Future<void> _loadQuality() async {
    final q = await MusicDBService.getSettingStr(MusicStrConsts.strmQuality) ?? 'high';
    if (mounted) setState(() => _qualityKey = q.toLowerCase());
  }

  String get _displayLabel {
    switch (_qualityKey) {
      case 'very_high':
        return 'MAX';
      case 'high':
        return 'HQ 320k';
      case 'medium':
        return '160k';
      case 'low':
        return '96k';
      default:
        return 'HQ';
    }
  }

  void _showQualitySheet(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      sheetAnimationStyle: kAnniSheetAnimationStyle,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E24) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.appColors.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  AppIcon(AppIcons.settings, size: 20, color: theme.appColors.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Streaming Audio Quality',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.appColors.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildQualityTile('Very High', 'Lossless / Max Available Bitrate', 'very_high', theme, sheetContext),
              _buildQualityTile('High (Recommended)', '320 kbps Crisp Audio', 'high', theme, sheetContext),
              _buildQualityTile('Medium', '160 kbps Balanced Playback', 'medium', theme, sheetContext),
              _buildQualityTile('Low', '96 kbps Data Saver Mode', 'low', theme, sheetContext),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQualityTile(
    String title,
    String subtitle,
    String key,
    ThemeData theme,
    BuildContext sheetContext,
  ) {
    final isSelected = _qualityKey == key;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: isSelected ? theme.appColors.primary : theme.appColors.onSurface.withValues(alpha: 0.4),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
          color: theme.appColors.onSurface,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: theme.appColors.onSurface.withValues(alpha: 0.6),
        ),
      ),
      onTap: () async {
        Navigator.pop(sheetContext);
        await MusicDBService.putSettingStr(MusicStrConsts.strmQuality, key);
        setState(() => _qualityKey = key);
        if (mounted) {
          UnifiedNotification.show(
            context,
            message: 'Audio Quality set to $title',
            duration: const Duration(seconds: 1),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => _showQualitySheet(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: theme.appColors.primary.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: theme.appColors.primary.withValues(alpha: 0.3),
              width: 1.0,
            ),
          ),
          child: Text(
            _displayLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: theme.appColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}
