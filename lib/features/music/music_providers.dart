import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/providers/db_provider.dart';
import 'package:desktop_music_player/features/music/providers/lyrics_provider.dart';
import 'package:desktop_music_player/features/music/providers/explore_provider.dart';
import 'package:desktop_music_player/features/music/providers/history_provider.dart';
import 'package:desktop_music_player/features/music/providers/search_provider.dart';
import 'package:desktop_music_player/features/music/providers/add_to_playlist_provider.dart';
import 'package:desktop_music_player/features/music/providers/downloader_provider.dart';

List<SingleChildWidget> musicProviders = [
  ChangeNotifierProvider(create: (_) => PlayerProvider()),
  ChangeNotifierProvider(create: (_) => DBProvider()),
  ChangeNotifierProvider(create: (_) => ExploreProvider()),
  ChangeNotifierProvider(create: (_) => HistoryProvider()),
  ChangeNotifierProvider(create: (_) => SearchProvider()),
  ChangeNotifierProvider(create: (_) => AddToPlaylistProvider()),
  ChangeNotifierProvider(create: (_) => DownloaderProvider()),
  ChangeNotifierProvider<MusicLyricsProvider>(
    lazy: false,
    create: (context) => MusicLyricsProvider(context.read<PlayerProvider>()),
  ),
];
