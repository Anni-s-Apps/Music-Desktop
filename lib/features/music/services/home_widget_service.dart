/// Android home-screen widget is a no-op on Windows desktop.
class AniPlixHomeWidgetService {
  static Function()? onPlayPauseTap;
  static Function()? onNextTap;
  static Function()? onPrevTap;

  static Future<void> init() async {}

  static Future<void> updateWidget({
    required String title,
    required String artist,
    required bool isPlaying,
    String? artworkUri,
    int positionSeconds = 0,
    int durationSeconds = 0,
    String? upcomingQueueJson,
  }) async {}
}
