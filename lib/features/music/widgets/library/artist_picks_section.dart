import 'dart:math';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/models/saavn_model.dart';
import 'package:desktop_music_player/features/music/models/yt_music_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/saavn_api.dart';
import 'package:desktop_music_player/features/music/repositories/youtube/ytm/ytmusic.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
/// Shows one library artist at a time with their top songs.
/// User can tap ← → to switch between artists.
/// Songs are fetched live from API when that artist card is shown.
class ArtistPicksSection extends StatefulWidget {
  const ArtistPicksSection({super.key});

  static final ValueNotifier<bool> showSpotlightNotifier = ValueNotifier<bool>(true);

  static Future<void> initNotifier() async {
    final val = await MusicDBService.getSettingBool('showArtistSpotlight', defaultValue: true);
    showSpotlightNotifier.value = val ?? true;
  }

  @override
  State<ArtistPicksSection> createState() => _ArtistPicksSectionState();
}

class _ArtistPicksSectionState extends State<ArtistPicksSection> {
  // All library artists
  List<MediaPlaylist> _artists = [];
  int _currentIndex = 0;
  bool _loadingArtists = true;

  // Collapse state
  bool _isExpanded = false;

  // Songs for the currently shown artist
  List<MediaItemModel> _songs = [];
  bool _loadingSongs = false;

  // Cache so we don't re-fetch on swipe back
  final Map<int, List<MediaItemModel>> _cache = {};

  @override
  void initState() {
    super.initState();
    ArtistPicksSection.initNotifier();
    _loadArtists();
  }

  // ── Step 1: load artist list from local DB ────────────────────────────────
  Future<void> _loadArtists() async {
    try {
      final playlists = await MusicDBService.getPlaylists4Library();
      final artists = playlists.where((p) {
        if (MusicDBService.standardPlaylists.contains(p.playlistName)) return false;
        if (p.isAlbum) return false;
        final hasRemote = (p.source?.isNotEmpty ?? false) || (p.permaURL?.isNotEmpty ?? false);
        final artistName = p.artists?.trim().toLowerCase();
        return hasRemote &&
            artistName != null &&
            artistName.isNotEmpty &&
            artistName == p.playlistName.trim().toLowerCase();
      }).toList();

      // Shuffle so it feels fresh every session
      artists.shuffle(Random());

      if (!mounted) return;
      setState(() {
        _artists = artists;
        _loadingArtists = false;
      });

      if (artists.isNotEmpty) _fetchSongsFor(0);
    } catch (_) {
      if (mounted) setState(() => _loadingArtists = false);
    }
  }

  // ── Step 2: fetch songs for the artist at [index] ─────────────────────────
  Future<void> _fetchSongsFor(int index) async {
    if (index >= _artists.length) return;

    // Return from cache instantly
    if (_cache.containsKey(index)) {
      if (mounted) setState(() => _songs = _cache[index]!);
      return;
    }

    if (mounted) setState(() { _loadingSongs = true; _songs = []; });

    final p = _artists[index];
    List<MediaItemModel> songs = [];

    try {
      // Prefer cached mediaItems first (instant)
      if (p.mediaItems.isNotEmpty) {
        songs = [...p.mediaItems]..shuffle(Random());
        songs = songs.take(10).toList();
      } else {
        // Live fetch
        final src = p.source?.trim().toLowerCase() ?? '';
        final token = _parseToken(p);

        if (src == 'saavn' && token.isNotEmpty) {
          final res = await SaavnAPI().fetchArtistDetails(token, ns: 10);
          songs = fromSaavnSongMapList2MediaItemList(
              List<dynamic>.from(res['songs'] ?? []));
        } else if ((src == 'youtube' || src == 'ytm') && token.isNotEmpty) {
          final res = await YTMusic().getArtistFull(token);
          if (res != null) {
            final raw = res['songs'] ?? res['top_songs'] ?? [];
            songs = ytmMapList2MediaItemList(List.from(raw));
          }
        }
      }
    } catch (_) {
      songs = [];
    }

    _cache[index] = songs;
    if (mounted) setState(() { _songs = songs; _loadingSongs = false; });
  }

  // Extract artist token/id from permaURL
  String _parseToken(MediaPlaylist p) {
    try {
      final uri = Uri.parse(p.permaURL ?? '');
      final segments = uri.pathSegments;
      if (segments.isNotEmpty) return segments.last;
    } catch (_) {}
    return '';
  }

  void _prev() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
      _fetchSongsFor(_currentIndex);
    }
  }

  void _next() {
    if (_currentIndex < _artists.length - 1) {
      setState(() => _currentIndex++);
      _fetchSongsFor(_currentIndex);
    }
  }

  Future<void> _playSong(MediaItemModel song, BuildContext ctx) async {
    final player = ctx.read<PlayerProvider>();
    if (!player.hasPlayer) return;
    final idx = _songs.indexWhere((s) => s.id == song.id);
    await player.aniplixPlayer.loadPlaylist(
      MediaPlaylist(
        playlistName: _artists[_currentIndex].playlistName,
        mediaItems: _songs,
      ),
      idx: idx != -1 ? idx : 0,
      doPlay: true,
    );
  }

  // ── Accent colors per artist slot ─────────────────────────────────────────
  static const List<Color> _palette = [
    Color(0xFFFF3366), Color(0xFF6C63FF), Color(0xFF00C853),
    Color(0xFFFF6F00), Color(0xFF00B4FF), Color(0xFFE040FB),
    Color(0xFF00BCD4), Color(0xFFFFD600),
  ];

  Color get _accent => _palette[_currentIndex % _palette.length];

  // ─────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ValueListenableBuilder<bool>(
      valueListenable: ArtistPicksSection.showSpotlightNotifier,
      builder: (context, showSpotlight, _) {
        if (!showSpotlight) return const SizedBox.shrink();

        if (_loadingArtists) {
          return Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(Color(0xFFFF3366)),
              ),
            ),
          );
        }
        if (_artists.isEmpty) return const SizedBox.shrink();

        final artist = _artists[_currentIndex];
        final src = artist.source?.trim().toLowerCase() ?? 'saavn';
        final isSaavn = src == 'saavn';
        final imgUrl = artist.imgUrl ?? '';

        return Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          // ── Section label ──────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: [
                AppIcon(
                  AppIcons.person,
                  color: context.appColors.icons.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  tr.tArtistSpotlight,
                  style: AppTypography.outfit(
                    color: theme.appColors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Spacer(),
                if (_artists.length > 1)
                  Text(
                    '${_currentIndex + 1} / ${_artists.length}',
                    style: TextStyle(
                      color: theme.appColors.onSurface.withValues(alpha: 0.35),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),

          // ── Main card ─────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AnimatedContainer(
              duration: Duration(milliseconds: 250),
              decoration: BoxDecoration(
                color: isDark ? Color(0xFF121216) : theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? _accent.withValues(alpha: 0.35) : theme.dividerColor, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: _accent.withValues(alpha: isDark ? 0.12 : 0.04),
                    blurRadius: 20,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // ── Artist header bar (Tap anywhere to expand/collapse) ─────────
                  InkWell(
                    onTap: () {
                      setState(() {
                        _isExpanded = !_isExpanded;
                      });
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        border: _isExpanded
                            ? Border(
                                bottom: BorderSide(
                                  color: theme.dividerColor,
                                  width: 1,
                                ),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          // Avatar
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: _accent.withValues(alpha: 0.5), width: 2),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(22),
                              child: imgUrl.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: formatImgURL(imgUrl, ImageQuality.low),
                                      width: 44, height: 44,
                                      fit: BoxFit.cover,
                                      errorWidget: (_, _, _) => _AvatarPlaceholder(color: _accent),
                                    )
                                  : _AvatarPlaceholder(color: _accent),
                            ),
                          ),
                          SizedBox(width: 12),

                          // Name + badge + subtitle hint
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  artist.playlistName.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: theme.appColors.onSurface,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Row(
                                  children: [
                                    _SourceBadge(isSaavn: isSaavn),
                                    SizedBox(width: 6),
                                    Text(
                                      _isExpanded ? tr.tTopTracks : tr.tTapToExpand,
                                      style: TextStyle(
                                        color: _isExpanded
                                            ? context.appTextColor
                                            : theme.appColors.onSurface.withValues(alpha: 0.45),
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // ← → nav arrows
                          if (_artists.length > 1) ...[
                            _NavBtn(
                              icon: AppIcons.chevronLeft,
                              onTap: _currentIndex > 0 ? _prev : null,
                              accent: _accent,
                            ),
                            SizedBox(width: 6),
                            _NavBtn(
                              icon: AppIcons.chevronRight,
                              onTap: _currentIndex < _artists.length - 1 ? _next : null,
                              accent: _accent,
                            ),
                            SizedBox(width: 8),
                          ],

                          // Sleek Chevron Toggle Icon with AnimatedRotation
                          AnimatedRotation(
                            turns: _isExpanded ? 0.5 : 0.0,
                            duration: Duration(milliseconds: 250),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: _accent.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _accent.withValues(alpha: 0.3),
                                  width: 1,
                                ),
                              ),
                              child: AppIcon(
                                AppIcons.chevronDown,
                                color: _accent,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ── Expandable Song list section ────────────────────
                  AnimatedCrossFade(
                    firstChild: const SizedBox.shrink(),
                    secondChild: Column(
                      children: [
                        if (_loadingSongs)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation(_accent),
                              ),
                            ),
                          )
                        else if (_songs.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                tr.tNoSongsFound,
                                style: TextStyle(
                                  color: theme.appColors.onSurface.withValues(alpha: 0.35),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          )
                        else
                          Consumer<PlayerProvider>(
                            builder: (context, player, _) {
                              final currentId = player.hasPlayer
                                  ? player.aniplixPlayer.mediaItem.value?.id
                                  : null;
                              final isPlaying = player.hasPlayer &&
                                  player.aniplixPlayer.audioPlayer.playing;

                              return SizedBox(
                                height: 305,
                                child: ListView.builder(
                                  physics: BouncingScrollPhysics(),
                                  itemCount: _songs.length,
                                  itemBuilder: (context, i) {
                                    final song = _songs[i];
                                    final isActive = currentId == song.id && isPlaying;
                                    final artUrl = song.artUri?.toString() ?? '';

                                    return MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: GestureDetector(
                                        onTap: () => _playSong(song, context),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isActive
                                              ? _accent.withValues(alpha: 0.08)
                                              : Colors.transparent,
                                          border: i < _songs.length - 1
                                              ? Border(
                                                  bottom: BorderSide(
                                                    color: theme.dividerColor,
                                                    width: 1,
                                                  ),
                                                )
                                              : null,
                                        ),
                                        child: Row(
                                          children: [
                                            SizedBox(
                                              width: 24,
                                              child: isActive
                                                  ? AppIcon(
                                                      AppIcons.tune,
                                                      color: _accent,
                                                      size: 16,
                                                    )
                                                  : Text(
                                                      '${i + 1}',
                                                      textAlign: TextAlign.center,
                                                      style: TextStyle(
                                                        color: theme.appColors.onSurface.withValues(alpha: 0.25),
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w700,
                                                      ),
                                                    ),
                                            ),
                                            SizedBox(width: 10),
                                            ClipRRect(
                                              borderRadius: BorderRadius.circular(6),
                                              child: artUrl.isNotEmpty
                                                  ? CachedNetworkImage(
                                                      imageUrl: formatImgURL(
                                                        artUrl,
                                                        ImageQuality.low,
                                                      ),
                                                      width: 40,
                                                      height: 40,
                                                      fit: BoxFit.cover,
                                                      errorWidget: (_, _, _) =>
                                                          _ThumbPlaceholder(color: _accent),
                                                    )
                                                  : _ThumbPlaceholder(color: _accent),
                                            ),
                                            SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    song.title,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: isActive
                                                          ? context.appTextColor
                                                          : theme.appColors.onSurface,
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w700,
                                                      letterSpacing: 0.1,
                                                    ),
                                                  ),
                                                  SizedBox(height: 2),
                                                  Text(
                                                    song.artist ?? artist.playlistName,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: theme.appColors.onSurface.withValues(alpha: 0.5),
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                              if (song.duration != null)
                                                Text(
                                                  _fmt(song.duration!),
                                                  style: TextStyle(
                                                    color: theme.appColors.onSurface.withValues(alpha: 0.35),
                                                    fontSize: 10,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        if (_artists.length > 1)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(0, 8, 0, 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(_artists.length.clamp(0, 8), (i) {
                                final active = i == _currentIndex;
                                return MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    onTap: () {
                                      setState(() => _currentIndex = i);
                                      _fetchSongsFor(i);
                                    },
                                    child: AnimatedContainer(
                                      duration: Duration(milliseconds: 200),
                                      margin: const EdgeInsets.symmetric(horizontal: 3),
                                      width: active ? 18 : 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: active
                                            ? _accent
                                            : theme.appColors.onSurface.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                      ],
                    ),
                    crossFadeState: _isExpanded
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    duration: Duration(milliseconds: 250),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
      },
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

// ── Small reusable widgets ──────────────────────────────────────────────────

class _NavBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color accent;
  const _NavBtn({required this.icon, required this.onTap, required this.accent});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = onTap != null;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 30, height: 30,
          decoration: BoxDecoration(
            color: active ? accent.withValues(alpha: 0.15) : theme.appColors.onSurface.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? accent.withValues(alpha: 0.4) : theme.dividerColor,
              width: 1,
            ),
          ),
          child: AppIcon(icon, color: active ? context.appColors.icons.primary : context.appColors.icons.secondary.withValues(alpha: 0.3), size: 18),
        ),
      ),
    );
  }
}

class _SourceBadge extends StatelessWidget {
  final bool isSaavn;
  const _SourceBadge({required this.isSaavn});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: isSaavn ? Color(0xFF00C853) : Color(0xFFFF0000),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        isSaavn ? tr.tJiosaavn : tr.tYtMusic,
        style: TextStyle(color: Colors.white, fontSize: 7, fontWeight: FontWeight.w900, letterSpacing: 0.5),
      ),
    );
  }
}

class _AvatarPlaceholder extends StatelessWidget {
  final Color color;
  const _AvatarPlaceholder({required this.color});
  @override
  Widget build(BuildContext context) => Container(
        width: 44, height: 44,
        color: color.withValues(alpha: 0.2),
        child: AppIcon(AppIcons.person, color: context.appColors.icons.secondary, size: 22),
      );
}

class _ThumbPlaceholder extends StatelessWidget {
  final Color color;
  const _ThumbPlaceholder({required this.color});
  @override
  Widget build(BuildContext context) => Container(
        width: 40, height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(6),
        ),
        child: AppIcon(AppIcons.musicNote, color: context.appColors.icons.secondary, size: 18),
      );
}
