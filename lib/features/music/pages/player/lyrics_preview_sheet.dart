import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class LyricsPreviewSheet extends StatefulWidget {
  final Lyrics lyrics;
  final VoidCallback? onSelect;
  final VoidCallback? onEdit;

  const LyricsPreviewSheet({
    super.key,
    required this.lyrics,
    this.onSelect,
    this.onEdit,
  });

  static void show(
    BuildContext context, {
    required Lyrics lyrics,
    VoidCallback? onSelect,
    VoidCallback? onEdit,
  }) {
    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          LyricsPreviewSheet(lyrics: lyrics, onSelect: onSelect, onEdit: onEdit),
    );
  }

  @override
  State<LyricsPreviewSheet> createState() => _LyricsPreviewSheetState();
}

class _LyricsPreviewSheetState extends State<LyricsPreviewSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  int _activeTab = 0; // 0 for Plain, 1 for Synced

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxHeight = screenHeight * 0.85;
    final theme = Theme.of(context);
    final colors = theme.extension<AppColors>()!;
    final surfaces = colors.surfaces;
    final text = colors.text;
    final borders = colors.borders;

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: BoxDecoration(
          color: surfaces.sheet,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(color: borders.subtle, width: 1),
            left: BorderSide(color: borders.subtle, width: 1),
            right: BorderSide(color: borders.subtle, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 24,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: text.tertiary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header
            _buildHeader(context),

            // Lyrics content
            Expanded(child: _buildLyricsContent(context)),

            // Action buttons
            _buildActionButtons(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.appColors;
    final colors = theme.extension<AppColors>()!;
    final text = colors.text;
    final surfaces = colors.surfaces;
    final borders = colors.borders;
    final isSynced = widget.lyrics.lyricsSynced != null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Text(
            widget.lyrics.title,
            style: TextStyle(
              color: text.primary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),

          SizedBox(height: 6),

          // Artist
          Text(
            widget.lyrics.artist,
            style: TextStyle(
              color: text.secondary,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),

          SizedBox(height: 14),

          // Status row
          Row(
            children: [
              // Synced status
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isSynced
                      ? colorScheme.primary.withValues(alpha: 0.15)
                      : surfaces.surface2,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSynced
                        ? colorScheme.primary.withValues(alpha: 0.3)
                        : borders.subtle,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(
                      isSynced
                          ? AppIcons.musicNote
                          : AppIcons.edit,
                      size: 14,
                      color: isSynced ? colorScheme.primary : text.tertiary,
                    ),
                    SizedBox(width: 5),
                    Text(
                      isSynced ? tr.tSyncedLyrics : tr.tPlainText,
                      style: TextStyle(
                        color: isSynced ? context.appTextColor : text.tertiary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(width: 10),

              // Provider
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: surfaces.surface2,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borders.subtle, width: 1),
                ),
                child: Text(
                  widget.lyrics.provider.name.toUpperCase(),
                  style: TextStyle(
                    color: text.tertiary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),

              const Spacer(),
              // Save button
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _downloadLyrics(context),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: AppIcon(
                      AppIcons.download,
                      size: 20,
                      color: text.secondary,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 8),
              // Copy button
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _copyLyrics(context),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: AppIcon(
                      AppIcons.copy,
                      size: 20,
                      color: text.secondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLyricsContent(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<AppColors>()!;
    final text = colors.text;
    final surfaces = colors.surfaces;
    final borders = colors.borders;

    final hasSynced = widget.lyrics.lyricsSynced != null && widget.lyrics.lyricsSynced!.trim().isNotEmpty;
    final contentText = _activeTab == 0
        ? widget.lyrics.lyricsPlain
        : (widget.lyrics.lyricsSynced ?? '');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 4, bottom: 10),
            child: Row(
              children: [
                AppIcon(AppIcons.musicNote, size: 16, color: context.appColors.icons.secondary),
                SizedBox(width: 6),
                Text(
                  tr.tLyricsPreview,
                  style: TextStyle(
                    color: text.tertiary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                const Spacer(),
                if (hasSynced) ...[
                  // Plain Tab
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => setState(() => _activeTab = 0),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _activeTab == 0
                              ? colors.primaryAccent.withValues(alpha: 0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _activeTab == 0 ? colors.primaryAccent : Colors.transparent,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          tr.tPlain,
                          style: TextStyle(
                            color: _activeTab == 0 ? colors.primaryAccent : text.secondary,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  // Synced Tab
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => setState(() => _activeTab = 1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _activeTab == 1
                              ? colors.primaryAccent.withValues(alpha: 0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _activeTab == 1 ? colors.primaryAccent : Colors.transparent,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          tr.tSynced,
                          style: TextStyle(
                            color: _activeTab == 1 ? colors.primaryAccent : text.secondary,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ] else if (widget.lyrics.lyricsPlain.isNotEmpty)
                  Text(
                    tr.tLinesChars('${widget.lyrics.lyricsPlain.split('\n').length}', '${widget.lyrics.lyricsPlain.length}'),
                    style: TextStyle(
                      color: text.tertiary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),

          // Lyrics container
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: surfaces.surface1,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borders.subtle, width: 1),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Text(
                  contentText.isNotEmpty
                      ? contentText
                      : tr.tNoLyricsAvailableFor,
                  style: TextStyle(
                    color: text.primary,
                    fontSize: 15,
                    height: 1.8,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.appColors;
    final colors = theme.extension<AppColors>()!;
    final text = colors.text;
    final surfaces = colors.surfaces;
    final borders = colors.borders;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: surfaces.surface2,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: borders.subtle, width: 1.2),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Close Button
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    child: Center(
                      child: Text(
                        tr.tClose,
                        style: TextStyle(
                          color: text.secondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Separator 1
              Container(width: 1, color: borders.subtle),
              // Edit Button
              if (widget.onEdit != null) ...[
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onEdit?.call();
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AppIcon(
                            AppIcons.edit,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                          SizedBox(width: 4),
                          Text(
                            tr.tEdit,
                            style: TextStyle(
                              color: context.appTextColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Separator 2
                Container(width: 1, color: borders.subtle),
              ],
              // Use Button
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.onSelect?.call();
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppIcon(
                          AppIcons.check,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        SizedBox(width: 4),
                        Text(
                          tr.tUse,
                          style: TextStyle(
                            color: context.appTextColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _copyLyrics(BuildContext context) {
    final content = _activeTab == 0
        ? widget.lyrics.lyricsPlain
        : (widget.lyrics.lyricsSynced ?? '');

    Clipboard.setData(ClipboardData(text: content));

    final colorScheme = context.appColors;

    UnifiedNotification.show(
      context,
      message: _activeTab == 0
          ? tr.tPlainLyricsCopiedTo
          : tr.tSyncedLrcLyricsCopied,
      backgroundColor: colorScheme.primary,
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> _downloadLyrics(BuildContext context) async {
    final content = _activeTab == 0
        ? widget.lyrics.lyricsPlain
        : (widget.lyrics.lyricsSynced ?? '');

    if (content.trim().isEmpty) {
      UnifiedNotification.show(
        context,
        message: tr.tNoLyricsAvailableTo,
        duration: const Duration(seconds: 4),
      );
      return;
    }

    final ext = _activeTab == 0 ? 'txt' : 'lrc';
    final rawFileName = '${widget.lyrics.title}_${widget.lyrics.artist}.$ext';
    final safeFileName = rawFileName
        .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
        .replaceAll(RegExp(r'\s+'), '_');

    try {
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/$safeFileName');
      await tempFile.writeAsString(content, flush: true);

      await Share.shareXFiles(
        [XFile(tempFile.path)],
        subject: '${widget.lyrics.title} Lyrics ($ext)',
      );
    } catch (e) {
      UnifiedNotification.show(
        context,
        message: tr.tFailedToSaveFile('$e'),
        duration: const Duration(seconds: 4),
      );
    }
  }
}
