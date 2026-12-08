import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';

enum DesktopTab {
  explore,
  simpHome,
  reels,
  search,
  finder,
  library,
  localMusic,
  downloads,
  settings,
}

class DesktopSidebar extends StatelessWidget {
  const DesktopSidebar({
    super.key,
    required this.selectedTab,
    required this.compact,
    required this.onSelectTab,
    required this.onToggleCompact,
    required this.onOpenNowPlaying,
  });

  final DesktopTab selectedTab;
  final bool compact;
  final ValueChanged<DesktopTab> onSelectTab;
  final VoidCallback onToggleCompact;
  final VoidCallback onOpenNowPlaying;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = compact ? 68.0 : 210.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: width,
      decoration: BoxDecoration(
        color: colors.pageBgColor,
        border: Border(
          right: BorderSide(color: colors.borderColorSubtle, width: 0.8),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 140;
          return Column(
            crossAxisAlignment:
                isCompact ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isCompact ? 10 : 14,
                  14,
                  isCompact ? 10 : 10,
                  6,
                ),
                child: Row(
                  mainAxisAlignment: isCompact
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.spaceBetween,
                  children: [
                    if (!isCompact)
                      Text(
                        'MENU',
                        style: AppTypography.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: colors.textTertiaryColor,
                        ),
                      ),
                    IconButton(
                      tooltip: isCompact ? 'Expand sidebar' : 'Collapse sidebar',
                      onPressed: onToggleCompact,
                      iconSize: 18,
                      visualDensity: VisualDensity.compact,
                      icon: AppIcon(
                        isCompact
                            ? AppIcons.chevronRight
                            : AppIcons.chevronLeft,
                        size: 18,
                        color: colors.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 10 : 12,
                    vertical: 6,
                  ),
                  child: Column(
                    crossAxisAlignment: isCompact
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    children: [
                      if (!isCompact) _SectionLabel('DISCOVER'),
                      _SidebarItem(
                        icon: AppIcons.navExplore,
                        label: 'Explore',
                        selected: selectedTab == DesktopTab.explore,
                        compact: isCompact,
                        onTap: () => onSelectTab(DesktopTab.explore),
                      ),
                      _SidebarItem(
                        icon: AppIcons.navHome,
                        label: 'For You',
                        selected: selectedTab == DesktopTab.simpHome,
                        compact: isCompact,
                        onTap: () => onSelectTab(DesktopTab.simpHome),
                      ),
                      _SidebarItem(
                        icon: AppIcons.playCircle,
                        label: 'Reels',
                        selected: selectedTab == DesktopTab.reels,
                        compact: isCompact,
                        onTap: () => onSelectTab(DesktopTab.reels),
                      ),
                      _SidebarItem(
                        icon: AppIcons.search,
                        label: tr.tSearchMusic,
                        selected: selectedTab == DesktopTab.search,
                        compact: isCompact,
                        onTap: () => onSelectTab(DesktopTab.search),
                      ),
                      _SidebarItem(
                        icon: AppIcons.aiSparkle,
                        label: 'Content Finder',
                        selected: selectedTab == DesktopTab.finder,
                        compact: isCompact,
                        onTap: () => onSelectTab(DesktopTab.finder),
                      ),
                      const SizedBox(height: 16),
                      if (!isCompact) _SectionLabel('YOUR LIBRARY'),
                      _SidebarItem(
                        icon: AppIcons.musicNote,
                        label: 'Library',
                        selected: selectedTab == DesktopTab.library,
                        compact: isCompact,
                        onTap: () => onSelectTab(DesktopTab.library),
                      ),
                      _SidebarItem(
                        icon: AppIcons.folder,
                        label: 'Local Music',
                        selected: selectedTab == DesktopTab.localMusic,
                        compact: isCompact,
                        onTap: () => onSelectTab(DesktopTab.localMusic),
                      ),
                      _SidebarItem(
                        icon: AppIcons.download,
                        label: 'Downloads',
                        selected: selectedTab == DesktopTab.downloads,
                        compact: isCompact,
                        onTap: () => onSelectTab(DesktopTab.downloads),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isCompact ? 10 : 12,
                  4,
                  isCompact ? 10 : 12,
                  12,
                ),
                child: Column(
                  children: [
                    _NowPlayingSidebarCard(
                      compact: isCompact,
                      onTap: onOpenNowPlaying,
                    ),
                    const SizedBox(height: 6),
                    _SidebarItem(
                      icon: AppIcons.settings,
                      label: tr.tMusicSettings,
                      selected: selectedTab == DesktopTab.settings,
                      compact: isCompact,
                      onTap: () => onSelectTab(DesktopTab.settings),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      child: Text(
        text,
        style: AppTypography.outfit(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: context.appColors.textTertiaryColor,
        ),
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final dynamic icon;
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final selected = widget.selected;

    final bg = selected
        ? colors.primaryAccent
        : (_hover
            ? colors.cardBgColor.withValues(alpha: 0.85)
            : Colors.transparent);

    final fg = selected
        ? colors.onPrimaryAccent
        : (_hover ? colors.textPrimaryColor : colors.textSecondaryColor);

    final item = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          margin: const EdgeInsets.symmetric(vertical: 2),
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact ? 0 : 12,
            vertical: 10,
          ),
          width: widget.compact ? 46 : double.infinity,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: colors.primaryAccent.withValues(alpha: 0.24),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: widget.compact
              ? Center(child: AppIcon(widget.icon, color: fg, size: 20))
              : Row(
                  children: [
                    AppIcon(widget.icon, color: fg, size: 19),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.outfit(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: fg,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );

    return widget.compact ? Tooltip(message: widget.label, child: item) : item;
  }
}

class _NowPlayingSidebarCard extends StatelessWidget {
  const _NowPlayingSidebarCard({
    required this.compact,
    required this.onTap,
  });
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final player = context.read<PlayerProvider>();
    final colors = context.appColors;

    return StreamBuilder<MediaItem?>(
      stream: player.aniplixPlayer.mediaItem,
      builder: (context, snap) {
        final item = snap.data;
        if (item == null) return const SizedBox.shrink();

        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Tooltip(
            message: tr.tNowPlaying,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
            child: Container(
              padding: EdgeInsets.all(compact ? 6 : 8),
              decoration: BoxDecoration(
                color: colors.cardBgColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.borderColorSubtle),
              ),
              child: compact
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 34,
                        height: 34,
                        child: MusicAlbumArt(
                          artUriStr: item.artUri?.toString() ?? '',
                          quality: ImageQuality.low,
                        ),
                      ),
                    )
                  : Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 34,
                            height: 34,
                            child: MusicAlbumArt(
                              artUriStr: item.artUri?.toString() ?? '',
                              quality: ImageQuality.low,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.outfit(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimaryColor,
                                ),
                              ),
                              Text(
                                item.artist ?? 'Playing',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.outfit(
                                  fontSize: 10.5,
                                  color: colors.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        );
      },
    );
  }
}
