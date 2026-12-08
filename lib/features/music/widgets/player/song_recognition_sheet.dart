import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/services/song_recognition_service.dart';

class SongRecognitionSheet extends StatefulWidget {
  final ValueChanged<String> onSongFound;

  const SongRecognitionSheet({
    super.key,
    required this.onSongFound,
  });

  static Future<void> show(BuildContext context, {required ValueChanged<String> onSongFound}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SongRecognitionSheet(onSongFound: onSongFound),
    );
  }

  @override
  State<SongRecognitionSheet> createState() => _SongRecognitionSheetState();
}

class _SongRecognitionSheetState extends State<SongRecognitionSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  RecognizedSong? _foundSong;
  RecognitionStatus _status = RecognitionStatus.listening;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    SongRecognitionService.instance.statusNotifier.addListener(_onStatusChanged);
    _startListening();
  }

  void _onStatusChanged() {
    if (!mounted) return;
    setState(() {
      _status = SongRecognitionService.instance.statusNotifier.value;
      if (_status == RecognitionStatus.found) {
        _foundSong = SongRecognitionService.instance.lastFound;
      }
    });
  }

  void _startListening() async {
    setState(() {
      _status = RecognitionStatus.listening;
      _foundSong = null;
    });
    final song = await SongRecognitionService.instance.startRecognition();
    if (!mounted) return;
    if (song != null) {
      setState(() {
        _foundSong = song;
        _status = RecognitionStatus.found;
      });
    }
  }

  @override
  void dispose() {
    SongRecognitionService.instance.statusNotifier.removeListener(_onStatusChanged);
    SongRecognitionService.instance.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = context.appColors.primaryAccent;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF181822) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF2C2C3C) : const Color(0xFFE2E2EC),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: context.appColors.borderColorSubtle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(
                        Icons.graphic_eq_rounded,
                        color: primary,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Song Recognition',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: context.appColors.textPrimaryColor,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: AppIcon(
                  AppIcons.close,
                  color: context.appColors.textSecondaryColor,
                  size: 20,
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Center visualizer / Found card
          if (_status == RecognitionStatus.found && _foundSong != null) ...[
            _buildFoundSongView(context, _foundSong!, primary, isDark),
          ] else if (_status == RecognitionStatus.noMatch || _status == RecognitionStatus.error) ...[
            _buildErrorView(context, primary, isDark),
          ] else ...[
            _buildPulsingView(context, primary, isDark),
          ],
        ],
      ),
    );
  }

  Widget _buildPulsingView(BuildContext context, Color primary, bool isDark) {
    final isIdentifying = _status == RecognitionStatus.identifying;

    return Column(
      children: [
        SizedBox(
          height: 170,
          child: Center(
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final val = _pulseController.value;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    // Outer ripple
                    Container(
                      width: 80 + 70 * val,
                      height: 80 + 70 * val,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: primary.withValues(alpha: (1.0 - val) * 0.20),
                      ),
                    ),
                    // Middle ripple
                    Container(
                      width: 80 + 40 * ((val + 0.5) % 1.0),
                      height: 80 + 40 * ((val + 0.5) % 1.0),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: primary.withValues(alpha: (1.0 - ((val + 0.5) % 1.0)) * 0.28),
                      ),
                    ),
                    // Center button
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            primary,
                            Color.lerp(primary, Colors.blueAccent, 0.4)!,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.45),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.graphic_eq_rounded,
                          color: Colors.white,
                          size: 38,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          isIdentifying ? 'Identifying with Shazam...' : 'Listening to music nearby...',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: context.appColors.textPrimaryColor,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isIdentifying
              ? 'Matching acoustic fingerprint'
              : 'Hold your device close to the sound source',
          style: TextStyle(
            fontSize: 13,
            color: context.appColors.textSecondaryColor,
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildFoundSongView(
      BuildContext context, RecognizedSong song, Color primary, bool isDark) {
    return Column(
      children: [
        // Shazam Match Badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: primary.withValues(alpha: 0.28),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.graphic_eq_rounded, size: 16, color: primary),
              const SizedBox(width: 7),
              Text(
                'Identified with Shazam',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: primary,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        // Glowing Hero Album Art
        Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Ambient glow shadow
              Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.38),
                      blurRadius: 36,
                      spreadRadius: 4,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
              ),
              // Album Art Image
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  width: 148,
                  height: 148,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E2A) : const Color(0xFFE8E8EE),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                      width: 1.5,
                    ),
                  ),
                  child: song.coverArt != null && song.coverArt!.isNotEmpty
                      ? Image.network(
                          song.coverArt!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _defaultCover(primary, size: 148),
                        )
                      : _defaultCover(primary, size: 148),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Song Title
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            song.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: context.appColors.textPrimaryColor,
              letterSpacing: -0.3,
              height: 1.25,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),

        const SizedBox(height: 6),

        // Artist Name
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            song.artist,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: context.appColors.textSecondaryColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),

        const SizedBox(height: 24),

        // Primary Action: Play / Search in AniPlix
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              widget.onSongFound(song.searchPrompt);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              elevation: 4,
              shadowColor: primary.withValues(alpha: 0.45),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.play_arrow_rounded, size: 24),
                SizedBox(width: 8),
                Text(
                  'Play in AniPlix',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 10),

        // Secondary Action: Scan another song
        SizedBox(
          width: double.infinity,
          height: 42,
          child: TextButton.icon(
            onPressed: _startListening,
            icon: Icon(
              Icons.refresh_rounded,
              size: 18,
              color: context.appColors.textSecondaryColor,
            ),
            label: Text(
              'Scan Another Song',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.appColors.textSecondaryColor,
              ),
            ),
            style: TextButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView(BuildContext context, Color primary, bool isDark) {
    return Column(
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.redAccent.withValues(alpha: 0.12),
          ),
          child: const Center(
            child: Icon(Icons.music_off_rounded, color: Colors.redAccent, size: 34),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'No Match Found',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: context.appColors.textPrimaryColor,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Could not identify the song. Make sure audio is clear and try again.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: context.appColors.textSecondaryColor,
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: OutlinedButton(
            onPressed: _startListening,
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: primary, width: 1.2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              'Try Again',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _defaultCover(Color primary, {double size = 72}) {
    return Container(
      width: size,
      height: size,
      color: primary.withValues(alpha: 0.15),
      child: Center(
        child: Icon(Icons.music_note_rounded, color: primary, size: size * 0.44),
      ),
    );
  }
}
