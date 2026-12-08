import 'dart:async';
import 'package:rxdart/rxdart.dart';
import 'package:desktop_music_player/features/music/services/system_volume_service.dart';

/// Unified volume: one scale from 0 to 200%.
///   0-100%   = the phone's media volume (hardware keys, same as always)
///   100-200% = software boost on top of a full phone volume (only when the
///              active player allows boost).
///
/// A boost-capable player (video player, Now Playing) registers itself as an
/// owner. While one is registered, hardware volume keys reach this service
/// instead of changing the system volume directly, so Up goes
/// system -> boost and Down goes boost -> system.
class VolumeBoostService {
  static final VolumeBoostService instance = VolumeBoostService._();
  VolumeBoostService._();

  static const double _step = 1.0 / 15.0;

  final List<_Owner> _owners = [];
  final BehaviorSubject<double> _gainSubject = BehaviorSubject<double>.seeded(1.0);
  StreamSubscription<String>? _keySub;

  _Owner? get _top => _owners.isEmpty ? null : _owners.last;

  /// True when a player is registered (keys are routed through this service).
  bool get hasOwner => _top != null;

  /// True when the top owner is a video player (it has its own volume bar, so
  /// the global overlay must stay hidden).
  bool get ownerHasOwnBar => _top?.ownBar ?? false;

  /// 1.0 = no boost, up to [maxLevel].
  double get gain => _top?.gain ?? 1.0;

  /// 1.0 when boost is not allowed, 2.0 when it is.
  double get maxLevel => _top?.maxLevel ?? 1.0;

  /// Unified level 0..maxLevel.
  double get level => gain > 1.0 ? gain : SystemVolumeService.instance.currentVolume;

  Stream<double> get levelStream => Rx.combineLatest2<double, double, double>(
        SystemVolumeService.instance.volumeStream,
        _gainSubject.stream,
        (sys, g) => g > 1.0 ? g : sys,
      );

  /// Registers [owner] as the active boost-capable player. [sink] receives the
  /// gain (1.0 = original loudness) whenever it changes.
  void register(
    Object owner, {
    required double maxLevel,
    required void Function(double gain) sink,
    bool ownBar = false,
    double initialGain = 1.0,
  }) {
    _owners.removeWhere((o) => identical(o.owner, owner));
    _owners.add(_Owner(owner, maxLevel, sink, ownBar)..gain = initialGain.clamp(1.0, maxLevel));
    _onOwnersChanged();
  }

  void unregister(Object owner) {
    _owners.removeWhere((o) => identical(o.owner, owner));
    _onOwnersChanged();
  }

  /// Boost switched on/off for an already registered owner.
  void setMaxLevel(Object owner, double maxLevel) {
    final o = _owners.where((o) => identical(o.owner, owner)).firstOrNull;
    if (o == null) return;
    o.maxLevel = maxLevel;
    if (o.gain > maxLevel) {
      o.gain = maxLevel;
      o.sink(o.gain);
    }
    _gainSubject.add(gain);
  }

  void _onOwnersChanged() {
    _gainSubject.add(gain);
    final on = _owners.isNotEmpty;
    SystemVolumeService.instance.setForwardVolumeKeys(on);
    if (on) {
      _keySub ??= SystemVolumeService.instance.keyForwardStream.listen((k) {
        if (k == 'up') {
          stepUp();
        } else if (k == 'down') {
          stepDown();
        }
      });
    } else {
      _keySub?.cancel();
      _keySub = null;
    }
  }

  void _applyGain(_Owner o, double g) {
    final next = g.clamp(1.0, o.maxLevel);
    if ((next - o.gain).abs() < 0.0001) return;
    o.gain = next;
    o.sink(next);
    _gainSubject.add(next);
  }

  /// One volume-up key press.
  void stepUp() {
    final o = _top;
    final sys = SystemVolumeService.instance;
    if (o == null) {
      sys.stepVolumeUp();
      return;
    }
    if (o.gain > 1.0 || (sys.currentVolume >= 0.999 && o.maxLevel > 1.0)) {
      _applyGain(o, o.gain + _step);
      sys.triggerOverlay();
    } else {
      sys.stepVolumeUp();
    }
  }

  /// One volume-down key press.
  void stepDown() {
    final o = _top;
    final sys = SystemVolumeService.instance;
    if (o == null) {
      sys.stepVolumeDown();
      return;
    }
    if (o.gain > 1.0) {
      _applyGain(o, o.gain - _step);
      sys.triggerOverlay();
    } else {
      sys.stepVolumeDown();
    }
  }

  /// Sets the unified level directly (slider drag / swipe), 0..maxLevel.
  void setLevel(double value) {
    final o = _top;
    final sys = SystemVolumeService.instance;
    final v = value.clamp(0.0, o?.maxLevel ?? 1.0);
    if (o == null) {
      sys.setSystemVolume(v);
      return;
    }
    if (v > 1.0) {
      if (sys.currentVolume < 0.999) sys.setSystemVolume(1.0);
      _applyGain(o, v);
    } else {
      if (o.gain > 1.0) _applyGain(o, 1.0);
      sys.setSystemVolume(v);
    }
  }
}

class _Owner {
  final Object owner;
  double maxLevel;
  final void Function(double gain) sink;
  final bool ownBar;
  double gain = 1.0;
  _Owner(this.owner, this.maxLevel, this.sink, this.ownBar);
}
