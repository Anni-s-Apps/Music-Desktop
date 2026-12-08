import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/services/artist_info_service.dart';

/// Helper to parse and split artist string into primary text and remaining artists list.
class ArtistSplitResult {
  final String primaryText;
  final List<String> remainingArtists;

  const ArtistSplitResult({
    required this.primaryText,
    required this.remainingArtists,
  });

  static ArtistSplitResult fromString(String? rawArtist) {
    final clean = rawArtist?.trim() ?? '';
    if (clean.isEmpty) {
      return const ArtistSplitResult(
        primaryText: 'Unknown',
        remainingArtists: [],
      );
    }

    final all = clean
        .split(
          RegExp(
            r'[,&/]|\s+ft\.?\s+|\s+feat\.?\s+|\s+x\s+',
            caseSensitive: false,
          ),
        )
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e.toLowerCase() != 'unknown artist')
        .toList();

    if (all.isEmpty) {
      return ArtistSplitResult(
        primaryText: clean,
        remainingArtists: const [],
      );
    }

    return ArtistSplitResult(
      primaryText: all.first,
      remainingArtists: all.length > 1 ? all.sublist(1) : const [],
    );
  }
}

class ArtistAvatarStack extends StatelessWidget {
  final List<String> artists;
  final String videoId;
  final int maxAvatars;
  final double avatarSize;

  const ArtistAvatarStack({
    super.key,
    required this.artists,
    required this.videoId,
    this.maxAvatars = 4,
    this.avatarSize = 17.0,
  });

  @override
  Widget build(BuildContext context) {
    if (artists.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final count = artists.length;
    final showCountBadge = count > maxAvatars;
    final displayArtists =
        showCountBadge ? artists.take(maxAvatars).toList() : artists;
    final extraCount = count - maxAvatars;

    final double overlap = avatarSize * 0.65;
    final totalItems = displayArtists.length + (showCountBadge ? 1 : 0);
    final totalWidth = avatarSize + (totalItems - 1) * overlap;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '+',
          style: TextStyle(
            color: context.appColors.textSecondaryColor,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(width: 3),
        SizedBox(
          width: totalWidth,
          height: avatarSize,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (int i = 0; i < displayArtists.length; i++)
                Positioned(
                  left: i * overlap,
                  child: _ArtistAvatar(
                    artistName: displayArtists[i],
                    videoId: videoId,
                    size: avatarSize,
                  ),
                ),
              if (showCountBadge)
                Positioned(
                  left: displayArtists.length * overlap,
                  child: Container(
                    width: avatarSize,
                    height: avatarSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.primaryContainer,
                      border: Border.all(
                        color: theme.colorScheme.surface,
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '+$extraCount',
                      style: TextStyle(
                        fontSize: 7.5,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ArtistAvatar extends StatefulWidget {
  final String artistName;
  final String videoId;
  final double size;

  const _ArtistAvatar({
    required this.artistName,
    required this.videoId,
    this.size = 17.0,
  });

  @override
  State<_ArtistAvatar> createState() => _ArtistAvatarState();
}

class _ArtistAvatarState extends State<_ArtistAvatar> {
  static final Map<String, String> _avatarUrlCache = {};
  String? _imageUrl;

  @override
  void initState() {
    super.initState();
    final cached = _avatarUrlCache[widget.artistName];
    if (cached != null) {
      _imageUrl = cached;
    } else {
      _fetchLogo();
    }
  }

  void _fetchLogo() async {
    try {
      final list = await ArtistInfoService.getMultiArtistInfo(
        widget.videoId,
        widget.artistName,
      );
      if (mounted && list.isNotEmpty) {
        final logo = list.first.logoUrl;
        if (logo.isNotEmpty) {
          _avatarUrlCache[widget.artistName] = logo;
          setState(() {
            _imageUrl = logo;
          });
        }
      }
    } catch (_) {}
  }

  Widget _buildFallback(ThemeData theme) {
    final initial = widget.artistName.trim().isNotEmpty
        ? widget.artistName.trim()[0].toUpperCase()
        : '?';
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.appColors.cardBgColor,
        border: Border.all(
          color: theme.colorScheme.surface,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 8,
          fontWeight: FontWeight.bold,
          color: context.appColors.textSecondaryColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final url = _imageUrl;

    if (url == null || url.isEmpty) {
      return _buildFallback(theme);
    }

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: theme.colorScheme.surface,
          width: 1.5,
        ),
      ),
      child: ClipOval(
        child: CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          placeholder: (_, _) => _buildFallback(theme),
          errorWidget: (_, _, _) => _buildFallback(theme),
        ),
      ),
    );
  }
}
