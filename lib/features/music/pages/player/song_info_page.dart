import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import 'package:desktop_music_player/features/music/services/artist_info_service.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class SongInfoPage extends StatelessWidget {
  final MediaItemModel song;

  const SongInfoPage({super.key, required this.song});

  String _formatDuration(Duration? d) {
    if (d == null) return '0:00';
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String _getSourceName(String id) {
    final lowerId = id.toLowerCase();
    if (lowerId.contains('youtube')) return 'YouTube';
    if (lowerId.contains('saavn') || lowerId.contains('jio')) return 'JioSaavn';
    if (song.artUri?.toString().startsWith('data:') == true || song.artUri?.toString().startsWith('file:') == true) {
      return 'Local';
    }
    return tr.tWebStream;
  }

  IconData _getSourceIcon(String id) {
    final lowerId = id.toLowerCase();
    if (lowerId.contains('youtube')) return AppIcons.videoLibrary;
    if (lowerId.contains('saavn') || lowerId.contains('jio')) return AppIcons.musicNote;
    return AppIcons.share;
  }

  Color _getSourceColor(String id) {
    final lowerId = id.toLowerCase();
    if (lowerId.contains('youtube')) return Color(0xFFFF0000);
    if (lowerId.contains('saavn') || lowerId.contains('jio')) return Color(0xFF00E676);
    return Color(0xFF00B0FF);
  }

  String? _getSongUrl() {
    final id = song.id.toLowerCase();
    if (id.contains('youtube')) {
      final cleanId = song.id.replaceAll('youtube', '');
      return 'https://www.youtube.com/watch?v=$cleanId';
    }
    if (id.contains('saavn') || id.contains('jio')) {
      // Check if permaURL is present in extras
      if (song.extras != null && song.extras!['perma_url'] != null) {
        return song.extras!['perma_url'] as String;
      }
      // If we don't have it, we can search on JioSaavn or return a fallback search url
      final query = Uri.encodeComponent('${song.title} ${song.artist}');
      return 'https://www.jiosaavn.com/search/$query';
    }
    return null;
  }

  Future<void> _launchUrl(BuildContext context, String urlStr) async {
    final url = Uri.parse(urlStr);
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $urlStr';
      }
    } catch (e) {
      if (context.mounted) {
        UnifiedNotification.show(
          context,
          message: tr.tCouldNotOpenLink0370('$e'),
          duration: const Duration(seconds: 4),
        );
      }
    }
  }

  Widget _buildStatChip(BuildContext context, String label, String value, IconData icon, Color color) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.appColors.surfaceContainerHigh.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.appColors.outlineVariant.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, color: context.appColors.icons.primary, size: 16),
          SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label.toUpperCase(),
                style: AppTypography.outfit(
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: theme.appColors.onSurface.withValues(alpha: 0.4),
                ),
              ),
              SizedBox(height: 2),
              Text(
                value,
                style: AppTypography.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: theme.appColors.onSurface,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetaRow(BuildContext context, String label, String value, {bool isCopyable = false}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: AppTypography.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: theme.appColors.onSurface.withValues(alpha: 0.45),
              ),
            ),
          ),
          Expanded(
            flex: 7,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value.isEmpty ? 'Unknown' : value,
                    style: AppTypography.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: theme.appColors.onSurface,
                    ),
                  ),
                ),
                if (isCopyable && value.isNotEmpty) ...[
                  SizedBox(width: 8),
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: value));
                        UnifiedNotification.show(
                          context,
                          message: tr.tCopied62d4(label),
                          duration: const Duration(seconds: 1),
                        );
                      },
                      child: AppIcon(
                        AppIcons.copy,
                        size: 16,
                        color: theme.appColors.primary.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final artUriStr = song.artUri?.toString() ?? '';
    final sourceName = _getSourceName(song.id);
    final sourceIcon = _getSourceIcon(song.id);
    final sourceColor = _getSourceColor(song.id);
    final songUrl = _getSongUrl();

    final colors = context.appColors;
    return Scaffold(
      backgroundColor: colors.pageBgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: colors.textPrimaryColor,
        iconTheme: IconThemeData(color: colors.textPrimaryColor),
        elevation: 0,
        centerTitle: true,
        title: Text(
          tr.tTrackMetadata,
          style: AppTypography.outfit(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
            color: colors.textPrimaryColor,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Premium Split Header (Art + Titles) ──
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    theme.appColors.surfaceContainerHigh.withValues(alpha: 0.8),
                    theme.appColors.surfaceContainerLow.withValues(alpha: 0.4),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: theme.appColors.outlineVariant.withValues(alpha: 0.25),
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  // Album Art with glowing shadow
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: sourceColor.withValues(alpha: 0.25),
                          blurRadius: 16,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: MusicAlbumArt(artUriStr: artUriStr),
                    ),
                  ),
                  SizedBox(width: 16),
                  // Title / Artist / Album details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: colors.textPrimaryColor,
                            height: 1.25,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          song.artist ?? 'Unknown Artist',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: theme.appColors.primary,
                          ),
                        ),
                        if (song.album != null && song.album!.isNotEmpty) ...[
                          SizedBox(height: 4),
                          Text(
                            song.album!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: colors.textSecondaryColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 16),

            // ── Grid of Compact Stats ──
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _buildStatChip(
                  context,
                  'Duration',
                  _formatDuration(song.duration),
                  AppIcons.clock,
                  theme.appColors.primary,
                ),
                _buildStatChip(
                  context,
                  'Source',
                  sourceName,
                  sourceIcon,
                  sourceColor,
                ),
                if (song.genre != null && song.genre!.isNotEmpty)
                  _buildStatChip(
                    context,
                    'Genre',
                    song.genre!,
                    AppIcons.musicNote,
                    Color(0xFFE040FB),
                  ),
              ],
            ),
            SizedBox(height: 16),

            // ── Online Stats Card (Views, Likes, Published, YT URL) ──
            FutureBuilder<SongDetails?>(
              future: ArtistInfoService.getSongDetails(song.id),
              builder: (context, snapshot) {
                final details = snapshot.data;
                final hasStats = details != null && (
                  details.viewCount.isNotEmpty ||
                  details.likeCount.isNotEmpty ||
                  details.uploadDate.isNotEmpty
                );

                if (!hasStats && snapshot.connectionState != ConnectionState.done) {
                  return Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: theme.appColors.surfaceContainerHigh.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: theme.appColors.outlineVariant.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                }

                if (!hasStats) return const SizedBox.shrink();

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: BoxDecoration(
                    color: theme.appColors.surfaceContainerHigh.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: theme.appColors.outlineVariant.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr.tOnlineStats,
                        style: AppTypography.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                          color: theme.appColors.onSurface.withValues(alpha: 0.35),
                        ),
                      ),
                      SizedBox(height: 12),
                      if (details.viewCount.isNotEmpty) ...[
                        _buildMetaRow(context, 'Plays', details.viewCount),
                        Divider(),
                      ],
                      if (details.likeCount.isNotEmpty) ...[
                        _buildMetaRow(context, 'Likes', details.likeCount),
                        Divider(),
                      ],
                      if (details.uploadDate.isNotEmpty) ...[
                        _buildMetaRow(context, 'Published', details.uploadDate),
                        Divider(),
                      ],
                      _buildMetaRow(
                        context,
                        tr.tYoutubeUrl,
                        'https://youtu.be/${song.id}',
                        isCopyable: true,
                      ),
                    ],
                  ),
                );
              },
            ),
            SizedBox(height: 16),

            // ── Interactive URL / Share Actions ──
            if (songUrl != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: theme.appColors.surfaceContainerHigh.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: theme.appColors.outlineVariant.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    AppIcon(AppIcons.link, color: context.appColors.icons.primary, size: 22),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr.tSourceLink,
                            style: AppTypography.outfit(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: theme.appColors.onSurface.withValues(alpha: 0.4),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            songUrl,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.appColors.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8),
                    // Action Buttons
                    IconButton(
                      icon: AppIcon(AppIcons.link, size: 20),
                      color: sourceColor,
                      constraints: BoxConstraints(),
                      padding: EdgeInsets.zero,
                      tooltip: tr.tOpenInBrowser,
                      onPressed: () => _launchUrl(context, songUrl),
                    ),
                    SizedBox(width: 12),
                    IconButton(
                      icon: AppIcon(AppIcons.copy, size: 20),
                      color: theme.appColors.primary,
                      constraints: BoxConstraints(),
                      padding: EdgeInsets.zero,
                      tooltip: tr.tCopyLink,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: songUrl));
                        UnifiedNotification.show(
                          context,
                          message: tr.tLinkCopiedToClipboard,
                          duration: const Duration(seconds: 1),
                        );
                      },
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16),
            ],

            // ── Technical Metadata Card ──
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: theme.appColors.surfaceContainerHigh.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: theme.appColors.outlineVariant.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.tTechnicalDetails,
                    style: AppTypography.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      color: theme.appColors.onSurface.withValues(alpha: 0.35),
                    ),
                  ),
                  SizedBox(height: 12),
                  _buildMetaRow(context, tr.tTrackId, song.id, isCopyable: true),
                  Divider(),
                  _buildMetaRow(context, tr.tTrackTitle, song.title, isCopyable: true),
                  Divider(),
                  _buildMetaRow(context, tr.tArtistName, song.artist ?? 'Unknown', isCopyable: true),
                  Divider(),
                  _buildMetaRow(context, tr.tAlbumName, song.album ?? 'Unknown', isCopyable: true),
                  if (song.extras != null && song.extras!['album_id'] != null) ...[
                    Divider(),
                    _buildMetaRow(context, tr.tAlbumId, song.extras!['album_id'].toString(), isCopyable: true),
                  ],
                  if (song.extras != null && song.extras!['primary_providers'] != null) ...[
                    Divider(),
                    _buildMetaRow(context, 'Providers', song.extras!['primary_providers'].toString()),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
