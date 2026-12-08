import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart' as lm;
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_fullscreen_page.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import 'package:desktop_music_player/features/music/services/artist_info_service.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/features/music/services/artist_resolver.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class NowPlayingExtraSections extends StatefulWidget {
  final MediaItemModel model;
  final Color paletteColor;

  const NowPlayingExtraSections({
    super.key,
    required this.model,
    required this.paletteColor,
  });

  @override
  State<NowPlayingExtraSections> createState() =>
      _NowPlayingExtraSectionsState();
}

class _NowPlayingExtraSectionsState extends State<NowPlayingExtraSections> {
  Future<List<ArtistInfo>>? _artistInfoFuture;
  Future<SongDetails?>? _songDetailsFuture;
  String _lastTrackId = '';
  final PageController _pageController = PageController();
  int _activeArtistIndex = 0;
  bool _isDescriptionExpanded = false;

  @override
  void initState() {
    super.initState();
    _fetchArtistInfo();
  }

  @override
  void didUpdateWidget(covariant NowPlayingExtraSections oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.model.id != widget.model.id ||
        oldWidget.model.artist != widget.model.artist) {
      _fetchArtistInfo();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _fetchArtistInfo() {
    final trackKey = '${widget.model.id}-${widget.model.artist}';
    if (_lastTrackId != trackKey) {
      _lastTrackId = trackKey;
      _activeArtistIndex = 0;
      _isDescriptionExpanded = false;
      debugPrint(
        '[NowPlayingExtraSections] 🎵 Track changed -> id: "${widget.model.id}", title: "${widget.model.title}", artist: "${widget.model.artist}". Triggering getMultiArtistInfo...',
      );
      _artistInfoFuture = ArtistInfoService.getMultiArtistInfo(
        widget.model.id,
        widget.model.artist ?? '',
      );
      _songDetailsFuture = ArtistInfoService.getSongDetails(widget.model.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paletteColor = widget.paletteColor;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardColor = isDark
        ? Color.lerp(paletteColor, Colors.black, 0.35)!
        : Color.lerp(paletteColor, Colors.white, 0.20)!;

    final textColor = isDark ? Colors.white : Colors.black87;
    final subTextColor = isDark
        ? Colors.white.withValues(alpha: 0.60)
        : Colors.black.withValues(alpha: 0.55);
    final mutedTextColor = isDark
        ? Colors.white.withValues(alpha: 0.50)
        : Colors.black.withValues(alpha: 0.45);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── 1. Lyrics Layout (SimpMusic ElevatedCard) ────────────────────
        Consumer<MusicLyricsProvider>(
          builder: (context, lyricsProvider, _) {
            final status = lyricsProvider.status;
            final lyrics = lyricsProvider.lyrics;
            final hasLyrics =
                status == LyricsStatus.loaded &&
                (lyrics.lyricsPlain.isNotEmpty || lyrics.parsedLyrics != null);

            if (!hasLyrics ||
                status == LyricsStatus.initial ||
                status == LyricsStatus.error) {
              return const SizedBox.shrink();
            }

            final syncTypeStr =
                (lyrics.lyricsSynced != null && lyrics.lyricsSynced!.isNotEmpty)
                ? 'LINE_SYNCED'
                : 'UNSYNCED';
            final providerName = switch (lyrics.provider) {
              lm.LyricsProvider.lrcnet => 'LrcLib',
              lm.LyricsProvider.simpmusic => 'SimpMusic',
              lm.LyricsProvider.youtube => tr.tYoutubeSubtitles,
              lm.LyricsProvider.betterLyrics => 'BetterLyrics',
              lm.LyricsProvider.spotify => 'Spotify',
              lm.LyricsProvider.none => (hasLyrics ? 'AniPlix' : ''),
              _ => lyrics.provider.displayName,
            };

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 5),
                  // Header Row
                  Row(
                    children: [
                      Text(
                        tr.tLyrics,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      const Spacer(),
                      if (hasLyrics)
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => LyricsFullscreenPage(),
                                ),
                              );
                            },
                            child: Text(
                              tr.tShow,
                              style: TextStyle(fontSize: 13, color: textColor),
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 18),

                  // Lyrics Content Container (300.dp in SimpMusic)
                  SizedBox(
                    height: 220,
                    width: double.infinity,
                    child: status == LyricsStatus.loading
                        ? Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: textColor,
                            ),
                          )
                        : (!hasLyrics || status == LyricsStatus.error)
                        ? Center(
                            child: Text(
                              tr.tNoLyricsAvailable,
                              style: TextStyle(
                                fontSize: 14,
                                color: mutedTextColor,
                              ),
                            ),
                          )
                        : (lyrics.parsedLyrics != null &&
                              lyrics.parsedLyrics!.lyrics.isNotEmpty)
                        ? _MiniSyncedLyricsView(
                            lyrics: lyrics,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => LyricsFullscreenPage(),
                                ),
                              );
                            },
                          )
                        : MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => LyricsFullscreenPage(),
                                  ),
                                );
                              },
                              child: SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                child: Text(
                                  _getLyricsPreviewText(lyrics),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: textColor,
                                    height: 1.6,
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),

                  // Footer: Sync Type & Provider
                  if (hasLyrics) ...[
                    SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        syncTypeStr,
                        style: TextStyle(
                          fontSize: 11,
                          color: subTextColor,
                        ),
                      ),
                    ),
                    if (providerName.isNotEmpty) ...[
                      SizedBox(height: 2),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          providerName,
                          style: TextStyle(
                            fontSize: 11,
                            color: subTextColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            );
          },
        ),

        SizedBox(height: 10),

        // ── 2. Artists Card (SimpMusic ElevatedCard: Author Thumbnail + Subscribers) ──
        _buildSimpArtistCard(cardColor),

        SizedBox(height: 10),

        // ── 3. Description Card (SimpMusic: Upload Date + View Count + Likes + Description) ──
        _buildSimpDescriptionCard(cardColor),

        SizedBox(height: 20),
      ],
    );
  }

  String _getLyricsPreviewText(lm.Lyrics lyrics) {
    final plain = lyrics.lyricsPlain.trim();
    if (plain.isNotEmpty) return plain;
    if (lyrics.parsedLyrics != null && lyrics.parsedLyrics!.lyrics.isNotEmpty) {
      return lyrics.parsedLyrics!.lyrics.map((l) => l.text).join('\n');
    }
    return '';
  }

  Widget _buildSingleArtistCard(
    ArtistInfo? info,
    String defaultAuthor,
    String artUriStr,
    Color cardColor, {
    String label = 'Artists',
  }) {
    final logoUrl = info?.logoUrl ?? '';
    final displayAuthor = (info?.authorName.isNotEmpty == true)
        ? info!.authorName
              .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
              .trim()
        : defaultAuthor;
    final subscribers = info?.subscriberCount ?? '';
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final textColor = isDark ? Colors.white : Colors.black87;
    final subTextColor = isDark
        ? Colors.white.withValues(alpha: 0.85)
        : Colors.black.withValues(alpha: 0.70);

    final overlayColors = isDark
        ? [
            Colors.black.withValues(alpha: 0.30),
            Colors.black.withValues(alpha: 0.70),
          ]
        : [
            Colors.white.withValues(alpha: 0.30),
            Colors.white.withValues(alpha: 0.70),
          ];

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          // Bug #2: one shared resolver (ArtistResolver) decides source + id.
          ArtistNavigator.openForSong(
            context,
            widget.model,
            artistName: displayAuthor,
            imageUrl: logoUrl,
            hintId: info?.channelId,
          );
        },
        child: Container(
        width: double.infinity,
        height: 210,
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            children: [
              // Author Thumbnail / Logo Image (0.8 opacity matching SimpMusic)
              Positioned.fill(
                child: Opacity(
                  opacity: 0.8,
                  child: logoUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: logoUrl,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          placeholder: (context, url) => MusicAlbumArt(
                            artUriStr: artUriStr,
                            fit: BoxFit.cover,
                            quality: ImageQuality.high,
                          ),
                          errorWidget: (context, url, error) => MusicAlbumArt(
                            artUriStr: artUriStr,
                            fit: BoxFit.cover,
                            quality: ImageQuality.high,
                          ),
                        )
                      : MusicAlbumArt(
                          artUriStr: artUriStr,
                          fit: BoxFit.cover,
                          quality: ImageQuality.high,
                        ),
                ),
              ),

              // Dynamic Gradient overlay for contrast
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: overlayColors,
                    ),
                  ),
                ),
              ),

              // Card Inner Content
              Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  children: [
                    // Top-left "Artists" label
                    Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    // Bottom-left Author Name + Subscribers
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            displayAuthor,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                          if (subscribers.isNotEmpty) ...[
                            SizedBox(height: 4),
                            Text(
                              subscribers,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: subTextColor,
                              ),
                            ),
                          ],
                          SizedBox(height: 5),
                        ],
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
  }

  Widget _buildSimpArtistCard(Color cardColor) {
    final rawAuthor = widget.model.artist ?? 'Unknown Artist';
    final cleanAuthor = rawAuthor
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .trim();
    final artUriStr = widget.model.artUri?.toString() ?? '';
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return FutureBuilder<List<ArtistInfo>>(
      future: _artistInfoFuture,
      builder: (context, snapshot) {
        final artistList = snapshot.data ?? [];

        if (artistList.length > 1) {
          return SizedBox(
            height: 210,
            child: Stack(
              children: [
                PageView.builder(
                  controller: _pageController,
                  clipBehavior: Clip.none,
                  itemCount: artistList.length,
                  onPageChanged: (idx) {
                    setState(() {
                      _activeArtistIndex = idx;
                    });
                  },
                  itemBuilder: (context, index) {
                    final item = artistList[index];
                    return Padding(
                      padding: EdgeInsets.only(
                        right: (index == artistList.length - 1) ? 0 : 12,
                      ),
                      child: _buildSingleArtistCard(
                        item,
                        item.authorName.isNotEmpty
                            ? item.authorName
                            : cleanAuthor,
                        artUriStr,
                        cardColor,
                        label: tr.tArtists('${index + 1}', '${artistList.length}'),
                      ),
                    );
                  },
                ),
                // Swipe Indicator Dots
                Positioned(
                  bottom: 12,
                  right: 15,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      artistList.length,
                      (idx) => AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: _activeArtistIndex == idx ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: _activeArtistIndex == idx
                              ? (isDark ? Colors.white : Colors.black87)
                              : (isDark ? Colors.white.withValues(alpha: 0.4) : Colors.black.withValues(alpha: 0.25)),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final singleInfo = artistList.isNotEmpty ? artistList.first : null;
        return _buildSingleArtistCard(
          singleInfo,
          cleanAuthor,
          artUriStr,
          cardColor,
          label: 'Artists',
        );
      },
    );
  }

  Widget _buildSimpDescriptionCard(Color cardColor) {
    final extras = widget.model.extras;
    final fallbackViews = extras?['views'] ?? extras?['viewCount'] ?? '';
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final textColor = isDark ? Colors.white : Colors.black87;
    final subTextColor = isDark
        ? Colors.white.withValues(alpha: 0.90)
        : Colors.black.withValues(alpha: 0.70);
    final descTextColor = isDark
        ? Colors.white.withValues(alpha: 0.85)
        : Colors.black.withValues(alpha: 0.80);

    return FutureBuilder<SongDetails?>(
      future: _songDetailsFuture,
      builder: (context, snapshot) {
        final details = snapshot.data;
        final uploadDate = details?.uploadDate.isNotEmpty == true
            ? details!.uploadDate
            : tr.tPublishedAtYoutube;
        final viewCount = details?.viewCount.isNotEmpty == true
            ? details!.viewCount
            : (fallbackViews.isNotEmpty ? '$fallbackViews views' : '');
        final likeCount = details?.likeCount.isNotEmpty == true
            ? details!.likeCount
            : '';
        final rawDescription = details?.description.isNotEmpty == true
            ? details!.description
            : tr.tOfficialTrackByAvailable(widget.model.title, widget.model.artist ?? "Artist");

        final isLongDesc = rawDescription.length > 140;
        final displayDesc = (!_isDescriptionExpanded && isLongDesc)
            ? '${rawDescription.substring(0, 140)}...'
            : rawDescription;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 5),
              // Published at date
              Text(
                uploadDate,
                style: TextStyle(
                  fontSize: 11,
                  color: subTextColor,
                ),
              ),
              if (viewCount.isNotEmpty) ...[
                SizedBox(height: 10),
                // View Count
                Text(
                  viewCount,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ],
              if (likeCount.isNotEmpty) ...[
                SizedBox(height: 10),
                // Likes & Dislikes count
                Text(
                  likeCount,
                  style: TextStyle(
                    fontSize: 13,
                    color: subTextColor,
                  ),
                ),
              ],
              SizedBox(height: 10),
              // Description Header
              Text(
                tr.tDescription,
                style: TextStyle(
                  fontSize: 11,
                  color: subTextColor,
                ),
              ),
              SizedBox(height: 10),
              // Description Body
              Text(
                displayDesc,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: descTextColor,
                ),
              ),
              if (isLongDesc) ...[
                SizedBox(height: 8),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _isDescriptionExpanded = !_isDescriptionExpanded;
                      });
                    },
                    child: Text(
                      _isDescriptionExpanded ? tr.tLess : tr.tMore,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MiniSyncedLyricsView extends StatefulWidget {
  final lm.Lyrics lyrics;
  final VoidCallback onTap;

  const _MiniSyncedLyricsView({required this.lyrics, required this.onTap});

  @override
  State<_MiniSyncedLyricsView> createState() => _MiniSyncedLyricsViewState();
}

class _MiniSyncedLyricsViewState extends State<_MiniSyncedLyricsView> {
  final ItemScrollController _itemScrollController = ItemScrollController();
  StreamSubscription? _posSub;
  int _currentIndex = -1;

  @override
  void initState() {
    super.initState();
    _listenPosition();
  }

  void _listenPosition() {
    final player = context.read<PlayerProvider>();
    _posSub = player.aniplixPlayer.audioPlayer.positionStream
        .listen((pos) {
          if (!mounted) return;
          final parsed = widget.lyrics.parsedLyrics?.lyrics ?? [];
          if (parsed.isEmpty) return;

          int idx = 0;
          for (int i = 0; i < parsed.length; i++) {
            final nextStart = i + 1 < parsed.length
                ? parsed[i + 1].start
                : const Duration(days: 1);
            if (pos >= parsed[i].start && pos < nextStart) {
              idx = i;
              break;
            }
          }
          if (idx != _currentIndex) {
            setState(() => _currentIndex = idx);
            if (_itemScrollController.isAttached && idx >= 0) {
              _itemScrollController.scrollTo(
                index: idx,
                alignment: 0.35,
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
              );
            }
          }
        });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final parsed = widget.lyrics.parsedLyrics?.lyrics ?? [];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: ScrollablePositionedList.builder(
          itemScrollController: _itemScrollController,
          itemCount: parsed.length,
          padding: const EdgeInsets.symmetric(vertical: 40),
          physics: const BouncingScrollPhysics(),
          itemBuilder: (context, index) {
            final item = parsed[index];
            final isActive = index == _currentIndex;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 300),
                style: AppTypography.inter(
                  fontSize: isActive ? 18 : 15,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                  color: isActive
                      ? (isDark ? Colors.white : Colors.black87)
                      : (isDark ? Colors.white.withValues(alpha: 0.45) : Colors.black.withValues(alpha: 0.40)),
                  height: 1.4,
                ),
                child: Text(item.text, textAlign: TextAlign.left),
              ),
            );
          },
        ),
      ),
    );
  }
}
