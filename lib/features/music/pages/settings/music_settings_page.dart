import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:desktop_music_player/features/desktop/desktop_window_controller.dart';
import 'package:desktop_music_player/features/desktop/pages/desktop_controls_settings_page.dart';
import 'package:desktop_music_player/features/desktop/services/desktop_subwindow_hub.dart';
import 'package:desktop_music_player/features/desktop/services/desktop_update_service.dart';
import 'package:desktop_music_player/features/desktop/services/discord_rpc_service.dart';
import 'package:desktop_music_player/features/desktop/widgets/desktop_update_dialog.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:desktop_music_player/features/music/services/music_pip_service.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_theme_utils.dart';
import '../../models/music_str_consts.dart';
import '../../providers/downloader_provider.dart';
import '../../providers/player_provider.dart';
import '../../services/music_db_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:desktop_music_player/features/music/services/player/player_initializer.dart';
import 'package:desktop_music_player/features/music/services/music_backup_service.dart';
import 'package:desktop_music_player/features/music/providers/db_provider.dart';
import 'package:desktop_music_player/features/music/widgets/library/artist_picks_section.dart';
import 'package:desktop_music_player/features/music/services/music_haptics_service.dart';
import 'package:desktop_music_player/features/music/models/eight_d_effect.dart';
import 'package:desktop_music_player/features/music/services/eight_d_audio_service.dart';
import 'package:desktop_music_player/features/music/widgets/player/eight_d_settings_section.dart';
import 'package:desktop_music_player/features/music/services/player/lyrics_translation_service.dart';
import 'package:desktop_music_player/features/music/services/player/youtube_stream_cache.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class MusicSettingsPage extends StatefulWidget {
  final String? highlightTarget;

  const MusicSettingsPage({super.key, this.highlightTarget});

  @override
  State<MusicSettingsPage> createState() => _MusicSettingsPageState();
}

class _MusicSettingsPageState extends State<MusicSettingsPage> {
  bool _isLoading = true;

  // Persisted settings
  bool _lyricAutoCache = true;
  bool _autoPlaySimilar = true;
  bool _autoDownloadPlaying = false;
  bool _showArtistSpotlight = true;
  String _downloadQuality = 'High';
  String _streamQuality = 'High';
  double _smoothPauseDuration = 0.5; // in seconds
  String? _downloadPath; // null = default app storage
  bool _isPickingFolder = false;

  // Audio & Lifecycle features (SuvMusic Parity)
  bool _pauseMusicOnMediaMuted = true;
  double _softModePercent = 0.3;
  bool _autoResumeAfterCall = true;
  bool _bluetoothAutoPlay = false;
  bool _pauseOnUnplug = true;
  bool _preloadNextTrack = true;
  String _defaultVideoQuality = 'Auto'; // 'Auto', '1080p', '720p', '480p', '360p'

  bool _normalizeVolume = false;
  bool _skipSilence = false;
  double _crossfadeDuration = 0; // 0-12 seconds

  // 8D Audio
  bool _eightDEnabled = false;
  EightDDirection _eightDDirection = EightDDirection.leftToRight;
  double _eightDPeriodSeconds = EightDEffect.defaultPeriodSeconds;

  // Offline Lyrics Translation Model
  bool _translationModelDownloaded = false;
  bool _translationModelBusy = false;

  // YouTube Stream Disk Cache
  int _ytCacheBytes = 0;

  static const _qualityLabels = ['Low', 'Medium', 'High', 'Very High'];
  static const _qualityKeys = ['low', 'medium', 'high', 'very_high'];
  static const _videoQualityLabels = ['Auto', '1080p', '720p', '480p', '360p'];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final lyricCache =
        await MusicDBService.getSettingBool(MusicStrConsts.autoSaveLyrics, defaultValue: true);
    final autoPlay =
        await MusicDBService.getSettingBool(MusicStrConsts.autoPlay, defaultValue: true);
    final autoDownload =
        await MusicDBService.getSettingBool(MusicStrConsts.autoDownloadPlaying, defaultValue: false);
    final showSpotlight =
        await MusicDBService.getSettingBool('showArtistSpotlight', defaultValue: true);
    final downQuality = await MusicDBService.getSettingStr(MusicStrConsts.downQuality,
        defaultValue: 'high');
    final strmQuality = await MusicDBService.getSettingStr(MusicStrConsts.strmQuality,
        defaultValue: 'high');
    final smoothMs = await MusicDBService.getSettingStr(MusicStrConsts.smoothPauseDuration,
        defaultValue: '500');
    // Only music-specific download path — stored in MusicDBService, not shared with video
    final musicDownloadPath = await MusicDBService.getSettingStr('downloadPath');
    final normalizeVol = await MusicDBService.getSettingBool(MusicStrConsts.normalizeVolume, defaultValue: false);
    final skipSil = await MusicDBService.getSettingBool(MusicStrConsts.skipSilence, defaultValue: false);
    final crossfadeMs = await MusicDBService.getSettingStr(MusicStrConsts.crossfadeDuration, defaultValue: '0');

    // Load SuvMusic features
    final pauseOnMute = await MusicDBService.getSettingBool(
        MusicStrConsts.pauseMusicOnMediaMuted, defaultValue: true);
    final callResume = await MusicDBService.getSettingBool(
        MusicStrConsts.autoResumeAfterCall, defaultValue: true);
    final btAuto = await MusicDBService.getSettingBool(
        MusicStrConsts.bluetoothAutoPlay, defaultValue: false);
    final unplug = await MusicDBService.getSettingBool(
        MusicStrConsts.pauseOnHeadphoneUnplug, defaultValue: true);
    final preloadNext = await MusicDBService.getSettingBool(
        MusicStrConsts.preloadNextTrack, defaultValue: true);
    final defVidQuality = await MusicDBService.getSettingStr(
        MusicStrConsts.defaultVideoQuality, defaultValue: 'Auto');
    final softPct = await MusicDBService.getSettingStr(
        MusicStrConsts.softModePercent, defaultValue: '0.3');

    await EightDAudioService.instance.init();
    final eightDEffect = EightDAudioService.instance.effect;

    if (!mounted) return;
    setState(() {
      _lyricAutoCache = lyricCache ?? true;
      _autoPlaySimilar = autoPlay ?? true;
      _autoDownloadPlaying = autoDownload ?? false;
      _showArtistSpotlight = showSpotlight ?? true;

      _eightDEnabled = eightDEffect.enabled;
      _eightDDirection = eightDEffect.direction;
      _eightDPeriodSeconds = eightDEffect.periodSeconds;

      final idx = _qualityKeys.indexOf(downQuality?.toLowerCase() ?? 'high');
      _downloadQuality = idx >= 0 ? _qualityLabels[idx] : 'High';

      final strmIdx = _qualityKeys.indexOf(strmQuality?.toLowerCase() ?? 'high');
      _streamQuality = strmIdx >= 0 ? _qualityLabels[strmIdx] : 'High';

      final ms = int.tryParse(smoothMs ?? '500') ?? 500;
      _smoothPauseDuration = (ms / 1000.0).clamp(0.0, 1.5);

      _downloadPath = (musicDownloadPath != null && musicDownloadPath.isNotEmpty)
          ? musicDownloadPath
          : null;
      _normalizeVolume = normalizeVol ?? false;
      _skipSilence = skipSil ?? false;
      _crossfadeDuration = (double.tryParse(crossfadeMs ?? '0') ?? 0.0).clamp(0.0, 12.0);

      _pauseMusicOnMediaMuted = pauseOnMute ?? true;
      _softModePercent = (double.tryParse(softPct ?? '') ?? 0.3).clamp(0.05, 1.0);
      _autoResumeAfterCall = callResume ?? true;
      _bluetoothAutoPlay = btAuto ?? false;
      _pauseOnUnplug = unplug ?? true;
      _preloadNextTrack = preloadNext ?? true;
      _defaultVideoQuality = defVidQuality ?? 'Auto';

      _isLoading = false;
    });
    _refreshTranslationModelStatus();
  }

  Future<void> _refreshTranslationModelStatus() async {
    final ready = await LyricsTranslationService.instance.isModelDownloaded();
    final cacheBytes = await YouTubeStreamCache.instance.getCacheSizeBytes();
    if (mounted) {
      setState(() {
        _translationModelDownloaded = ready;
        _ytCacheBytes = cacheBytes;
      });
    }
  }

  Future<void> _clearYtCache() async {
    await YouTubeStreamCache.instance.clearCache();
    if (mounted) {
      setState(() => _ytCacheBytes = 0);
      UnifiedNotification.show(
        context,
        message: 'YouTube audio cache cleared',
        icon: Icons.check_circle_rounded,
      );
    }
  }

  Future<void> _pickFolder() async {
    setState(() => _isPickingFolder = true);
    try {
      final path = await FilePicker.platform.getDirectoryPath(
        dialogTitle: tr.tChooseMusicDownloadFolder,
      );
      if (path == null) return; // user cancelled

      // Verify the folder is writable before saving
      try {
        final testFile = await (File('$path/.aniplix_music_test')).create();
        await testFile.delete();
      } catch (_) {
        if (!mounted) return;
        UnifiedNotification.show(
          context,
          message: tr.tCouldNotWriteTo,
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 4),
        );
        return;
      }

      // Save ONLY to music-specific MusicDBService — does NOT affect anime/video downloads
      await MusicDBService.putSettingStr('downloadPath', path);
      // Clear the cached directory so next download uses the new path immediately
      if (!mounted) return;
      context.read<DownloaderProvider>().refreshDownloadDirectory();
      setState(() => _downloadPath = path);
      UnifiedNotification.show(
        context,
        message: tr.tMusicDownloadFolderUpdated,
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 4),
      );
    } finally {
      if (mounted) setState(() => _isPickingFolder = false);
    }
  }

  Future<void> _resetToDefaultFolder() async {
    // Clear ONLY the music-specific key — anime/video downloads are unaffected
    await MusicDBService.putSettingStr('downloadPath', '');
    if (!mounted) return;
    context.read<DownloaderProvider>().refreshDownloadDirectory();
    setState(() => _downloadPath = null);
  }

  Future<void> _saveLyricsCache(bool value) async {
    setState(() => _lyricAutoCache = value);
    await MusicDBService.putSettingBool(MusicStrConsts.autoSaveLyrics, value);
  }

  Future<void> _saveAutoPlay(bool value) async {
    setState(() => _autoPlaySimilar = value);
    await MusicDBService.putSettingBool(MusicStrConsts.autoPlay, value);
  }

  Future<void> _saveAutoDownload(bool value) async {
    setState(() => _autoDownloadPlaying = value);
    await MusicDBService.putSettingBool(MusicStrConsts.autoDownloadPlaying, value);
  }

  Future<void> _saveShowArtistSpotlight(bool value) async {
    setState(() => _showArtistSpotlight = value);
    await MusicDBService.putSettingBool('showArtistSpotlight', value);
    ArtistPicksSection.showSpotlightNotifier.value = value;
  }

  Future<void> _saveDownloadQuality(String label) async {
    setState(() => _downloadQuality = label);
    final idx = _qualityLabels.indexOf(label);
    final key = idx >= 0 ? _qualityKeys[idx] : 'high';
    await MusicDBService.putSettingStr(MusicStrConsts.downQuality, key);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _saveStreamQuality(String label) async {
    setState(() => _streamQuality = label);
    final idx = _qualityLabels.indexOf(label);
    final key = idx >= 0 ? _qualityKeys[idx] : 'high';
    await MusicDBService.putSettingStr(MusicStrConsts.strmQuality, key);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _saveSmoothPauseDuration(double seconds) async {
    setState(() => _smoothPauseDuration = seconds);
    final ms = (seconds * 1000).round();
    await MusicDBService.putSettingStr(
        MusicStrConsts.smoothPauseDuration, ms.toString());
    // Also update the live player immediately — no restart needed
    if (mounted) {
      final player = context.read<PlayerProvider>();
      if (player.hasPlayer) {
        player.aniplixPlayer.smoothPauseDuration = ms;
      }
    }
  }

  Future<void> _saveNormalizeVolume(bool value) async {
    setState(() => _normalizeVolume = value);
    await MusicDBService.putSettingBool(MusicStrConsts.normalizeVolume, value);
    if (mounted) {
      final player = context.read<PlayerProvider>();
      if (player.hasPlayer) player.aniplixPlayer.normalizeVolume = value;
    }
  }

  Future<void> _saveSkipSilence(bool value) async {
    setState(() => _skipSilence = value);
    await MusicDBService.putSettingBool(MusicStrConsts.skipSilence, value);
    if (mounted) {
      final player = context.read<PlayerProvider>();
      if (player.hasPlayer) player.aniplixPlayer.skipSilence = value;
    }
  }

  Future<void> _saveCrossfadeDuration(double seconds) async {
    setState(() => _crossfadeDuration = seconds);
    await MusicDBService.putSettingStr(
        MusicStrConsts.crossfadeDuration, seconds.toStringAsFixed(0));
    if (mounted) {
      final player = context.read<PlayerProvider>();
      if (player.hasPlayer) {
        player.aniplixPlayer.crossfadeDuration = seconds.round();
      }
    }
  }

  Future<void> _saveEightDEnabled(bool value) async {
    setState(() => _eightDEnabled = value);
    await EightDAudioService.instance.setEnabled(value);
  }

  Future<void> _saveEightDDirection(EightDDirection direction) async {
    setState(() => _eightDDirection = direction);
    await EightDAudioService.instance.setDirection(direction);
  }

  Future<void> _saveEightDPeriodSeconds(double seconds) async {
    final normalized = EightDEffect.normalizePeriod(seconds);
    setState(() => _eightDPeriodSeconds = normalized);
    await EightDAudioService.instance.setPeriodSeconds(normalized);
  }

  Future<void> _saveSoftModePercent(double value) async {
    final v = value.clamp(0.05, 1.0);
    setState(() => _softModePercent = v);
    final player = PlayerInitializer.aniplixMusicPlayer;
    if (player != null) {
      await player.setSoftPercent(v);
    } else {
      await MusicDBService.putSettingStr(
        MusicStrConsts.softModePercent,
        v.toString(),
      );
    }
  }

  void _showSoftModeSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final c = ctx.appColors;
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            decoration: BoxDecoration(
              color: c.sheetBgColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr.tSoftModeVolume,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr.tHowLoudTheMusic,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.textPrimaryColor.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final pct in [10, 20, 30, 40, 50, 60, 70, 80, 90])
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () {
                            _saveSoftModePercent(pct / 100.0);
                            setSheet(() {});
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: (_softModePercent * 100).round() == pct
                                  ? c.primaryAccent.withValues(alpha: 0.16)
                                  : c.cardBgColor,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: (_softModePercent * 100).round() == pct
                                    ? c.primaryAccent
                                    : c.borderColorSubtle,
                              ),
                            ),
                            child: Text(
                              '$pct%',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: (_softModePercent * 100).round() == pct
                                    ? c.primaryAccent
                                    : c.textPrimaryColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _savePauseMusicOnMediaMuted(bool value) async {
    setState(() => _pauseMusicOnMediaMuted = value);
    await MusicDBService.putSettingBool(MusicStrConsts.pauseMusicOnMediaMuted, value);
  }

  Future<void> _saveAutoResumeAfterCall(bool value) async {
    setState(() => _autoResumeAfterCall = value);
    await MusicDBService.putSettingBool(MusicStrConsts.autoResumeAfterCall, value);
  }

  Future<void> _savePauseOnUnplug(bool value) async {
    setState(() => _pauseOnUnplug = value);
    await MusicDBService.putSettingBool(MusicStrConsts.pauseOnHeadphoneUnplug, value);
  }

  Future<void> _saveBluetoothAutoPlay(bool value) async {
    setState(() => _bluetoothAutoPlay = value);
    await MusicDBService.putSettingBool(MusicStrConsts.bluetoothAutoPlay, value);
  }

  Future<void> _savePreloadNextTrack(bool value) async {
    setState(() => _preloadNextTrack = value);
    await MusicDBService.putSettingBool(MusicStrConsts.preloadNextTrack, value);
  }

  Future<void> _saveDefaultVideoQuality(String quality) async {
    setState(() => _defaultVideoQuality = quality);
    await MusicDBService.putSettingStr(MusicStrConsts.defaultVideoQuality, quality);
    if (mounted) Navigator.pop(context);
  }



  Future<void> _exportBackup() async {
    final path = await MusicBackupService.exportPlaylistsToJson();
    if (!mounted) return;
    if (path != null) {
      UnifiedNotification.show(
        context,
        message: tr.tBackupExportedSuccessfullyT(path.split("/").last),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 4),
      );
    }
  }

  Future<void> _importBackup() async {
    final result = await MusicBackupService.importLibraryFile();
    if (!mounted) return;
    if (result['success'] == true) {
      final type = result['type'];
      final count = result['count'];
      UnifiedNotification.show(
        context,
        message: tr.tSuccessfullyImportedPlaylis('$count', '$type'),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 4),
      );
      // Refresh DB provider
      context.read<DBProvider>().refresh();
    } else if (result['error'] != 'No file selected') {
      UnifiedNotification.show(
        context,
        message: tr.tImportFaileda150('${result['error']}'),
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 4),
      );
    }
  }

  Future<void> _exportPlaylistM3uPrompt() async {
    final userPlaylists = await MusicDBService.getUserPlaylists();
    final names = userPlaylists.map((p) => p.playlistName).toList();
    if (!mounted) return;

    if (names.isEmpty) {
      UnifiedNotification.show(
        context,
        message: tr.tNoPlaylistsFoundTo,
        backgroundColor: Colors.orange.shade800,
        duration: const Duration(seconds: 4),
      );
      return;
    }
    final selected = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr.tExportPlaylistM3u),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: names.length,
            itemBuilder: (context, index) {
              final name = names[index];
              return ListTile(
                title: Text(name),
                leading: AppIcon(AppIcons.playlist),
                onTap: () => Navigator.pop(ctx, name),
              );
            },
          ),
        ),
      ),
    );

    if (selected != null && mounted) {
      final path = await MusicBackupService.exportPlaylistToM3u(selected);
      if (!mounted) return;
      if (path != null) {
        UnifiedNotification.show(
          context,
          message: tr.tPlaylistExportedToM3u,
          backgroundColor: Colors.green.shade700,
          duration: const Duration(seconds: 4),
        );
      }
    }
  }

  List<_MusicSettingsGroup> _groups() => [
    _MusicSettingsGroup(
      id: 'appearance',
      title: 'Appearance',
      icon: AppIcons.palette,
      summary: 'Navigation style (Sidebar / NavBar) & Light / Dark theme',
      items: [
        (context) => ListenableBuilder(
              listenable: DesktopWindowController.instance,
              builder: (context, _) {
                final ctrl = DesktopWindowController.instance;
                final useSidebar = ctrl.mode == DesktopNavMode.sidebar;
                final sz = ctrl.currentWindowSize;
                return _buildSwitchTile(
                  context,
                  icon: AppIcons.palette,
                  title: 'Sidebar Navigation',
                  subtitle: useSidebar
                      ? 'Sidebar + mobile pane (${sz.width.toInt()}×${sz.height.toInt()})'
                      : 'Bottom NavBar (${sz.width.toInt()}×${sz.height.toInt()})',
                  value: useSidebar,
                  onChanged: (v) => ctrl.setMode(
                    v ? DesktopNavMode.sidebar : DesktopNavMode.navbar,
                  ),
                );
              },
            ),
        (context) => ListenableBuilder(
              listenable: DesktopWindowController.instance,
              builder: (context, _) {
                final ctrl = DesktopWindowController.instance;
                final isLight = ctrl.themeMode == ThemeMode.light;
                return _buildSwitchTile(
                  context,
                  icon: AppIcons.settings,
                  title: 'Light Mode',
                  subtitle: isLight ? 'Light theme active' : 'Dark OLED theme active',
                  value: isLight,
                  onChanged: (v) =>
                      ctrl.setThemeMode(v ? ThemeMode.light : ThemeMode.dark),
                );
              },
            ),
      ],
    ),
    _MusicSettingsGroup(
      id: 'controls',
      title: 'Desktop & Controls',
      icon: AppIcons.tune,
      summary: 'Customize keybindings, Discord RPC & Dynamic Island',
      items: [
        (context) => _buildTapTile(
              context,
              icon: AppIcons.tune,
              title: 'Customize Keybindings',
              subtitle: 'Rebind playback, volume, lyrics & navigation keys',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const DesktopControlsSettingsPage(),
                ),
              ),
            ),
        (context) => ListenableBuilder(
              listenable: DiscordRpcService.instance,
              builder: (context, _) {
                final rpc = DiscordRpcService.instance;
                return _buildSwitchTile(
                  context,
                  icon: AppIcons.headphones,
                  title: 'Discord Rich Presence',
                  subtitle: rpc.isConnected
                      ? (rpc.connectedUsername != null
                          ? 'Connected as ${rpc.connectedUsername}'
                          : 'Connected to Discord Desktop')
                      : (rpc.enabled
                          ? 'Discord Desktop not detected (open Discord)'
                          : 'Show listening status on Discord'),
                  value: rpc.enabled,
                  onChanged: rpc.setEnabled,
                );
              },
            ),
        (context) => ListenableBuilder(
              listenable: DesktopSubWindowHub.instance,
              builder: (context, _) {
                final hub = DesktopSubWindowHub.instance;
                return _buildSwitchTile(
                  context,
                  icon: AppIcons.pip,
                  title: 'Desktop Dynamic Island',
                  subtitle: hub.isIslandRunning
                      ? 'Floating pill active on desktop'
                      : 'Show animated floating player pill on desktop',
                  value: hub.isIslandRunning,
                  onChanged: (v) => hub.toggleDynamicIsland(v),
                );
              },
            ),
      ],
    ),
    _MusicSettingsGroup(
      id: 'playback',
      title: tr.tPlayback,
      icon: AppIcons.playlist,
      summary: tr.tAutoplayFadeCrossfadePreloa,
      items: [
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.autoplay_similar',
                activeTargetKey: widget.highlightTarget,
                child: _buildSwitchTile(
                  context,
                  icon: AppIcons.queue,
                  title: tr.tAutoPlaySimilar,
                  subtitle: tr.tKeepPlayingWhenThe,
                  value: _autoPlaySimilar,
                  onChanged: _saveAutoPlay,
                ),
              ),
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.preload_next',
                activeTargetKey: widget.highlightTarget,
                child: _buildSwitchTile(
                  context,
                  icon: AppIcons.skipNext,
                  title: tr.tPreloadNextSong,
                  subtitle: tr.tPreCacheAudioStream,
                  value: _preloadNextTrack,
                  onChanged: _savePreloadNextTrack,
                ),
              ),
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.skip_silence',
                activeTargetKey: widget.highlightTarget,
                child: _buildSwitchTile(
                  context,
                  icon: AppIcons.musicNote,
                  title: tr.tSkipSilence,
                  subtitle: tr.tSkipSilenceAtTrack,
                  value: _skipSilence,
                  onChanged: _saveSkipSilence,
                ),
              ),
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.crossfade',
                activeTargetKey: widget.highlightTarget,
                child: _buildSliderTile(
                  context,
                  icon: AppIcons.sync,
                  title: tr.tCrossfade,
                  subtitle: _crossfadeDuration == 0
                      ? tr.tOff
                      : tr.tSFadeBetweenSongs('${_crossfadeDuration.round()}'),
                  value: _crossfadeDuration,
                  min: 0.0,
                  max: 12.0,
                  divisions: 12,
                  onChanged: _saveCrossfadeDuration,
                ),
              ),
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.smooth_pause',
                activeTargetKey: widget.highlightTarget,
                child: _buildSliderTile(
                  context,
                  icon: AppIcons.speed,
                  title: tr.tSmoothPause,
                  subtitle: tr.tMsFadeOut('${(_smoothPauseDuration * 1000).round()}'),
                  value: _smoothPauseDuration,
                  min: 0.0,
                  max: 1.5,
                  onChanged: _saveSmoothPauseDuration,
                ),
              ),
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.pause_muted',
                activeTargetKey: widget.highlightTarget,
                child: _buildSwitchTile(
                  context,
                  icon: AppIcons.volumeMute,
                  title: tr.tPauseWhenMuted,
                  subtitle: tr.tAutomaticallyPausePlaybackI,
                  value: _pauseMusicOnMediaMuted,
                  onChanged: _savePauseMusicOnMediaMuted,
                ),
              ),
      ],
    ),
    _MusicSettingsGroup(
      id: 'sound',
      title: tr.tSoundVolume,
      icon: AppIcons.volumeUp,
      summary: tr.tVolumeSliderBoostSoft,
      items: [
        (context) => SpotlightHighlightWrapper(
 itemKey: 'setting.music.soft_mode',
 activeTargetKey: widget.highlightTarget,
 child: _buildTapTile(
                context,
                icon: AppIcons.volumeMute,
                title: tr.tSoftModeVolume,
                subtitle:
                    tr.tTurnSoftModeOn('${(_softModePercent * 100).round()}'),
                onTap: () => _showSoftModeSheet(context),
              ),
 ),
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.normalize_volume',
                activeTargetKey: widget.highlightTarget,
                child: _buildSwitchTile(
                  context,
                  icon: AppIcons.equalizer,
                  title: tr.tVolumeNormalization,
                  subtitle: tr.tBalanceLoudnessAcrossAll,
                  value: _normalizeVolume,
                  onChanged: _saveNormalizeVolume,
                ),
              ),
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.eight_d',
                activeTargetKey: widget.highlightTarget,
                child: EightDAudioSettingsWidget(
                  enabled: _eightDEnabled,
                  direction: _eightDDirection,
                  periodSeconds: _eightDPeriodSeconds,
                  onEnabledChanged: _saveEightDEnabled,
                  onDirectionChanged: _saveEightDDirection,
                  onPeriodChanged: _saveEightDPeriodSeconds,
                ),
              ),
      ],
    ),
    if (!Platform.isWindows)
    _MusicSettingsGroup(
      id: 'devices',
      title: tr.tHeadphonesCalls,
      icon: AppIcons.headphones,
      summary: tr.tBluetoothAutoPlayUnplug,
      items: [
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.bluetooth_autoplay',
                activeTargetKey: widget.highlightTarget,
                child: _buildSwitchTile(
                  context,
                  icon: AppIcons.headphones,
                  title: tr.tBluetoothAutoPlay,
                  subtitle: tr.tResumeMusicAutomaticallyWhe,
                  value: _bluetoothAutoPlay,
                  onChanged: _saveBluetoothAutoPlay,
                ),
              ),
        (context) => SpotlightHighlightWrapper(
 itemKey: 'setting.music.pause_unplug',
 activeTargetKey: widget.highlightTarget,
 child: _buildSwitchTile(
                context,
                icon: AppIcons.headphones,
                title: tr.tPauseOnHeadphoneUnplug3b24,
                subtitle: tr.tPauseMusicWhenHeadphones,
                value: _pauseOnUnplug,
                onChanged: _savePauseOnUnplug,
              ),
 ),
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.call_resume',
                activeTargetKey: widget.highlightTarget,
                child: _buildSwitchTile(
                  context,
                  icon: AppIcons.smartphone,
                  title: tr.tAutoResumeAfterCalls,
                  subtitle: tr.tResumePlayingAfterIncoming,
                  value: _autoResumeAfterCall,
                  onChanged: _saveAutoResumeAfterCall,
                ),
              ),
      ],
    ),
    _MusicSettingsGroup(
      id: 'quality',
      title: tr.tAudioVideoQuality,
      icon: AppIcons.tune,
      summary: tr.tStreamingDownloadAndVideo,
      items: [
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.stream_quality',
                activeTargetKey: widget.highlightTarget,
                child: _buildTapTile(
                  context,
                  icon: AppIcons.play,
                  title: tr.tStreamingAudioQuality,
                  subtitle: _streamQuality,
                  onTap: () => _showStreamQualityPicker(context),
                ),
              ),
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.download_quality',
                activeTargetKey: widget.highlightTarget,
                child: _buildTapTile(
                  context,
                  icon: AppIcons.downloadDone,
                  title: tr.tDownloadAudioQuality,
                  subtitle: _downloadQuality,
                  onTap: () => _showQualityPicker(context),
                ),
              ),
        (context) => _buildTapTile(
                context,
                icon: AppIcons.videoLibrary,
                title: tr.tDefaultVideoQuality,
                subtitle: _defaultVideoQuality,
                onTap: () => _showVideoQualityPicker(context),
              ),
      ],
    ),
    _MusicSettingsGroup(
      id: 'downloads',
      title: tr.tDownloadsStorage,
      icon: AppIcons.downloadDone,
      summary: tr.tFolderAutoDownload,
      items: [
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.download_storage',
                activeTargetKey: widget.highlightTarget,
                child: _buildFolderTile(context),
              ),
        (context) => _buildSwitchTile(
                context,
                icon: AppIcons.downloadDone,
                title: tr.tAutoDownloadCurrent,
                subtitle: tr.tAutomaticallyDownloadThePla,
                value: _autoDownloadPlaying,
                onChanged: _saveAutoDownload,
              ),
        (context) => _buildTapTile(
                context,
                icon: Icons.cached_rounded,
                title: 'YouTube Audio Stream Cache',
                subtitle: _ytCacheBytes <= 0
                    ? '0.0 MB cached (auto-caches played tracks up to 500 MB)'
                    : '${(_ytCacheBytes / (1024 * 1024)).toStringAsFixed(1)} MB cached • Tap to clear',
                onTap: _ytCacheBytes > 0 ? _clearYtCache : () {},
              ),
      ],
    ),
    _MusicSettingsGroup(
      id: 'lyrics',
      title: tr.tLyricsDiscover,
      icon: AppIcons.bookmark,
      summary: tr.tLyricsCacheArtistSpotlight,
      items: [
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.lyrics_cache',
                activeTargetKey: widget.highlightTarget,
                child: _buildSwitchTile(
                  context,
                  icon: AppIcons.bookmark,
                  title: tr.tLyricsAutoCache,
                  subtitle: tr.tSaveLyricsLocallyWhen,
                  value: _lyricAutoCache,
                  onChanged: _saveLyricsCache,
                ),
              ),
        (context) => _buildSwitchTile(
                context,
                icon: AppIcons.star,
                title: tr.tArtistSpotlightdf4f,
                subtitle: tr.tShowArtistPicksOn,
                value: _showArtistSpotlight,
                onChanged: _saveShowArtistSpotlight,
              ),
      ],
    ),
    _MusicSettingsGroup(
      id: 'backup',
      title: tr.tBackupRestore,
      icon: AppIcons.cloudUpload,
      summary: 'Export / import library and playlists',
      items: [
        (context) => SpotlightHighlightWrapper(
                itemKey: 'setting.music.backup_restore',
                activeTargetKey: widget.highlightTarget,
                child: Column(
                  children: [
                    _buildTapTile(
                      context,
                      icon: AppIcons.cloudUpload,
                      title: tr.tExportLibraryJson,
                      subtitle: tr.tExportAllPlaylistsTo,
                      onTap: _exportBackup,
                    ),
                    _buildDivider(context),
                    _buildTapTile(
                      context,
                      icon: AppIcons.sync,
                      title: tr.tImportLibraryJsonM3u,
                      subtitle: tr.tImportPlaylistsFromA,
                      onTap: _importBackup,
                    ),
                    _buildDivider(context),
                    _buildTapTile(
                      context,
                      icon: AppIcons.playlist,
                      title: tr.tExportPlaylistAsM3u,
                      subtitle: tr.tExportAPlaylistTo,
                      onTap: _exportPlaylistM3uPrompt,
                    ),
                  ],
                ),
              ),
      ],
    ),
    _MusicSettingsGroup(
      id: 'updates',
      title: 'Updates',
      icon: AppIcons.download,
      summary: 'Check for new releases and install inside the app',
      items: [
        (context) => ListenableBuilder(
              listenable: DesktopUpdateService.instance,
              builder: (context, _) {
                final svc = DesktopUpdateService.instance;
                String subtitle = 'Current version: v$kAppVersion';
                if (svc.status == UpdateCheckStatus.checking) {
                  subtitle = 'Checking GitHub Releases…';
                } else if (svc.hasUpdate) {
                  subtitle =
                      'v${svc.availableUpdate!.version} available — tap to update';
                } else if (svc.status == UpdateCheckStatus.upToDate) {
                  subtitle = 'Up to date (v$kAppVersion)';
                } else if (svc.status == UpdateCheckStatus.error) {
                  subtitle = 'Could not check updates — tap to retry';
                }
                return _buildTapTile(
                  context,
                  icon: svc.hasUpdate ? AppIcons.download : AppIcons.refresh,
                  title: svc.hasUpdate
                      ? 'Update Available (v${svc.availableUpdate!.version})'
                      : 'Check for Updates',
                  subtitle: subtitle,
                  onTap: () async {
                    final info = await svc.checkForUpdates();
                    if (!context.mounted) return;
                    if (info != null) {
                      await DesktopUpdateDialog.show(context, info);
                    } else if (svc.status == UpdateCheckStatus.upToDate) {
                      UnifiedNotification.show(
                        context,
                        message: 'You are already on the latest version (v$kAppVersion).',
                        duration: const Duration(seconds: 3),
                      );
                    } else if (svc.status == UpdateCheckStatus.error) {
                      UnifiedNotification.show(
                        context,
                        message: 'Could not check for updates. Check your internet connection.',
                        duration: const Duration(seconds: 3),
                      );
                    }
                  },
                );
              },
            ),
      ],
    ),
  ];

  /// Hub of categories (opens one page per category). When the screen is opened
  /// from search / a spotlight deep link, every group is shown flat instead so
  /// the highlighted setting is on screen.
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return SettingsLayoutWrapper(
        title: 'Music',
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final groups = _groups();

    if (widget.highlightTarget != null) {
      // Finder / deep link: open the category page that holds the target
      // (with the highlight), not a flat list of everything.
      final target = widget.highlightTarget!;
      for (final g in groups) {
        for (final item in g.items) {
          final w = item(context);
          if (w is SpotlightHighlightWrapper && w.itemKey == target) {
            return _groupPageBody(g.id, context);
          }
        }
      }
      final flat = <Widget>[];
      for (var i = 0; i < groups.length; i++) {
        final g = groups[i];
        final kids = <Widget>[];
        for (var j = 0; j < g.items.length; j++) {
          if (j > 0) kids.add(_buildDivider(context));
          kids.add(g.items[j](context));
        }
        flat.add(SettingsSectionCard(
          title: g.title,
          index: (i + 1).toString().padLeft(2, '0'),
          children: kids,
        ));
        flat.add(const SizedBox(height: 10));
      }
      return SettingsLayoutWrapper(title: 'Music', child: Column(children: flat));
    }

    final tiles = <Widget>[];
    for (var i = 0; i < groups.length; i++) {
      if (i > 0) tiles.add(_buildDivider(context));
      final g = groups[i];
      tiles.add(_buildTapTile(
        context,
        icon: g.icon,
        title: g.title,
        subtitle: g.summary,
        onTap: () => _openGroup(g.id),
      ));
    }
    return SettingsLayoutWrapper(
      title: 'Music',
      child: Column(
        children: [
          SettingsSectionCard(title: tr.tMusicSettings4aa1, index: '01', children: tiles),
        ],
      ),
    );
  }

  Widget _groupPageBody(String id, BuildContext ctx) {
    return ValueListenableBuilder<int>(
      valueListenable: _rebuildTick,
      builder: (pageCtx, _, _) {
        final g = _groups().firstWhere((e) => e.id == id);
        final kids = <Widget>[];
        for (var j = 0; j < g.items.length; j++) {
          if (j > 0) kids.add(_buildDivider(pageCtx));
          kids.add(g.items[j](pageCtx));
        }
        return SettingsLayoutWrapper(
          title: g.title,
          child: Column(
            children: [
              SettingsSectionCard(title: g.title, index: '01', children: kids),
            ],
          ),
        );
      },
    );
  }

  void _openGroup(String id) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (ctx) => _groupPageBody(id, ctx)),
    );
  }

  /// Pushed category pages live outside this State's build, so every setState
  /// also pokes this notifier to refresh them.
  final ValueNotifier<int> _rebuildTick = ValueNotifier<int>(0);

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _rebuildTick.value++;
  }

  // ── Tile Builders ──────────────────────────────────────────────────

  Widget _buildTapTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
  }) {

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(9),
              ),
              child: AppIcon(icon, size: 17, color: context.appColors.icons.primary),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: AppTypography.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.appColors.text.primary,
                      )),
                  Text(subtitle,
                      style: AppTypography.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: context.appColors.text.secondary,
                      )),
                ],
              ),
            ),
            AppIcon(AppIcons.chevronRight,
                size: 18, color: context.appColors.text.tertiary),
          ],
        ),
      ),
    );
  }

  Widget _buildFolderTile(BuildContext context) {
    final hasCustom = _downloadPath != null;
    return InkWell(
      onTap: _isPickingFolder ? null : _pickFolder,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: context.appColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: _isPickingFolder
                  ? Padding(
                      padding: const EdgeInsets.all(9),
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: context.appColors.primary),
                    )
                  : AppIcon(AppIcons.videoLibrary,
                      size: 17, color: context.appColors.primary),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr.tDownloadFolder,
                      style: AppTypography.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.appColors.text.primary,
                      )),
                  Text(
                    hasCustom ? _downloadPath! : tr.tAppInternalStorageDefault,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: hasCustom
                          ? context.appColors.primary
                          : context.appColors.text.secondary,
                    ),
                  ),
                ],
              ),
            ),
            if (hasCustom)
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: _resetToDefaultFolder,
                  child: AppIcon(AppIcons.close,
                      size: 16, color: context.appColors.text.tertiary),
                ),
              )
            else
              AppIcon(AppIcons.chevronRight,
                  size: 18, color: context.appColors.text.tertiary),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    bool isLocked = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: isLocked ? () => onChanged(!value) : null,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: AppIcon(icon, size: 17, color: context.appColors.icons.primary),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(title,
                            style: AppTypography.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: context.appColors.text.primary,
                            )),
                        if (isLocked) ...[
                          const SizedBox(width: 6),
                          AppIcon(AppIcons.lock,
                              size: 13,
                              color: context.appColors.icons.secondary),
                        ],
                      ],
                    ),
                    Text(subtitle,
                        style: AppTypography.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isLocked
                              ? context.appColors.text.tertiary
                              : context.appColors.text.secondary,
                        )),
                  ],
                ),
              ),
              Transform.scale(
                scale: 0.75,
                child: Switch.adaptive(
                  value: isLocked ? false : value,
                  onChanged: isLocked ? (val) => onChanged(val) : onChanged,
                  activeTrackColor: context.appColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSliderTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
    int? divisions,
  }) {

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 4),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: AppIcon(icon, size: 17, color: context.appColors.icons.primary),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: AppTypography.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: context.appColors.text.primary,
                        )),
                    Text(subtitle,
                        style: AppTypography.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: context.appColors.text.secondary,
                        )),
                  ],
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2.5,
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: context.appColors.primary,
              inactiveTrackColor: context.appColors.onSurface.withValues(alpha: 0.1),
              thumbColor: context.appColors.primary,
            ),
            child: Slider(
                value: value,
                min: min,
                max: max,
                divisions: divisions,
                onChanged: onChanged),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Divider(
      indent: 58,
      endIndent: 12,
      height: 1,
      color: context.appColors.onSurface.withValues(alpha: 0.06),
    );
  }



  void _showQualityPicker(BuildContext context) {
    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      backgroundColor: context.appColors.surfaces.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr.tDownloadQuality,
                style: AppTypography.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.appColors.text.primary,
                )),
            SizedBox(height: 12),
            ..._qualityLabels.map((q) {
              final selected = q == _downloadQuality;
              return MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => _saveDownloadQuality(q),
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 150),
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: selected
                          ? context.appColors.primary.withValues(alpha: 0.12)
                          : context.appColors.onSurface.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? context.appColors.primary.withValues(alpha: 0.4)
                            : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(q,
                            style: AppTypography.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? context.appColors.primary
                                  : context.appColors.text.primary,
                            )),
                        Spacer(),
                        if (selected)
                          AppIcon(AppIcons.checkCircle,
                              size: 18, color: context.appColors.primary),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  void _showStreamQualityPicker(BuildContext context) {
    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      backgroundColor: context.appColors.surfaces.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr.tStreamingQuality,
                style: AppTypography.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: context.appColors.text.primary,
                )),
            SizedBox(height: 16),
            ..._qualityLabels.map((q) {
              final selected = q == _streamQuality;
              return MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => _saveStreamQuality(q),
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: selected
                          ? context.appColors.primary.withValues(alpha: 0.12)
                          : context.appColors.onSurface.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? context.appColors.primary.withValues(alpha: 0.4)
                            : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(q,
                            style: AppTypography.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? context.appColors.primary
                                  : context.appColors.text.primary,
                            )),
                        Spacer(),
                        if (selected)
                          AppIcon(AppIcons.checkCircle,
                              size: 20, color: context.appColors.primary),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  void _showVideoQualityPicker(BuildContext context) {
    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      backgroundColor: context.appColors.sheetBgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr.tDefaultVideoQuality,
                style: AppTypography.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: context.appColors.text.primary,
                )),
            const SizedBox(height: 14),
            ..._videoQualityLabels.map((q) {
              final selected = q == _defaultVideoQuality;
              return MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => _saveDefaultVideoQuality(q),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: selected
                          ? context.appColors.primary.withValues(alpha: 0.12)
                          : context.appColors.onSurface.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? context.appColors.primary.withValues(alpha: 0.4)
                            : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(q,
                            style: AppTypography.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? context.appColors.primary
                                  : context.appColors.text.primary,
                            )),
                        const Spacer(),
                        if (selected)
                          AppIcon(AppIcons.checkCircle,
                              size: 18, color: context.appColors.primary),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _MusicSettingsGroup {
  final String id;
  final String title;
  final IconData icon;
  final String summary;
  final List<Widget Function(BuildContext)> items;
  const _MusicSettingsGroup({
    required this.id,
    required this.title,
    required this.icon,
    required this.summary,
    required this.items,
  });
}


class SpotlightHighlightWrapper extends StatelessWidget {
  const SpotlightHighlightWrapper({
    super.key,
    required this.itemKey,
    this.activeTargetKey,
    required this.child,
  });

  final String itemKey;
  final String? activeTargetKey;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class SettingsLayoutWrapper extends StatelessWidget {
  const SettingsLayoutWrapper({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

class SettingsSectionCard extends StatelessWidget {
  const SettingsSectionCard({
    super.key,
    required this.title,
    required this.index,
    required this.children,
  });

  final String title;
  final String index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}
