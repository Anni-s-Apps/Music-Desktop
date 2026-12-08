import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_background.dart';
import 'package:desktop_music_player/features/music/widgets/player/rain_glass_backdrop.dart';

/// Separate 16:9 non-resizable landscape Canvas / Lyrics window with Fullscreen toggle.
class CanvasWindowApp extends StatefulWidget {
  final int port;
  const CanvasWindowApp({super.key, required this.port});

  @override
  State<CanvasWindowApp> createState() => _CanvasWindowAppState();
}

class _CanvasWindowAppState extends State<CanvasWindowApp> {
  WebSocket? _ws;
  String _title = 'AnRit Music';
  String _artist = '';
  String _artUrl = '';
  bool _isPlaying = false;
  int _posMs = 0;
  int _durMs = 0;
  List<Map<String, dynamic>> _lyrics = const [];
  bool _isFullScreen = false;
  CanvasRainIntensity _rain = CanvasRainIntensity.drizzle;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    _ws?.close();
    super.dispose();
  }

  Future<void> _connect() async {
    try {
      final ws = await WebSocket.connect('ws://127.0.0.1:${widget.port}');
      _ws = ws;
      ws.listen(
        (raw) {
          if (!mounted) return;
          final data = jsonDecode(raw.toString()) as Map<String, dynamic>;
          setState(() {
            _title = data['title']?.toString() ?? 'AnRit Music';
            _artist = data['artist']?.toString() ?? '';
            _artUrl = data['artUrl']?.toString() ?? '';
            _isPlaying = data['isPlaying'] == true;
            _posMs = (data['posMs'] as num?)?.toInt() ?? 0;
            _durMs = (data['durMs'] as num?)?.toInt() ?? 0;
            _lyrics = ((data['lyrics'] as List?) ?? const [])
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          });
        },
        onDone: () {
          if (mounted) windowManager.close();
        },
      );
    } catch (_) {}
  }

  void _sendCmd(String cmd, {int? posMs}) {
    try {
      _ws?.add(jsonEncode({
        'cmd': cmd,
        if (posMs != null) 'posMs': posMs,
      }));
    } catch (_) {}
  }

  int _activeLyricIndex() {
    if (_lyrics.isEmpty) return -1;
    for (int i = _lyrics.length - 1; i >= 0; i--) {
      final start = (_lyrics[i]['startMs'] as num?)?.toInt() ?? 0;
      if (_posMs >= start) return i;
    }
    return 0;
  }

  Future<void> _toggleFullscreen() async {
    final next = !_isFullScreen;
    await windowManager.setFullScreen(next);
    if (mounted) setState(() => _isFullScreen = next);
  }

  @override
  Widget build(BuildContext context) {
    final activeIdx = _activeLyricIndex();
    final progress = _durMs > 0 ? (_posMs / _durMs).clamp(0.0, 1.0) : 0.0;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(
        backgroundColor: const Color(0xFF0A0C14),
        body: Stack(
          fit: StackFit.expand,
          children: [
            RainGlassBackdrop(
              artworkUrl: _artUrl.startsWith('http') ? _artUrl : null,
              accentColor: const Color(0xFF9E5520),
              rainIntensity: _rain,
              backdropDim: 0.45,
              blurSigma: 22,
            ),
            Column(
              children: [
                // Frameless top drag bar + Fullscreen / Rain / Close
                DragToMoveArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
                    child: Row(
                      children: [
                        AppIcon(AppIcons.musicNote, size: 16, color: Colors.white70),
                        const SizedBox(width: 8),
                        Text(
                          'AnRit Canvas',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Cycle Rain Shader (${_rain.label})',
                          onPressed: () {
                            final vals = CanvasRainIntensity.values;
                            setState(() {
                              _rain = vals[(_rain.index + 1) % vals.length];
                            });
                          },
                          icon: AppIcon(AppIcons.palette,
                              size: 18, color: Colors.white70),
                        ),
                        IconButton(
                          tooltip: _isFullScreen ? 'Exit Fullscreen' : 'Fullscreen',
                          onPressed: _toggleFullscreen,
                          icon: AppIcon(
                            _isFullScreen
                                ? AppIcons.fullscreenExit
                                : AppIcons.fullscreen,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close Canvas',
                          onPressed: () => windowManager.close(),
                          icon: AppIcon(AppIcons.close,
                              size: 18, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
                // Landscape split: Artwork + Info on left, Synced Lyrics on right
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 12),
                    child: Row(
                      children: [
                        // Left: Album Art + Controls
                        SizedBox(
                          width: 280,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: SizedBox(
                                  width: 210,
                                  height: 210,
                                  child: _artUrl.startsWith('http')
                                      ? CachedNetworkImage(
                                          imageUrl: _artUrl,
                                          fit: BoxFit.cover,
                                        )
                                      : Container(
                                          color: Colors.white10,
                                          child: AppIcon(AppIcons.musicNote,
                                              size: 56, color: Colors.white54),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.65),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 12),
                              LinearProgressIndicator(
                                value: progress,
                                minHeight: 3,
                                backgroundColor: Colors.white24,
                                valueColor:
                                    const AlwaysStoppedAnimation(Colors.white),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    onPressed: () => _sendCmd('prev'),
                                    icon: AppIcon(AppIcons.skipPrev,
                                        size: 24, color: Colors.white),
                                  ),
                                  const SizedBox(width: 12),
                                  InkWell(
                                    onTap: () => _sendCmd('playPause'),
                                    customBorder: const CircleBorder(),
                                    child: Container(
                                      width: 46,
                                      height: 46,
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: AppIcon(
                                          _isPlaying
                                              ? AppIcons.pause
                                              : AppIcons.play,
                                          size: 24,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  IconButton(
                                    onPressed: () => _sendCmd('next'),
                                    icon: AppIcon(AppIcons.skipNext,
                                        size: 24, color: Colors.white),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 36),
                        // Right: Synced Lyrics Focus
                        Expanded(
                          child: _lyrics.isEmpty
                              ? Center(
                                  child: Text(
                                    'No synced lyrics for this track',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.5),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.symmetric(vertical: 80),
                                  itemCount: _lyrics.length,
                                  itemBuilder: (_, i) {
                                    final line = _lyrics[i];
                                    final isActive = i == activeIdx;
                                    return MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: GestureDetector(
                                        onTap: () => _sendCmd(
                                          'seek',
                                          posMs: (line['startMs'] as num?)?.toInt(),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 8),
                                          child: AnimatedDefaultTextStyle(
                                            duration:
                                                const Duration(milliseconds: 220),
                                            style: TextStyle(
                                              color: isActive
                                                  ? Colors.white
                                                  : Colors.white
                                                      .withValues(alpha: 0.35),
                                              fontSize: isActive ? 24 : 18,
                                              fontWeight: isActive
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              height: 1.35,
                                            ),
                                            child: Text(
                                                line['text']?.toString() ?? ''),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
