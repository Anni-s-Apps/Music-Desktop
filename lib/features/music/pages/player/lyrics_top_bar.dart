import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/features/desktop/services/desktop_subwindow_hub.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/pages/settings/music_settings_page.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class LyricsTopBar extends StatelessWidget {
  final PlayerProvider player;
  final bool isDesktop;
  final VoidCallback? onSettingsTap;

  const LyricsTopBar({
    super.key,
    required this.player,
    required this.isDesktop,
    this.onSettingsTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final scrimBase = isDark ? Colors.black : context.appColors.pageBgColor;
    final primaryText = context.appTextPrimaryColor;
    final secondaryText = context.appTextSecondaryColor;

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 8,
        16,
        18,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            scrimBase.withValues(alpha: isDark ? 0.78 : 0.90),
            Colors.transparent,
          ],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.pop(context),
                icon: AppIcon(
                  AppIcons.chevronDown,
                  color: primaryText,
                  size: 24,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StreamBuilder<MediaItem?>(
                  stream: player.aniplixPlayer.mediaItem,
                  builder: (context, snapshot) {
                    final item = snapshot.data;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item?.title ?? tr.tLyrics,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: primaryText,
                            fontSize: isDesktop ? 16 : 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item?.artist ?? 'Unknown',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: secondaryText,
                            fontSize: isDesktop ? 12.5 : 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              if (isDesktop)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Open Landscape Canvas Window',
                  onPressed: () =>
                      DesktopSubWindowHub.instance.openCanvasWindow(),
                  icon: AppIcon(
                    AppIcons.tv,
                    color: primaryText,
                    size: 20,
                  ),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Lyrics Appearance',
                onPressed: onSettingsTap ??
                    () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MusicSettingsPage(),
                        ),
                      );
                    },
                icon: AppIcon(
                  AppIcons.settings,
                  color: primaryText,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class FloatingLyricsToggleButton extends StatelessWidget {
  const FloatingLyricsToggleButton({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
