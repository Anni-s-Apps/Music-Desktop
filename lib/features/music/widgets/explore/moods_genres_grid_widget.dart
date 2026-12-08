import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';
import 'package:desktop_music_player/features/music/pages/details/youtube_playlist_page.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class MoodsGenresGridWidget extends StatefulWidget {
  const MoodsGenresGridWidget({super.key});

  @override
  State<MoodsGenresGridWidget> createState() => _MoodsGenresGridWidgetState();
}

class _MoodsGenresGridWidgetState extends State<MoodsGenresGridWidget> {
  static const List<Map<String, dynamic>> _categories = [
    {'title': 'Relax', 'color': Color(0xFF00C853), 'query': 'Relaxing Music'},
    {'title': 'Workout', 'color': Color(0xFFFF3366), 'query': 'Workout Hits'},
    {'title': 'Focus', 'color': Color(0xFF6C63FF), 'query': 'Focus Study Music'},
    {'title': 'Party', 'color': Color(0xFFFF6F00), 'query': 'Party Anthems'},
    {'title': 'Romance', 'color': Color(0xFFE040FB), 'query': 'Romantic Hits'},
    {'title': 'Sleep', 'color': Color(0xFF00B4FF), 'query': 'Deep Sleep Music'},
    {'title': 'Feel Good', 'color': Color(0xFFFFD600), 'query': 'Feel Good Pop'},
    {'title': 'Sad & Chill', 'color': Color(0xFF00BCD4), 'query': 'Sad Lo-Fi Songs'},
  ];

  Future<void> _openMoodCategory(String title, String query) async {
    UnifiedNotification.show(
      context,
      message: tr.tLoadingPlaylists(title),
      duration: const Duration(seconds: 2),
    );

    try {
      final res = await YTMusic().searchYtm(query, type: 'playlists');
      final playlists = res?['playlists'];
      if (playlists is List && playlists.isNotEmpty) {
        final firstPl = Map<String, dynamic>.from(playlists.first as Map);
        final playlistId = firstPl['playlistId']?.toString() ?? firstPl['browseId']?.toString() ?? '';
        final plTitle = firstPl['title']?.toString() ?? title;
        final thumbnail = firstPl['thumbnail']?.toString() ?? '';
        final author = firstPl['author']?.toString() ?? tr.tYoutubeMusic;

        if (playlistId.isNotEmpty && mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => YoutubePlaylistPage(
                id: playlistId,
                title: plTitle,
                subtitle: author,
                imgPath: thumbnail,
                type: 'playlist',
              ),
            ),
          );
          return;
        }
      }
    } catch (_) {}

    if (mounted) {
      UnifiedNotification.show(
        context,
        message: tr.tSearchingFor(query),
        duration: const Duration(seconds: 4),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr.tMoodsMoments,
                style: TextStyle(
                  color: context.appColors.text.tertiary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              SizedBox(height: 2),
              Text(
                tr.tExploreMusicByVibe,
                style: TextStyle(
                  color: context.appColors.textPrimaryColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 54,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (context, index) => SizedBox(width: 10),
            itemBuilder: (context, index) {
              final cat = _categories[index];
              final title = cat['title'] as String;
              final color = cat['color'] as Color;
              final query = cat['query'] as String;

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _openMoodCategory(title, query),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 145,
                    decoration: BoxDecoration(
                      color: context.appColors.cardBgColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: context.appColors.borderColorSubtle,
                      ),
                    ),
                    child: Row(
                      children: [
                        // Left Accent Color Bar
                        Container(
                          width: 8,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(14),
                              bottomLeft: Radius.circular(14),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.appColors.textPrimaryColor,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
