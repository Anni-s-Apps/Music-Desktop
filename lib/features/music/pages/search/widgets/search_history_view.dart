import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';

class SearchHistoryView extends StatelessWidget {
  final List<Map<String, String>> searchHistory;
  final List<String> trendingTags;
  final ValueChanged<String> onSearch;
  final ValueChanged<String> onFillSearch;
  final ValueChanged<String> onDeleteHistoryItem;
  final VoidCallback onClearAllHistory;

  const SearchHistoryView({
    super.key,
    required this.searchHistory,
    required this.onSearch,
    required this.onFillSearch,
    required this.onDeleteHistoryItem,
    required this.onClearAllHistory,
    this.trendingTags = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── TOP STICKY 'CLEAR ALL' HEADER ────────────────────────────
        if (searchHistory.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            decoration: BoxDecoration(
              color: context.appColors.pageBgColor,
              border: Border(
                bottom: BorderSide(
                  color: context.appColors.borderColorSubtle.withValues(
                    alpha: 0.5,
                  ),
                  width: 0.5,
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(
                      AppIcons.history,
                      size: 15,
                      color: context.appColors.textSecondaryColor,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      tr.tRecentSearches5c79,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.appColors.textSecondaryColor,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: onClearAllHistory,
                  icon: AppIcon(
                    AppIcons.delete,
                    size: 14,
                    color: context.appColors.primaryAccent,
                  ),
                  label: Text(
                    tr.tClearAll,
                    style: TextStyle(
                      color: context.appColors.primaryAccent,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 30),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),

        // ── HISTORY LIST & TRENDING TAGS ──────────────────────────────
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              if (searchHistory.isNotEmpty) ...[
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: searchHistory.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    thickness: 0.5,
                    indent: 48,
                    endIndent: 16,
                    color: context.appColors.borderColorSubtle.withValues(
                      alpha: 0.35,
                    ),
                  ),
                  itemBuilder: (context, index) {
                    final item = searchHistory[index];
                    final query = item['query'] ?? '';
                    final id = item['id'] ?? '';
                    return InkWell(
                      onTap: () => onSearch(query),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            AppIcon(
                              AppIcons.history,
                              size: 18,
                              color: context.appColors.textSecondaryColor,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                query,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: context.appColors.textPrimaryColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            // ↗ (ArrowOutward) button: append/fill text without submitting
                            IconButton(
                              icon: Icon(
                                Icons.arrow_outward,
                                size: 18,
                                color: context.appColors.textSecondaryColor,
                              ),
                              splashRadius: 18,
                              padding: const EdgeInsets.all(6),
                              constraints: const BoxConstraints(),
                              tooltip: 'Fill into search',
                              onPressed: () => onFillSearch(query),
                            ),
                            const SizedBox(width: 8),
                            // Delete individual query button
                            IconButton(
                              icon: AppIcon(
                                AppIcons.close,
                                size: 16,
                                color: context.appColors.textSecondaryColor,
                              ),
                              splashRadius: 18,
                              padding: const EdgeInsets.all(6),
                              constraints: const BoxConstraints(),
                              tooltip: 'Delete',
                              onPressed: () => onDeleteHistoryItem(
                                id.isNotEmpty ? id : query,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ] else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(
                          AppIcons.history,
                          size: 32,
                          color: context.appColors.textSecondaryColor
                              .withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No recent searches',
                          style: TextStyle(
                            fontSize: 13,
                            color: context.appColors.textSecondaryColor
                                .withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              // Trending Tags section (Everyone is Searching)
              if (trendingTags.isNotEmpty) ...[
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    tr.tEveryoneIsSearching,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: context.appColors.textPrimaryColor,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: trendingTags.map((tag) {
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => onSearch(tag),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: context.appColors.cardBgColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: context.appColors.borderColorSubtle,
                                width: 0.5,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(
                                  AppIcons.trending,
                                  size: 14,
                                  color: context.appColors.primaryAccent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tag,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: context.appColors.textPrimaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
