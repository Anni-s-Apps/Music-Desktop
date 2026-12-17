// ignore_for_file: non_constant_identifier_names
import 'dart:convert';
import 'package:http/http.dart' as http;

final Map<String, String> headers = {
  'accept': '*/*',
  'content-type': 'application/json',
  'user-agent':
      'com.google.android.youtube/19.29.1 (Linux; U; Android 11) gzip',
  'referer': 'https://www.youtube.com/',
  'origin': 'https://www.youtube.com/',
};

final VISIONOS_CONTEXT = {
  'client': {
    'clientName': 'VISIONOS',
    'clientVersion': '1.02',
    'deviceMake': 'Apple',
    'deviceModel': 'RealityDevice17,1',
    'userAgent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15',
    'osName': 'visionOS',
    'osVersion': '26.5.23O471',
    'hl': 'en',
    'timeZone': 'UTC',
    'utcOffsetMinutes': 0,
  },
};

final ANDROID_VR_CONTEXT = {
  'client': {
    'clientName': 'ANDROID_VR',
    'clientVersion': '1.62.27',
    'deviceMake': 'Oculus',
    'deviceModel': 'Quest 3',
    'hl': 'en',
    'gl': 'US',
    'osName': 'Android',
    'osVersion': '12',
    'timeZone': 'UTC',
    'utcOffsetMinutes': 0,
  },
};

final ANDROID_MUSIC_CONTEXT = {
  'client': {
    'clientName': 'ANDROID_MUSIC',
    'clientVersion': '6.40.52',
    'androidSdkVersion': 34,
    'hl': 'en',
    'gl': 'US',
    'timeZone': 'UTC',
    'utcOffsetMinutes': 0,
  },
};

final IOS_CONTEXT = {
  'client': {
    'clientName': 'IOS',
    'clientVersion': '20.50.2',
    'deviceMake': 'Apple',
    'deviceModel': 'iPhone17,2',
    'hl': 'en',
    'gl': 'US',
    'osName': 'iPhone',
    'osVersion': '18.2.1',
    'timeZone': 'UTC',
    'userAgent':
        'com.google.ios.youtube/20.50.2 (iPhone17,2; U; CPU iOS 18_2_1 like Mac OS X;)',
    'utcOffsetMinutes': 0,
  },
};

final WEB_CONTEXT = {
  'client': {
    'clientName': 'WEB',
    'clientVersion': '2.20240828.00.00',
    'hl': 'en',
    'gl': 'US',
    'timeZone': 'UTC',
    'utcOffsetMinutes': 0,
  },
};

final TVHTML5_CONTEXT = {
  'client': {
    'clientName': 'TVHTML5',
    'clientVersion': '7.20240828.00.00',
    'hl': 'en',
    'gl': 'US',
    'timeZone': 'UTC',
    'utcOffsetMinutes': 0,
  },
};

const kPartIOS = "AIzaSyB-63vPrdThhKuerbB2N_l7Kwwcxj6yUAc";
const kPartAndroid = "AIzaSyAOghZGza2MQSZkY_zfZ370N-PUdXEo8AI";
const kPartWeb = "AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8";
const allKeys = [kPartAndroid, kPartIOS, kPartWeb];

const int maxInnerTubeOptions = 6;

// YouTube now rejects InnerTube `player` requests that lack a guest session
// token (playabilityStatus: LOGIN_REQUIRED, "Sign in to confirm you're not a
// bot"). A `visitorData` token bootstrapped from sw.js_data or visitor_id
// restores playback without login. It is bound to a session and reused across
// all client options.
String? _visitorData;

Future<String?> getVisitorData() async {
  if (_visitorData != null) return _visitorData;
  try {
    final ua = VISIONOS_CONTEXT['client']!['userAgent'] as String;
    final swResp = await http
        .get(
          Uri.parse('https://www.youtube.com/sw.js_data'),
          headers: {'User-Agent': ua, 'Content-Type': 'application/json'},
        )
        .timeout(const Duration(seconds: 6));
    if (swResp.statusCode == 200) {
      var body = swResp.body;
      if (body.startsWith(")]}'")) {
        body = body.substring(4);
      }
      final data = jsonDecode(body) as List<dynamic>;
      final vd = data[0][2][0][0][13] as String?;
      if (vd != null && vd.isNotEmpty) {
        _visitorData = vd;
        return vd;
      }
    }
  } catch (_) {}

  try {
    final response = await http
        .post(
          Uri.parse(
            "https://www.youtube.com/youtubei/v1/visitor_id?key=$kPartWeb&prettyPrint=false",
          ),
          headers: headers,
          body: jsonEncode({
            "context": {"client": WEB_CONTEXT["client"]},
          }),
        )
        .timeout(const Duration(seconds: 3));
    if (response.statusCode == 200) {
      final visitorData =
          (jsonDecode(response.body)["responseContext"] as Map?)?["visitorData"]
              as String?;
      if (visitorData != null && visitorData.isNotEmpty) {
        return visitorData;
      }
    }
  } catch (e) {
    // debugPrint("⚠️ [YtStreams] Failed to bootstrap visitorData: $e");
  }
  return null;
}

String getUrl(int option) => option == 0
    ? "https://www.youtube.com/youtubei/v1/player?prettyPrint=false"
    : "https://www.youtube.com/youtubei/v1/player?key=${allKeys[option % allKeys.length]}&prettyPrint=false";

Map<String, dynamic> getBody(int option, {String? visitorData}) {
  Map<String, dynamic> context;
  switch (option) {
    case 0:
      context = VISIONOS_CONTEXT;
      break;
    case 1:
      context = IOS_CONTEXT;
      break;
    case 2:
      context = ANDROID_VR_CONTEXT;
      break;
    case 3:
      context = ANDROID_MUSIC_CONTEXT;
      break;
    case 4:
      context = TVHTML5_CONTEXT;
      break;
    default:
      context = WEB_CONTEXT;
  }
  if (visitorData != null && visitorData.isNotEmpty) {
    final client = Map<String, Object>.from(context["client"] as Map);
    client["visitorData"] = visitorData;
    context["client"] = client;
  }
  return {"context": context};
}

enum YtAudioCodec { mp4a, opus }

class YtStreams {
  final bool playable;
  final List<Audio> audioFormats;
  YtStreams({required this.playable, required this.audioFormats});

  static Future<YtStreams?> fetch(String videoId, {int option = 0}) async {
    final visitorData = await getVisitorData();
    return fetchWithContext(videoId, visitorData, option);
  }

  static Future<YtStreams?> fetchWithContext(String videoId,
      String? visitorData, int option) async {
    final url = getUrl(option);
    final body = getBody(option, visitorData: visitorData);
    body['videoId'] = videoId;
    body['playbackContext'] = {
      'contentPlaybackContext': {'html5Preference': 'HTML5_PREF_WANTS'},
    };

    final reqHeaders = <String, String>{
      ...headers,
      if (body['context']?['client']?['userAgent'] is String)
        'user-agent': body['context']['client']['userAgent'] as String,
      if (visitorData != null && visitorData.isNotEmpty)
        'x-goog-visitor-id': visitorData,
    };

    // debugPrint('⚡ [YtStreams] Calling InnerTube option $option for $videoId');
    try {
      final response = await http
          .post(Uri.parse(url), headers: reqHeaders, body: jsonEncode(body))
          .timeout(const Duration(seconds: 6));

      // debugPrint('⚡ [YtStreams] Response status: ${response.statusCode}');
      if (response.statusCode == 200) {
        final res = jsonDecode(response.body);
        final status = res["playabilityStatus"]?["status"];
        // debugPrint('⚡ [YtStreams] playabilityStatus: $status');
        // Accept formats even when status is LOGIN_REQUIRED — YouTube often
        // still includes working streamingData in that case. Only reject
        // statuses that guarantee no usable streams.
        final rejected = const {
          'UNPLAYABLE',
          'ERROR',
          'CONTENT_CHECK_REQUIRED',
          'LIVE_STREAM_OFFLINE',
        };
        if (!rejected.contains(status)) {
          final result = YtStreams.fromJson(res);
          // debugPrint(
          //   '⚡ [YtStreams] Parsed playable audio formats count: ${result.audioFormats.length}',
          // );
          if (result.audioFormats.isNotEmpty) {
            return result;
          }
        }
      }
    } catch (e) {
      // debugPrint("⚠️ [YtStreams] InnerTube fetch error (option $option): $e");
    }

    if (option < maxInnerTubeOptions - 1) {
      // debugPrint(
      //   '⚡ [YtStreams] Retrying with next client option ${option + 1}...',
      // );
      return await fetchWithContext(videoId, visitorData, option + 1);
    }
    return null;
  }

  factory YtStreams.fromJson(dynamic json) {
    final streamingData = json["streamingData"];
    if (streamingData == null) {
      return YtStreams(playable: false, audioFormats: []);
    }
    final adaptiveFormats = streamingData["adaptiveFormats"] as List? ?? [];
    final availableAudioFormats = adaptiveFormats
        .where(
          (item) =>
              item['mimeType'] != null &&
              item['mimeType'].toString().contains("audio") &&
              item['url'] != null &&
              item['url'].toString().isNotEmpty,
        )
        .map((item) => Audio.fromJson(item))
        .toList();

    return YtStreams(
      playable: availableAudioFormats.isNotEmpty,
      audioFormats: availableAudioFormats,
    );
  }

  Audio get highestBitrateAudio => sortByBitrate[0];

  Audio get highestQualityAudio => audioFormats.lastWhere(
    (item) => item.itag == 251 || item.itag == 140,
    orElse: () => sortByBitrate.first,
  );

  Audio get highestBitrateMp4aAudio => audioFormats.lastWhere(
    (item) => item.itag == 140 || item.itag == 139,
    orElse: () => highestBitrateOpusAudio,
  );

  Audio get highestBitrateOpusAudio => audioFormats.lastWhere(
    (item) => item.itag == 251 || item.itag == 250,
    orElse: () => highestBitrateMp4aAudio,
  );

  Audio get lowQualityAudio => audioFormats.lastWhere(
    (item) => item.itag == 249 || item.itag == 139,
    orElse: () => audioFormats.last,
  );

  List<Audio> get sortByBitrate {
    final audioFormatsCopy = audioFormats.toList();
    audioFormatsCopy.sort(
      (audio1, audio2) => audio1.bitrate.compareTo(audio2.bitrate),
    );
    return audioFormatsCopy;
  }

  List<dynamic> get hmStreamingData {
    if (!playable) return [false, null, null];
    return [true, lowQualityAudio.url, highestQualityAudio.url];
  }
}

class Audio {
  final int itag;
  final YtAudioCodec audioCodec;
  final int bitrate;
  final int duration;
  final int size;
  final double loudnessDb;
  final String url;
  Audio({
    required this.itag,
    required this.audioCodec,
    required this.bitrate,
    required this.duration,
    required this.loudnessDb,
    required this.url,
    required this.size,
  });

  factory Audio.fromJson(dynamic json) => Audio(
    audioCodec: (json["mimeType"] as String).contains("mp4a")
        ? YtAudioCodec.mp4a
        : YtAudioCodec.opus,
    itag: json['itag'],
    duration: int.tryParse(json["approxDurationMs"]?.toString() ?? '') ?? 0,
    bitrate: json["bitrate"] is int
        ? json["bitrate"]
        : int.tryParse(json["bitrate"]?.toString() ?? '') ?? 0,
    loudnessDb: (json['loudnessDb'])?.toDouble() ?? 0.0,
    url: json['url'],
    size: int.tryParse(json["contentLength"]) ?? 0,
  );

  Map<String, dynamic> toJson() => {
    "itag": itag,
    "audioCodec": audioCodec.toString(),
    "bitrate": bitrate,
    "loudnessDb": loudnessDb,
    "url": url,
    "approxDurationMs": duration,
    "size": size,
  };
}
