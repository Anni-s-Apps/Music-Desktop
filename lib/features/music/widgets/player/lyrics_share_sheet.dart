import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';

class LyricsShareSheetWidget extends StatefulWidget {
  final String songTitle;
  final String artistName;
  final String? artUrl;
  final List<ParsedLyric> lyricsLines;

  const LyricsShareSheetWidget({
    super.key,
    required this.songTitle,
    required this.artistName,
    this.artUrl,
    required this.lyricsLines,
  });

  @override
  State<LyricsShareSheetWidget> createState() => _LyricsShareSheetWidgetState();
}

class _LyricsShareSheetWidgetState extends State<LyricsShareSheetWidget> {
  final Set<int> _selectedIndices = {};
  final GlobalKey _cardKey = GlobalKey();
  int _themeIndex = 0;
  bool _isExporting = false;

  static const List<List<Color>> _cardGradients = [
    [Color(0xFF141418), Color(0xFF1E2235), Color(0xFF0E0F14)],
    [Color(0xFF2B122A), Color(0xFF1B142C), Color(0xFF0F0D18)],
    [Color(0xFF0E2924), Color(0xFF101D2A), Color(0xFF0A1118)],
    [Color(0xFF311914), Color(0xFF1D1216), Color(0xFF100B0D)],
  ];

  List<String> get _selectedLines {
    final sorted = _selectedIndices.toList()..sort();
    return sorted
        .where((i) => i >= 0 && i < widget.lyricsLines.length)
        .map((i) => widget.lyricsLines[i].text.trim())
        .where((t) => t.isNotEmpty)
        .toList();
  }

  Future<void> _exportAndShare() async {
    if (_isExporting || _selectedLines.isEmpty) return;
    setState(() => _isExporting = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        UnifiedNotification.show(
          context,
          message: 'Could not capture lyrics card',
          icon: Icons.error_outline_rounded,
          accentColor: Colors.redAccent,
        );
        return;
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        if (mounted) {
          UnifiedNotification.show(
            context,
            message: 'Failed to encode PNG',
            icon: Icons.error_outline_rounded,
            accentColor: Colors.redAccent,
          );
        }
        return;
      }
      final dir = await getTemporaryDirectory();
      final outFile = File(
        '${dir.path}/aniplix_lyrics_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await outFile.writeAsBytes(byteData.buffer.asUint8List());
      if (!mounted) return;
      Navigator.pop(context);
      await Share.shareXFiles(
        [XFile(outFile.path)],
        text: '${widget.songTitle} — ${widget.artistName}',
      );
    } catch (e) {
      if (mounted) {
        UnifiedNotification.show(
          context,
          message: 'Share failed: $e',
          icon: Icons.error_outline_rounded,
          accentColor: Colors.redAccent,
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gradient = _cardGradients[_themeIndex % _cardGradients.length];
    final selected = _selectedLines;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: BoxDecoration(
        color: context.appColors.surfaces.surface3,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: context.appColors.borders.subtle.withValues(alpha: 0.6),
          width: 1.0,
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    tr.tShareLyricsCard,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: context.appColors.text.primary,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: context.appColors.text.secondary,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Text(
                tr.tTapLinesToSelect,
                style: TextStyle(
                  fontSize: 12,
                  color: context.appColors.text.secondary.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 12),

              // Card Preview (9:16 Story ratio scaled)
              Center(
                child: RepaintBoundary(
                  key: _cardKey,
                  child: Container(
                    width: 220,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: gradient,
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: widget.artUrl != null &&
                                      widget.artUrl!.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: widget.artUrl!,
                                      width: 38,
                                      height: 38,
                                      fit: BoxFit.cover,
                                      errorWidget: (_, _, _) =>
                                          _ArtFallback(),
                                    )
                                  : _ArtFallback(),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.songTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.artistName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.68),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        if (selected.isEmpty)
                          Text(
                            'Select up to 5 lyric lines below...',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.45),
                              fontSize: 14,
                              fontStyle: FontStyle.italic,
                            ),
                          )
                        else
                          for (final line in selected)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                line,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15.5,
                                  height: 1.32,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'ANRIT MUSIC',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                              ),
                            ),
                            Icon(
                              Icons.graphic_eq_rounded,
                              size: 14,
                              color: Colors.white.withValues(alpha: 0.55),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),
              // Gradient theme selector
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_cardGradients.length, (i) {
                  final active = i == _themeIndex;
                  return MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => setState(() => _themeIndex = i),
                      child: Container(
                        width: 24,
                        height: 24,
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: _cardGradients[i]),
                          border: Border.all(
                            color: active ? Colors.white : Colors.white24,
                            width: active ? 2.2 : 1,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),

              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: widget.lyricsLines.length,
                  itemBuilder: (context, index) {
                    final line = widget.lyricsLines[index];
                    final isSelected = _selectedIndices.contains(index);

                    return InkWell(
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            _selectedIndices.remove(index);
                          } else if (_selectedIndices.length < 5) {
                            _selectedIndices.add(index);
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 12,
                        ),
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? context.appColors.primary.withValues(alpha: 0.18)
                              : context.appColors.surfaces.glass
                                  .withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected
                                ? context.appColors.primary
                                    .withValues(alpha: 0.4)
                                : Colors.transparent,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          line.text,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected
                                ? context.appColors.primary
                                : context.appColors.text.primary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.appColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: (_selectedIndices.isEmpty || _isExporting)
                      ? null
                      : _exportAndShare,
                  icon: _isExporting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: context.appColors.onPrimary,
                          ),
                        )
                      : Icon(
                          Icons.ios_share_rounded,
                          color: context.appColors.onPrimary,
                        ),
                  label: Text(
                    tr.tExportCardLines('${_selectedIndices.length}'),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: context.appColors.onPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArtFallback extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      color: Colors.white12,
      child: const Icon(Icons.music_note_rounded, color: Colors.white70, size: 20),
    );
  }
}
