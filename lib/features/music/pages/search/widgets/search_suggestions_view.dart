import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';
import 'package:desktop_music_player/features/music/models/artist_model.dart';
import 'package:desktop_music_player/features/music/models/search_suggestion_model.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:cached_network_image/cached_network_image.dart';

class SearchSuggestionsView extends StatelessWidget {
  final List<SearchSuggestion> suggestions;
  final bool isLoading;
  final ValueChanged<String> onSearch;
  final ValueChanged<String> onFillSearch;
  final ValueChanged<MediaItemModel> onPlaySong;
  final ValueChanged<ArtistModel> onOpenArtist;

  const SearchSuggestionsView({
    super.key,
    required this.suggestions,
    required this.isLoading,
    required this.onSearch,
    required this.onFillSearch,
    required this.onPlaySong,
    required this.onOpenArtist,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (isLoading && suggestions.isEmpty) {
      return const _SuggestionsSkeleton();
    }

    if (suggestions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                AppIcons.search,
                size: 36,
                color: context.appColors.textSecondaryColor.withValues(
                  alpha: 0.4,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                tr.tNoSuggestionsFound,
                style: TextStyle(
                  color: context.appColors.textSecondaryColor,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Partition into direct cards and query suggestions
    final directCards = suggestions
        .where(
          (s) =>
              s.type == SuggestionType.song || s.type == SuggestionType.artist,
        )
        .toList();
    final querySuggestions = suggestions
        .where((s) => s.type == SuggestionType.text)
        .toList();

    return Column(
      children: [
        if (isLoading)
          LinearProgressIndicator(
            minHeight: 2,
            backgroundColor: Colors.transparent,
            valueColor: AlwaysStoppedAnimation<Color>(
              theme.appColors.primaryAccent,
            ),
          ),
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              // ── 1. DIRECT SONG & ARTIST CARDS ──────────────────────
              if (directCards.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Text(
                    'Direct Matches',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: context.appColors.textSecondaryColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                ...directCards.map((suggestion) {
                  if (suggestion.type == SuggestionType.song &&
                      suggestion.song != null) {
                    return _DirectSongCard(
                      song: suggestion.song!,
                      onPlay: () => onPlaySong(suggestion.song!),
                      onFill: () => onFillSearch(suggestion.song!.title),
                    );
                  } else if (suggestion.type == SuggestionType.artist &&
                      suggestion.artist != null) {
                    return _DirectArtistCard(
                      artist: suggestion.artist!,
                      onOpen: () => onOpenArtist(suggestion.artist!),
                      onFill: () => onFillSearch(suggestion.artist!.name),
                    );
                  }
                  return const SizedBox.shrink();
                }),
                const SizedBox(height: 4),
                Divider(
                  height: 1,
                  thickness: 0.5,
                  indent: 16,
                  endIndent: 16,
                  color: context.appColors.borderColorSubtle.withValues(
                    alpha: 0.4,
                  ),
                ),
                const SizedBox(height: 4),
              ],

              // ── 2. QUERY STRING SUGGESTIONS ────────────────────────
              ...querySuggestions.map((suggestion) {
                return InkWell(
                  onTap: () => onSearch(suggestion.query),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 7,
                    ),
                    child: Row(
                      children: [
                        AppIcon(
                          AppIcons.search,
                          size: 16,
                          color: context.appColors.textSecondaryColor,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            suggestion.query,
                            style: TextStyle(
                              fontSize: 13.5,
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
                            size: 16,
                            color: context.appColors.textSecondaryColor,
                          ),
                          splashRadius: 16,
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(),
                          tooltip: 'Fill into search',
                          onPressed: () => onFillSearch(suggestion.query),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}

class _DirectSongCard extends StatefulWidget {
  final MediaItemModel song;
  final VoidCallback onPlay;
  final VoidCallback onFill;

  const _DirectSongCard({
    required this.song,
    required this.onPlay,
    required this.onFill,
  });

  @override
  State<_DirectSongCard> createState() => _DirectSongCardState();
}

class _DirectSongCardState extends State<_DirectSongCard> {
  double _aspectRatio = 1.0;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  @override
  void initState() {
    super.initState();
    _loadImageAspectRatio();
  }

  @override
  void didUpdateWidget(_DirectSongCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.artUri != widget.song.artUri) {
      _loadImageAspectRatio();
    }
  }

  void _loadImageAspectRatio() {
    final artUriStr = widget.song.artUri?.toString() ?? '';
    if (artUriStr.isEmpty || artUriStr == 'null') {
      setState(() => _aspectRatio = 1.0);
      return;
    }

    final urlLower = artUriStr.toLowerCase();
    if (urlLower.contains('/vi/') ||
        urlLower.contains('default.jpg') ||
        urlLower.contains('default.webp') ||
        urlLower.contains('hqdefault') ||
        urlLower.contains('mqdefault')) {
      _aspectRatio = 16 / 9;
    } else {
      _aspectRatio = 1.0;
    }

    final formattedUrl = formatImgURL(artUriStr, ImageQuality.medium);
    final provider = CachedNetworkImageProvider(formattedUrl);

    if (_imageListener != null) {
      _imageStream?.removeListener(_imageListener!);
    }
    _imageStream = provider.resolve(ImageConfiguration.empty);
    _imageListener = ImageStreamListener(
      (ImageInfo info, bool _) {
        if (mounted) {
          final ratio = info.image.width / info.image.height;
          if ((ratio - _aspectRatio).abs() > 0.05) {
            setState(() => _aspectRatio = ratio);
          }
        }
      },
      onError: (_, _) {
        if (mounted) setState(() => _aspectRatio = 1.0);
      },
    );
    _imageStream!.addListener(_imageListener!);
  }

  @override
  void dispose() {
    if (_imageListener != null) {
      _imageStream?.removeListener(_imageListener!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final artUriStr = widget.song.artUri?.toString() ?? '';
    final isWide = _aspectRatio > 1.3;
    final imageWidth = isWide ? 60.0 : 42.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onPlay,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          child: Row(
            children: [
              // Auto poster-sized Song Artwork
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  width: imageWidth,
                  height: 42,
                  child: MusicAlbumArt(
                    artUriStr: artUriStr,
                    fit: BoxFit.cover,
                    quality: ImageQuality.low,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Title & Subtitle & Tag
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.song.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: context.appColors.textPrimaryColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: theme.appColors.primaryAccent.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'SONG',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.bold,
                              color: theme.appColors.primaryAccent,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.song.artist?.isNotEmpty == true
                          ? widget.song.artist!
                          : (widget.song.album?.isNotEmpty == true ? widget.song.album! : 'Song'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.appColors.textSecondaryColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // ↗ (ArrowOutward) button: append/fill text without submitting
              IconButton(
                icon: Icon(
                  Icons.arrow_outward,
                  size: 16,
                  color: context.appColors.textSecondaryColor,
                ),
                splashRadius: 16,
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(),
                tooltip: 'Fill into search',
                onPressed: widget.onFill,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DirectArtistCard extends StatelessWidget {
  final ArtistModel artist;
  final VoidCallback onOpen;
  final VoidCallback onFill;

  const _DirectArtistCard({
    required this.artist,
    required this.onOpen,
    required this.onFill,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattedUrl = formatImgURL(artist.imageUrl, ImageQuality.medium);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          child: Row(
            children: [
              // Artist Avatar
              ClipOval(
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: CachedNetworkImage(
                    imageUrl: formattedUrl,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => Container(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.08,
                      ),
                    ),
                    errorWidget: (_, _, _) => Container(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.1,
                      ),
                      child: Center(
                        child: AppIcon(
                          AppIcons.person,
                          size: 18,
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Name & Subtitle & Tag
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            artist.name,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: context.appColors.textPrimaryColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: theme.appColors.primaryAccent.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'ARTIST',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.bold,
                              color: theme.appColors.primaryAccent,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      artist.subscribers?.isNotEmpty == true
                          ? artist.subscribers!
                          : 'Artist',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.appColors.textSecondaryColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // ↗ (ArrowOutward) button: append/fill text without submitting
              IconButton(
                icon: Icon(
                  Icons.arrow_outward,
                  size: 16,
                  color: context.appColors.textSecondaryColor,
                ),
                splashRadius: 16,
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(),
                tooltip: 'Fill into search',
                onPressed: onFill,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionsSkeleton extends StatefulWidget {
  const _SuggestionsSkeleton();

  @override
  State<_SuggestionsSkeleton> createState() => _SuggestionsSkeletonState();
}

class _SuggestionsSkeletonState extends State<_SuggestionsSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final baseColor = theme.colorScheme.onSurface.withValues(alpha: 0.05);
    final highlightColor = theme.colorScheme.onSurface.withValues(alpha: 0.12);

    return AnimatedBuilder(
      animation: _animController,
      builder: (context, _) {
        final shimmer = Color.lerp(
          baseColor,
          highlightColor,
          _animController.value,
        )!;
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          physics: const NeverScrollableScrollPhysics(),
          children: [
            // Skeleton direct card
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: shimmer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: shimmer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 140,
                          height: 14,
                          decoration: BoxDecoration(
                            color: shimmer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: 90,
                          height: 11,
                          decoration: BoxDecoration(
                            color: shimmer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Skeleton query rows
            ...List.generate(6, (index) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: shimmer,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Container(
                      width: 120.0 + (index % 4) * 35.0,
                      height: 14,
                      decoration: BoxDecoration(
                        color: shimmer,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        );
      },
    );
  }
}
