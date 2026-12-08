import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/features/music/providers/explore_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/chart_model.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/pages/details/youtube_playlist_page.dart';
import 'package:desktop_music_player/features/music/pages/library/recently_played_page.dart';
import '../../widgets/library/tab_song_list_widget.dart';
import 'package:desktop_music_player/features/music/widgets/library/song_tile.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import '../../widgets/library/artist_picks_section.dart';
import '../../../../widgets/global_pull_refresh.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final explore = context.read<ExploreProvider>();
      if (explore.ytCharts.isEmpty) {
        explore.getTrendingVideos();
      }
      explore.getRecentlyPlayed();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GlobalPullRefresh(
        onRefresh: () async {
          context.read<ExploreProvider>().getTrendingVideos();
          context.read<ExploreProvider>().fetchYTMusic();
        },
        child: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 4)),
            _buildRecentlyPlayed(),
            const SliverToBoxAdapter(child: SizedBox(height: 4)),
            const SliverToBoxAdapter(child: ArtistPicksSection()),
            _buildTrendingVideos(),
            _buildYTMusicHome(),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentlyPlayed() {
    return Consumer<ExploreProvider>(
      builder: (context, explore, _) {
        final recent = explore.recentlyPlayed;
        if (recent.mediaItems.isEmpty) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 6.0, bottom: 4.0),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const RecentlyPlayedPage(),
                    ),
                  );
                  if (context.mounted) {
                    context.read<ExploreProvider>().getRecentlyPlayed();
                  }
                },
                child: TabSongListWidget(
                  category: tr.tRecentlyPlayed,
                  columnSize: 4,
                  list: recent.mediaItems.map((song) {
                    return SongCardWidget(
                      song: song,
                      isWide: true,
                      onTap: () async {
                        final items = recent.mediaItems;
                        final targetIndex = items.indexWhere((item) => item.id == song.id);
                        final playIndex = targetIndex >= 0 ? targetIndex : 0;

                        await context
                            .read<PlayerProvider>()
                            .aniplixPlayer
                            .loadPlaylist(
                              MediaPlaylist(
                                playlistName: tr.tRecentlyPlayed,
                                mediaItems: items,
                              ),
                              idx: playIndex,
                              doPlay: true,
                            );
                      },
                      onOptionsTap: () => showDefaultOptionsSheet(context, song),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }



  Future<void> _playChartItem(BuildContext context, ChartItemModel item) async {
    final query = "${item.name ?? ''} ${item.subtitle ?? ''}".trim();
    debugPrint(
      '[ExploreScreen][Trending] tap item '
      'name="${item.name}" subtitle="${item.subtitle}" image="${item.imageUrl}" query="$query"',
    );
    UnifiedNotification.show(
      context,
      message: tr.tSearchingAndLoading('${item.name}'),
      duration: const Duration(seconds: 2),
    );

    try {
      debugPrint('[ExploreScreen][Trending] searching YTMusic type=songs');
      final searchResult = await YTMusic().searchYtm(query, type: 'songs');
      debugPrint(
        '[ExploreScreen][Trending] search result type=${searchResult.runtimeType} '
        'keys=${searchResult?.keys.toList()}',
      );

      final songs = searchResult?["songs"];
      debugPrint(
        '[ExploreScreen][Trending] songs type=${songs.runtimeType} '
        'count=${songs is List ? songs.length : 0}',
      );

      if (songs is List && songs.isNotEmpty) {
        final songData = Map<String, dynamic>.from(songs.first as Map);
        debugPrint('[ExploreScreen][Trending] first song raw=$songData');

        final videoId = songData["videoId"]?.toString() ?? '';
        final title =
            songData["title"]?.toString() ?? item.name ?? tr.tUnknownSong;
        final artists =
            songData["artists"]?.toString() ??
            songData["artist"]?.toString() ??
            item.subtitle ??
            'Unknown Artist';
        final thumbnail =
            songData["thumbnail"]?.toString() ?? item.imageUrl ?? '';
        debugPrint(
          '[ExploreScreen][Trending] selected videoId="$videoId" '
          'title="$title" artists="$artists" thumbnail="$thumbnail"',
        );

        final type = songData["type"]?.toString() ?? "";
        final isVideo = type.toLowerCase() == 'video';
        final mediaItem = MediaItemModel(
          id: videoId,
          title: title,
          artist: artists,
          album: songData["album"]?.toString() ?? "Single",
          artUri: thumbnail.isNotEmpty ? Uri.tryParse(thumbnail) : null,
          genre: type,
          extras: {
            "source": "youtube",
            "perma_url": "https://music.youtube.com/watch?v=$videoId",
            "type": type,
            "isVideo": isVideo ? "true" : "false",
            "playVideo": isVideo ? "true" : "false",
          },
        );

        final playlist = MediaPlaylist(
          mediaItems: [mediaItem],
          playlistName: mediaItem.title,
        );

        if (context.mounted) {
          debugPrint(
            '[ExploreScreen][Trending] loading playlist title="${playlist.playlistName}" '
            'mediaId="${mediaItem.id}"',
          );
          await context.read<PlayerProvider>().aniplixPlayer.loadPlaylist(
            playlist,
            idx: 0,
            doPlay: true,
          );
          debugPrint('[ExploreScreen][Trending] loadPlaylist completed');
        }
      } else {
        debugPrint(
          '[ExploreScreen][Trending] no songs found for query="$query"',
        );
        if (context.mounted) {
          UnifiedNotification.show(
            context,
            message: tr.tCouldNotFindOn('${item.name}'),
            duration: const Duration(seconds: 4),
          );
        }
      }
    } catch (e, st) {
      debugPrint('[ExploreScreen][Trending] error loading item: $e');
      debugPrint('[ExploreScreen][Trending] stack: $st');
      if (context.mounted) {
        UnifiedNotification.show(
          context,
          message: tr.tErrorLoadingSong('$e'),
          duration: const Duration(seconds: 4),
        );
      }
    }
  }

  Widget _buildTrendingVideos() {
    return Consumer<ExploreProvider>(
      builder: (context, explore, _) {
        if (explore.ytCharts.isEmpty) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        final chart = explore.ytCharts[0];
        final items = chart.chartItems ?? [];
        if (items.isEmpty) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      tr.tTrendingVideos,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: context.appColors.textPrimaryColor,
                      ),
                    ),
                    Text(
                      '${items.length} Songs',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.appColors.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 160,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () {
                          debugPrint(
                            '[ExploreScreen][Trending] card tapped index=$index '
                            'name="${item.name}" subtitle="${item.subtitle}"',
                          );
                          _playChartItem(context, item);
                        },
                        child: _TrendingSongCard(
                          rank: index + 1,
                          imgPath: item.imageUrl ?? '',
                          title: item.name ?? tr.tUnknownSong,
                          subtitle: item.subtitle ?? 'Unknown Artist',
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildYTMusicHome() {
    return Consumer<ExploreProvider>(
      builder: (context, explore, _) {
        final body = explore.ytmData["body"];
        if (body == null || body.isEmpty) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        return SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            final section = body[index] as Map<String, dynamic>;
            return _HorizontalSectionView(data: section);
          }, childCount: body.length),
        );
      },
    );
  }
}

class _HorizontalSectionView extends StatelessWidget {
  final Map<String, dynamic> data;

  const _HorizontalSectionView({required this.data});

  @override
  Widget build(BuildContext context) {
    final items = data['items'] as List<dynamic>? ?? [];
    if (items.isEmpty) return const SizedBox.shrink();

    final isWide = items.any((it) => it is Map && it['isWide'] == true);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              data["title"].toString(),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: context.appTextColor,
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: isWide ? 172.0 : 162.0,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index] as Map<String, dynamic>;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () {
                      final type = item['type']?.toString();
                      if (type == "playlist" || type == "chart") {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => YoutubePlaylistPage(
                              imgPath: item["image"].toString(),
                              title: item["title"].toString(),
                              subtitle: item["subtitle"].toString(),
                              type: type ?? "playlist",
                              id: item["id"].toString(),
                            ),
                          ),
                        );
                      } else if (type == "video" || type == "song") {
                        // Load song directly into player
                        final isVideo = type == "video";
                        final mediaItem = MediaItemModel(
                          id: item["id"].toString(),
                          title: item["title"].toString(),
                          artist: item["subtitle"].toString(),
                          album: item["album"]?.toString() ?? "Single",
                          artUri: Uri.parse(item["image"].toString()),
                          genre: type,
                          extras: {
                            "source": "youtube",
                            "perma_url": "https://music.youtube.com/watch?v=${item["id"]}",
                            "type": type,
                            "isVideo": isVideo ? "true" : "false",
                            "playVideo": isVideo ? "true" : "false",
                          },
                        );
                        final playlist = MediaPlaylist(
                          mediaItems: [mediaItem],
                          playlistName: mediaItem.title,
                        );
                        context.read<PlayerProvider>().aniplixPlayer.loadPlaylist(
                          playlist,
                          idx: 0,
                          doPlay: true,
                        );
                      }
                    },
                    child: _SquareCard(
                      imgPath: item["image"].toString(),
                      title: item["title"].toString(),
                      subtitle: item["subtitle"].toString(),
                      tag: item["count"]?.toString(),
                      isWide: item['isWide'] == true,
                      isPlaylist:
                          item['type'] == "playlist" || item['type'] == "chart",
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SquareCard extends StatelessWidget {
  final String imgPath;
  final String title;
  final String subtitle;
  final String? tag;
  final bool isWide;
  final bool isPlaylist;

  const _SquareCard({
    required this.imgPath,
    required this.title,
    required this.subtitle,
    this.tag,
    required this.isWide,
    required this.isPlaylist,
  });

  @override
  Widget build(BuildContext context) {
    final width = isWide ? 195.0 : 118.0;
    final imageHeight = isWide ? 110.0 : 118.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                children: [
                  SizedBox(
                    height: imageHeight,
                    width: width,
                    child: MusicAlbumArt(
                      artUriStr: imgPath,
                      fit: BoxFit.cover,
                      quality: ImageQuality.medium,
                    ),
                  ),
                  if (tag != null && tag!.isNotEmpty)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: context.appColors.primaryAccent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isPlaylist) ...[
                              AppIcon(AppIcons.playlist,
                                size: 12,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 2),
                            ],
                            Text(
                              tag!,
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: context.appColors.textPrimaryColor),
            ),
            const SizedBox(height: 1),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: context.appColors.textSecondaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendingSongCard extends StatelessWidget {
  final int rank;
  final String imgPath;
  final String title;
  final String subtitle;

  const _TrendingSongCard({
    required this.rank,
    required this.imgPath,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    const width = 118.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                children: [
                  SizedBox(
                    height: 118,
                    width: width,
                    child: CachedNetworkImage(
                      imageUrl: formatImgURL(imgPath, ImageQuality.low),
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: context.appColors.cardBgColor,
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: context.appColors.cardBgColor,
                        child: AppIcon(AppIcons.musicNote, size: 32, color: context.appColors.textTertiaryColor),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: context.appColors.primaryAccent.withValues(
                            alpha: 0.5,
                          ),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '#$rank',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.2),
                      child: Center(
                        child: AppIcon(
                          AppIcons.playCircle,
                          size: 42,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: context.appColors.textPrimaryColor),
            ),
            SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: context.appColors.textSecondaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoodChipsRow extends StatefulWidget {
  const _MoodChipsRow();

  @override
  State<_MoodChipsRow> createState() => _MoodChipsRowState();
}

class _MoodChipsRowState extends State<_MoodChipsRow> {
  String _selectedChip = 'All';

  final List<String> _chips = [
    'All',
    'Relax',
    'Sleep',
    'Energize',
    'Sad',
    'Romance',
    tr.tFeelGood,
    'Workout',
    'Party',
    'Commute',
    'Focus',
  ];

  @override
  Widget build(BuildContext context) {

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, top: 10, bottom: 8),
          child: Text(
            tr.tMoodsGenres,
            style: TextStyle(
              color: context.appColors.textTertiaryColor,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _chips.length,
            separatorBuilder: (_, _) => SizedBox(width: 8),
            itemBuilder: (context, index) {
              final chip = _chips[index];
              final isSelected = _selectedChip == chip;

              return ChoiceChip(
                label: Text(chip),
                selected: isSelected,
                onSelected: (selected) {
                  if (selected) {
                    setState(() => _selectedChip = chip);
                  }
                },
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: isSelected
                      ? context.appColors.textOnAccentColor
                      : context.appColors.textSecondaryColor,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  fontSize: 12,
                ),
                selectedColor: context.appColors.primaryAccent,
                backgroundColor: context.appColors.borderColorSubtle.withValues(alpha: 0.1),
                side: BorderSide(
                  color: isSelected
                      ? context.appColors.primaryAccent
                      : context.appColors.borderColorSubtle,
                  width: 1,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              );
            },
          ),
        ),
      ],
    );
  }
}

