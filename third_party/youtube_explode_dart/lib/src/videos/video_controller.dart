import 'dart:convert';

import 'package:meta/meta.dart';

import '../../youtube_explode_dart.dart';
import '../reverse_engineering/pages/watch_page.dart';
import '../reverse_engineering/player/player_response.dart';

@internal
class VideoController {
  @protected
  final YoutubeHttpClient httpClient;

  VideoController(this.httpClient);

  Future<PlayerResponse> getPlayerResponse(
      VideoId videoId, YoutubeApiClient client,
      {WatchPage? watchPage}) async {
    final payload = client.payload;
    assert(payload['context'] != null, 'client must contain a context');
    assert(payload['context']!['client'] != null,
        'client must contain a context.client');

    final userAgent = payload['context']!['client']!['userAgent'] as String?;
    final ytCfg = watchPage?.ytCfg;

    final body = {
      ...payload,
      'videoId': videoId.value,
      if (ytCfg?.containsKey('STS') ?? false)
        'playbackContext': {
          'contentPlaybackContext': {
            'html5Preference': 'HTML5_PREF_WANTS',
            'signatureTimestamp': ytCfg!['STS'].toString()
          }
        }
    };
    final clientName = payload['context']!['client']['clientName'];
    String? extractedVisitorData;
    if ((clientName == 'IOS' || clientName == 'VISIONOS') && ytCfg == null) {
      extractedVisitorData = await _extractVisitorData(httpClient, client);
      if (extractedVisitorData.isNotEmpty) {
        final clonedContext = Map<String, dynamic>.from(body['context']! as Map);
        final clonedClient =
            Map<String, dynamic>.from(clonedContext['client'] as Map);
        clonedClient['visitorData'] = extractedVisitorData;
        clonedContext['client'] = clonedClient;
        body['context'] = clonedContext;
      }
    }

    final content = await httpClient.postString(
      client.apiUrl,
      body: body,
      headers: {
        if (userAgent != null) 'User-Agent': userAgent,
        'X-Youtube-Client-Name': payload['context']!['client']!['clientName'],
        'X-Youtube-Client-Version':
            payload['context']!['client']!['clientVersion'],
        if (ytCfg != null)
          'X-Goog-Visitor-Id': ytCfg['INNERTUBE_CONTEXT']['client']
              ['visitorData']
        else if (extractedVisitorData != null)
          'X-Goog-Visitor-Id': extractedVisitorData,
        'Origin': 'https://www.youtube.com',
        'Sec-Fetch-Mode': 'navigate',
        'Content-Type': 'application/json',
        if (watchPage != null) 'Cookie': watchPage.cookieString,
        ...client.headers,
      },
    );
    return PlayerResponse.parse(content);
  }

  static String? sharedVisitorData;
  String? _visitorData;

  Future<String> _extractVisitorData(
      YoutubeHttpClient http, YoutubeApiClient client) async {
    if (_visitorData != null && _visitorData!.isNotEmpty) {
      return _visitorData!;
    }
    if (sharedVisitorData != null && sharedVisitorData!.isNotEmpty) {
      return _visitorData = sharedVisitorData!;
    }

    var response =
        await http.getString('https://www.youtube.com/sw.js_data', headers: {
      'User-Agent': client.payload['context']['client']['userAgent']!,
      'Content-Type': 'application/json',
    });

    if (response.startsWith(")]}'")) {
      response = response.substring(4);
    }

    final trimmed = response.trimLeft();
    if (!trimmed.startsWith('[')) {
      return '';
    }

    final data = json.decode(trimmed) as List<dynamic>;
    final value = data[0][2][0][0][13] as String;
    sharedVisitorData = value;
    return _visitorData = value;
  }
}
