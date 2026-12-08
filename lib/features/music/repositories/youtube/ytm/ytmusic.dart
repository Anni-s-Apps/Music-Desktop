library;

import 'dart:developer';
import './mixins/browsing.dart';
import './mixins/library.dart';
import './mixins/search.dart';
import './yt_service_provider.dart';

class YTMusic extends YTMusicServices
    with BrowsingMixin, LibraryMixin, SearchMixin {
  static YTMusic? _instance;
  YTMusic._();

  factory YTMusic() {
    _instance ??= YTMusic._();
    return _instance!;
  }

  Future<List<Map>> getRelatedSongs(String videoId) async {
    final relatedSongs = await super.getNextSongList(
      videoId: videoId,
      radio: true,
    );
    List<Map> songs = [];
    for (var item in relatedSongs) {
      try {
        songs.add({
          "title": item["title"],
          "album": item["album"]?["name"] ?? "Unknown",
          "artists": item["artists"] != null
              ? item["artists"].map((e) => e["name"]).toList().join(", ")
              : "Unknown",
          "videoId": item["videoId"],
          "thumbnail": item["thumbnails"].first["url"],
          "duration": item["duration"],
          "type": item["type"],
          "artist_map": item['artists'],
          "perma_url": "https://music.youtube.com/watch?v=${item["videoId"]}",
          "subtitle": item["subtitle"],
        });
      } catch (e) {
        log(e.toString(), name: "YTMusic");
      }
    }
    return songs;
  }

  Future<Map?> getHomeSongs() async {
    final year = DateTime.now().year;
    final searchResults = await super.search(
      "top songs $year india",
      filter: 'songs',
    );
    Map? results;
    try {
      if (searchResults["sections"].isEmpty) return null;
      final content = searchResults["sections"].first["contents"];
      List<Map> songs = [];
      for (var item in content) {
        if (item['videoId'] == null) continue;
        try {
          songs.add({
            "title": item["title"],
            "album": item["album"]?["name"] ?? "Unknown",
            "artists": item["artists"] != null
                ? item["artists"].map((e) => e["name"]).toList().join(", ")
                : (item["subtitle"] ?? "Unknown"),
            "artists_map": item["artists"] ?? [],
            "videoId": item["videoId"],
            "thumbnail": item["thumbnails"] != null
                ? (item["thumbnails"] is List
                      ? item["thumbnails"].first["url"]
                      : item["thumbnails"])
                : "",
            "duration": item["duration"],
            "type": item["type"],
            "perma_url": "https://music.youtube.com/watch?v=${item["videoId"]}",
            "subtitle": item["subtitle"],
          });
        } catch (_) {}
        if (songs.length >= 20) break;
      }
      results = {"songs": songs};
    } catch (e) {
      log(e.toString(), name: "YTMusic");
      results = null;
    }
    return results;
  }

  Future<Map?> getPlaylistFull(String playlistId) async {
    try {
      final playlistDetails = await super.getPlaylistSongs(playlistId);

      final List<Map> songs = [];
      for (var item in playlistDetails) {
        if (item['videoId'] == null) continue;
        try {
          songs.add({
            "title": item["title"] ?? "",
            "album": item["album"]?["name"] ?? "Unknown",
            "artists": item["artists"] != null
                ? (item["artists"] is List
                    ? (item["artists"] as List).map((e) => e["name"]).toList().join(", ")
                    : item["artists"].toString())
                : (item["subtitle"] ?? "Unknown"),
            "videoId": item["videoId"],
            "thumbnail": (item["thumbnails"] != null &&
                    (item["thumbnails"] as List).isNotEmpty)
                ? (item["thumbnails"] is List
                    ? item["thumbnails"].first["url"]
                    : item["thumbnails"])
                : "",
            "duration": item["duration"],
            "type": item["type"],
            "perma_url": "https://music.youtube.com/watch?v=${item["videoId"]}",
            "subtitle": item["subtitle"],
          });
        } catch (e) {
          log(e.toString(), name: "YTMusic");
        }
      }
      return {
        "playlistId": playlistId,
        "perma_url": "https://music.youtube.com/playlist?list=$playlistId",
        "songs": songs,
      };
    } catch (e) {
      log("Error in getPlaylistFull: $e", name: "YTMusic");
      return null;
    }
  }

  Future<Map?> getAlbumFull(String browseId) async {
    try {
      final cleanBrowseId = (browseId.startsWith("OLAK") || browseId.startsWith("PL"))
          ? (browseId.startsWith("VL") ? browseId : "VL$browseId")
          : browseId;
      final albumDetails = await super.browse(body: {"browseId": cleanBrowseId});

      final header = albumDetails["header"];
      Map<String, dynamic> results = {
        "title": header?["title"] ?? "",
        "subtitle": header?["subtitle"] ?? "",
        "secondSubtitle": header?["secondSubtitle"] ?? "",
        "thumbnails": header?["thumbnails"],
        "playlistId": header?["playlistId"] ?? browseId,
        "browseId": browseId,
        "perma_url": header?["playlistId"] != null
            ? "https://music.youtube.com/playlist?list=${header!["playlistId"]}"
            : "https://music.youtube.com/playlist?list=$browseId",
        "artists": header?["artists"] != null
            ? (header!["artists"] as List)
                  .map((e) => e["name"])
                  .toList()
                  .join(", ")
            : "Unknown",
      };

      List<Map> songs = [];
      final albumThumb =
          (header?["thumbnails"] as List?)?.isNotEmpty == true
          ? header!["thumbnails"].last["url"] as String
          : "";
      if (albumDetails["sections"] != null &&
          (albumDetails["sections"] as List).isNotEmpty) {
        for (var item in albumDetails["sections"].first["contents"]) {
          try {
            if (item["videoId"] == null) continue;
            final thumbList = item["thumbnails"] as List?;
            final thumbUrl = (thumbList != null && thumbList.isNotEmpty)
                ? thumbList.last["url"] as String
                : albumThumb;
            songs.add({
              "title": item["title"] ?? "",
              "subtitle": item["subtitle"],
              "album": header?["title"] ?? "Unknown",
              "videoId": item["videoId"],
              "type": item["type"],
              "duration": item["duration"],
              "artists": item["artists"] != null
                  ? (item["artists"] is List
                      ? (item["artists"] as List).map((e) => e["name"]).toList().join(", ")
                      : item["artists"].toString())
                  : (header?["artists"] != null
                      ? (header!["artists"] as List).map((e) => e["name"]).toList().join(", ")
                      : "Unknown"),
              "thumbnail": thumbUrl,
              "perma_url": "https://music.youtube.com/watch?v=${item["videoId"]}",
            });
          } catch (e) {
            log(e.toString(), name: "YTMusic");
          }
        }
      }
      results["songs"] = songs;

      // If browse sections did not return songs, fallback to getPlaylistFull
      if (songs.isEmpty) {
        final plRes = await getPlaylistFull(browseId);
        if (plRes != null && (plRes["songs"] as List?)?.isNotEmpty == true) {
          results["songs"] = plRes["songs"];
          if (results["title"] == "" && plRes["title"] != null) {
            results["title"] = plRes["title"];
          }
        }
      }

      return results;
    } catch (e) {
      log("Error in getAlbumFull: $e", name: "YTMusic");
      try {
        return await getPlaylistFull(browseId);
      } catch (_) {
        return null;
      }
    }
  }

  Future<Map?> getArtistDetails(String browseId) async {
    try {
      final artistDetails = await super.browse(body: {"browseId": browseId});

      final header = artistDetails["header"];
      return {
        "title": header != null ? header["title"] : null,
        "subtitle": header != null ? header["subtitle"] : null,
        "description": header != null ? header["description"] : null,
        "thumbnail":
            (header != null &&
                header["thumbnails"] != null &&
                (header["thumbnails"] as List).isNotEmpty)
            ? header["thumbnails"].first["url"]
            : null,
        "playlistId": header != null ? header["playlistId"] : null,
        "channelId": header != null ? header["channelId"] : null,
        "browseId": browseId,
        "perma_url": (header != null && header["channelId"] != null)
            ? "https://music.youtube.com/channel/${header["channelId"]}"
            : "https://music.youtube.com/channel/$browseId",
      };
    } catch (e) {
      log(e.toString(), name: "YTMusic");
    }
    return null;
  }

  Future<Map?> getArtistFull(String browseId) async {
    try {
      final artistDetails = await super.browse(body: {"browseId": browseId});

      final header = artistDetails["header"];
      Map<String, dynamic> results = {
        "title": header != null ? header["title"] : null,
        "subtitle": header != null ? header["subtitle"] : null,
        "description": header != null ? header["description"] : null,
        "thumbnail":
            (header != null &&
                header["thumbnails"] != null &&
                (header["thumbnails"] as List).isNotEmpty)
            ? header["thumbnails"].first["url"]
            : null,
        "playlistId": header != null ? header["playlistId"] : null,
        "channelId": header != null ? header["channelId"] : null,
        "browseId": browseId,
        "perma_url": (header != null && header["channelId"] != null)
            ? "https://music.youtube.com/channel/${header["channelId"]}"
            : "https://music.youtube.com/channel/$browseId",
        // Extra artist-page data (all real fields of the YouTube Music page).
        "subscribers": header != null ? header["subscribers"] : null,
        "monthlyListeners": header != null ? header["monthlyListeners"] : null,
        "extraSections": ytmArtistExtraSections(artistDetails["sections"] as List?),
      };

      String? songListId;
      try {
        final sections = artistDetails["sections"] as List?;
        if (sections != null) {
          for (var item in sections) {
            if (item["title"] == "Top songs" || item["title"] == "Songs") {
              if (item["contents"] != null &&
                  (item["contents"] as List).isNotEmpty) {
                List<Map> directSongs = [];
                for (var songItem in item["contents"]) {
                  try {
                    directSongs.add({
                      "title": songItem["title"] ?? "",
                      "album": songItem["album"] != null
                          ? songItem["album"]["name"]
                          : "Unknown",
                      "artists": songItem["artists"] != null
                          ? (songItem["artists"] as List)
                                .map((e) => e["name"])
                                .join(", ")
                          : (results["title"] ?? "Unknown"),
                      "videoId": songItem["videoId"] ?? "",
                      "thumbnail":
                          (songItem["thumbnails"] != null &&
                              (songItem["thumbnails"] as List).isNotEmpty)
                          ? songItem["thumbnails"].first["url"]
                          : "",
                      "duration": songItem["duration"],
                      "type": songItem["type"],
                      "perma_url":
                          "https://music.youtube.com/watch?v=${songItem["videoId"]}",
                    });
                  } catch (_) {}
                }
                if (directSongs.isNotEmpty) {
                  results["songs"] = directSongs;
                }
              }
              if (item["trailing"] != null &&
                  item["trailing"]["endpoint"] != null) {
                songListId = item["trailing"]["endpoint"]["browseId"];
              }
              break;
            }
          }
        }
      } catch (e) {
        log(e.toString(), name: "YTMusic");
      }

      if (songListId != null) {
        try {
          final songs = await super.browse(body: {"browseId": songListId});
          List<Map> songsList = [];
          if (songs["sections"] != null &&
              (songs["sections"] as List).isNotEmpty) {
            final contents = songs["sections"].first["contents"] as List?;
            if (contents != null) {
              for (var item in contents) {
                try {
                  songsList.add({
                    "title": item["title"],
                    "album": item["album"] != null
                        ? item["album"]["name"]
                        : "Unknown",
                    "artists": item["artists"] != null
                        ? item["artists"]
                              .map((e) => e["name"])
                              .toList()
                              .join(", ")
                        : "Unknown",
                    "artists_map": item["artists"] != null
                        ? item["artists"]
                              .map(
                                (e) => {
                                  "name": e["name"],
                                  "browseId": e["endpoint"] != null
                                      ? e["endpoint"]["browseId"]
                                      : null,
                                },
                              )
                              .toList()
                        : [],
                    "videoId": item["videoId"],
                    "thumbnail":
                        (item["thumbnails"] != null &&
                            (item["thumbnails"] as List).isNotEmpty)
                        ? item["thumbnails"].first["url"]
                        : "",
                    "duration": item["duration"],
                    "type": item["type"],
                    "perma_url":
                        "https://music.youtube.com/watch?v=${item["videoId"]}",
                  });
                } catch (e) {
                  log(e.toString(), name: "YTMusic");
                }
              }
              results["songs"] = songsList;
            }
          }
        } catch (e) {
          log("Error browsing songListId: $e", name: "YTMusic");
        }
      }

      String? albumListId;
      List<Map> directAlbums = [];
      try {
        final sections = artistDetails["sections"] as List?;
        if (sections != null) {
          for (var item in sections) {
            final title = item["title"].toString();
            if (title.contains("Albums") ||
                title.contains("Singles") ||
                title.contains("EPs")) {
              if (item["contents"] != null &&
                  (item["contents"] as List).isNotEmpty) {
                for (var albumItem in item["contents"]) {
                  try {
                    final albumThumbs = albumItem["thumbnails"] as List?;
                    final thumbUrl = (albumThumbs != null && albumThumbs.isNotEmpty)
                        ? albumThumbs.first["url"] as String
                        : "";
                    final bId = (albumItem["endpoint"] != null && albumItem["endpoint"]["browseId"] != null)
                        ? albumItem["endpoint"]["browseId"].toString()
                        : (albumItem["browseId"]?.toString() ?? "");
                    if (bId.isNotEmpty) {
                      directAlbums.add({
                        "title": albumItem["title"] ?? "",
                        "artists": results["title"] ?? "",
                        "thumbnail": thumbUrl,
                        "type": albumItem["type"] ?? "album",
                        "browseId": bId,
                        "perma_url": "https://music.youtube.com/browse/$bId",
                        "subtitle": albumItem["subtitle"] ?? "",
                      });
                    }
                  } catch (_) {}
                }
              }
              if (item["trailing"] != null &&
                  item["trailing"]["endpoint"] != null) {
                albumListId = item["trailing"]["endpoint"]["browseId"];
                break;
              }
            }
          }
        }
        if (directAlbums.isNotEmpty) {
          results["albums"] = directAlbums;
        }
      } catch (e) {
        log(e.toString(), name: "YTMusic");
      }

      if (albumListId != null) {
        try {
          final albums = await super.browse(body: {"browseId": albumListId});
          List<Map> albumsList = [];
          if (albums["sections"] != null &&
              (albums["sections"] as List).isNotEmpty) {
            final contents = albums["sections"].first["contents"] as List?;
            if (contents != null) {
              for (var item in contents) {
                try {
                  albumsList.add({
                    "title": item["title"],
                    "artists":
                        (albums['header'] != null &&
                            albums['header']['title'] != null)
                        ? albums['header']['title']
                        : "",
                    "thumbnail":
                        (item["thumbnails"] != null &&
                            (item["thumbnails"] as List).isNotEmpty)
                        ? item["thumbnails"].first["url"]
                        : "",
                    "type": item["type"],
                    "browseId": (item["endpoint"] != null)
                        ? item["endpoint"]["browseId"]
                        : "",
                    "perma_url": (item["endpoint"] != null)
                        ? "https://music.youtube.com/browse/${item["endpoint"]["browseId"]}"
                        : "",
                    "subtitle": item["subtitle"],
                  });
                } catch (e) {
                  log(e.toString(), name: "YTMusic");
                }
              }
              if (albumsList.isNotEmpty) {
                results["albums"] = albumsList;
              }
            }
          }
        } catch (e) {
          log("Error browsing albumListId: $e", name: "YTMusic");
        }
      }

      return results;
    } catch (e) {
      log("Error in getArtistFull: $e", name: "YTMusic");
    }
    return null;
  }

  Future<Map?> searchYtm(String query, {String? type, String? continuation}) async {
    try {
      final searchResults = await super.search(
        query,
        filter: type,
        additionalParams: continuation ?? '',
      );

      if (searchResults["sections"] == null ||
          (searchResults["sections"] as List).isEmpty) {
        return null;
      }

      final sections = searchResults["sections"] as List;

      String getThumbUrl(dynamic thumbsObj) {
        if (thumbsObj == null) return '';
        if (thumbsObj is String) return thumbsObj;
        if (thumbsObj is List && thumbsObj.isNotEmpty) {
          final first = thumbsObj.first;
          if (first is String) return first;
          if (first is Map) return first['url']?.toString() ?? '';
        }
        if (thumbsObj is Map) {
          return thumbsObj['url']?.toString() ?? '';
        }
        return '';
      }

      String getArtists(dynamic artistsObj, dynamic subtitleObj) {
        if (artistsObj != null && artistsObj is List) {
          final names = artistsObj
              .map((e) => e is Map ? (e['name'] ?? '') : e.toString())
              .where((n) => n.toString().isNotEmpty)
              .join(', ');
          if (names.isNotEmpty) return names;
        }
        return subtitleObj?.toString() ?? 'Unknown';
      }

      // Handle type == null (Search All)
      if (type == null) {
        List<Map<String, dynamic>> songs = [];
        List<Map<String, dynamic>> artists = [];
        List<Map<String, dynamic>> albums = [];
        List<Map<String, dynamic>> playlists = [];

        for (var sec in sections) {
          final contents = sec["contents"] as List? ?? [];
          for (var item in contents) {
            final itemType = (item["type"] ?? "").toString().toUpperCase();
            final title = item["title"] ?? "";
            if (title.toString().isEmpty) continue;

            final thumbnail = getThumbUrl(item["thumbnails"]);
            final artistsStr = getArtists(item["artists"], item["subtitle"]);

            if (itemType == "SONG" ||
                itemType == "VIDEO" ||
                item["videoId"] != null) {
              final albumName = item["album"] is String
                  ? item["album"]
                  : (item["album"]?["name"] ?? item["albumName"] ?? "");
              final albumId = item["albumId"] ?? item["album_id"] ?? "";
              songs.add({
                "title": title,
                "album": albumName,
                "albumId": albumId,
                "album_id": albumId,
                "artists": artistsStr,
                "videoId": item["videoId"] ?? "",
                "thumbnail": thumbnail,
                "duration": item["duration"] ?? "",
                "type": "song",
              });
            } else if (itemType == "ARTIST") {
              artists.add({
                "title": title,
                "subtitle": item["subtitle"] ?? "",
                "thumbnail": thumbnail,
                "browseId": item["endpoint"]?["browseId"] ?? "",
                "type": "artist",
              });
            } else if (itemType == "ALBUM") {
              albums.add({
                "title": title,
                "artists": artistsStr,
                "thumbnail": thumbnail,
                "type": "album",
                "browseId": item["endpoint"]?["browseId"] ?? "",
              });
            } else if (itemType == "PLAYLIST") {
              playlists.add({
                "title": title,
                "subtitle": item["subtitle"] ?? "",
                "thumbnail": thumbnail,
                "playlistId": item["playlistId"] ?? "",
                "type": "playlist",
              });
            }
          }
        }

        return {
          "songs": songs,
          "artists": artists,
          "albums": albums,
          "playlists": playlists,
        };
      }

      // For specific filter sections (e.g. songs, videos, albums, etc.)
      List<Map<String, dynamic>> itemsList = [];
      for (var sec in sections) {
        final content = sec["contents"] as List? ?? [];
        for (var item in content) {
          try {
            final thumbnail = getThumbUrl(item["thumbnails"]);
            final artistsStr = getArtists(item["artists"], item["subtitle"]);

            final albumName = item["album"] is String
                ? item["album"]
                : (item["album"]?["name"] ?? item["albumName"] ?? "");
            final albumId = item["albumId"] ?? item["album_id"] ?? "";

            final bId = (item["endpoint"]?["browseId"] ?? item["browseId"] ?? "").toString();
            String playlistId = (item["playlistId"] ?? "").toString();
            if (playlistId.isEmpty && bId.isNotEmpty) {
              if (bId.startsWith("VL")) {
                playlistId = bId.substring(2);
              } else if (bId.startsWith("PL") || bId.startsWith("RDAMPL") || bId.startsWith("RD")) {
                playlistId = bId;
              }
            }

            itemsList.add({
              "title": item["title"] ?? "Unknown",
              "album": albumName,
              "albumId": albumId,
              "album_id": albumId,
              "artists": artistsStr,
              "videoId": item["videoId"] ?? "",
              "playlistId": playlistId.isNotEmpty ? playlistId : (item["playlistId"] ?? ""),
              "id": playlistId.isNotEmpty ? playlistId : (item["id"] ?? (item["videoId"] ?? bId)),
              "browseId": bId,
              "thumbnail": thumbnail,
              "image": thumbnail,
              "duration": item["duration"] ?? "",
              "type": type,
              "subtitle": item["subtitle"] ?? "",
            });
          } catch (e) {
            log("Error parsing search item: $e", name: "YTMusic");
          }
        }
      }

      if (type == "songs" || type == "videos") {
        return {
          "continuation": searchResults["continuation"],
          "songs": itemsList,
          "videos": itemsList,
        };
      } else if (type == "artists") {
        return {
          "continuation": searchResults["continuation"],
          "artists": itemsList,
        };
      } else if (type == "albums") {
        return {
          "continuation": searchResults["continuation"],
          "albums": itemsList,
        };
      } else if (type == "podcasts") {
        return {
          "continuation": searchResults["continuation"],
          "podcasts": itemsList,
          "playlists": itemsList,
        };
      } else {
        return {
          "continuation": searchResults["continuation"],
          "playlists": itemsList,
        };
      }
    } catch (e, stack) {
      log("Error in searchYtm: $e\n$stack", name: "YTMusic");
    }
    return null;
  }
}

/// Pulls the non-song shelves of an artist page (videos, live performances,
/// featured on, playlists, fans might also like) into plain maps:
/// `{title, kind: video|playlist|artist, items:[{title, subtitle, thumbnail, ...}]}`.
/// Albums / singles stay on the existing albums path. Empty shelves are dropped.
List<Map> ytmArtistExtraSections(List? sections) {
  final out = <Map>[];
  if (sections == null) return out;
  String thumb(dynamic t) {
    if (t is List && t.isNotEmpty) {
      final last = t.last;
      if (last is Map) return last['url']?.toString() ?? '';
    }
    return '';
  }

  for (final sec in sections) {
    if (sec is! Map) continue;
    final title = (sec['title'] ?? '').toString();
    final contents = sec['contents'];
    if (title.isEmpty || contents is! List || contents.isEmpty) continue;
    final lower = title.toLowerCase();
    String? kind;
    if (lower.contains('video') || lower.contains('live performance')) {
      kind = 'video';
    } else if (lower.contains('featured on') || lower.startsWith('playlists')) {
      kind = 'playlist';
    } else if (lower.contains('fans might also like') || lower.contains('similar') || lower.contains('related')) {
      kind = 'artist';
    }
    if (kind == null) continue;
    final items = <Map>[];
    for (final it in contents) {
      if (it is! Map) continue;
      final t = (it['title'] ?? '').toString();
      if (t.isEmpty) continue;
      final bId = (it['endpoint'] is Map ? it['endpoint']['browseId'] : null)?.toString() ?? '';
      if (kind == 'video') {
        final vid = it['videoId']?.toString() ?? '';
        if (vid.isEmpty) continue;
        items.add({
          'title': t,
          'subtitle': it['subtitle']?.toString() ?? '',
          'thumbnail': thumb(it['thumbnails']),
          'videoId': vid,
        });
      } else if (bId.isNotEmpty) {
        items.add({
          'title': t,
          'subtitle': it['subtitle']?.toString() ?? '',
          'thumbnail': thumb(it['thumbnails']),
          'browseId': bId,
        });
      }
    }
    if (items.isNotEmpty) out.add({'title': title, 'kind': kind, 'items': items});
  }
  return out;
}
