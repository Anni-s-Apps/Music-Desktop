import 'dart:async';
import 'dart:developer';
import 'package:flutter/foundation.dart';
import 'package:desktop_music_player/features/music/models/lyrics_models.dart' as models;
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/repositories/lyrics/lyrics_repository.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/services/floating_lyrics_service.dart';
import 'package:desktop_music_player/features/music/services/music_pip_service.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
enum LyricsStatus { initial, loading, loaded, error }

class MusicLyricsProvider extends ChangeNotifier {
  final PlayerProvider _playerProvider;
  models.Lyrics _lyrics = models.Lyrics(
    artist: "",
    title: "",
    lyricsPlain: "",
    id: "",
    provider: models.LyricsProvider.none,
  );
  LyricsStatus _status = LyricsStatus.initial;
  MediaItemModel? _currentMediaItem;
  StreamSubscription? _mediaItemSub;
  StreamSubscription? _positionSub;
  int _lastSentIndex = -1;
  int _requestSerial = 0;
  bool _disposed = false;

  MusicLyricsProvider(this._playerProvider) {
    unawaited(_bindPlayer());
    unawaited(_loadSavedProvider());
  }

  Future<void> _loadSavedProvider() async {
    final saved = await MusicDBService.getSettingStr('preferredLyricsProvider');
    if (saved != null && saved.isNotEmpty) {
      final matched = models.LyricsProvider.values.firstWhere(
        (p) => p.name == saved,
        orElse: () => models.LyricsProvider.lrcRed,
      );
      _selectedProvider = matched;
      log('Loaded preferred lyrics provider: ${_selectedProvider.name}', name: 'MusicLyricsProvider');
    }
  }

  Future<void> _bindPlayer() async {
    await _playerProvider.initialized;
    if (_disposed || !_playerProvider.hasPlayer) return;

    _mediaItemSub = _playerProvider.aniplixPlayer.mediaItem.listen((item) {
      if (item != null) {
        final model = mediaItem2MediaItemModel(item);
        if (_currentMediaItem?.id != model.id) {
          getLyrics(model);
        }
      }
    });

    _positionSub = _playerProvider.aniplixPlayer.audioPlayer.positionStream.listen((position) {
      _onPositionChanged(position);
    });
  }

  void _onPositionChanged(Duration position) async {
    if (_disposed) return;
    final parsed = _lyrics.parsedLyrics;
    if (parsed == null) return;

    final list = parsed.lyrics;
    if (list.isEmpty) return;

    var index = -1;
    if (position < list[0].start) {
      index = 0;
    } else if (position >= list.last.start) {
      index = list.length - 1;
    } else {
      for (var i = 0; i < list.length; i++) {
        final nextStart = i + 1 < list.length
            ? list[i + 1].start
            : const Duration(days: 1);
        if (position >= list[i].start && position < nextStart) {
          index = i;
          break;
        }
      }
    }

    if (index != -1 && index != _lastSentIndex) {
      _lastSentIndex = index;
      final text = list[index].text;
      MusicPipService.instance.lyricLine.value = text;
      if (!await FloatingLyricsService.instance.isEnabled()) return;
      final older2Text = (index - 2 >= 0) ? list[index - 2].text : '';
      final older1Text = (index - 1 >= 0) ? list[index - 1].text : '';
      final upcoming1Text = (index + 1 < list.length) ? list[index + 1].text : '';
      final upcoming2Text = (index + 2 < list.length) ? list[index + 2].text : '';
      
      await FloatingLyricsService.instance.updateLyrics(
        text,
        older2: older2Text,
        older1: older1Text,
        upcoming1: upcoming1Text,
        upcoming2: upcoming2Text,
      );
    }
  }

  void _updateEmptyState(String statusText) async {
    final media = _currentMediaItem;
    if (media == null) return;
    
    final isEnabled = await FloatingLyricsService.instance.isEnabled();
    if (!isEnabled) return;

    await FloatingLyricsService.instance.updateLyrics(
      media.title,
      older2: '',
      older1: '',
      upcoming1: media.artist ?? 'Unknown Artist',
      upcoming2: statusText,
    );
  }

  models.LyricsProvider _selectedProvider = models.LyricsProvider.lrcnet;
  models.LyricsProvider get selectedProvider => _selectedProvider;

  models.Lyrics get lyrics => _lyrics;
  LyricsStatus get status => _status;
  MediaItemModel? get currentMediaItem => _currentMediaItem;

  Future<void> changeLyricsProvider(models.LyricsProvider provider) async {
    _selectedProvider = provider;
    await MusicDBService.putSettingStr('preferredLyricsProvider', provider.name);
    if (_currentMediaItem != null) {
      final media = _currentMediaItem!;
      _currentMediaItem = null; // Force reload
      await getLyrics(media, forceProvider: provider);
    } else {
      notifyListeners();
    }
  }

  Future<void> getLyrics(MediaItemModel mediaItem, {models.LyricsProvider? forceProvider}) async {
    if (forceProvider == null &&
        _status == LyricsStatus.loading &&
        _currentMediaItem?.id == mediaItem.id) {
      return;
    }
    if (forceProvider == null &&
        _status == LyricsStatus.loaded &&
        _currentMediaItem?.id == mediaItem.id) {
      return;
    }

    final targetProvider = forceProvider ?? _selectedProvider;
    final requestId = ++_requestSerial;
    _currentMediaItem = mediaItem;
    _status = LyricsStatus.loading;
    _lastSentIndex = -1;
    _lyrics = models.Lyrics(
      artist: "",
      title: "",
      lyricsPlain: "",
      id: "",
      provider: models.LyricsProvider.none,
    );
    if (!_disposed) notifyListeners();
    _updateEmptyState(tr.tLoadingLyricsb821);

    try {
      if (forceProvider == null) {
        final cached = await MusicDBService.getLyrics(mediaItem.id);
        if (_isStale(requestId)) return;
        if (cached != null) {
          _lyrics = cached;
          _status = LyricsStatus.loaded;
          if (!_disposed) notifyListeners();
          log(
            tr.tLyricsLoadedForId(mediaItem.id),
            name: 'MusicLyricsProvider',
          );
          if (_lyrics.parsedLyrics == null || _lyrics.parsedLyrics!.lyrics.isEmpty) {
            _updateEmptyState(tr.tPlainLyricsNoSync);
          }
          return;
        }
      }

      final lyrics = await LyricsRepository.getLyrics(
        mediaItem.title,
        mediaItem.artist ?? "",
        album: mediaItem.album,
        duration: mediaItem.duration,
        videoId: mediaItem.id,
        provider: targetProvider,
      );
      if (_isStale(requestId)) return;
      _lyrics = lyrics.copyWith(mediaID: mediaItem.id);
      _status = LyricsStatus.loaded;
      // Only persist lyrics when the user has auto-cache enabled (default: on)
      final shouldCache = await MusicDBService.getSettingBool(
        'autoSaveLyrics',
        defaultValue: true,
      );
      if (shouldCache ?? true) {
        unawaited(MusicDBService.putLyrics(_lyrics));
      }
      log(
        tr.tLyricsLoadedForId31c2(mediaItem.id),
        name: 'MusicLyricsProvider',
      );
      if (_lyrics.parsedLyrics == null || _lyrics.parsedLyrics!.lyrics.isEmpty) {
        _updateEmptyState(tr.tPlainLyricsNoSync);
      }
    } catch (e) {
      if (_isStale(requestId)) return;
      _status = LyricsStatus.error;
      _lyrics = models.Lyrics(
        artist: "",
        title: "",
        lyricsPlain: "",
        id: "",
        provider: models.LyricsProvider.none,
      );
      _updateEmptyState(tr.tNoLyricsFound);
    }
    if (!_disposed) notifyListeners();
  }

  bool _isStale(int requestId) => requestId != _requestSerial;

  Future<void> setLyricsToDB(models.Lyrics lyrics, String mediaID) async {
    await MusicDBService.putLyrics(lyrics);
    _lyrics = lyrics;
    notifyListeners();
  }

  Future<void> deleteLyricsFromDB(MediaItemModel mediaItem) async {
    await MusicDBService.removeLyricsById(mediaItem.id);
    _lyrics = models.Lyrics(
      artist: "",
      title: "",
      lyricsPlain: "",
      id: "",
      provider: models.LyricsProvider.none,
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _mediaItemSub?.cancel();
    _positionSub?.cancel();
    super.dispose();
  }
}
