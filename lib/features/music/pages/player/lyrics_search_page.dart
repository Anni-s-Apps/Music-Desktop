import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:desktop_music_player/features/music/repositories/lyrics/lyrics_repository.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_preview_sheet.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class LyricsSearchDelegate extends SearchDelegate {
  final String mediaID;
  final String? artist;
  final String? album;

  @override
  String? get searchFieldLabel => tr.tSearchLyrics0a29;

  List<Lyrics> lyrics = [];

  LyricsSearchDelegate({required this.mediaID, this.artist, this.album});

  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.appColors;
    final colors = theme.extension<AppColors>()!;
    final surfaces = colors.surfaces;
    final text = colors.text;

    return theme.copyWith(
      scaffoldBackgroundColor: surfaces.bgBase,
      appBarTheme: AppBarTheme(
        backgroundColor: surfaces.bgElevated,
        foregroundColor: text.primary,
        elevation: 0,
        iconTheme: IconThemeData(color: colorScheme.primary),
        titleTextStyle: TextStyle(
          color: text.primary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(color: text.hint, fontSize: 16),
        border: InputBorder.none,
      ),
    );
  }

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          onPressed: () => query = '',
          icon: AppIcon(AppIcons.close, color: context.appColors.icons.primary),
        ),
      if (query.trim().isNotEmpty)
        IconButton(
          onPressed: () => showResults(context),
          icon: AppIcon(AppIcons.search, color: context.appColors.icons.primary),
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      onPressed: () => close(context, null),
      icon: AppIcon(AppIcons.back, color: context.appColors.icons.primary),
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    final colorScheme = context.appColors;

    if (query.trim().isEmpty) {
      return _buildEmptyState(
        context,
        tr.tTypeSomethingToSearch,
        AppIcons.search,
      );
    }

    return FutureBuilder(
      future: LyricsRepository.searchLyrics(query, artist ?? "", album: album),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  color: colorScheme.primary,
                  strokeWidth: 3,
                ),
                SizedBox(height: 16),
                Text(
                  'Searching...',
                  style: TextStyle(
                    color: Theme.of(context)
                        .extension<AppColors>()!
                        .text
                        .secondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }

        if (snapshot.hasError) {
          return _buildEmptyState(
            context,
            'Error: ${snapshot.error.toString().replaceAll('Exception:', '').trim()}',
            AppIcons.error,
          );
        }

        if (!snapshot.hasData || snapshot.data == null) {
          return _buildEmptyState(
            context,
            tr.tNoDataReceived,
            AppIcons.warning,
          );
        }

        if (snapshot.data!.isEmpty) {
          return _buildEmptyState(
            context,
            tr.tNoLyricsFoundFor(query),
            AppIcons.search,
          );
        }

        lyrics = snapshot.data as List<Lyrics>;

        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 12),
          itemCount: lyrics.length,
          itemBuilder: (context, index) => _buildLyricsListItem(context, index),
        );
      },
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    if (query.trim().isEmpty) {
      return _buildEmptyState(
        context,
        tr.tSearchBySongTitle,
        AppIcons.musicNote,
      );
    }

    // Immediately show results when query is pre-filled/populated
    return buildResults(context);
  }

  Widget _buildLyricsListItem(BuildContext context, int index) {
    final theme = Theme.of(context);
    final colorScheme = theme.appColors;
    final colors = theme.extension<AppColors>()!;
    final surfaces = colors.surfaces;
    final text = colors.text;
    final borders = colors.borders;
    final isSynced = lyrics[index].lyricsSynced != null;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: surfaces.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borders.subtle, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            context.read<MusicLyricsProvider>().setLyricsToDB(
              lyrics[index],
              mediaID,
            );
            close(context, lyrics[index]);
          },
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lyrics[index].title,
                  style: TextStyle(
                    color: text.primary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 6),
                Text(
                  lyrics[index].artist,
                  style: TextStyle(
                    color: text.secondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isSynced
                            ? colorScheme.primary.withValues(alpha: 0.15)
                            : surfaces.surface2,
                        borderRadius: BorderRadius.circular(8),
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
                            size: 12,
                            color: isSynced
                                ? colorScheme.primary
                                : text.tertiary,
                          ),
                          SizedBox(width: 4),
                          Text(
                            isSynced ? tr.tSynced5bef : tr.tPlain4cd8,
                            style: TextStyle(
                              color: isSynced
                                  ? context.appTextColor
                                  : text.tertiary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: surfaces.surface2,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borders.subtle, width: 1),
                      ),
                      child: Text(
                        lyrics[index].provider.name.toUpperCase(),
                        style: TextStyle(
                          color: text.tertiary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          LyricsPreviewSheet.show(
                            context,
                            lyrics: lyrics[index],
                            onSelect: () {
                              context
                                  .read<MusicLyricsProvider>()
                                  .setLyricsToDB(lyrics[index], mediaID);
                              close(context, lyrics[index]);
                            },
                            onEdit: () {
                              final playerProvider = context.read<PlayerProvider>();
                              close(context, null);
                            },
                          );
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon(
                                AppIcons.eyeOpen,
                                size: 16,
                                color: colorScheme.primary,
                              ),
                              SizedBox(width: 4),
                              Text(
                                tr.tPreview31fd,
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, String message, IconData icon) {
    final text = Theme.of(context).extension<AppColors>()!.text;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(icon, size: 72, color: context.appColors.icons.secondary.withValues(alpha: 0.3)),
            SizedBox(height: 20),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: text.secondary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
