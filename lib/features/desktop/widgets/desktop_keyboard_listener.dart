import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import 'package:desktop_music_player/features/desktop/adaptive_music_shell.dart';
import 'package:desktop_music_player/features/desktop/services/desktop_keybindings_service.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_fullscreen_page.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/services/system_volume_service.dart';
import 'package:desktop_music_player/features/music/services/volume_boost_service.dart';

/// Root keyboard shortcut dispatcher for physical keyboards on desktop.
class DesktopKeyboardListener extends StatefulWidget {
  final Widget child;
  const DesktopKeyboardListener({super.key, required this.child});

  @override
  State<DesktopKeyboardListener> createState() =>
      _DesktopKeyboardListenerState();
}

class _DesktopKeyboardListenerState extends State<DesktopKeyboardListener> {
  double _lastNonZeroVolume = 0.8;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _isTypingInTextField() {
    final focus = FocusManager.instance.primaryFocus;
    final ctx = focus?.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    bool found = false;
    ctx.visitAncestorElements((el) {
      if (el.widget is EditableText) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  bool _onKey(KeyEvent event) {
    if (!mounted) return false;
    if (DesktopKeybindingsService.instance.isCapturing) return false;

    final svc = DesktopKeybindingsService.instance;
    if (event is KeyUpEvent) {
      if (_isTypingInTextField()) return false;
      for (final b in svc.bindings.values) {
        if (b.matches(event)) return true;
      }
      return false;
    }

    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;

    final action = svc.matchEvent(event);
    if (action == null) return false;

    // Allow Back even from text fields; skip other shortcuts while typing.
    if (action != DesktopAction.navigateBack && _isTypingInTextField()) {
      return false;
    }

    return _executeAction(action);
  }

  bool _executeAction(DesktopAction action) {
    final player = context.read<PlayerProvider>();
    final ap = player.aniplixPlayer;
    final sysVol = SystemVolumeService.instance;
    final boost = VolumeBoostService.instance;

    switch (action) {
      case DesktopAction.playPause:
        if (ap.audioPlayer.playing) {
          ap.pause();
        } else {
          ap.play();
        }
        return true;

      case DesktopAction.nextTrack:
        ap.skipToNext();
        return true;

      case DesktopAction.prevTrack:
        ap.skipToPrevious();
        return true;

      case DesktopAction.seekForward:
        ap.seekNSecForward(const Duration(seconds: 5));
        return true;

      case DesktopAction.seekBackward:
        ap.seekNSecBackward(const Duration(seconds: 5));
        return true;

      case DesktopAction.toggleShuffle:
        ap.toggleShuffle();
        return true;

      case DesktopAction.cycleRepeat:
        final cur = ap.loopMode.value;
        final next = cur == LoopMode.off
            ? LoopMode.all
            : (cur == LoopMode.all ? LoopMode.one : LoopMode.off);
        ap.setLoopMode(next);
        return true;

      case DesktopAction.volumeUp:
        boost.stepUp();
        sysVol.triggerOverlay();
        return true;

      case DesktopAction.volumeDown:
        boost.stepDown();
        sysVol.triggerOverlay();
        return true;

      case DesktopAction.muteToggle:
        final curVol = sysVol.currentVolume;
        if (curVol > 0.01) {
          _lastNonZeroVolume = curVol;
          sysVol.setSystemVolume(0.0);
        } else {
          sysVol.setSystemVolume(_lastNonZeroVolume.clamp(0.1, 1.0));
        }
        sysVol.triggerOverlay();
        return true;

      case DesktopAction.toggleSoftMode:
        ap.setSoftMode(!ap.softMode.value);
        return true;

      case DesktopAction.toggleNowPlaying:
        if (ap.mediaItem.value == null) return false;
        AdaptiveMusicShell.openNowPlaying();
        return true;

      case DesktopAction.toggleLyrics:
        if (ap.mediaItem.value == null) return false;
        Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute(builder: (_) => const LyricsFullscreenPage()),
        );
        return true;

      case DesktopAction.navigateBack:
        final rootNav = Navigator.of(context, rootNavigator: true);
        if (rootNav.canPop()) {
          rootNav.pop();
          return true;
        }
        return AdaptiveMusicShell.popContentIfPossible();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.arrowUp): DoNothingIntent(),
        SingleActivator(LogicalKeyboardKey.arrowDown): DoNothingIntent(),
        SingleActivator(LogicalKeyboardKey.arrowLeft): DoNothingIntent(),
        SingleActivator(LogicalKeyboardKey.arrowRight): DoNothingIntent(),
      },
      child: widget.child,
    );
  }
}
