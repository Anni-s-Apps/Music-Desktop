import 'package:flutter/material.dart';
import 'package:solar_iconkit/solar_iconkit.dart';
import 'app_theme_utils.dart';

// -----------------------------------------------------------------------------
// AniPlix Centralized Icon Registry — solar_iconkit SVG-based rendering
// -----------------------------------------------------------------------------

/// Identifiers for the selectable icon packs.
enum IconPackId {
  solarLinear('solarLinear', 'Linear'),
  solarBroken('solarBroken', 'Broken'),
  solarBold('solarBold', 'Bold'),
  solarLineDuotone('solarLineDuotone', 'Line Duotone'),
  solarBoldDuotone('solarBoldDuotone', 'Bold Duotone');

  const IconPackId(this.id, this.label);

  final String id;
  final String label;

  static IconPackId fromId(String? id) {
    return IconPackId.values.firstWhere(
      (p) => p.id == id,
      orElse: () => IconPackId.solarLinear,
    );
  }
}

abstract final class AppIcons {
  static IconPackId activePack = IconPackId.solarBroken;

  /// Theme-aware icon color: White in Dark, Black in Light.
  static Color color(
    BuildContext context, {
    bool muted = false,
    bool accent = false,
  }) {
    if (accent) return context.appColors.icons.accent;
    return muted
        ? context.appColors.icons.secondary
        : context.appColors.icons.primary;
  }

  /// Icon color resolved from a [Brightness] (context-free variant).
  static Color colorFor(Brightness brightness, {bool muted = false}) {
    if (muted) {
      return brightness == Brightness.dark
          ? Colors.white.withValues(alpha: 0.7)
          : Colors.black.withValues(alpha: 0.6);
    }
    return brightness == Brightness.dark ? Colors.white : Colors.black;
  }

  /// List of keys to map indices back to keys

  /// List of keys to map indices back to keys

  /// List of keys to map indices back to keys
  static const List<String> _keys = [
    'nav_home',
    'nav_explore',
    'nav_lists',
    'nav_profile',
    'play',
    'pause',
    'skip_next',
    'fullscreen',
    'music_note',
    'movie',
    'search',
    'settings',
    'favorite',
    'share',
    'download',
    'close',
    'back',
    'add',
    'check',
    'check_circle',
    'chevron_right',
    'filter',
    'refresh',
    'rotate',
    'person',
    'lock',
    'delete',
    'link',
    'notification',
    'edit',
    'history',
    'play_circle',
    'pause_circle',
    'skip_prev',
    'volume_up',
    'volume_mute',
    'fullscreen_exit',
    'subtitles',
    'speed',
    'headphones',
    'video_library',
    'quality',
    'pip',
    'album',
    'playlist',
    'queue',
    'camera',
    'image',
    'tv',
    'info',
    'error',
    'warning',
    'more_vert',
    'chevron_down',
    'chevron_up',
    'chevron_left',
    'eye_open',
    'eye_off',
    'copy',
    'send',
    'mic',
    'bookmark',
    'pin',
    'star',
    'chat',
    'group',
    'calendar',
    'clock',
    'palette',
    'tune',
    'grid',
    'lock_open',
    'premium',
    'trending',
    'ai_sparkle',
    'verified',
    'sync',
    'broken_image',
    'download_done',
    'language',
    'security',
    'help',
    'scissors',
    'movie_filter',
    'shuffle',
    'replay_10',
    'forward_10',
    'login',
    'upload',
    'cloud_upload',
    'rocket',
    'notes',
    'code',
    'wifi',
    'meditation',
    'inbox',
    'checklist',
    'repeat',
    'repeat_one',
    'radio',
    'equalizer',
    'text',
    'scale',
    'sticker_circle',
    'magic_stick',
    'letter',
    'location',
    'gps',
    'flash',
    'flash_off',
    'qr_code',
    'devices',
    'smartphone',
    'folder',
    'shield_check',
    'battery',
    'diskette',
    'reaction',
  ];

  /// Registry of every semantic icon used across the app.
  static const Map<String, String> _specs = {
    'nav_home': 'home',
    'nav_explore': 'compass',
    'nav_lists': 'video-library',
    'nav_profile': 'user-rounded',
    'play': 'play',
    'pause': 'pause',
    'skip_next': 'skip-next',
    'fullscreen': 'maximize',
    'music_note': 'music-note',
    'movie': 'clapperboard',
    'search': 'magnifier',
    'settings': 'settings',
    'favorite': 'heart',
    'share': 'share',
    'download': 'download',
    'close': 'close-circle',
    'back': 'alt-arrow-left',
    'add': 'add-circle',
    'check': 'check-circle',
    'check_circle': 'check-circle',
    'chevron_right': 'alt-arrow-right',
    'filter': 'filters',
    'refresh': 'refresh',
    'rotate': 'smartphone-rotate-orientation',
    'person': 'user-rounded',
    'lock': 'lock',
    'delete': 'trash-bin-trash',
    'link': 'link',
    'notification': 'bell',
    'edit': 'pen-new-round',
    'history': 'history',
    'play_circle': 'play-circle',
    'pause_circle': 'pause-circle',
    'skip_prev': 'skip-previous',
    'volume_up': 'volume',
    'volume_mute': 'volume-cross',
    'fullscreen_exit': 'minimize',
    'subtitles': 'subtitles',
    'speed': 'speedometer-middle',
    'headphones': 'headphones-round',
    'video_library': 'video-library',
    'quality': 'radial-blur',
    'pip': 'pip',
    'album': 'album',
    'playlist': 'playlist',
    'queue': 'playlist',
    'camera': 'camera',
    'image': 'gallery',
    'tv': 'tv',
    'info': 'info-circle',
    'error': 'danger-circle',
    'warning': 'danger-triangle',
    'more_vert': 'menu-dots',
    'chevron_down': 'alt-arrow-down',
    'chevron_up': 'alt-arrow-up',
    'chevron_left': 'alt-arrow-left',
    'eye_open': 'eye',
    'eye_off': 'eye-closed',
    'copy': 'copy',
    'send': 'forward',
    'mic': 'microphone',
    'bookmark': 'bookmark',
    'pin': 'pin',
    'star': 'star',
    'chat': 'chat-round',
    'group': 'users-group-rounded',
    'calendar': 'calendar',
    'clock': 'clock-circle',
    'palette': 'palette',
    'tune': 'tuning',
    'grid': 'widget-add',
    'lock_open': 'lock-keyhole-minimalistic',
    'premium': 'crown-minimalistic',
    'trending': 'fire',
    'ai_sparkle': 'magic-stick',
    'verified': 'verified-check',
    'sync': 'refresh',
    'broken_image': 'gallery-remove',
    'download_done': 'check-circle',
    'language': 'globus',
    'security': 'shield',
    'help': 'question-circle',
    'scissors': 'scissors',
    'movie_filter': 'clapperboard',
    'shuffle': 'shuffle',
    'replay_10': 'rewind-10-seconds-back',
    'forward_10': 'rewind-10-seconds-forward',
    'login': 'login',
    'upload': 'upload',
    'cloud_upload': 'cloud-upload',
    'rocket': 'rocket',
    'notes': 'notes-minimalistic',
    'code': 'code',
    'wifi': 'home-wi-fi',
    'meditation': 'meditation',
    'inbox': 'inbox',
    'checklist': 'checklist',
    'repeat': 'repeat',
    'repeat_one': 'repeat-one',
    'radio': 'radio',
    'equalizer': 'tuning',
    'text': 'text',
    'scale': 'scale',
    'sticker_circle': 'sticker-circle',
    'magic_stick': 'magic-stick',
    'letter': 'letter',
    'location': 'map-point',
    'gps': 'gps',
    'flash': 'bolt',
    'flash_off': 'bolt-circle',
    'qr_code': 'qr-code',
    'devices': 'devices',
    'smartphone': 'smartphone',
    'folder': 'folder-with-files',
    'shield_check': 'shield-check',
    'battery': 'battery-full-minimalistic',
    'diskette': 'diskette',
    'reaction': 'smile-circle',
  };

  /// Compile-time constant IconData instances to satisfy tree-shaking requirements
  static const List<IconData> _baseIcons = [
    IconData(0, fontFamily: 'SolarIconKit'),
    IconData(1, fontFamily: 'SolarIconKit'),
    IconData(2, fontFamily: 'SolarIconKit'),
    IconData(3, fontFamily: 'SolarIconKit'),
    IconData(4, fontFamily: 'SolarIconKit'),
    IconData(5, fontFamily: 'SolarIconKit'),
    IconData(6, fontFamily: 'SolarIconKit'),
    IconData(7, fontFamily: 'SolarIconKit'),
    IconData(8, fontFamily: 'SolarIconKit'),
    IconData(9, fontFamily: 'SolarIconKit'),
    IconData(10, fontFamily: 'SolarIconKit'),
    IconData(11, fontFamily: 'SolarIconKit'),
    IconData(12, fontFamily: 'SolarIconKit'),
    IconData(13, fontFamily: 'SolarIconKit'),
    IconData(14, fontFamily: 'SolarIconKit'),
    IconData(15, fontFamily: 'SolarIconKit'),
    IconData(16, fontFamily: 'SolarIconKit'),
    IconData(17, fontFamily: 'SolarIconKit'),
    IconData(18, fontFamily: 'SolarIconKit'),
    IconData(19, fontFamily: 'SolarIconKit'),
    IconData(20, fontFamily: 'SolarIconKit'),
    IconData(21, fontFamily: 'SolarIconKit'),
    IconData(22, fontFamily: 'SolarIconKit'),
    IconData(23, fontFamily: 'SolarIconKit'),
    IconData(24, fontFamily: 'SolarIconKit'),
    IconData(25, fontFamily: 'SolarIconKit'),
    IconData(26, fontFamily: 'SolarIconKit'),
    IconData(27, fontFamily: 'SolarIconKit'),
    IconData(28, fontFamily: 'SolarIconKit'),
    IconData(29, fontFamily: 'SolarIconKit'),
    IconData(30, fontFamily: 'SolarIconKit'),
    IconData(31, fontFamily: 'SolarIconKit'),
    IconData(32, fontFamily: 'SolarIconKit'),
    IconData(33, fontFamily: 'SolarIconKit'),
    IconData(34, fontFamily: 'SolarIconKit'),
    IconData(35, fontFamily: 'SolarIconKit'),
    IconData(36, fontFamily: 'SolarIconKit'),
    IconData(37, fontFamily: 'SolarIconKit'),
    IconData(38, fontFamily: 'SolarIconKit'),
    IconData(39, fontFamily: 'SolarIconKit'),
    IconData(40, fontFamily: 'SolarIconKit'),
    IconData(41, fontFamily: 'SolarIconKit'),
    IconData(42, fontFamily: 'SolarIconKit'),
    IconData(43, fontFamily: 'SolarIconKit'),
    IconData(44, fontFamily: 'SolarIconKit'),
    IconData(45, fontFamily: 'SolarIconKit'),
    IconData(46, fontFamily: 'SolarIconKit'),
    IconData(47, fontFamily: 'SolarIconKit'),
    IconData(48, fontFamily: 'SolarIconKit'),
    IconData(49, fontFamily: 'SolarIconKit'),
    IconData(50, fontFamily: 'SolarIconKit'),
    IconData(51, fontFamily: 'SolarIconKit'),
    IconData(52, fontFamily: 'SolarIconKit'),
    IconData(53, fontFamily: 'SolarIconKit'),
    IconData(54, fontFamily: 'SolarIconKit'),
    IconData(55, fontFamily: 'SolarIconKit'),
    IconData(56, fontFamily: 'SolarIconKit'),
    IconData(57, fontFamily: 'SolarIconKit'),
    IconData(58, fontFamily: 'SolarIconKit'),
    IconData(59, fontFamily: 'SolarIconKit'),
    IconData(60, fontFamily: 'SolarIconKit'),
    IconData(61, fontFamily: 'SolarIconKit'),
    IconData(62, fontFamily: 'SolarIconKit'),
    IconData(63, fontFamily: 'SolarIconKit'),
    IconData(64, fontFamily: 'SolarIconKit'),
    IconData(65, fontFamily: 'SolarIconKit'),
    IconData(66, fontFamily: 'SolarIconKit'),
    IconData(67, fontFamily: 'SolarIconKit'),
    IconData(68, fontFamily: 'SolarIconKit'),
    IconData(69, fontFamily: 'SolarIconKit'),
    IconData(70, fontFamily: 'SolarIconKit'),
    IconData(71, fontFamily: 'SolarIconKit'),
    IconData(72, fontFamily: 'SolarIconKit'),
    IconData(73, fontFamily: 'SolarIconKit'),
    IconData(74, fontFamily: 'SolarIconKit'),
    IconData(75, fontFamily: 'SolarIconKit'),
    IconData(76, fontFamily: 'SolarIconKit'),
    IconData(77, fontFamily: 'SolarIconKit'),
    IconData(78, fontFamily: 'SolarIconKit'),
    IconData(79, fontFamily: 'SolarIconKit'),
    IconData(80, fontFamily: 'SolarIconKit'),
    IconData(81, fontFamily: 'SolarIconKit'),
    IconData(82, fontFamily: 'SolarIconKit'),
    IconData(83, fontFamily: 'SolarIconKit'),
    IconData(84, fontFamily: 'SolarIconKit'),
    IconData(85, fontFamily: 'SolarIconKit'),
    IconData(86, fontFamily: 'SolarIconKit'),
    IconData(87, fontFamily: 'SolarIconKit'),
    IconData(88, fontFamily: 'SolarIconKit'),
    IconData(89, fontFamily: 'SolarIconKit'),
    IconData(90, fontFamily: 'SolarIconKit'),
    IconData(91, fontFamily: 'SolarIconKit'),
    IconData(92, fontFamily: 'SolarIconKit'),
    IconData(93, fontFamily: 'SolarIconKit'),
    IconData(94, fontFamily: 'SolarIconKit'),
    IconData(95, fontFamily: 'SolarIconKit'),
    IconData(96, fontFamily: 'SolarIconKit'),
    IconData(97, fontFamily: 'SolarIconKit'),
    IconData(98, fontFamily: 'SolarIconKit'),
    IconData(99, fontFamily: 'SolarIconKit'),
    IconData(100, fontFamily: 'SolarIconKit'),
    IconData(101, fontFamily: 'SolarIconKit'),
    IconData(102, fontFamily: 'SolarIconKit'),
    IconData(103, fontFamily: 'SolarIconKit'),
    IconData(104, fontFamily: 'SolarIconKit'),
    IconData(105, fontFamily: 'SolarIconKit'),
    IconData(106, fontFamily: 'SolarIconKit'),
    IconData(107, fontFamily: 'SolarIconKit'),
    IconData(108, fontFamily: 'SolarIconKit'),
    IconData(109, fontFamily: 'SolarIconKit'),
    IconData(110, fontFamily: 'SolarIconKit'),
    IconData(111, fontFamily: 'SolarIconKit'),
    IconData(112, fontFamily: 'SolarIconKit'),
    IconData(113, fontFamily: 'SolarIconKit'),
    IconData(114, fontFamily: 'SolarIconKit'),
    IconData(115, fontFamily: 'SolarIconKit'),
    IconData(116, fontFamily: 'SolarIconKit'),
    IconData(117, fontFamily: 'SolarIconKit'),
  ];

  /// Resolves a registered semantic key to an [IconData].
  static IconData get(String key) {
    final index = _keys.indexOf(key);
    if (index >= 0 && index < _baseIcons.length) {
      return _baseIcons[index];
    }
    return _baseIcons[0];
  }

  /// Resolves for a specific pack (used in style previews).
  static IconData getForPack(String key, IconPackId pack) {
    return get(key);
  }

  // ── Type-safe static getters ─────────────────────────────────────────────
  static IconData get navHome => get('nav_home');
  static IconData get navExplore => get('nav_explore');
  static IconData get navLists => get('nav_lists');
  static IconData get navProfile => get('nav_profile');
  static IconData get search => get('search');
  static IconData get settings => get('settings');
  static IconData get favorite => get('favorite');
  static IconData get share => get('share');
  static IconData get download => get('download');
  static IconData get close => get('close');
  static IconData get back => get('back');
  static IconData get play => get('play');
  static IconData get pause => get('pause');
  static IconData get skipNext => get('skip_next');
  static IconData get fullscreen => get('fullscreen');
  static IconData get add => get('add');
  static IconData get check => get('check');
  static IconData get chevronRight => get('chevron_right');
  static IconData get filter => get('filter');
  static IconData get refresh => get('refresh');
  static IconData get rotate => get('rotate');
  static IconData get musicNote => get('music_note');
  static IconData get movie => get('movie');
  static IconData get person => get('person');
  static IconData get lock => get('lock');
  static IconData get delete => get('delete');
  static IconData get link => get('link');
  static IconData get notification => get('notification');
  static IconData get edit => get('edit');
  static IconData get history => get('history');
  static IconData get playCircle => get('play_circle');
  static IconData get pauseCircle => get('pause_circle');
  static IconData get skipPrev => get('skip_prev');
  static IconData get volumeUp => get('volume_up');
  static IconData get volumeMute => get('volume_mute');
  static IconData get fullscreenExit => get('fullscreen_exit');
  static IconData get subtitles => get('subtitles');
  static IconData get speed => get('speed');
  static IconData get headphones => get('headphones');
  static IconData get videoLibrary => get('video_library');
  static IconData get quality => get('quality');
  static IconData get pip => get('pip');
  static IconData get album => get('album');
  static IconData get playlist => get('playlist');
  static IconData get queue => get('queue');
  static IconData get camera => get('camera');
  static IconData get image => get('image');
  static IconData get tv => get('tv');
  static IconData get info => get('info');
  static IconData get error => get('error');
  static IconData get warning => get('warning');
  static IconData get alertTriangle => get('warning');
  static IconData get verified => get('verified');
  static IconData get downloadDone => get('download_done');
  static IconData get brokenImage => get('broken_image');
  static IconData get sync => get('sync');
  static IconData get checkCircle => get('check_circle');
  static IconData get moreVert => get('more_vert');
  static IconData get chevronDown => get('chevron_down');
  static IconData get chevronUp => get('chevron_up');
  static IconData get chevronLeft => get('chevron_left');
  static IconData get eyeOpen => get('eye_open');
  static IconData get eyeOff => get('eye_off');
  static IconData get copy => get('copy');
  static IconData get send => get('send');
  static IconData get mic => get('mic');
  static IconData get bookmark => get('bookmark');
  static IconData get pin => get('pin');
  static IconData get star => get('star');
  static IconData get chat => get('chat');
  static IconData get group => get('group');
  static IconData get calendar => get('calendar');
  static IconData get clock => get('clock');
  static IconData get palette => get('palette');
  static IconData get tune => get('tune');
  static IconData get grid => get('grid');
  static IconData get lockOpen => get('lock_open');
  static IconData get premium => get('premium');
  static IconData get trending => get('trending');
  static IconData get aiSparkle => get('ai_sparkle');
  static IconData get language => get('language');
  static IconData get security => get('security');
  static IconData get help => get('help');
  static IconData get scissors => get('scissors');
  static IconData get movieFilter => get('movie_filter');
  static IconData get shuffle => get('shuffle');
  static IconData get replay10 => get('replay_10');
  static IconData get forward10 => get('forward_10');
  static IconData get login => get('login');
  static IconData get upload => get('upload');
  static IconData get cloudUpload => get('cloud_upload');
  static IconData get rocket => get('rocket');
  static IconData get notes => get('notes');
  static IconData get code => get('code');
  static IconData get wifi => get('wifi');
  static IconData get meditation => get('meditation');
  static IconData get inbox => get('inbox');
  static IconData get checklist => get('checklist');
  static IconData get repeat => get('repeat');
  static IconData get repeatOne => get('repeat_one');
  static IconData get radio => get('radio');
  static IconData get equalizer => get('equalizer');
  static IconData get text => get('text');
  static IconData get scale => get('scale');
  static IconData get stickerCircle => get('sticker_circle');
  static IconData get magicStick => get('magic_stick');
  static IconData get letter => get('letter');
  static IconData get location => get('location');
  static IconData get gps => get('gps');
  static IconData get flash => get('flash');
  static IconData get flashOff => get('flash_off');
  static IconData get qrCode => get('qr_code');
  static IconData get devices => get('devices');
  static IconData get smartphone => get('smartphone');
  static IconData get folder => get('folder');
  static IconData get shieldCheck => get('shield_check');
  static IconData get battery => get('battery');
  static IconData get diskette => get('diskette');
  static IconData get reaction => get('reaction');
}

class AppIcon extends StatelessWidget {
  final dynamic icon;
  final double? size;
  final Color? color;
  final List<Shadow>? shadows;
  final String? semanticLabel;
  final TextDirection? textDirection;
  final SolarIconStyle? style;
  final IconPackId? overridePack;

  const AppIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.shadows,
    this.semanticLabel,
    this.textDirection,
    this.style,
    this.overridePack,
  });

  SolarIconStyle _resolveStyle(IconPackId pack) {
    switch (pack) {
      case IconPackId.solarLinear:
        return SolarIconStyle.linear;
      case IconPackId.solarBroken:
        return SolarIconStyle.broken;
      case IconPackId.solarBold:
        return SolarIconStyle.bold;
      case IconPackId.solarLineDuotone:
        return SolarIconStyle.lineDuotone;
      case IconPackId.solarBoldDuotone:
        return SolarIconStyle.boldDuotone;
    }
  }

  @override
  Widget build(BuildContext context) {
    final IconThemeData iconTheme = IconTheme.of(context);
    final double? iconSize = size ?? iconTheme.size;
    final Color? iconColor = color ?? iconTheme.color;

    String? solarName;
    IconPackId? packOverride = overridePack;

    if (icon is IconData) {
      final IconData iconData = icon as IconData;
      if (iconData.fontFamily == 'SolarIconKit') {
        final index = iconData.codePoint;
        if (index >= 0 && index < AppIcons._keys.length) {
          final key = AppIcons._keys[index];
          solarName = AppIcons._specs[key];
        }
      } else {
        return Icon(
          iconData,
          size: size,
          color: color,
          shadows: shadows,
          semanticLabel: semanticLabel,
          textDirection: textDirection,
        );
      }
    } else if (icon is String) {
      solarName = icon as String;
    }

    if (solarName != null) {
      final effectiveStyle = style ?? _resolveStyle(packOverride ?? AppIcons.activePack);
      final double sizeVal = iconSize ?? 24.0;
      return SizedBox(
        width: sizeVal,
        height: sizeVal,
        child: Center(
          child: SolarIcon(
            solarName,
            style: effectiveStyle,
            size: sizeVal,
            color: iconColor,
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
