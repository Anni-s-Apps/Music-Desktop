import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

import 'package:desktop_music_player/core/theme/app_icons.dart';

/// Always-on-top floating Dynamic Island pill window for Windows Desktop.
/// Features smooth top-centered spring morphing, live audio spectrum bars,
/// interactive seek bar, pin-open lock, and obsidian-glass styling.
class DynamicIslandWindowApp extends StatefulWidget {
  final int port;
  const DynamicIslandWindowApp({super.key, required this.port});

  @override
  State<DynamicIslandWindowApp> createState() => _DynamicIslandWindowAppState();
}

class _DynamicIslandWindowAppState extends State<DynamicIslandWindowApp>
    with SingleTickerProviderStateMixin {
  WebSocket? _ws;
  String _title = 'AnRit Music';
  String _artist = '';
  String _artUrl = '';
  bool _isPlaying = false;
  int _posMs = 0;
  int _durMs = 0;

  bool _expanded = false;
  bool _pinned = false;
  bool _hovered = false;
  double _screenWidth = 1920;

  Timer? _enterTimer;
  Timer? _exitTimer;
  Timer? _collapseWindowTimer;
  late final AnimationController _waveCtrl;

  static const Size _collapsedWindow = Size(268, 56);
  static const Size _expandedWindow = Size(396, 158);
  static const Size _collapsedPill = Size(254, 44);
  static const Size _expandedPill = Size(382, 144);

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
    _initScreenWidth();
    _connect();
  }

  Future<void> _initScreenWidth() async {
    try {
      final display = await screenRetriever.getPrimaryDisplay();
      _screenWidth = display.size.width;
    } catch (_) {}
  }

  @override
  void dispose() {
    _enterTimer?.cancel();
    _exitTimer?.cancel();
    _collapseWindowTimer?.cancel();
    _waveCtrl.dispose();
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

  Future<void> _setWindowCenteredBounds(Size size) async {
    final x = ((_screenWidth - size.width) / 2).roundToDouble();
    await windowManager.setBounds(Rect.fromLTWH(x, 8, size.width, size.height));
  }

  void _onPointerEnter() {
    _hovered = true;
    _exitTimer?.cancel();
    _collapseWindowTimer?.cancel();
    if (_expanded) return;
    _enterTimer?.cancel();
    _enterTimer = Timer(const Duration(milliseconds: 70), _expandSmoothly);
  }

  void _onPointerExit() {
    _hovered = false;
    _enterTimer?.cancel();
    if (_pinned || !_expanded) return;
    _exitTimer?.cancel();
    _exitTimer = Timer(const Duration(milliseconds: 340), () {
      if (!_hovered && !_pinned) {
        _collapseSmoothly();
      }
    });
  }

  Future<void> _expandSmoothly() async {
    if (!mounted || _expanded) return;
    await _setWindowCenteredBounds(_expandedWindow);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _expanded = true);
    });
  }

  Future<void> _collapseSmoothly() async {
    if (!mounted || !_expanded) return;
    setState(() => _expanded = false);
    _collapseWindowTimer?.cancel();
    _collapseWindowTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted && !_expanded) {
        _setWindowCenteredBounds(_collapsedWindow);
      }
    });
  }

  String _fmtMs(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 86400);
    final m = totalSec ~/ 60;
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final progress = _durMs > 0 ? (_posMs / _durMs).clamp(0.0, 1.0) : 0.0;
    final pillSize = _expanded ? _expandedPill : _collapsedPill;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => _onPointerEnter(),
              onExit: (_) => _onPointerExit(),
              child: GestureDetector(
                onTap: () {
                  if (_expanded) {
                    if (!_pinned) _collapseSmoothly();
                  } else {
                    _expandSmoothly();
                  }
                },
                child: DragToMoveArea(
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: _expanded ? 380 : 280),
                    curve: _expanded
                        ? Curves.easeOutBack
                        : Curves.easeInOutCubic,
                    width: pillSize.width,
                    height: pillSize.height,
                    padding: EdgeInsets.symmetric(
                      horizontal: _expanded ? 15 : 10,
                      vertical: _expanded ? 12 : 7,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: _isPlaying
                            ? const [
                                Color(0xFF151321),
                                Color(0xFF0A0A0F),
                                Color(0xFF0E141D),
                              ]
                            : const [
                                Color(0xFF131318),
                                Color(0xFF09090D),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(_expanded ? 28 : 24),
                      border: Border.all(
                        color: _isPlaying
                            ? const Color(0xFF8B7CFF).withValues(alpha: 0.34)
                            : Colors.white.withValues(alpha: 0.14),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          blurRadius: _expanded ? 16 : 10,
                          offset: const Offset(0, 4),
                        ),
                        if (_isPlaying)
                          BoxShadow(
                            color: const Color(0xFF6C5CE7).withValues(alpha: 0.22),
                            blurRadius: _expanded ? 20 : 12,
                            spreadRadius: -2,
                          ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(_expanded ? 22 : 20),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: _expanded
                            ? _buildExpandedContent(progress)
                            : _buildCollapsedContent(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollapsedContent() {
    return Row(
      key: const ValueKey('collapsed'),
      children: [
        _buildArtwork(size: 28, radius: 14),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.1,
                ),
              ),
              if (_artist.isNotEmpty)
                Text(
                  _artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.52),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _buildSpectrumBars(count: 5, maxHeight: 16),
      ],
    );
  }

  Widget _buildExpandedContent(double progress) {
    return Column(
      key: const ValueKey('expanded'),
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            _buildArtwork(size: 52, radius: 14),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _artist.isEmpty ? 'AnRit Music' : _artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.60),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _buildSpectrumBars(count: 5, maxHeight: 18),
            const SizedBox(width: 4),
            _GlassMiniIconBtn(
              tooltip: _pinned ? 'Unpin Island' : 'Pin Open',
              active: _pinned,
              onTap: () => setState(() => _pinned = !_pinned),
              icon: AppIcons.pin,
            ),
            _GlassMiniIconBtn(
              tooltip: 'Open AnRit Music',
              onTap: () => _sendCmd('restore'),
              icon: AppIcons.fullscreen,
            ),
          ],
        ),
        // Interactive seek bar + timestamps
        Column(
          children: [
            LayoutBuilder(
              builder: (context, box) {
                void seekAt(double dx) {
                  if (_durMs <= 0) return;
                  final ratio = (dx / box.maxWidth).clamp(0.0, 1.0);
                  final targetMs = (_durMs * ratio).round();
                  setState(() => _posMs = targetMs);
                  _sendCmd('seek', posMs: targetMs);
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => seekAt(d.localPosition.dx),
                  onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        FractionallySizedBox(
                          widthFactor: progress,
                          child: Container(
                            height: 4,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF8B7CFF), Color(0xFF4FD1C5)],
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _fmtMs(_posMs),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.48),
                    fontSize: 10,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                // Tactile Playback Controls
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _GlassMiniIconBtn(
                      tooltip: 'Previous',
                      onTap: () => _sendCmd('prev'),
                      icon: AppIcons.skipPrev,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => _sendCmd('playPause'),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF8B7CFF), Color(0xFF5A48E8)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF7B6BFF)
                                    .withValues(alpha: 0.45),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: Center(
                            child: AppIcon(
                              _isPlaying ? AppIcons.pause : AppIcons.play,
                              size: 17,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _GlassMiniIconBtn(
                      tooltip: 'Next',
                      onTap: () => _sendCmd('next'),
                      icon: AppIcons.skipNext,
                      size: 18,
                    ),
                  ],
                ),
                Text(
                  _fmtMs(_durMs),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.48),
                    fontSize: 10,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildArtwork({required double size, required double radius}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 0.8,
        ),
        boxShadow: _isPlaying
            ? [
                BoxShadow(
                  color: const Color(0xFF7B6BFF).withValues(alpha: 0.35),
                  blurRadius: 10,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: _artUrl.startsWith('http')
            ? CachedNetworkImage(
                imageUrl: _artUrl,
                fit: BoxFit.cover,
              )
            : Container(
                color: Colors.white10,
                child: AppIcon(
                  AppIcons.musicNote,
                  size: size * 0.48,
                  color: Colors.white70,
                ),
              ),
      ),
    );
  }

  Widget _buildSpectrumBars({required int count, required double maxHeight}) {
    return AnimatedBuilder(
      animation: _waveCtrl,
      builder: (context, _) {
        final t = _waveCtrl.value * math.pi * 2;
        return SizedBox(
          height: maxHeight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(count, (i) {
              final phase = t + i * 1.15;
              final h = _isPlaying
                  ? (0.28 + 0.72 * ((math.sin(phase) + 1) * 0.5)) * maxHeight
                  : 4.0;
              return Container(
                width: 2.6,
                height: h,
                margin: const EdgeInsets.symmetric(horizontal: 1.4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: _isPlaying
                        ? const [Color(0xFF8B7CFF), Color(0xFF4FD1C5)]
                        : [
                            Colors.white.withValues(alpha: 0.35),
                            Colors.white.withValues(alpha: 0.35),
                          ],
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

class _GlassMiniIconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final bool active;
  final double size;

  const _GlassMiniIconBtn({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.active = false,
    this.size = 15,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? const Color(0xFF8B7CFF).withValues(alpha: 0.28)
                : Colors.white.withValues(alpha: 0.08),
          ),
          child: Center(
            child: AppIcon(
              icon,
              size: size,
              color: active ? const Color(0xFFB3A8FF) : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
