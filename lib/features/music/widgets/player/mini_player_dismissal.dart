/// Remembers which queue item the user swiped out of the mini player and in
/// which "play session" (see `AniplixMusicPlayer.playEpoch`).
///
/// The old code kept a set of dismissed media ids forever, so playing the SAME
/// song again after dismissing the mini player never showed it again, and it
/// also had no link to new play requests. Here a dismissal only holds until the
/// next play request bumps the epoch.
class MiniPlayerDismissal {
  String? _id;
  int? _epoch;

  void dismiss(String mediaId, int epoch) {
    _id = mediaId;
    _epoch = epoch;
  }

  bool isHidden(String mediaId, int epoch) => _id == mediaId && _epoch == epoch;

  void reset() {
    _id = null;
    _epoch = null;
  }
}
