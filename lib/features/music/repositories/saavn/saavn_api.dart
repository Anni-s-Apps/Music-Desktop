import 'dart:convert';
import 'dart:developer';
import 'package:http/http.dart';
import 'package:flutter/foundation.dart';
import 'package:desktop_music_player/features/music/repositories/saavn/format.dart';

class SaavnAPI {
  Map<String, String> headers = {};
  String baseUrl = 'www.jiosaavn.com';
  String apiStr = '/api.php?_format=json&_marker=0&api_version=4&ctx=web6dot0';
  Map<String, String> endpoints = {
    'homeData': '__call=webapi.getLaunchData',
    'topSearches': '__call=content.getTopSearches',
    'fromToken': '__call=webapi.get',
    'featuredRadio': '__call=webradio.createFeaturedStation',
    'artistRadio': '__call=webradio.createArtistStation',
    'entityRadio': '__call=webradio.createEntityStation',
    'radioSongs': '__call=webradio.getSong',
    'songDetails': '__call=song.getDetails',
    'playlistDetails': '__call=playlist.getDetails',
    'albumDetails': '__call=content.getAlbumDetails',
    'getResults': '__call=search.getResults',
    'albumResults': '__call=search.getAlbumResults',
    'artistResults': '__call=search.getArtistResults',
    'playlistResults': '__call=search.getPlaylistResults',
    'getReco': '__call=reco.getreco',
    'getAlbumReco': '__call=reco.getAlbumReco',
    'artistOtherTopSongs': '__call=search.artistOtherTopSongs',
  };

  Future<Response> getResponse(String params, {bool usev4 = false}) async {
    Uri url;
    String param = params;
    if (!usev4) {
      param.replaceAll('&api_version=4', '');
    }
    url = Uri.parse('https://$baseUrl$apiStr&$param');
    const String languageHeader = 'L=Hindi';
    headers = {
      'cookie': languageHeader,
      'Accept': 'application/json, text/plain, */*',
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/129.0.0.0 Safari/537.36',
    };
    try {
      return await get(url, headers: headers)
          .timeout(const Duration(seconds: 10));
    } catch (error) {
      return Response(
        jsonEncode({
          'status': 'failure',
          'error': error.toString(),
        }),
        404,
      );
    }
  }

  Future<Map> getRelated(String id) async {
    final String params = '${endpoints['getReco']}&pid=$id';
    final response = await getResponse(params, usev4: true);
    if (response.statusCode == 200) {
      final List getMain = json.decode(response.body);
      final List responseList = getMain;
      return {
        'songs': await formatSongsResponse(responseList, 'song'),
        'error': '',
        'total': responseList.length,
      };
    } else {
      return {
        'songs': List.empty(),
        'error': response.body,
        'total': 0,
      };
    }
  }

  Future<Map> getRelatedViaRadio(String id) async {
    try {
      final String encodedId = Uri.encodeComponent('["$id"]');
      final String params = 'entity_id=$encodedId&entity_type=song&${endpoints['entityRadio']}';
      debugPrint('👉 getRelatedViaRadio URL params: $params');
      final response1 = await getResponse(params, usev4: true);
      debugPrint('👉 response1 status: ${response1.statusCode}, body: ${response1.body}');
      if (response1.statusCode == 200) {
        final Map mainData1 = json.decode(response1.body) as Map;
        final String? stationId = mainData1['stationid']?.toString();
        if (stationId != null && stationId.isNotEmpty) {
          final String params2 = 'stationid=$stationId&count=15&${endpoints['radioSongs']}';
          debugPrint('👉 getRelatedViaRadio params2: $params2');
          final response2 = await getResponse(params2, usev4: true);
          debugPrint('👉 response2 status: ${response2.statusCode}, body: ${response2.body}');
          if (response2.statusCode == 200) {
            final dynamic decodedBody = json.decode(response2.body);
            List responseList = [];
            if (decodedBody is Map) {
              if (decodedBody.containsKey('songs')) {
                responseList = decodedBody['songs'] as List;
              } else {
                final dynamic possibleList = decodedBody['data'] ?? decodedBody['results'];
                if (possibleList is List) {
                  responseList = possibleList;
                }
              }
            } else if (decodedBody is List) {
              responseList = decodedBody;
            }
            
            if (responseList.isNotEmpty) {
              return {
                'songs': await formatSongsResponse(responseList, 'song'),
                'error': '',
                'total': responseList.length,
              };
            }
          }
        }
      }
    } catch (e) {
      log('Error in getRelatedViaRadio: $e');
    }
    return {
      'songs': List.empty(),
      'error': 'Failed to fetch radio songs',
      'total': 0,
    };
  }

  Future<Map> querySongsSearch(String queryText, {int maxResults = 5}) async {
    final String apiUrl =
        "https://www.jiosaavn.com/api.php?p=1&q=${queryText.replaceAll(' ', '+')}&_format=json&_marker=0&ctx=wap6dot0&n=$maxResults&__call=search.getResults";

    try {
      final response = await get(Uri.parse(apiUrl))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final Map results = json.decode(response.body) as Map;
        final List getMain = results["results"];
        return {
          "songs":
              await formatSongsResponse(getMain, "song").then((value) => value),
          "error": ""
        };
      }
    } catch (e) {
      log('Error in querySongsSearch: $e');
    }
    return {"no": "error"};
  }

  Future<Map> getSongFromToken(
    String token,
    String type, {
    int n = 10,
    int p = 1,
  }) async {
    if (n == -1) {
      final String params =
          "token=$token&type=$type&n=5&p=$p&${endpoints['fromToken']}";
      try {
        final res = await getResponse(params);
        if (res.statusCode == 200) {
          final Map getMain = json.decode(res.body) as Map;
          final String count = getMain['list_count'].toString();
          final String params2 =
              "token=$token&type=$type&n=$count&p=$p&${endpoints['fromToken']}";
          final res2 = await getResponse(params2);
          if (res2.statusCode == 200) {
            final Map getMain2 = json.decode(res2.body) as Map;
            if (type == 'album' || type == 'playlist') return getMain2;
            final List responseList = getMain2['songs'] as List;
            return {
              'songs': responseList,
              'title': getMain2['title'],
            };
          }
        }
      } catch (e) {
        log('Error in getSongFromToken with -1: $e');
      }
      return {'songs': List.empty()};
    } else {
      final String params =
          "token=$token&type=$type&n=$n&p=$p&${endpoints['fromToken']}";
      try {
        final res = await getResponse(params);
        if (res.statusCode == 200) {
          final Map getMain = json.decode(res.body) as Map;
          if (getMain['status'] == 'failure') {
            log('Error in getSongFromToken response: $getMain');
            return {'songs': List.empty()};
          }
          if (type == 'album' || type == 'playlist') {
            return getMain;
          }
          if (type == 'show') {
            final List responseList = getMain['episodes'] as List;
            return {
              'songs': responseList,
            };
          }
          if (type == 'mix') {
            final List responseList = getMain['list'] as List;
            return {
              'songs': responseList,
            };
          }
          final List responseList = getMain['songs'] as List;
          return {
            'songs': responseList,
            'title': getMain['title'],
          };
        }
      } catch (e) {
        log('Error in getSongFromToken: $e');
      }
      return {'songs': List.empty()};
    }
  }

  Future<List<Map>> fetchSearchResults(String searchQuery) async {
    final Map<String, List> result = {};
    final Map<int, String> position = {};
    List searchedAlbumList = [];
    List searchedPlaylistList = [];
    List searchedArtistList = [];
    List searchedTopQueryList = [];

    final String params =
        '__call=autocomplete.get&cc=in&includeMetaTags=1&query=$searchQuery';

    final res = await getResponse(params, usev4: false);
    try {
      if (res.statusCode == 200) {
        final getMain = json.decode(res.body);
        final List albumResponseList = getMain['albums']['data'] as List;
        position[getMain['albums']['position'] as int] = 'Albums';

        final List playlistResponseList = getMain['playlists']['data'] as List;
        position[getMain['playlists']['position'] as int] = 'Playlists';

        final List artistResponseList = getMain['artists']['data'] as List;
        position[getMain['artists']['position'] as int] = 'Artists';

        final List topQuery = getMain['topquery']['data'] as List;

        searchedAlbumList =
            await formatAlbumResponse(albumResponseList, 'album');
        if (searchedAlbumList.isNotEmpty) {
          result['Albums'] = searchedAlbumList;
        }

        searchedPlaylistList = await formatAlbumResponse(
          playlistResponseList,
          'playlist',
        );
        if (searchedPlaylistList.isNotEmpty) {
          result['Playlists'] = searchedPlaylistList;
        }

        searchedArtistList = await formatAlbumResponse(
          artistResponseList,
          'artist',
        );
        if (searchedArtistList.isNotEmpty) {
          result['Artists'] = searchedArtistList;
        }

        if (topQuery.isNotEmpty &&
            (topQuery[0]['type'] != 'playlist' ||
                topQuery[0]['type'] == 'artist' ||
                topQuery[0]['type'] == 'album')) {
          position[getMain['topquery']['position'] as int] = 'Top Result';
          position[getMain['songs']['position'] as int] = 'Songs';

          switch (topQuery[0]['type'] as String) {
            case 'artist':
              searchedTopQueryList =
                  await formatAlbumResponse(topQuery, 'artist');
              break;
            case 'album':
              searchedTopQueryList =
                  await formatAlbumResponse(topQuery, 'album');
              break;
            case 'playlist':
              searchedTopQueryList =
                  await formatAlbumResponse(topQuery, 'playlist');
              break;
            default:
              break;
          }
          if (searchedTopQueryList.isNotEmpty) {
            result['Top Result'] = searchedTopQueryList;
          }
        } else {
          if (topQuery.isNotEmpty && topQuery[0]['type'] == 'song') {
            position[getMain['topquery']['position'] as int] = 'Songs';
          } else {
            position[getMain['songs']['position'] as int] = 'Songs';
          }
        }
      }
    } catch (e) {
      log('Failed to fetch data - $e');
    }
    return [result, position];
  }

  Future<Map> fetchSongSearchResults({
    required String searchQuery,
    int count = 20,
    int page = 1,
  }) async {
    final String params =
        "p=$page&q=$searchQuery&n=$count&${endpoints['getResults']}";

    try {
      final res = await getResponse(params, usev4: true);
      if (res.statusCode == 200) {
        final Map getMain = json.decode(res.body) as Map;
        final List responseList = getMain['results'] as List;
        if (responseList.isNotEmpty) {
          debugPrint('👉 ALL KEYS IN RAW MATCH: ${responseList[0].keys.toList()}');
          if (responseList[0]['more_info'] != null) {
            debugPrint('👉 ALL KEYS IN MORE_INFO: ${responseList[0]['more_info'].keys.toList()}');
          }
        }
        return {
          'songs': await formatSongsResponse(responseList, 'song'),
          'error': '',
        };
      } else {
        return {
          'songs': List.empty(),
          'error': res.body,
        };
      }
    } catch (e) {
      log('Error in fetchSongSearchResults: $e');
      return {
        'songs': List.empty(),
        'error': e,
      };
    }
  }

  Future<List> getTopSearches() async {
    try {
      final response = await get(Uri.parse(
          "https://www.jiosaavn.com/api.php?__call=content.getTopSearches"))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        return json.decode(response.body) as List;
      } else {
        log("Request failed with status: ${response.statusCode}");
      }
    } catch (e) {
      log("Error in getTopSearches: $e");
    }
    return ["error"];
  }

  Future<Map> fetchTrendingSongs() async {
    final param =
        '${endpoints['fromToken']!}&token=VuJUPQ9ch77bB%2CU5Yp5iAA__&type=playlist&n=20&p=1';
    final response = await getResponse(param, usev4: true);
    if (response.statusCode == 200) {
      final Map getMain = json.decode(response.body) as Map;
      final List responseList = getMain['list'] as List? ?? [];
      final songs = await formatSongsResponse(responseList, 'song');
      return {
        'songs': songs,
        'error': '',
      };
    } else {
      log("Trending fetch failed: ${response.statusCode}");
      return {
        'songs': List.empty(),
        'error': response.body,
      };
    }
  }

  Future<List> fetchAlbumResults(String searchQuery, {int page = 1, int count = 20}) async {
    final param = '__call=search.getAlbumResults&q=$searchQuery&p=$page&n=$count';
    final response = await getResponse(param);
    if (response.statusCode == 200) {
      final Map getMain = json.decode(response.body) as Map;
      final List responseList = (getMain['results'] as List?) ?? [];
      return await formatAlbumResponse(responseList, 'albumSearched');
    } else {
      log("Request failed with status: ${response.statusCode}");
      return [];
    }
  }

  Future<List> fetchArtistResults(String searchQuery, {int page = 1, int count = 20}) async {
    final param = '${endpoints['artistResults']!}&q=$searchQuery&p=$page&n=$count';
    final response = await getResponse(param);
    if (response.statusCode == 200) {
      final Map getMain = json.decode(response.body) as Map;
      final List responseList = (getMain['results'] as List?) ?? [];
      return await formatAlbumResponse(responseList, 'artist');
    } else {
      log("Request failed with status: ${response.statusCode}");
      return [];
    }
  }

  Future<List> fetchPlaylistResults(String searchQuery, {int page = 1, int count = 20}) async {
    final param = '${endpoints['playlistResults']!}&q=$searchQuery&p=$page&n=$count';
    final response = await getResponse(param);
    if (response.statusCode == 200) {
      final Map getMain = json.decode(response.body) as Map;
      final List responseList = (getMain['results'] as List?) ?? [];
      return await formatAlbumResponse(responseList, 'playlist');
    } else {
      log("Request failed with status: ${response.statusCode}");
      return [];
    }
  }

  Future<Map<String, dynamic>> fetchAlbumDetails(String token) async {
    final param = '${endpoints['fromToken']!}&token=$token&type=album';
    final response = await getResponse(param, usev4: true);
    if (response.statusCode == 200) {
      final Map getMain = json.decode(response.body) as Map;
      final List responseList = getMain['list'] as List;
      final Map albumDetails = await formatSearchedAlbumResponse(
        getMain,
      );
      final List songs = await formatSongsResponse(responseList, 'song');
      return {
        'albumDetails': albumDetails,
        'songs': songs,
      };
    } else {
      log("Request failed with status: ${response.statusCode}");
      return {
        'albumDetails': {"error": "error"},
        'songs': List.empty(),
      };
    }
  }

  Future<Map<String, dynamic>> fetchArtistDetails(
    String token, {
    int ns = 50,
    int na = 50,
    int p = 0,
    bool loadMore = false,
  }) async {
    final param =
        '${endpoints['fromToken']!}&token=$token&type=artist&p=$p&n_song=$ns&n_album=$na&sub_type=&category=&sort_order=&includeMetaTags=0';

    final response = await getResponse(param, usev4: true);
    if (response.statusCode == 200) {
      final Map getMain = json.decode(response.body) as Map;

      final List responseList = getMain['topSongs'] as List;
      final Map artistDetails = await formatSingleArtistResponse(getMain);
      final List songs = await formatSongsResponse(responseList, 'song');
      final List albumResponseList = getMain['topAlbums'] as List;
      final List albums =
          await formatAlbumResponse(albumResponseList, 'albumSearched');
      // Extra artist-page data (bio, followers, singles, playlists, similar
      // artists, social links). Additive keys; the raw payload is kept so the
      // About tab can read every real field Saavn returned.
      List singles = const [], latest = const [], similar = const [], playlists = const [];
      try {
        List listOf(String key) => (getMain[key] is List) ? (getMain[key] as List) : const [];
        singles = await formatAlbumResponse(listOf('singles'), 'albumSearched');
        latest = await formatAlbumResponse(listOf('latest_release'), 'albumSearched');
        similar = await formatAlbumResponse(listOf('similarArtists'), 'artist');
        playlists = await formatAlbumResponse(
          [...listOf('dedicated_artist_playlist'), ...listOf('featured_artist_playlist')],
          'playlist',
        );
      } catch (e) {
        log('Error formatting extra artist data: $e');
      }
      return {
        'artistDetails': artistDetails,
        'songs': songs,
        'albums': albums,
        'singles': singles,
        'latestRelease': latest,
        'similarArtists': similar,
        'playlists': playlists,
        'raw': getMain,
      };
    } else {
      log("Request failed with status: ${response.statusCode}");
      return {
        'artistDetails': {"error": "error"},
        'songs': List.empty(),
      };
    }
  }

  Future<Map<String, dynamic>> fetchPlaylistDetails(
    String token, {
    int n = 100,
    int p = 1,
  }) async {
    final param =
        '${endpoints['fromToken']!}&token=$token&type=playlist&n=$n&p=$p';
    final response = await getResponse(param, usev4: true);
    if (response.statusCode == 200) {
      final Map getMain = json.decode(response.body) as Map;
      final List responseList = getMain['list'] as List;
      final Map playlistDetails = await formatSinglePlaylistResponse(
        getMain,
      );
      final List songs = await formatSongsResponse(responseList, 'song');
      return {
        'playlistDetails': playlistDetails,
        'songs': songs,
      };
    } else {
      log("Request failed with status: ${response.statusCode}");
      return {
        'playlistDetails': {"error": "error"},
        'songs': List.empty(),
      };
    }
  }

  Future<Map?> fetchSongDetails(String id) async {
    try {
      final String params = '${endpoints['songDetails']!}&pids=$id';
      final response = await getResponse(params, usev4: true);
      if (response.statusCode == 200) {
        final List getMain = json.decode(response.body);
        if (getMain.isNotEmpty) {
          return await formatSingleSongResponse(getMain[0] as Map);
        }
      }
    } catch (e) {
      log('Error in fetchSongDetails: $e');
    }
    return null;
  }
}
