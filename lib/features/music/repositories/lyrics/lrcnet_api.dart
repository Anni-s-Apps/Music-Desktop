import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:isolate';
import 'dart:async';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:fuzzywuzzy/fuzzywuzzy.dart' as fw;
import 'package:desktop_music_player/features/music/models/lyrics_models.dart';
import 'package:crypto/crypto.dart';

const String lrcURL = "https://lrclib.net/";
const String lrcSearch = "api/search";
const String lrcGet = "api/get";
const String lrcGetCached = "api/get-cached";
const String lrcRequestChallenge = "api/request-challenge";
const String lrcPublish = "api/publish";
const Duration _lrcTimeout = Duration(seconds: 15);

// Main function for LRCNetAPI
Future<Lyrics> getLRCNetAPILyrics(
  String title, {
  String? artist,
  String? album,
  String? duration,
  String? id,
}) async {
  Lyrics lyrics;
  if (id != null) {
    lyrics = await getLRCNetLyricsById(id);
  } else {
    // Clean and validate inputs
    final cleanArtist = _sanitizeArtist(artist ?? '');
    final cleanTitle = _sanitizeTitle(title, cleanArtist);
    final cleanAlbum = (album ?? '').trim();
    final cleanDuration = (duration ?? '').trim();

    if (cleanTitle.isEmpty || cleanArtist.isEmpty) {
      throw const HttpException("Title and artist are required");
    }

    try {
      lyrics = await getLRCNetLyrics(
        cleanTitle,
        cleanArtist,
        cleanAlbum,
        cleanDuration,
      );

      // If no synced lyrics found, try search fallback
      if (lyrics.lyricsSynced == null) {
        log(
          "No synced lyrics found, trying search fallback",
          name: "LRCNetAPI",
        );
        final temp = await searchSingleLRCNetLyrics(
          cleanTitle,
          artist: cleanArtist,
          album: cleanAlbum,
        );
        final ratio = fw.ratio(
          '${lyrics.title} ${lyrics.artist} ${lyrics.album}',
          '${temp.title} ${temp.artist} ${temp.album}',
        );
        if (ratio <= 90) {
          lyrics = temp;
        }
      }
    } catch (e) {
      log("GET failed, using search fallback: $e", name: "LRCNetAPI");
      lyrics = await searchSingleLRCNetLyrics(
        cleanTitle,
        artist: cleanArtist,
        album: cleanAlbum,
      );
    }
  }
  return lyrics;
}

String _sanitizeArtist(String artist) {
  return artist
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(
        RegExp(r'\b(feat\.?|ft\.?|featuring)\b.*$', caseSensitive: false),
        '',
      )
      .trim();
}

String _sanitizeTitle(String title, String artist) {
  var clean = title.replaceAll(RegExp(r'\s+'), ' ').trim();
  clean = clean
      .replaceAll(
        RegExp(
          r'\([^)]*(official|visualizer|lyrics?|audio|video|remaster|sped up|slowed)[^)]*\)',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(
        RegExp(
          r'\[[^\]]*(official|visualizer|lyrics?|audio|video|remaster|sped up|slowed)[^\]]*\]',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  if (artist.trim().isNotEmpty &&
      clean.toLowerCase().endsWith(artist.trim().toLowerCase())) {
    clean = clean.substring(0, clean.length - artist.trim().length).trim();
    clean = clean.replaceAll(RegExp(r'[,\-\|\s]+$'), '').trim();
  }

  return clean.isEmpty ? title.trim() : clean;
}

List<String> _uniqueNonEmpty(Iterable<String> values) {
  final seen = <String>{};
  final output = <String>[];
  for (final value in values) {
    final normalized = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    final key = normalized.toLowerCase();
    if (normalized.isNotEmpty && seen.add(key)) output.add(normalized);
  }
  return output;
}

Future<Lyrics> getLRCNetLyricsById(String id) async {
  // [IN]
  // Field	    Required	Type	  Description
  // id	        true	    number	ID of the lyrics record

  // [OUT]
  // {
  //   "id": 3396226,
  //   "trackName": "I Want to Live",
  //   "artistName": "Borislav Slavov",
  //   "albumName": "Baldur's Gate 3 (Original Game Soundtrack)",
  //   "duration": 233,
  //   "instrumental": false,
  //   "plainLyrics": "I feel your breath upon my neck\n...The clock won't stop and this is what we get\n",
  //   "syncedLyrics": "[00:17.12] I feel your breath upon my neck\n...[03:20.31] The clock won't stop and this is what we get\n[03:25.72] "
  // }

  final response = await http.get(
    Uri.parse("$lrcURL$lrcGet/$id"),
    headers: {"User-Agent": "AniPlix/Mobile (https://github.com/Anni-s-Apps/AniPlix)"},
  ).timeout(_lrcTimeout);
  log("LRCLibNet by ID: $id", name: "LRCNetAPI");
  if (response.statusCode == 200) {
    // decode json object response body to map
    final responseUTF = utf8.decode(response.bodyBytes);
    final data = json.decode(responseUTF);

    return Lyrics(
      artist: data['artistName'],
      title: data['trackName'],
      lyricsPlain: data['plainLyrics'],
      lyricsSynced: data["syncedLyrics"],
      id: data['id'].toString(),
      album: data['albumName'],
      duration: data['duration'].toString(),
      provider: LyricsProvider.lrcnet,
    );
  } else {
    throw const HttpException("Failed to get lyrics");
  }
}

Future<Lyrics> getLRCNetLyrics(
  String title,
  String artist,
  String album,
  String duration,
) async {
  log("LRCLibNet by Title/GET: $title", name: "LRCNetAPI");

  final titleVariants = _uniqueNonEmpty([
    title,
    title.replaceAll(RegExp(r'\s+-\s+.*$'), ''),
    title.replaceAll(RegExp(r'\s+\|\s+.*$'), ''),
  ]);

  // Phase 1: Try cached GET for all variants (fastest)
  log(
    "⚡ Phase 1: Trying cached GET for ${titleVariants.length} variants",
    name: "LRCNetAPI",
  );
  for (final variant in titleVariants) {
    final cached = await _tryGetLyrics(
      endpoint: lrcGetCached,
      title: variant,
      artist: artist,
    );
    if (cached != null) {
      log(
        "⚡ Cached GET Success: ${cached.title} by ${cached.artist}",
        name: "LRCNetAPI",
      );
      return cached;
    }
  }

  // Phase 2: Try simple GET for all variants (network request)
  log(
    "🔍 Phase 2: Trying simple GET for ${titleVariants.length} variants",
    name: "LRCNetAPI",
  );
  for (final variant in titleVariants) {
    final simple = await _tryGetLyrics(
      endpoint: lrcGet,
      title: variant,
      artist: artist,
    );
    if (simple != null) {
      log(
        "✅ Simple GET Success: ${simple.title} by ${simple.artist}",
        name: "LRCNetAPI",
      );
      return simple;
    }
  }

  // Phase 3: Try full GET with album and duration (if available)
  if (album.isNotEmpty && duration.isNotEmpty) {
    log("🔍 Phase 3: Trying full GET with album/duration", name: "LRCNetAPI");
    final full = await _tryGetLyrics(
      endpoint: lrcGet,
      title: title,
      artist: artist,
      album: album,
      duration: duration,
    );
    if (full != null) {
      log(
        "✅ Full GET Success: ${full.title} by ${full.artist}",
        name: "LRCNetAPI",
      );
      return full;
    }
  }

  // If both GET methods fail, throw exception to trigger search fallback
  throw const HttpException("Failed to get lyrics via GET");
}

Future<Lyrics?> _tryGetLyrics({
  required String endpoint,
  required String title,
  required String artist,
  String? album,
  String? duration,
}) async {
  try {
    final params = <String, String>{
      'track_name': title,
      'artist_name': artist,
      if (album != null && album.isNotEmpty) 'album_name': album,
      if (duration != null && duration.isNotEmpty) 'duration': duration,
    };
    final uri = Uri.parse('$lrcURL$endpoint').replace(queryParameters: params);
    final response = await http.get(
      uri,
      headers: {"User-Agent": "AniPlix/Mobile (https://github.com/Anni-s-Apps/AniPlix)"},
    ).timeout(_lrcTimeout);
    if (response.statusCode != 200) return null;
    final data = json.decode(utf8.decode(response.bodyBytes));
    return Lyrics(
      artist: data['artistName'],
      title: data['trackName'],
      lyricsPlain: data['plainLyrics'] ?? '',
      lyricsSynced: data["syncedLyrics"],
      id: data['id'].toString(),
      album: data['albumName'],
      duration: data['duration'].toString(),
      provider: LyricsProvider.lrcnet,
    );
  } catch (e) {
    log("$endpoint failed for $title: $e", name: "LRCNetAPI");
    return null;
  }
}

Future<List<Lyrics>> searchLRCNetLyrics(
  String q, {
  String? trackName,
  String? artistName,
  String? albumName,
}) async {
  log("LRCLibNet by Search: $q", name: "LRCNetAPI");

  final searchQuery = Uri.encodeComponent(q.trim());

  final response = await http.get(
    Uri.parse("$lrcURL$lrcSearch?q=$searchQuery"),
    headers: {"User-Agent": "AniPlix/Mobile (https://github.com/Anni-s-Apps/AniPlix)"},
  ).timeout(_lrcTimeout);

  if (response.statusCode == 200) {
    final resUTF = utf8.decode(response.bodyBytes);
    final data = json.decode(resUTF);

    return List<Lyrics>.from(
      data.map(
        (lyrics) => Lyrics(
          artist: lyrics['artistName'],
          title: lyrics['trackName'],
          lyricsPlain: lyrics['plainLyrics'] ?? "No Lyrics Found!",
          lyricsSynced: lyrics["syncedLyrics"],
          id: lyrics['id'].toString(),
          album: lyrics['albumName'],
          duration: lyrics['duration'].toString(),
          provider: LyricsProvider.lrcnet,
        ),
      ),
    );
  } else {
    throw const HttpException("Failed to get lyrics");
  }
}

Future<Lyrics> searchSingleLRCNetLyrics(
  String q, {
  String? track,
  String? artist,
  String? album,
}) async {
  log("LRCLibNet by Search Single: $q", name: "LRCNetAPI");
  Lyrics lyrics;
  Lyrics? synced;
  final List<Lyrics> lyricsList = await searchLRCNetLyrics(
    q,
    artistName: artist,
    albumName: album,
  );

  if (lyricsList.isNotEmpty) {
    String query = '$q $artist';
    if (album != null) {
      query += ' $album';
    }
    final List<Lyrics> syncedList = lyricsList
        .where((element) => element.lyricsSynced != null)
        .toList();

    if (syncedList.isNotEmpty) {
      synced =
          syncedList[fw
              .extractOne(
                query: query,
                choices: syncedList.map((e) {
                  return '${e.title} ${e.artist} ${e.album}';
                }).toList(),
              )
              .index];

      // log('Synced: ${_synced.toString()}', name: "LRCNetAPI");
    }
    lyrics =
        lyricsList[fw
            .extractOne(
              query: query,
              choices: lyricsList.map((e) {
                // log('${e.title} ${e.artist} ${e.album}', name: "LRCNetAPI");
                return '${e.title} ${e.artist} ${e.album}';
              }).toList(),
            )
            .index];
    if (synced != null) {
      final ratio = fw.ratio(
        '${synced.title} ${synced.artist} ${synced.album}',
        '${lyrics.title} ${lyrics.artist} ${lyrics.album}',
      );
      if (ratio >= 80) {
        lyrics = synced;
        // log("Ratio: $_ratio - $lyrics", name: "LRCNetAPI");
      }
    }
  } else {
    throw const HttpException("Failed to get lyrics");
  }
  return lyrics;
}

/// Request a cryptographic challenge from LRCLIB
Future<Map<String, dynamic>> requestLRCNetChallenge() async {
  final uri = Uri.parse("$lrcURL$lrcRequestChallenge");
  final response = await http.post(
    uri,
    headers: {
      "User-Agent": "AniPlix/Mobile (https://github.com/Anni-s-Apps/AniPlix)",
    },
  ).timeout(const Duration(seconds: 15));

  if (response.statusCode == 200) {
    return json.decode(utf8.decode(response.bodyBytes));
  } else {
    throw HttpException(
      "Failed to request lyrics challenge (Status: ${response.statusCode}, Body: ${response.body})",
    );
  }
}

int _writeIntToBytes(Uint8List buffer, int offset, int value) {
  if (value == 0) {
    buffer[offset] = 48; // '0'
    return 1;
  }
  int temp = value;
  int digitCount = 0;
  while (temp > 0) {
    digitCount++;
    temp ~/= 10;
  }
  int pos = offset + digitCount - 1;
  temp = value;
  while (temp > 0) {
    buffer[pos] = 48 + (temp % 10);
    temp ~/= 10;
    pos--;
  }
  return digitCount;
}

// Isolate worker entry point for parallel solving
void _solverWorker(List<dynamic> args) {
  final String prefix = args[0];
  final String target = args[1];
  final int startNonce = args[2];
  final int step = args[3];
  final int workerId = args[4];
  final SendPort resultPort = args[5];

  final targetBytes = List<int>.filled(32, 0);
  final paddedTarget = target.padLeft(64, '0');
  for (int i = 0; i < 32; i++) {
    final hexByte = paddedTarget.substring(i * 2, i * 2 + 2);
    targetBytes[i] = int.parse(hexByte, radix: 16);
  }

  final prefixBytes = Uint8List.fromList(utf8.encode(prefix));
  final buffer = Uint8List(prefixBytes.length + 20);
  buffer.setRange(0, prefixBytes.length, prefixBytes);

  int nonce = startNonce;
  int iterations = 0;

  while (true) {
    final digitCount = _writeIntToBytes(buffer, prefixBytes.length, nonce);
    final combinedView = Uint8List.sublistView(buffer, 0, prefixBytes.length + digitCount);

    final hash = sha256.convert(combinedView).bytes;

    bool success = false;
    for (int i = 0; i < 32; i++) {
      if (hash[i] < targetBytes[i]) {
        success = true;
        break;
      }
      if (hash[i] > targetBytes[i]) {
        break;
      }
    }

    if (success) {
      resultPort.send(['result', workerId, nonce.toString()]);
      return;
    }

    nonce += step;
    iterations++;

    // Periodically report progress to avoid message overhead
    if (iterations % 10000 == 0) {
      resultPort.send(['progress', workerId, iterations]);
    }
    
    // Safety limit
    if (nonce > 100000000) {
      return;
    }
  }
}

/// Solve the LRCLIB challenge (PoW) - Single-threaded fallback
/// [progressPort] can be used to send progress updates (number of attempts)
String solveLRCNetChallenge(
  String prefix,
  String target, {
  SendPort? progressPort,
}) {
  final targetBytes = List<int>.filled(32, 0);
  final paddedTarget = target.padLeft(64, '0');
  for (int i = 0; i < 32; i++) {
    final hexByte = paddedTarget.substring(i * 2, i * 2 + 2);
    targetBytes[i] = int.parse(hexByte, radix: 16);
  }

  final prefixBytes = Uint8List.fromList(utf8.encode(prefix));
  final buffer = Uint8List(prefixBytes.length + 20);
  buffer.setRange(0, prefixBytes.length, prefixBytes);

  int nonce = 0;
  while (true) {
    final digitCount = _writeIntToBytes(buffer, prefixBytes.length, nonce);
    final combinedView = Uint8List.sublistView(buffer, 0, prefixBytes.length + digitCount);

    final hash = sha256.convert(combinedView).bytes;

    bool success = false;
    for (int i = 0; i < 32; i++) {
      if (hash[i] < targetBytes[i]) {
        success = true;
        break;
      }
      if (hash[i] > targetBytes[i]) {
        break;
      }
    }

    if (success) {
      return nonce.toString();
    }
    nonce++;

    // Periodically report progress to avoid isolate communication overhead
    if (progressPort != null && nonce % 10000 == 0) {
      progressPort.send(nonce);
    }

    // Safety break after 100 million attempts
    if (nonce > 100000000) {
      throw const HttpException(
        "Challenge solver timed out after 100M attempts",
      );
    }
  }
}

/// Helper for running the single-threaded solver in an Isolate
void solveLRCNetIsolateEntryPoint(List<dynamic> args) {
  final String prefix = args[0];
  final String target = args[1];
  final SendPort resultPort = args[2];
  final SendPort progressPort = args[3];

  try {
    final nonce = solveLRCNetChallenge(
      prefix,
      target,
      progressPort: progressPort,
    );
    resultPort.send(nonce);
  } catch (e) {
    resultPort.send(e);
  }
}

class LRCChallengeSolver {
  static final List<Isolate> _activeSolvers = [];
  static ReceivePort? _activePort;
  static Completer<String>? _activeCompleter;

  static Future<String> solve(
    String prefix,
    String target, {
    void Function(int totalHashes)? onProgress,
  }) async {
    cancel(); // Cancel any existing solver first
    
    final receivePort = ReceivePort();
    _activePort = receivePort;
    
    final completer = Completer<String>();
    _activeCompleter = completer;
    
    final int numCores = Platform.numberOfProcessors;
    final int workerCount = numCores > 1 ? (numCores > 6 ? 6 : numCores) : 2;

    final List<int> workerProgress = List<int>.filled(workerCount, 0);

    receivePort.listen((message) {
      if (message is List) {
        final type = message[0] as String;
        final workerId = message[1] as int;
        
        if (type == 'result') {
          final nonce = message[2] as String;
          if (!completer.isCompleted) {
            completer.complete(nonce);
          }
        } else if (type == 'progress') {
          final progress = message[2] as int;
          workerProgress[workerId] = progress;
          
          if (onProgress != null) {
            final total = workerProgress.reduce((a, b) => a + b);
            onProgress(total);
          }
        }
      }
    });

    for (int i = 0; i < workerCount; i++) {
      final isolate = await Isolate.spawn(
        _solverWorker,
        [prefix, target, i, workerCount, i, receivePort.sendPort],
      );
      _activeSolvers.add(isolate);
    }

    try {
      return await completer.future;
    } finally {
      _cleanup();
    }
  }

  static void cancel() {
    try {
      if (_activeCompleter != null && !_activeCompleter!.isCompleted) {
        _activeCompleter!.completeError(Exception('Challenge solving was cancelled by user.'));
      }
    } catch (_) {}
    _cleanup();
  }

  static void _cleanup() {
    for (final worker in _activeSolvers) {
      try {
        worker.kill(priority: Isolate.beforeNextEvent);
      } catch (_) {}
    }
    _activeSolvers.clear();
    _activePort?.close();
    _activePort = null;
    _activeCompleter = null;
  }
}

/// Solves the challenge in background isolates natively using Parallel multi-threading
Future<String> solveLRCNetChallengeInIsolate(
  String prefix,
  String target, {
  void Function(int totalHashes)? onProgress,
}) async {
  return LRCChallengeSolver.solve(prefix, target, onProgress: onProgress);
}

/// Cancels the ongoing challenge solving
void cancelLRCNetChallenge() {
  LRCChallengeSolver.cancel();
}

/// Publish lyrics to LRCLIB
Future<bool> publishLRCNetLyrics({
  required String trackName,
  required String artistName,
  required String albumName,
  required int duration,
  required String plainLyrics,
  required String syncedLyrics,
  required String publishToken, // Format: "prefix:nonce"
}) async {
  final body = {
    "trackName": trackName,
    "artistName": artistName,
    "albumName": albumName,
    "duration": duration,
    "plainLyrics": plainLyrics,
    "syncedLyrics": syncedLyrics,
  };

  final response = await http.post(
    Uri.parse("$lrcURL$lrcPublish"),
    headers: {
      "Content-Type": "application/json",
      "X-Publish-Token": publishToken,
      "User-Agent": "AniPlix/Mobile (https://github.com/Anni-s-Apps/AniPlix)",
    },
    body: json.encode(body),
  ).timeout(const Duration(seconds: 15));

  if (response.statusCode == 201 || response.statusCode == 200) {
    return true;
  } else {
    final decoded = json.decode(utf8.decode(response.bodyBytes));
    throw HttpException(
      decoded['message'] ?? "Failed to publish lyrics (Status: ${response.statusCode})",
    );
  }
}
