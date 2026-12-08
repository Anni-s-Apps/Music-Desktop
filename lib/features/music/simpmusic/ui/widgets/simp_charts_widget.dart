import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/pages/details/artist_detail_page.dart';
import '../../models/simp_models.dart';
import '../../provider/simp_home_provider.dart';
import './country_picker_bottom_sheet.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class SimpChartsWidget extends StatelessWidget {
  const SimpChartsWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<SimpHomeProvider>();
    final chart = provider.chart;
    final isChartLoading = provider.isChartLoading;

    if (chart == null && !isChartLoading) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header & Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr.tWhatIsBestChoice,
                  style: TextStyle(
                    color: theme.appColors.onSurface.withValues(alpha: 0.4),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Charts",
                      style: TextStyle(
                        color: theme.appColors.onSurface,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    // 3D Country Selector Pill
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          CountryPickerBottomSheet.show(
                            context,
                            provider.selectedCountryCode,
                            (code) => provider.changeChartCountry(code),
                          );
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark
                                ? const Color(0xFF1E1E26)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? const Color(0xFF3F3D52)
                                  : const Color(0xFFB4AFD0),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? Colors.black.withValues(alpha: 0.50)
                                    : const Color(0xFF7E769E).withValues(alpha: 0.28),
                                blurRadius: 4,
                                offset: const Offset(0, 2.5),
                              ),
                              BoxShadow(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? Colors.white.withValues(alpha: 0.06)
                                    : Colors.white.withValues(alpha: 0.95),
                                blurRadius: 0,
                                offset: const Offset(0, -1),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                supportedCountries[provider.selectedCountryCode] ?? tr.tIndia8d54,
                                style: TextStyle(
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white.withValues(alpha: 0.95)
                                      : const Color(0xFF181824),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 6),
                              AppIcon(
                                AppIcons.chevronDown,
                                size: 16,
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? Colors.white.withValues(alpha: 0.6)
                                    : const Color(0xFF181824).withValues(alpha: 0.6),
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
          SizedBox(height: 14),

          if (isChartLoading)
            SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (chart != null) ...[
            // Top Songs / Videos Row
            if (chart.topVideos.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(
                  tr.tTopSongsVideos,
                  style: TextStyle(
                    color: theme.appColors.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 180,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: chart.topVideos.length,
                  itemBuilder: (context, idx) {
                    final item = chart.topVideos[idx];
                    return _VideoChartCard(item: item);
                  },
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Top Artists Grid (4-row grid)
            if (chart.topArtists.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(
                  tr.tTopArtists,
                  style: TextStyle(
                    color: theme.appColors.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _buildTopArtistsGrid(context, chart.topArtists),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildTopArtistsGrid(BuildContext context, List<SimpItemArtist> artists) {
    const int rowsPerColumn = 4;
    final int columnCount = (artists.length / rowsPerColumn).ceil();

    return SizedBox(
      height: 236,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: columnCount,
        itemBuilder: (context, colIdx) {
          final int startIndex = colIdx * rowsPerColumn;
          final int endIndex = (startIndex + rowsPerColumn < artists.length)
              ? startIndex + rowsPerColumn
              : artists.length;
          final columnItems = artists.sublist(startIndex, endIndex);

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: columnItems.map((artist) {
                return _ArtistChartCard(artist: artist);
              }).toList(),
            ),
          );
        },
      ),
    );
  }
}

class _VideoChartCard extends StatelessWidget {
  final SimpItemVideo item;

  const _VideoChartCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: 140,
      margin: const EdgeInsets.symmetric(horizontal: 5),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (item.videoId.isNotEmpty) {
              final player = context.read<PlayerProvider>();
              player.aniplixPlayer.playMediaItem(
                MediaItem(
                  id: 'youtube${item.videoId}',
                  title: item.title,
                  artist: item.artist,
                  album: item.title,
                  artUri: Uri.parse(item.thumbnail),
                  extras: {
                    'url': '',
                    'perma_url': 'https://music.youtube.com/watch?v=${item.videoId}',
                    'source': 'youtube',
                    'isVideo': 'true',
                    'playVideo': 'true',
                  },
                ),
                doPlay: true,
              );
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1:1 Square Artwork Card with shadow
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: item.thumbnail.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: item.thumbnail,
                              width: 140,
                              height: 140,
                              fit: BoxFit.cover,
                              errorWidget: (context, url, error) => Container(
                                width: 140,
                                height: 140,
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : Colors.black.withValues(alpha: 0.05),
                                child: AppIcon(AppIcons.musicNote, color: context.appColors.icons.secondary),
                              ),
                            )
                          : Container(
                              width: 140,
                              height: 140,
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.black.withValues(alpha: 0.05),
                              child: AppIcon(AppIcons.musicNote, color: context.appColors.icons.secondary),
                            ),
                    ),
                    Positioned(
                      top: 7,
                      left: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                            width: 0.5,
                          ),
                        ),
                        child: Text(
                          "#${item.rank}",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: theme.appColors.onSurface,
                  fontSize: 12.5,
                  height: 1.15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: theme.appColors.onSurface.withValues(alpha: 0.55),
                  fontSize: 10.5,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArtistChartCard extends StatelessWidget {
  final SimpItemArtist artist;

  const _ArtistChartCard({required this.artist});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          final bId = artist.browseId;
          if (bId != null && bId.isNotEmpty) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ArtistDetailPage(
                  artist: ArtistModel(
                    name: artist.title,
                    imageUrl: artist.thumbnail,
                    source: "youtube",
                    sourceId: bId,
                    sourceURL: "",
                  ),
                ),
              ),
            );
          }
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 215,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Row(
            children: [
              // Circular Artist Avatar Card with elevation
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: artist.thumbnail.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: artist.thumbnail,
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          width: 44,
                          height: 44,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.black.withValues(alpha: 0.05),
                          child: AppIcon(AppIcons.person, color: context.appColors.icons.secondary),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      artist.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.appColors.onSurface,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      artist.subscribers,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.appColors.onSurface.withValues(alpha: 0.5),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
