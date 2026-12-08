import 'dart:async';
import 'dart:developer' as dev;

import 'recovery_budget.dart';

/// Engine states as the supervisor sees them (mirrors just_audio's
/// ProcessingState without importing the plugin, so the logic is unit-testable).
enum EngineState { idle, loading, buffering, ready, completed }

/// The few things the supervisor needs from the real audio engine.
abstract class PlayerEngine {
  bool get playing;
  EngineState get state;
  Duration get position;

  /// Must reset the platform side (just_audio: stop() drops the native player
  /// so the next setAudioSource builds a fresh one).
  Future<void> stop();
}

typedef ReloadCurrent = Future<void> Function({Duration? startAt, required bool autoPlay});

/// Self-healing for the playback chain.
///
/// Field symptom (Ankesh's phone): after the app sat in the background the song
/// was paused, tapping play did nothing, and even a NEW song did nothing until
/// the app was killed. That is the signature of an engine whose native side is
/// gone / hung while the Dart side still believes it is alive: every call
/// either throws or never returns, so no state ever recovers.
///
/// The supervisor adds the missing pieces:
///  * a watchdog after every play request: if the engine claims to be playing but
///    is idle or has not advanced for [stallAfter], it is reset and reloaded;
///  * [guard] gives every awaited engine call a timeout so one hung call cannot
///    freeze the whole play path;
///  * [recover] = invalidate the (possibly expired) stream URL, hard-reset the
///    engine, reload the current item at the same position. Bounded by a
///    [RecoveryBudget] so a truly broken stream cannot loop forever.
class PlaybackSupervisor {
  final PlayerEngine engine;
  final ReloadCurrent reload;
  final Future<void> Function()? invalidateStream;
  final bool Function() isLoading;
  final Duration stallAfter;
  final Duration stopTimeout;
  final RecoveryBudget budget;

  Timer? _timer;
  bool _recovering = false;
  int watchdogTrips = 0;
  int recoveries = 0;

  PlaybackSupervisor({
    required this.engine,
    required this.reload,
    required this.isLoading,
    this.invalidateStream,
    this.stallAfter = const Duration(seconds: 8),
    this.stopTimeout = const Duration(seconds: 3),
    RecoveryBudget? budget,
  }) : budget = budget ?? RecoveryBudget();

  bool get recovering => _recovering;

  /// True when the engine is supposed to be producing sound but is not.
  static bool isStalled({
    required bool playing,
    required EngineState state,
    required Duration before,
    required Duration now,
  }) {
    if (!playing) return false; // paused by the user / interruption: not a stall
    if (state == EngineState.completed) return false; // track end handles itself
    if (state == EngineState.idle) return true; // "playing" with nothing loaded
    return now <= before; // loading / buffering / ready but the clock is frozen
  }

  /// Arm the watchdog (call right when playback is requested).
  void watchPlayback() {
    _timer?.cancel();
    final before = engine.position;
    _timer = Timer(stallAfter, () async {
      if (_recovering) return;
      if (isLoading()) {
        // A load is in flight (it has its own timeout); look again afterwards.
        watchPlayback();
        return;
      }
      if (isStalled(
        playing: engine.playing,
        state: engine.state,
        before: before,
        now: engine.position,
      )) {
        watchdogTrips++;
        dev.log('Watchdog: playback stalled -> recovering', name: 'PlaybackSupervisor');
        await recover(reason: 'stalled');
      }
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  /// Runs [f] with a timeout; a hang or error returns null instead of blocking.
  Future<T?> guard<T>(String label, Future<T> Function() f, Duration timeout) async {
    try {
      return await f().timeout(timeout);
    } on TimeoutException {
      dev.log('$label timed out after ${timeout.inSeconds}s', name: 'PlaybackSupervisor');
    } catch (e) {
      dev.log('$label failed: $e', name: 'PlaybackSupervisor');
    }
    return null;
  }

  /// Like [guard] for void calls: true when it completed in time without error.
  Future<bool> guardOk(String label, Future<void> Function() f, Duration timeout) async {
    final r = await guard<bool>(label, () async {
      await f();
      return true;
    }, timeout);
    return r == true;
  }

  /// Drops the native player. Never throws, never hangs longer than [stopTimeout].
  Future<void> hardReset() async {
    await guardOk('engine.stop', engine.stop, stopTimeout);
  }

  /// invalidate stream -> hard reset -> reload at the same position.
  Future<bool> recover({required String reason, Duration? resumeAt, bool? wasPlaying}) async {
    if (_recovering) return false;
    if (!budget.tryConsume(DateTime.now())) {
      dev.log('Recovery budget exhausted ($reason)', name: 'PlaybackSupervisor');
      return false;
    }
    _recovering = true;
    try {
      final playing = wasPlaying ?? engine.playing;
      final pos = resumeAt ?? (engine.position > Duration.zero ? engine.position : null);
      dev.log('Recovering ($reason) at $pos, autoPlay=$playing', name: 'PlaybackSupervisor');
      await guardOk('invalidateStream', () async => invalidateStream?.call(), const Duration(seconds: 3));
      await hardReset();
      await reload(startAt: pos, autoPlay: playing);
      recoveries++;
      return true;
    } catch (e) {
      dev.log('Recovery failed: $e', name: 'PlaybackSupervisor');
      return false;
    } finally {
      _recovering = false;
    }
  }
}
