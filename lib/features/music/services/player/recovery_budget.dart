/// Bounded retry budget for self-healing playback: at most [maxAttempts]
/// recoveries inside a rolling [window]; the counter resets once the player has
/// been healthy for a full window. Pure logic so it can be unit tested.
class RecoveryBudget {
  final int maxAttempts;
  final Duration window;
  int _attempts = 0;
  DateTime? _last;

  RecoveryBudget({this.maxAttempts = 3, this.window = const Duration(minutes: 2)});

  int get attempts => _attempts;

  /// Returns true (and counts the attempt) when another recovery is allowed.
  bool tryConsume(DateTime now) {
    final last = _last;
    if (last != null && now.difference(last) > window) _attempts = 0;
    if (_attempts >= maxAttempts) return false;
    _attempts++;
    _last = now;
    return true;
  }
}
