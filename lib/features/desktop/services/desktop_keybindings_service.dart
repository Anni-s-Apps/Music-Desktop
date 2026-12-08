import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum DesktopAction {
  playPause('Play / Pause', 'Playback'),
  nextTrack('Next Track', 'Playback'),
  prevTrack('Previous Track', 'Playback'),
  seekForward('Seek Forward (+5s)', 'Playback'),
  seekBackward('Seek Backward (-5s)', 'Playback'),
  toggleShuffle('Toggle Shuffle', 'Playback'),
  cycleRepeat('Cycle Repeat Mode', 'Playback'),
  volumeUp('Volume Up', 'Audio & Volume'),
  volumeDown('Volume Down', 'Audio & Volume'),
  muteToggle('Mute / Unmute', 'Audio & Volume'),
  toggleSoftMode('Toggle Soft Mode', 'Audio & Volume'),
  toggleNowPlaying('Open Now Playing', 'Navigation'),
  toggleLyrics('Fullscreen Lyrics', 'Navigation'),
  navigateBack('Back / Close Sheet', 'Navigation');

  final String label;
  final String category;
  const DesktopAction(this.label, this.category);

  bool get allowRepeat =>
      this == DesktopAction.volumeUp ||
      this == DesktopAction.volumeDown ||
      this == DesktopAction.seekForward ||
      this == DesktopAction.seekBackward;
}

class KeyBinding {
  final int keyId;
  final bool ctrl;
  final bool shift;
  final bool alt;

  const KeyBinding({
    required this.keyId,
    this.ctrl = false,
    this.shift = false,
    this.alt = false,
  });

  factory KeyBinding.fromKey(
    LogicalKeyboardKey key, {
    bool ctrl = false,
    bool shift = false,
    bool alt = false,
  }) =>
      KeyBinding(keyId: key.keyId, ctrl: ctrl, shift: shift, alt: alt);

  bool matches(KeyEvent event) {
    if (event.logicalKey.keyId != keyId) return false;
    final hw = HardwareKeyboard.instance;
    return hw.isControlPressed == ctrl &&
        hw.isShiftPressed == shift &&
        hw.isAltPressed == alt;
  }

  String get displayLabel {
    final parts = <String>[];
    if (ctrl) parts.add('Ctrl');
    if (alt) parts.add('Alt');
    if (shift) parts.add('Shift');
    parts.add(_formatKeyName(keyId));
    return parts.join(' + ');
  }

  static String _formatKeyName(int keyId) {
    if (keyId == LogicalKeyboardKey.space.keyId) return 'Space';
    if (keyId == LogicalKeyboardKey.arrowUp.keyId) return 'Up';
    if (keyId == LogicalKeyboardKey.arrowDown.keyId) return 'Down';
    if (keyId == LogicalKeyboardKey.arrowLeft.keyId) return 'Left';
    if (keyId == LogicalKeyboardKey.arrowRight.keyId) return 'Right';
    if (keyId == LogicalKeyboardKey.escape.keyId) return 'Esc';
    if (keyId == LogicalKeyboardKey.enter.keyId) return 'Enter';
    if (keyId == LogicalKeyboardKey.backspace.keyId) return 'Backspace';
    final key = LogicalKeyboardKey.findKeyByKeyId(keyId);
    final raw = key?.keyLabel ?? '';
    if (raw.isEmpty) return 'Key(${keyId.toRadixString(16)})';
    if (raw.length == 1) return raw.toUpperCase();
    return raw;
  }

  Map<String, dynamic> toJson() => {
        'keyId': keyId,
        'ctrl': ctrl,
        'shift': shift,
        'alt': alt,
      };

  factory KeyBinding.fromJson(Map<String, dynamic> json) => KeyBinding(
        keyId: (json['keyId'] as num).toInt(),
        ctrl: json['ctrl'] == true,
        shift: json['shift'] == true,
        alt: json['alt'] == true,
      );

  @override
  bool operator ==(Object other) =>
      other is KeyBinding &&
      other.keyId == keyId &&
      other.ctrl == ctrl &&
      other.shift == shift &&
      other.alt == alt;

  @override
  int get hashCode => Object.hash(keyId, ctrl, shift, alt);
}

class DesktopKeybindingsService extends ChangeNotifier {
  DesktopKeybindingsService._();
  static final DesktopKeybindingsService instance =
      DesktopKeybindingsService._();

  static const _prefKey = 'desktop_keybindings_v1';

  /// True while the user is actively recording a new key in Controls Settings.
  bool isCapturing = false;

  static final Map<DesktopAction, KeyBinding> defaultBindings = {
    DesktopAction.playPause: KeyBinding.fromKey(LogicalKeyboardKey.space),
    DesktopAction.nextTrack: KeyBinding.fromKey(LogicalKeyboardKey.keyN),
    DesktopAction.prevTrack: KeyBinding.fromKey(LogicalKeyboardKey.keyP),
    DesktopAction.seekForward: KeyBinding.fromKey(LogicalKeyboardKey.arrowRight),
    DesktopAction.seekBackward: KeyBinding.fromKey(LogicalKeyboardKey.arrowLeft),
    DesktopAction.toggleShuffle: KeyBinding.fromKey(LogicalKeyboardKey.keyS),
    DesktopAction.cycleRepeat: KeyBinding.fromKey(LogicalKeyboardKey.keyR),
    DesktopAction.volumeUp: KeyBinding.fromKey(LogicalKeyboardKey.arrowUp),
    DesktopAction.volumeDown: KeyBinding.fromKey(LogicalKeyboardKey.arrowDown),
    DesktopAction.muteToggle: KeyBinding.fromKey(LogicalKeyboardKey.keyM),
    DesktopAction.toggleSoftMode: KeyBinding.fromKey(LogicalKeyboardKey.keyF),
    DesktopAction.toggleNowPlaying: KeyBinding.fromKey(LogicalKeyboardKey.keyO),
    DesktopAction.toggleLyrics: KeyBinding.fromKey(LogicalKeyboardKey.keyL),
    DesktopAction.navigateBack: KeyBinding.fromKey(LogicalKeyboardKey.escape),
  };

  final Map<DesktopAction, KeyBinding> _bindings = Map.of(defaultBindings);

  Map<DesktopAction, KeyBinding> get bindings => Map.unmodifiable(_bindings);

  KeyBinding bindingFor(DesktopAction action) =>
      _bindings[action] ?? defaultBindings[action]!;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      for (final action in DesktopAction.values) {
        final item = decoded[action.name];
        if (item is Map<String, dynamic>) {
          _bindings[action] = KeyBinding.fromJson(item);
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  /// Assigns [binding] to [action]. Returns the previous owner if a conflict was cleared.
  Future<DesktopAction?> setBinding(
    DesktopAction action,
    KeyBinding binding,
  ) async {
    DesktopAction? conflict;
    for (final entry in _bindings.entries) {
      if (entry.key != action && entry.value == binding) {
        conflict = entry.key;
        break;
      }
    }
    if (conflict != null) {
      // Swap keys cleanly so no action becomes unbound.
      _bindings[conflict] = _bindings[action] ?? defaultBindings[conflict]!;
    }
    _bindings[action] = binding;
    notifyListeners();
    await _save();
    return conflict;
  }

  Future<void> resetDefaults() async {
    _bindings
      ..clear()
      ..addAll(defaultBindings);
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = <String, dynamic>{
        for (final e in _bindings.entries) e.key.name: e.value.toJson(),
      };
      await prefs.setString(_prefKey, jsonEncode(map));
    } catch (_) {}
  }

  DesktopAction? matchEvent(KeyEvent event) {
    for (final action in DesktopAction.values) {
      final b = _bindings[action];
      if (b != null && b.matches(event)) {
        if (event is KeyRepeatEvent && !action.allowRepeat) return null;
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) return null;
        return action;
      }
    }
    return null;
  }
}
