import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';

bool reelHasVideo(MediaItemModel song) {
  final src = song.extras?['source']?.toString().toLowerCase() ?? '';
  return src.contains('youtube') || song.id.contains('youtube');
}

/// Desktop Reels visual layer: smooth slow Ken-Burns motion on the album
/// artwork poster synced to playback state.
class ReelsVideoLayer extends StatefulWidget {
  final MediaItemModel song;
  final Widget poster;

  const ReelsVideoLayer({super.key, required this.song, required this.poster});

  @override
  State<ReelsVideoLayer> createState() => _ReelsVideoLayerState();
}

class _ReelsVideoLayerState extends State<ReelsVideoLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kenBurns;
  StreamSubscription<bool>? _playingSub;

  @override
  void initState() {
    super.initState();
    _kenBurns = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    final player = context.read<PlayerProvider>().aniplixPlayer;
    if (player.audioPlayer.playing) {
      _kenBurns.repeat(reverse: true);
    }
    _playingSub = player.audioPlayer.playingStream.listen((playing) {
      if (!mounted) return;
      if (playing) {
        if (!_kenBurns.isAnimating) _kenBurns.repeat(reverse: true);
      } else {
        _kenBurns.stop();
      }
    });
  }

  @override
  void dispose() {
    _playingSub?.cancel();
    _kenBurns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _kenBurns,
      builder: (context, child) {
        final scale = 1.0 + 0.06 * _kenBurns.value;
        return Transform.scale(scale: scale, child: child);
      },
      child: widget.poster,
    );
  }
}
