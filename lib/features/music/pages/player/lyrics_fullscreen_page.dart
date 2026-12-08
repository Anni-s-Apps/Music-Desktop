import 'dart:async';

import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_background.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_top_bar.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_bottom_controls.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_sync_controls.dart';
import 'package:desktop_music_player/features/music/pages/player/fullscreen_synced_lyrics.dart';
import 'package:desktop_music_player/features/music/pages/player/lyrics_message.dart';
import 'package:desktop_music_player/features/music/services/player/lyrics_translation_service.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class LyricsFullscreenPage extends StatefulWidget {
  const LyricsFullscreenPage({super.key});

  @override
  State<LyricsFullscreenPage> createState() => _LyricsFullscreenPageState();
}

class _LyricsFullscreenPageState extends State<LyricsFullscreenPage> {
  bool _showControls = true;
  bool _isSyncMode = false;
  bool _showBackground = true;
  CanvasRainIntensity _rainIntensity = CanvasRainIntensity.drizzle;
  double _blurSigma = 20.0;
  double _backdropDim = 0.45;
  bool _translationEnabled = false;
  bool _isTranslating = false;
  String _translatedForId = '';
  List<String> _translatedLines = const [];
  Timer? _hideControlsTimer;
  Timer? _holdTimer;
  Duration _lyricOffset = Duration.zero;

  final ValueNotifier<Duration> _positionNotifier = ValueNotifier(
    Duration.zero,
  );

  @override
  void initState() {
    super.initState();
    _startHideControlsTimer();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _hideControlsTimer?.cancel();
    _positionNotifier.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _startHideControlsTimer() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 10), () {
      if (mounted && _showControls && !_isSyncMode && !_isTranslating) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _startHideControlsTimer();
    } else {
      _hideControlsTimer?.cancel();
    }
  }

  void _onInteraction() {
    if (!_showControls) setState(() => _showControls = true);
    _startHideControlsTimer();
  }

  void _startOffsetChange(int ms) {
    setState(() => _lyricOffset += Duration(milliseconds: ms));
    _holdTimer?.cancel();
    _holdTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      setState(() => _lyricOffset += Duration(milliseconds: ms));
    });
  }

  void _stopOffsetChange() {
    _holdTimer?.cancel();
    _holdTimer = null;
  }

  void _showAppearanceSheet() {
    showModalBottomSheet<void>(
      sheetAnimationStyle: kAnniSheetAnimationStyle,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              decoration: BoxDecoration(
                color: ctx.appColors.sheetBgColor,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: ctx.appColors.borderColorSubtle,
                  width: 1,
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: ctx.appColors.borderColorSubtle,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Text(
                      'Lyrics Appearance',
                      style: TextStyle(
                        color: ctx.appTextPrimaryColor,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Album Art Background',
                        style: TextStyle(
                          color: ctx.appTextPrimaryColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Show blurred album art behind lyrics',
                        style: TextStyle(
                          color: ctx.appTextSecondaryColor,
                          fontSize: 12,
                        ),
                      ),
                      value: _showBackground,
                      onChanged: (v) {
                        setState(() => _showBackground = v);
                        setSheetState(() {});
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Background Blur',
                          style: TextStyle(
                            color: ctx.appTextSecondaryColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${_blurSigma.round()}',
                          style: TextStyle(
                            color: ctx.appTextPrimaryColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _blurSigma,
                      min: 0,
                      max: 32,
                      divisions: 16,
                      onChanged: _showBackground
                          ? (v) {
                              setState(() => _blurSigma = v);
                              setSheetState(() {});
                            }
                          : null,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Backdrop Dim',
                          style: TextStyle(
                            color: ctx.appTextSecondaryColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${(_backdropDim * 100).round()}%',
                          style: TextStyle(
                            color: ctx.appTextPrimaryColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _backdropDim,
                      min: 0.15,
                      max: 0.85,
                      divisions: 14,
                      onChanged: (v) {
                        setState(() => _backdropDim = v);
                        setSheetState(() {});
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Rain Glass Shader',
                      style: TextStyle(
                        color: ctx.appTextSecondaryColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final mode in CanvasRainIntensity.values)
                          ChoiceChip(
                            label: Text(mode.label),
                            selected: _rainIntensity == mode,
                            onSelected: (_) {
                              setState(() => _rainIntensity = mode);
                              setSheetState(() {});
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _toggleTranslation({bool forceRefresh = false}) async {
    if (_isTranslating) return;
    if (_translationEnabled && !forceRefresh) {
      setState(() => _translationEnabled = false);
      return;
    }

    final lyricsProvider = context.read<MusicLyricsProvider>();
    final lyrics = lyricsProvider.lyrics;
    final parsed = lyrics.parsedLyrics?.lyrics;
    final rawLines = (parsed != null && parsed.isNotEmpty)
        ? parsed.map((e) => e.text).toList()
        : lyrics.lyricsPlain.split('\n');

    if (rawLines.isEmpty || rawLines.every((l) => l.trim().isEmpty)) {
      UnifiedNotification.show(
        context,
        message: 'No lyrics lines available to translate',
        icon: Icons.info_outline_rounded,
      );
      return;
    }

    if (!forceRefresh &&
        _translatedForId == lyrics.id &&
        _translatedLines.length == rawLines.length) {
      setState(() => _translationEnabled = true);
      return;
    }

    if (forceRefresh) {
      HapticFeedback.mediumImpact();
      UnifiedNotification.show(
        context,
        message: 'Refreshing translation...',
        icon: Icons.refresh_rounded,
      );
    }

    setState(() => _isTranslating = true);
    try {
      final res = await LyricsTranslationService.instance.translateLines(
        songId: lyrics.id,
        lines: rawLines,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      if (res.unsupportedPlatform) {
        UnifiedNotification.show(
          context,
          message: 'Offline ML Kit translation is supported on Android & iOS',
          icon: Icons.info_outline_rounded,
        );
        return;
      }
      if (res.modelMissing) {
        final ok = await showModalBottomSheet<bool>(
          sheetAnimationStyle: kAnniSheetAnimationStyle,
          context: context,
          backgroundColor: Colors.transparent,
          isDismissible: false,
          enableDrag: false,
          builder: (sheetCtx) {
            bool downloading = false;
            String stage = 'Hindi + English offline model (~30 MB)';
            double progress = 0.0;
            double mb = 0.0;

            return StatefulBuilder(
              builder: (ctx, setSheetState) {
                return Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  decoration: BoxDecoration(
                    color: ctx.appColors.sheetBgColor,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: ctx.appColors.borderColorSubtle,
                      width: 1,
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: ctx.appColors.borderColorSubtle,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            Icon(
                              Icons.translate_rounded,
                              color: ctx.appColors.primary,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                downloading
                                    ? 'Downloading Translation Model'
                                    : 'Download Translation Model?',
                                style: TextStyle(
                                  color: ctx.appTextPrimaryColor,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          downloading
                              ? stage
                              : 'To translate Hinglish/Hindi lyrics offline, AniPlix needs the Hindi + English ML Kit model (~30 MB).',
                          style: TextStyle(
                            color: ctx.appTextSecondaryColor,
                            fontSize: 13.5,
                            height: 1.4,
                          ),
                        ),
                        if (downloading) ...[
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: progress > 0 ? progress : null,
                              minHeight: 6,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${(progress * 100).round()}%',
                                style: TextStyle(
                                  color: ctx.appTextPrimaryColor,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${mb.toStringAsFixed(1)} / ${LyricsTranslationService.totalModelSizeMb.toStringAsFixed(0)} MB',
                                style: TextStyle(
                                  color: ctx.appTextSecondaryColor,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => Navigator.pop(sheetCtx),
                                  child: const Text('Later'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () async {
                                    setSheetState(() {
                                      downloading = true;
                                      stage = 'Starting download...';
                                      progress = 0.02;
                                      mb = 0.6;
                                    });
                                    final dlOk = await LyricsTranslationService
                                        .instance
                                        .downloadModels(
                                      onProgress: (s, p, m) {
                                        if (!sheetCtx.mounted) return;
                                        setSheetState(() {
                                          stage = s;
                                          progress = p;
                                          mb = m;
                                        });
                                      },
                                    );
                                    if (sheetCtx.mounted) {
                                      Navigator.pop(sheetCtx, dlOk);
                                    }
                                  },
                                  child: const Text('Download'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
        if (ok == true && mounted) {
          final retry = await LyricsTranslationService.instance.translateLines(
            songId: lyrics.id,
            lines: rawLines,
          );
          if (mounted && retry.hasTranslations) {
            setState(() {
              _translatedForId = lyrics.id;
              _translatedLines = retry.translatedLines;
              _translationEnabled = true;
            });
          }
        } else if (ok == false && mounted) {
          UnifiedNotification.show(
            context,
            message: 'Model download failed',
            icon: Icons.error_outline_rounded,
            accentColor: Colors.redAccent,
          );
        }
        return;
      }
      if (res.hasTranslations) {
        setState(() {
          _translatedForId = lyrics.id;
          _translatedLines = res.translatedLines;
          _translationEnabled = true;
        });
      } else {
        UnifiedNotification.show(
          context,
          message: 'Could not translate lyrics',
          icon: Icons.error_outline_rounded,
          accentColor: Colors.redAccent,
        );
      }
    } finally {
      if (mounted) setState(() => _isTranslating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final isDesktop = MediaQuery.of(context).size.width > 600;
    final darkTheme = Theme.of(context).copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.black,
    );

    return Theme(
      data: darkTheme,
      child: Builder(
        builder: (context) {
          return Scaffold(
            backgroundColor: Colors.black,
            resizeToAvoidBottomInset: false,
            body: GestureDetector(
              onTap: _toggleControls,
              behavior: HitTestBehavior.translucent,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: LyricsBackground(
                      player: player,
                      showArtwork: _showBackground,
                      rainIntensity: _rainIntensity,
                      backdropDim: _backdropDim,
                      blurSigma: _blurSigma,
                    ),
                  ),
            Positioned.fill(
              child: Consumer<MusicLyricsProvider>(
                builder: (context, lyricsProvider, _) {
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    child: _LyricsBody(
                      key: ValueKey(
                        '${lyricsProvider.status}_${lyricsProvider.lyrics.id}_$_translationEnabled',
                      ),
                      player: player,
                      provider: lyricsProvider,
                      lyricOffset: _lyricOffset,
                      positionNotifier: _positionNotifier,
                      onInteraction: _onInteraction,
                      isDesktop: isDesktop,
                      translatedLines: (_translationEnabled &&
                              _translatedForId == lyricsProvider.lyrics.id)
                          ? _translatedLines
                          : null,
                    ),
                  );
                },
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              top: _showControls ? 0 : -150,
              left: 0,
              right: 0,
              child: Listener(
                onPointerDown: (_) => _startHideControlsTimer(),
                child: GestureDetector(
                  onTap: () {},
                  child: LyricsTopBar(
                    player: player,
                    isDesktop: isDesktop,
                    onSettingsTap: _showAppearanceSheet,
                  ),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              bottom: _showControls ? 0 : -240,
              left: 0,
              right: 0,
              child: Listener(
                onPointerDown: (_) => _startHideControlsTimer(),
                child: GestureDetector(
                  onTap: () {},
                  child: LyricsBottomControls(
                  player: player,
                  isDesktop: isDesktop,
                  showBackground: _showBackground,
                  onToggleBackground: () {
                    setState(() => _showBackground = !_showBackground);
                  },
                  onTranslateTap: () => _toggleTranslation(),
                  onTranslateLongPress: () =>
                      _toggleTranslation(forceRefresh: true),
                  translationEnabled: _translationEnabled,
                  isTranslating: _isTranslating,
                  onSyncTap: () {
                    setState(() {
                      _isSyncMode = true;
                      _showControls = true;
                    });
                    _hideControlsTimer?.cancel();
                  },
                ),
              ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutBack,
              bottom: _isSyncMode
                  ? (_showControls ? (isDesktop ? 132 : 136) : 56)
                  : -110,
              left: 0,
              right: 0,
              child: GestureDetector(
                onTap: () {},
                child: LyricsSyncControls(
                  offset: _lyricOffset,
                  onDecreaseStart: () => _startOffsetChange(-50),
                  onIncreaseStart: () => _startOffsetChange(50),
                  onStop: _stopOffsetChange,
                  onReset: () =>
                      setState(() => _lyricOffset = Duration.zero),
                  onDone: () {
                    setState(() => _isSyncMode = false);
                    _startHideControlsTimer();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
        },
      ),
    );
  }
}

class _LyricsBody extends StatelessWidget {
  final PlayerProvider player;
  final MusicLyricsProvider provider;
  final Duration lyricOffset;
  final ValueNotifier<Duration> positionNotifier;
  final VoidCallback onInteraction;
  final bool isDesktop;
  final List<String>? translatedLines;

  const _LyricsBody({
    super.key,
    required this.player,
    required this.provider,
    required this.lyricOffset,
    required this.positionNotifier,
    required this.onInteraction,
    required this.isDesktop,
    this.translatedLines,
  });

  @override
  Widget build(BuildContext context) {
    switch (provider.status) {
      case LyricsStatus.initial:
      case LyricsStatus.loading:
        return LyricsMessage(
          icon: AppIcons.musicNote,
          title: tr.tLoadingLyrics,
          subtitle: tr.tFindingSyncedLyrics,
          loading: true,
        );
      case LyricsStatus.error:
        return LyricsMessage(
          icon: AppIcons.volumeMute,
          title: tr.tNoLyricsFound,
          subtitle: tr.tTryAnotherSongOr,
          action: TextButton.icon(
            onPressed: () {
              final media = provider.currentMediaItem;
              if (media != null) provider.getLyrics(media);
            },
            icon: AppIcon(AppIcons.refresh, color: context.appColors.icons.primary),
            label:
                Text(tr.tRetry, style: TextStyle(color: context.appTextPrimaryColor)),
          ),
        );
      case LyricsStatus.loaded:
        final lyrics = provider.lyrics;
        if (lyrics.parsedLyrics?.lyrics.isNotEmpty ?? false) {
          return FullscreenSyncedLyrics(
            player: player,
            lyrics: lyrics,
            positionNotifier: positionNotifier,
            lyricOffset: lyricOffset,
            onInteraction: onInteraction,
            isDesktop: isDesktop,
            translatedLines: translatedLines,
          );
        }
        if (lyrics.lyricsPlain.trim().isNotEmpty) {
          return PlainLyricsView(
            lyrics: lyrics,
            isDesktop: isDesktop,
            translatedLines: translatedLines,
          );
        }
        return LyricsMessage(
          icon: AppIcons.musicNote,
          title: tr.tNoLyricsAvailable,
          subtitle: tr.tThisTrackMayBe,
        );
    }
  }
}
