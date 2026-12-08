import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/models/artist_extras.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/models/media_playlist_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/pages/details/album_detail_page.dart';
import 'package:desktop_music_player/features/music/pages/details/playlist_detail_page.dart';
import 'package:desktop_music_player/features/music/pages/details/youtube_playlist_page.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/services/artist_resolver.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
/// "About" tab of the artist page: bio, stats and every extra shelf the source
/// returned (videos, featured on, playlists, singles, similar artists, links).
/// Sections / rows with no data are not built at all.
class ArtistAboutTab extends StatelessWidget {
  final ArtistModel artist;
  final ArtistExtras extras;
  final bool isLoading;

  const ArtistAboutTab({super.key, required this.artist, required this.extras, required this.isLoading});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (isLoading) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    if (extras.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            tr.tNoExtraInformationAvailable,
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.appColors.onSurface.withValues(alpha: 0.5), fontSize: 13),
          ),
        ),
      );
    }

    final stats = <MapEntry<String, String>>[
      if (extras.subscribers.isNotEmpty) MapEntry('Subscribers', extras.subscribers),
      if (extras.monthlyListeners.isNotEmpty) MapEntry(tr.tMonthlyListeners, extras.monthlyListeners),
      if (extras.followers.isNotEmpty) MapEntry('Followers', extras.followers),
      if (extras.listeners.isNotEmpty) MapEntry('Listeners', extras.listeners),
      if (extras.type.isNotEmpty) MapEntry(tr.tKnownFor, extras.type),
      if (extras.language.isNotEmpty) MapEntry('Language', extras.language),
      if (extras.born.isNotEmpty) MapEntry('Born', extras.born),
      if (extras.verified) MapEntry('Status', tr.tVerifiedArtist),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 0, 120),
      children: [
        if (stats.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 16, bottom: 14),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [for (final s in stats) _StatChip(label: s.key, value: s.value)],
            ),
          ),
        if (extras.bio.isNotEmpty) _Bio(text: extras.bio),
        if (extras.links.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 16, bottom: 18),
            child: Wrap(
              spacing: 8,
              children: [
                for (final e in extras.links.entries)
                  ActionChip(
                    label: Text(e.key),
                    onPressed: () => launchUrl(Uri.parse(e.value), mode: LaunchMode.externalApplication),
                  ),
              ],
            ),
          ),
        for (final sec in extras.sections) _Shelf(artist: artist, section: sec),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  const _StatChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.appColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 11, color: theme.appColors.onSurface.withValues(alpha: 0.55))),
        ],
      ),
    );
  }
}

class _Bio extends StatefulWidget {
  final String text;
  const _Bio({required this.text});

  @override
  State<_Bio> createState() => _BioState();
}

class _BioState extends State<_Bio> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final long = widget.text.length > 280;
    return Padding(
      padding: const EdgeInsets.only(right: 16, bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr.tAbout, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            widget.text,
            maxLines: _expanded ? null : 6,
            overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13.5, height: 1.4, color: theme.appColors.onSurface.withValues(alpha: 0.8)),
          ),
          if (long)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _expanded ? tr.tShowLessc74e : tr.tReadMore,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: theme.appColors.primary),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Shelf extends StatelessWidget {
  final ArtistModel artist;
  final ArtistExtraSection section;
  const _Shelf({required this.artist, required this.section});

  bool get _circle => section.kind == 'artist';
  bool get _wide => section.kind == 'video';

  void _open(BuildContext context, ArtistExtraItem item, int index) {
    switch (section.kind) {
      case 'artist':
        if (item.artist != null) ArtistNavigator.openModel(context, item.artist!);
        break;
      case 'video':
        final items = section.items
            .map((v) => MediaItemModel(
                  id: 'youtube${v.id}',
                  title: v.title,
                  artist: artist.name,
                  album: v.title,
                  artUri: Uri.tryParse(v.imageUrl),
                  extras: {
                    'url': '',
                    'perma_url': 'https://music.youtube.com/watch?v=${v.id}',
                    'source': 'youtube',
                    'isVideo': 'true',
                    'playVideo': 'true',
                  },
                ))
            .toList();
        context.read<PlayerProvider>().aniplixPlayer.loadPlaylist(
              MediaPlaylist(mediaItems: items, playlistName: section.title),
              idx: index,
              doPlay: true,
            );
        break;
      case 'album':
        if (item.album != null) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => AlbumDetailPage(album: item.album!)));
        }
        break;
      case 'playlist':
        if (item.playlist != null) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistDetailPage(playlist: item.playlist!)));
        } else if (item.id.isNotEmpty) {
          final isAlbum = item.id.startsWith('MPRE') || item.id.startsWith('MPED');
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => YoutubePlaylistPage(
                id: item.id,
                title: item.title,
                subtitle: item.subtitle.isNotEmpty ? item.subtitle : artist.name,
                type: isAlbum ? 'album' : 'playlist',
                imgPath: item.imageUrl,
              ),
            ),
          );
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final double w = _wide ? 150 : 110;
    final double imgH = _wide ? 84 : 110;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(section.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          SizedBox(
            height: imgH + 60,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 16),
              itemCount: section.items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final item = section.items[i];
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => _open(context, item, i),
                  child: SizedBox(
                    width: w,
                    child: Column(
                      crossAxisAlignment: _circle ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(_circle ? imgH / 2 : 8),
                          child: Container(
                            width: _circle ? imgH : w,
                            height: imgH,
                            color: theme.appColors.surfaceContainerHigh,
                            child: item.imageUrl.isEmpty
                                ? null
                                : CachedNetworkImage(
                                    imageUrl: item.imageUrl,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 300,
                                    errorWidget: (_, _, _) => const SizedBox.shrink(),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          maxLines: 1,
                          textAlign: _circle ? TextAlign.center : TextAlign.start,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.2),
                        ),
                        if (item.subtitle.isNotEmpty)
                          Text(
                            item.subtitle,
                            maxLines: 1,
                            textAlign: _circle ? TextAlign.center : TextAlign.start,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: theme.appColors.onSurface.withValues(alpha: 0.5)),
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
      ),
    );
  }
}
