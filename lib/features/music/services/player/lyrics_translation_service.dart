class LyricsTranslationResult {
  final List<String> translatedLines;
  final bool modelMissing;
  final bool unsupportedPlatform;
  final String? error;

  const LyricsTranslationResult({
    this.translatedLines = const [],
    this.modelMissing = false,
    this.unsupportedPlatform = false,
    this.error,
  });

  bool get hasTranslations => translatedLines.isNotEmpty;
}

/// On-device MLKit translation is unsupported on Windows desktop.
class LyricsTranslationService {
  LyricsTranslationService._();
  static final LyricsTranslationService instance = LyricsTranslationService._();
  static const double totalModelSizeMb = 0.0;

  bool get isPlatformSupported => false;
  Future<bool> isModelDownloaded() async => false;

  Future<bool> downloadModels({
    void Function(String stage, double progress, double downloadedMb)? onProgress,
  }) async =>
      false;

  Future<void> deleteModels() async {}

  Future<LyricsTranslationResult> translateLines({
    required String songId,
    required List<String> lines,
    bool forceRefresh = false,
  }) async {
    return const LyricsTranslationResult(unsupportedPlatform: true);
  }
}
