import 'dart:convert';
import 'dart:developer';
import 'package:audio_service/audio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class QueuePersistenceService {
  static const String _queueKey = 'player_queue';
  static const String _currentIndexKey = 'player_current_index';
  static const String _currentPositionKey = 'player_current_position';
  static const String _playlistNameKey = 'player_playlist_name';
  static const String _lastSavedKey = 'player_last_saved';

  static Future<void> saveQueueState({
    required List<MediaItem> queue,
    required int currentIndex,
    required Duration currentPosition,
    String? playlistName,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJson = queue.map((item) => _mediaItemToJson(item)).toList();

      await prefs.setString(_queueKey, jsonEncode(queueJson));
      await prefs.setInt(_currentIndexKey, currentIndex);
      await prefs.setInt(_currentPositionKey, currentPosition.inMilliseconds);
      if (playlistName != null) {
        await prefs.setString(_playlistNameKey, playlistName);
      }
      await prefs.setString(_lastSavedKey, DateTime.now().toIso8601String());

      log('Saved queue: ${queue.length} songs, index: $currentIndex',
          name: 'QueuePersistence');
    } catch (e) {
      log('Error saving queue: $e', name: 'QueuePersistence');
    }
  }

  static Future<QueueState?> restoreQueueState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final queueJsonStr = prefs.getString(_queueKey);
      if (queueJsonStr == null) return null;

      final queueJson = jsonDecode(queueJsonStr) as List;
      final queue = queueJson
          .map((json) => _jsonToMediaItem(json as Map<String, dynamic>))
          .toList();

      final currentIndex = prefs.getInt(_currentIndexKey) ?? 0;
      final currentPositionMs = prefs.getInt(_currentPositionKey) ?? 0;
      final playlistName = prefs.getString(_playlistNameKey);
      final lastSavedStr = prefs.getString(_lastSavedKey);

      return QueueState(
        queue: queue,
        currentIndex: currentIndex,
        currentPosition: Duration(milliseconds: currentPositionMs),
        playlistName: playlistName,
        lastSaved: lastSavedStr != null ? DateTime.parse(lastSavedStr) : null,
      );
    } catch (e) {
      log('Error restoring queue: $e', name: 'QueuePersistence');
      return null;
    }
  }

  static Future<void> clearQueueState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_queueKey);
      await prefs.remove(_currentIndexKey);
      await prefs.remove(_currentPositionKey);
      await prefs.remove(_playlistNameKey);
      await prefs.remove(_lastSavedKey);
    } catch (e) {
      log('Error clearing queue: $e', name: 'QueuePersistence');
    }
  }

  static Future<bool> isSavedQueueRecent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastSavedStr = prefs.getString(_lastSavedKey);
      if (lastSavedStr == null) return false;
      final lastSaved = DateTime.parse(lastSavedStr);
      return DateTime.now().difference(lastSaved).inDays <= 7;
    } catch (e) {
      return false;
    }
  }

  static Map<String, dynamic> _mediaItemToJson(MediaItem item) {
    return {
      'id': item.id,
      'title': item.title,
      'artist': item.artist,
      'album': item.album,
      'artUri': item.artUri?.toString(),
      'duration': item.duration?.inMilliseconds,
      'extras': item.extras,
    };
  }

  static MediaItem _jsonToMediaItem(Map<String, dynamic> json) {
    return MediaItem(
      id: json['id'] as String,
      title: json['title'] as String,
      artist: json['artist'] as String?,
      album: json['album'] as String?,
      artUri:
          json['artUri'] != null ? Uri.parse(json['artUri'] as String) : null,
      duration: json['duration'] != null
          ? Duration(milliseconds: json['duration'] as int)
          : null,
      extras: json['extras'] as Map<String, dynamic>?,
    );
  }
}

class QueueState {
  final List<MediaItem> queue;
  final int currentIndex;
  final Duration currentPosition;
  final String? playlistName;
  final DateTime? lastSaved;

  QueueState({
    required this.queue,
    required this.currentIndex,
    required this.currentPosition,
    this.playlistName,
    this.lastSaved,
  });

  bool get isEmpty => queue.isEmpty;
  bool get isNotEmpty => queue.isNotEmpty;

  MediaItem? get currentSong => queue.isNotEmpty && currentIndex < queue.length
      ? queue[currentIndex]
      : null;
}
