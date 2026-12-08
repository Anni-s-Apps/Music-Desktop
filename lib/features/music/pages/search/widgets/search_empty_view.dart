import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class SearchEmptyView extends StatelessWidget {
  final List<String> trendingTags;
  final List<Map<String, String>> searchHistory;
  final ValueChanged<String> onSearch;
  final ValueChanged<String>? onFillSearch;
  final ValueChanged<String>? onDeleteHistoryItem;
  final VoidCallback? onClearHistory;

  const SearchEmptyView({
    super.key,
    required this.trendingTags,
    required this.onSearch,
    this.onFillSearch,
    this.searchHistory = const [],
    this.onDeleteHistoryItem,
    this.onClearHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. RECENT SEARCHES (Exact MovieBox / SearchHotWidget Style) ──
          if (searchHistory.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    tr.tRecentSearches5c79,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: context.appColors.textPrimaryColor,
                    ),
                  ),
                  TextButton(
                    onPressed: onClearHistory,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: const Size(0, 30),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      tr.tClearAll,
                      style: TextStyle(
                        color: context.appColors.textSecondaryColor,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: searchHistory.map((item) {
                  final title = item['query'] ?? '';
                  return Material(
                    color: Colors.transparent,
                    child: Container(
                      decoration: BoxDecoration(
                        color: context.appColors.cardBgColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: context.appColors.borderColorSubtle,
                          width: 0.5,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: IntrinsicHeight(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Left Section: Search Action
                              InkWell(
                                onTap: () => onSearch(title),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppIcon(
                                        AppIcons.history,
                                        size: 14,
                                        color: context.appColors.textSecondaryColor,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        title,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w400,
                                          color: context.appColors.textPrimaryColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Fill Into Search Action
                              if (onFillSearch != null) ...[
                                Container(
                                  width: 0.5,
                                  margin: const EdgeInsets.symmetric(vertical: 6),
                                  color: context.appColors.borderColorSubtle,
                                ),
                                InkWell(
                                  onTap: () => onFillSearch!(title),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 8,
                                    ),
                                    child: Icon(
                                      Icons.arrow_outward,
                                      size: 13,
                                      color: context.appColors.textSecondaryColor,
                                    ),
                                  ),
                                ),
                              ],

                              // Separator Line
                              Container(
                                width: 0.5,
                                margin: const EdgeInsets.symmetric(vertical: 6),
                                color: context.appColors.borderColorSubtle,
                              ),

                              // Right Section: Delete Action
                              InkWell(
                                onTap: () => onDeleteHistoryItem?.call(title),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 8,
                                  ),
                                  child: AppIcon(
                                    AppIcons.close,
                                    size: 14,
                                    color: context.appColors.textSecondaryColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            SizedBox(height: 16),
          ],

          // ── 2. EVERYONE IS SEARCHING / TRENDING CHIPS ──────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              tr.tEveryoneIsSearching,
              style: theme.textTheme.titleMedium?.copyWith(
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
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
                        SizedBox(width: 6),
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
        ],
      ),
    );
  }
}
