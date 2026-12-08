import 'package:flutter/material.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
export 'package:desktop_music_player/features/music/widgets/volume/global_volume_slider_overlay.dart';

/// Legacy stub retained for backward compatibility.
/// Volume slider is now mounted globally at the root app stack in [GlobalVolumeSliderOverlay]
/// so that hardware buttons and gestures operate seamlessly across the entire app.
class InAppVolumeSlider extends StatelessWidget {
  final PlayerProvider? player;
  final bool compact;

  const InAppVolumeSlider({
    super.key,
    this.player,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
