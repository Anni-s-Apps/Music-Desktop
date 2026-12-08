import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/services/system_volume_service.dart';
import 'package:desktop_music_player/features/music/services/volume_boost_service.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';

/// Lets the video player react when an output is picked (it moves the video
/// to ExoPlayer, the only engine that can be pinned to an output device).
class AudioOutputHooks {
  static Future<void> Function()? onDeviceChosen;
}

/// Shared audio output picker (music bottom sheet + video side panel).
/// Lists the phone speaker and connected Bluetooth / wired outputs, marks the
/// active one, lets the user switch with a tap and has the volume bar inside.
class AudioOutputContent extends StatefulWidget {
  const AudioOutputContent({super.key});

  @override
  State<AudioOutputContent> createState() => _AudioOutputContentState();
}

class _AudioOutputContentState extends State<AudioOutputContent> {
  List<Map<String, dynamic>> _devices = [];
  Timer? _poll;
  StreamSubscription<double>? _levelSub;
  String? _note;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    // Outputs can change while the sheet is open (Bluetooth connects/drops).
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
    _levelSub = VolumeBoostService.instance.levelStream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _levelSub?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final list = await SystemVolumeService.instance.getOutputDevices();
    if (mounted) setState(() => _devices = list);
  }

  Future<void> _tap(Map<String, dynamic> d) async {
    if (_busy || d['active'] == true) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _note = null;
    });
    final ok = await SystemVolumeService.instance.selectOutputDevice(
      (d['id'] as num).toInt(),
      deviceName: d['deviceName'] as String?,
    );
    if (ok) {
      try {
        await AudioOutputHooks.onDeviceChosen?.call();
      } catch (_) {}
    }
    await Future.delayed(const Duration(milliseconds: 300));
    await _refresh();
    if (!mounted) return;
    if (!ok) {
      // Android did not let the app move the audio itself: use its own switcher.
      final opened = await SystemVolumeService.instance.openOutputSwitcher();
      _note = opened
          ? tr.tCouldNotSwitchInside
          : 'Could not switch the output on this phone.';
    }
    if (mounted) setState(() => _busy = false);
  }

  IconData _icon(String kind) {
    switch (kind) {
      case 'bluetooth':
        return AppIcons.headphones;
      case 'speaker':
        return AppIcons.volumeUp;
      default:
        return AppIcons.headphones;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final boost = VolumeBoostService.instance;
    final hasBoost = boost.maxLevel > 1.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_devices.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              tr.tNoOutputsFound,
              style: TextStyle(color: c.textPrimaryColor.withValues(alpha: 0.6)),
            ),
          ),
        for (final d in _devices)
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _tap(d),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: d['active'] == true
                      ? c.primaryAccent.withValues(alpha: 0.14)
                      : c.cardBgColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: d['active'] == true
                        ? c.primaryAccent
                        : c.borderColorSubtle,
                  ),
                ),
                child: Row(
                  children: [
                    AppIcon(
                      _icon(d['kind'] as String),
                      size: 20,
                      color: d['active'] == true
                          ? c.primaryAccent
                          : c.textPrimaryColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d['name'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimaryColor,
                            ),
                          ),
                          Text(
                            (d['deviceName'] == 'auto')
                                ? 'System Default'
                                : d['kind'] == 'speaker'
                                    ? (Platform.isWindows ||
                                            Platform.isLinux ||
                                            Platform.isMacOS
                                        ? 'System Audio'
                                        : tr.tPhoneSpeaker)
                                    : d['kind'] == 'bluetooth'
                                        ? tr.tBluetooth
                                        : d['kind'] == 'usb'
                                            ? 'USB'
                                            : tr.tWired,
                            style: TextStyle(
                              fontSize: 11,
                              color: c.textPrimaryColor.withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (d['active'] == true)
                      Text(
                        tr.tPlayingc9db,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: c.primaryAccent,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        if (_note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _note!,
              style: TextStyle(
                fontSize: 11,
                color: c.textPrimaryColor.withValues(alpha: 0.6),
              ),
            ),
          ),
        const SizedBox(height: 4),
        Text(
          tr.tVolume,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: c.textPrimaryColor.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 8),
        _HorizontalVolumeBar(
          level: boost.level,
          max: boost.maxLevel,
          boostFrom: hasBoost ? 1.0 : null,
          normal: c.primaryAccent,
          boostColor: const Color(0xFFFF9F1C),
          track: c.borderColorSubtle,
          onChanged: (v) {
            boost.setLevel(v);
            setState(() {});
          },
        ),
      ],
    );
  }
}

/// Music: bottom sheet.
Future<void> showAudioOutputSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      final c = ctx.appColors;
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        decoration: BoxDecoration(
          color: c.sheetBgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr.tAudioOutput,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 12),
                const AudioOutputContent(),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Video: right side panel (same look as the other player panels).
Future<void> showAudioOutputSidePanel(BuildContext context) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr.tAudioOutput,
    barrierColor: Colors.black38,
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (ctx, _, _) {
      final c = ctx.appColors;
      return Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: c.cardBgColor.withValues(alpha: 0.96),
          child: SizedBox(
            width: 320,
            height: double.infinity,
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr.tAudioOutput,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimaryColor,
                            ),
                          ),
                        ),
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () => Navigator.of(ctx).pop(),
                            child: AppIcon(
                              AppIcons.close,
                              size: 20,
                              color: c.textPrimaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const AudioOutputContent(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (ctx, anim, _, child) => SlideTransition(
      position: Tween(begin: const Offset(1, 0), end: Offset.zero)
          .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
}

/// Full-width horizontal volume bar: 0-100% in the accent colour, 100-200%
/// (when boost is on) in the boost colour.
class _HorizontalVolumeBar extends StatelessWidget {
  final double level;
  final double max;
  final double? boostFrom;
  final Color normal;
  final Color boostColor;
  final Color track;
  final ValueChanged<double> onChanged;
  const _HorizontalVolumeBar({
    required this.level,
    required this.max,
    required this.boostFrom,
    required this.normal,
    required this.boostColor,
    required this.track,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    const segs = 24;
    int lastStep = -1;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        void update(double dx) {
          final v = (dx / w).clamp(0.0, 1.0) * max;
          final step = (v / max * segs).round();
          if (step != lastStep) {
            lastStep = step;
            HapticFeedback.selectionClick();
          }
          onChanged(v);
        }

        final active = (level / max * segs).round().clamp(0, segs);
        final boostStart =
            boostFrom == null ? segs + 1 : (segs * boostFrom! / max).round();
        return Row(
          children: [
            AppIcon(
              level <= 0 ? AppIcons.volumeMute : AppIcons.volumeUp,
              size: 18,
              color: c.textPrimaryColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => update(d.localPosition.dx),
                onHorizontalDragUpdate: (d) => update(d.localPosition.dx),
                child: SizedBox(
                  height: 40,
                  child: Row(
                    children: [
                      for (var i = 0; i < segs; i++)
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 1.5),
                            height: i < active ? 14 : 8,
                            decoration: BoxDecoration(
                              color: i < active
                                  ? (i >= boostStart ? boostColor : normal)
                                  : track,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 40,
              child: Text(
                '${(level * 100).round()}%',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: level > 1.0 ? boostColor : c.textPrimaryColor,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
