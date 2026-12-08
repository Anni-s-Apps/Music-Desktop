import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/repositories/lyrics/lyrics_repository.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
enum ProviderFetchStatus { found, fetching, notFound, notFetched }

class LyricsProviderSheetWidget extends StatefulWidget {
  final LyricsProvider? currentProvider;
  final MediaItemModel? song;
  final ValueChanged<LyricsProvider> onSelectProvider;

  const LyricsProviderSheetWidget({
    super.key,
    required this.currentProvider,
    this.song,
    required this.onSelectProvider,
  });

  @override
  State<LyricsProviderSheetWidget> createState() => _LyricsProviderSheetWidgetState();
}

class _LyricsProviderSheetWidgetState extends State<LyricsProviderSheetWidget> {
  final Map<LyricsProvider, ProviderFetchStatus> _statuses = {};

  final List<LyricsProvider> _allProviders = const [
    LyricsProvider.lrcnet,
    LyricsProvider.lrcRed,
    LyricsProvider.biniLyrics,
    LyricsProvider.betterLyrics,
    LyricsProvider.betterLyricsPortato,
    LyricsProvider.paxSenix,
    LyricsProvider.paxSenixSpotify,
    LyricsProvider.paxSenixMusixmatch,
    LyricsProvider.lyricsPlus,
    LyricsProvider.unison,
    LyricsProvider.youtubeTranscript,
    LyricsProvider.youtubeMusic,
    LyricsProvider.kugou,
    LyricsProvider.musixmatch,
    LyricsProvider.genius,
    LyricsProvider.simpmusic,
    LyricsProvider.megalobiz,
    LyricsProvider.embedded,
    LyricsProvider.sidecar,
  ];

  @override
  void initState() {
    super.initState();
    if (widget.song != null) {
      _probeAllProviders();
    }
  }

  void _probeAllProviders() {
    for (final provider in _allProviders) {
      _statuses[provider] = ProviderFetchStatus.fetching;
      _probeSingleProvider(provider);
    }
  }

  Future<void> _probeSingleProvider(LyricsProvider provider) async {
    if (widget.song == null) return;
    try {
      final lyrics = await LyricsRepository.checkAvailability(
        widget.song!.title,
        widget.song!.artist ?? '',
        album: widget.song!.album,
        duration: widget.song!.duration,
        videoId: widget.song!.id,
        provider: provider,
      );

      if (mounted) {
        setState(() {
          _statuses[provider] = (lyrics != null &&
                  (lyrics.lyricsPlain.isNotEmpty ||
                      (lyrics.parsedLyrics?.lyrics.isNotEmpty ?? false)))
              ? ProviderFetchStatus.found
              : ProviderFetchStatus.notFound;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _statuses[provider] = ProviderFetchStatus.notFound;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: context.appColors.surfaces.surface3,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: context.appColors.borders.subtle.withValues(alpha: 0.6),
          width: 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.subtitles_rounded,
                    size: 20,
                    color: context.appColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    tr.tSelectLyricsProvider,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: context.appColors.text.primary,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: Icon(Icons.close_rounded, color: context.appColors.text.secondary),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr.tBitchordLocalLrcProviders,
            style: TextStyle(
              fontSize: 12,
              color: context.appColors.text.secondary.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.6,
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: _allProviders.length,
              separatorBuilder: (context, index) => Divider(
                color: context.appColors.borders.subtle.withValues(alpha: 0.4),
                height: 1,
              ),
              itemBuilder: (context, index) {
                final provider = _allProviders[index];
                final isCurrent = provider == widget.currentProvider;
                final status = _statuses[provider] ?? ProviderFetchStatus.notFetched;

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  onTap: () {
                    widget.onSelectProvider(provider);
                    Navigator.pop(context);
                  },
                  title: Text(
                    provider.displayName,
                    style: TextStyle(
                      fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                      color: isCurrent
                          ? context.appColors.primary
                          : context.appColors.text.primary,
                    ),
                  ),
                  subtitle: Text(
                    provider.isWordSynced
                        ? tr.tWordByWordKaraoke
                        : tr.tLineSyncedPlainText,
                    style: TextStyle(
                      fontSize: 11,
                      color: context.appColors.text.secondary.withValues(alpha: 0.7),
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildStatusIcon(context, status),
                      if (isCurrent) ...[
                        const SizedBox(width: 8),
                        Icon(
                          Icons.check_circle_rounded,
                          color: context.appColors.primary,
                          size: 20,
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusIcon(BuildContext context, ProviderFetchStatus status) {
    switch (status) {
      case ProviderFetchStatus.found:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: context.appColors.status.success.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_rounded, color: context.appColors.status.success, size: 13),
              const SizedBox(width: 4),
              Text(
                tr.tLyricsAvailable,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: context.appColors.status.success,
                ),
              ),
            ],
          ),
        );
      case ProviderFetchStatus.fetching:
        return SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: context.appColors.primary,
          ),
        );
      case ProviderFetchStatus.notFound:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: context.appColors.text.secondary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            tr.tNoLyrics,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: context.appColors.text.secondary.withValues(alpha: 0.5),
            ),
          ),
        );
      case ProviderFetchStatus.notFetched:
        return const SizedBox.shrink();
    }
  }
}
