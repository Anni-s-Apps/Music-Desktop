import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/providers/app_ui_settings_provider.dart';
import 'package:desktop_music_player/core/theme/app_theme.dart';
import 'package:desktop_music_player/core/utils/safe_shared_preferences.dart';
import 'package:desktop_music_player/features/desktop/adaptive_music_shell.dart';
import 'package:desktop_music_player/features/desktop/desktop_window_controller.dart';
import 'package:desktop_music_player/features/desktop/pages/canvas_window_app.dart';
import 'package:desktop_music_player/features/desktop/pages/dynamic_island_window_app.dart';
import 'package:desktop_music_player/features/desktop/services/desktop_keybindings_service.dart';
import 'package:desktop_music_player/features/desktop/services/discord_rpc_service.dart';
import 'package:desktop_music_player/features/desktop/widgets/desktop_keyboard_listener.dart';
import 'package:desktop_music_player/features/desktop/widgets/desktop_title_bar.dart';
import 'package:desktop_music_player/features/music/music_providers.dart';
import 'package:desktop_music_player/features/music/services/music_db_service.dart';
import 'package:desktop_music_player/features/music/widgets/volume/global_volume_slider_overlay.dart';
import 'package:screen_retriever/screen_retriever.dart';

int _parsePortArg(List<String> args) {
  for (final a in args) {
    if (a.startsWith('--port=')) {
      return int.tryParse(a.substring('--port='.length)) ?? 0;
    }
  }
  return 0;
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  if (args.contains('--canvas-window')) {
    final port = _parsePortArg(args);
    const canvasSize = Size(960, 540);
    final options = const WindowOptions(
      size: canvasSize,
      minimumSize: canvasSize,
      maximumSize: canvasSize,
      center: true,
      title: 'AnRit Canvas',
      titleBarStyle: TitleBarStyle.hidden,
    );
    windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.setResizable(false);
      await windowManager.show();
      await windowManager.focus();
    });
    runApp(CanvasWindowApp(port: port));
    return;
  }

  if (args.contains('--dynamic-island')) {
    final port = _parsePortArg(args);
    const islandSize = Size(268, 56);
    final display = await screenRetriever.getPrimaryDisplay();
    final x = ((display.size.width - islandSize.width) / 2).roundToDouble();
    final options = const WindowOptions(
      size: islandSize,
      backgroundColor: Colors.transparent,
      skipTaskbar: true,
      titleBarStyle: TitleBarStyle.hidden,
    );
    windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.setAsFrameless();
      await windowManager.setAlwaysOnTop(true);
      await windowManager.setResizable(false);
      await windowManager.setPosition(Offset(x, 8));
      await windowManager.show();
    });
    runApp(DynamicIslandWindowApp(port: port));
    return;
  }

  JustAudioMediaKit.ensureInitialized();
  await repairCorruptSharedPreferences();
  final initialSize = await DesktopWindowController.instance.initWindow();
  final alreadyVisible = await windowManager.isVisible();
  if (alreadyVisible) {
    await windowManager.setMinimumSize(initialSize);
    await windowManager.setMaximumSize(initialSize);
    await windowManager.setSize(initialSize);
    await windowManager.setResizable(false);
    await windowManager.setMaximizable(false);
  } else {
    final windowOptions = WindowOptions(
      size: initialSize,
      minimumSize: initialSize,
      maximumSize: initialSize,
      center: true,
      title: 'AnRit Music',
      titleBarStyle: TitleBarStyle.hidden,
    );
    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.setResizable(false);
      await windowManager.setMaximizable(false);
      await windowManager.show();
      await windowManager.focus();
    });
  }

  final suppDir = await getApplicationSupportDirectory();
  final docDir = await getApplicationDocumentsDirectory();
  MusicDBService(appSuppPath: suppDir.path, appDocPath: docDir.path);
  await MusicDBService.db;
  await DesktopKeybindingsService.instance.init();
  await DiscordRpcService.instance.init();

  runApp(const DesktopMusicApp());
}

class DesktopMusicApp extends StatelessWidget {
  const DesktopMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    final winCtrl = DesktopWindowController.instance;

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppUiSettingsProvider()),
        ...musicProviders,
      ],
      child: ListenableBuilder(
        listenable: winCtrl,
        builder: (context, _) {
          return MaterialApp(
            title: 'AnRit Music',
            debugShowCheckedModeBanner: false,
            scaffoldMessengerKey: UnifiedNotification.messengerKey,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: winCtrl.themeMode,
            scrollBehavior: const _NoScrollbarScrollBehavior(),
            builder: (context, child) {
              final maxSheetH = MediaQuery.sizeOf(context).height * 0.85;
              final baseTheme = Theme.of(context);
              return Theme(
                data: baseTheme.copyWith(
                  bottomSheetTheme: baseTheme.bottomSheetTheme.copyWith(
                    constraints: BoxConstraints(maxHeight: maxSheetH),
                  ),
                ),
                child: Column(
                  children: [
                    const Material(
                      type: MaterialType.transparency,
                      child: DesktopTitleBar(),
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          child ?? const SizedBox.shrink(),
                          const GlobalVolumeSliderOverlay(),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
            home: const DesktopKeyboardListener(
              child: AdaptiveMusicShell(),
            ),
          );
        },
      ),
    );
  }
}

class _NoScrollbarScrollBehavior extends MaterialScrollBehavior {
  const _NoScrollbarScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}
