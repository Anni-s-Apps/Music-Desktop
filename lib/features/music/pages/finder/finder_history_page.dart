import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';

class FinderHistoryEntry {
  final String query;
  final String title;
  final String subtitle;
  final String imageUrl;
  final String kind;
  final int timestampMs;

  const FinderHistoryEntry({
    required this.query,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.kind,
    required this.timestampMs,
  });

  factory FinderHistoryEntry.fromJson(Map<String, dynamic> m) =>
      FinderHistoryEntry(
        query: m['query']?.toString() ?? '',
        title: m['title']?.toString() ?? '',
        subtitle: m['subtitle']?.toString() ?? '',
        imageUrl: m['imageUrl']?.toString() ?? '',
        kind: m['kind']?.toString() ?? 'track',
        timestampMs: (m['timestampMs'] as num?)?.toInt() ?? 0,
      );
}

class FinderHistoryPage extends StatefulWidget {
  const FinderHistoryPage({super.key});

  static const prefKey = 'desktop_music_finder_history_v1';

  @override
  State<FinderHistoryPage> createState() => _FinderHistoryPageState();
}

class _FinderHistoryPageState extends State<FinderHistoryPage> {
  List<FinderHistoryEntry> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(FinderHistoryPage.prefKey);
      if (raw != null && raw.isNotEmpty) {
        final list = (jsonDecode(raw) as List)
            .whereType<Map>()
            .map((e) => FinderHistoryEntry.fromJson(Map<String, dynamic>.from(e)))
            .where((e) => e.query.isNotEmpty)
            .toList();
        if (mounted) {
          setState(() {
            _items = list;
            _loading = false;
          });
          return;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(FinderHistoryPage.prefKey);
    if (mounted) setState(() => _items = const []);
  }

  Future<void> _removeAt(int index) async {
    final updated = List<FinderHistoryEntry>.from(_items)..removeAt(index);
    setState(() => _items = updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      FinderHistoryPage.prefKey,
      jsonEncode(updated
          .map((e) => {
                'query': e.query,
                'title': e.title,
                'subtitle': e.subtitle,
                'imageUrl': e.imageUrl,
                'kind': e.kind,
                'timestampMs': e.timestampMs,
              })
          .toList()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Scaffold(
      backgroundColor: colors.pageBgColor,
      appBar: AppBar(
        backgroundColor: colors.pageBgColor,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: AppIcon(AppIcons.back, color: colors.textPrimaryColor),
        ),
        title: Text(
          'Finder History',
          style: AppTypography.outfit(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: colors.textPrimaryColor,
          ),
        ),
        actions: [
          if (_items.isNotEmpty)
            TextButton.icon(
              onPressed: _clearAll,
              icon: AppIcon(AppIcons.delete,
                  size: 16, color: colors.textSecondaryColor),
              label: Text(
                'Clear All',
                style: TextStyle(
                  fontSize: 12.5,
                  color: colors.textSecondaryColor,
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(AppIcons.history,
                          size: 44,
                          color: colors.textSecondaryColor
                              .withValues(alpha: 0.45)),
                      const SizedBox(height: 10),
                      Text(
                        'No Finder History yet',
                        style: AppTypography.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Resolved links & searches will appear here.',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final h = _items[index];
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: h.imageUrl.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: h.imageUrl,
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) => Container(
                                  width: 44,
                                  height: 44,
                                  color: colors.cardBgColor,
                                  child: AppIcon(AppIcons.musicNote, size: 18),
                                ),
                              )
                            : Container(
                                width: 44,
                                height: 44,
                                color: colors.cardBgColor,
                                child: AppIcon(AppIcons.musicNote, size: 18),
                              ),
                      ),
                      title: Text(
                        h.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimaryColor,
                        ),
                      ),
                      subtitle: Text(
                        h.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.textSecondaryColor,
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove',
                        onPressed: () => _removeAt(index),
                        icon: AppIcon(AppIcons.close,
                            size: 16, color: colors.textSecondaryColor),
                      ),
                      onTap: () => Navigator.pop(context, h.query),
                    );
                  },
                ),
    );
  }
}
