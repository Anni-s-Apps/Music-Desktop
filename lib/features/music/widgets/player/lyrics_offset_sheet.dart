import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
class LyricsOffsetSheetWidget extends StatefulWidget {
  final int currentOffsetMs;
  final ValueChanged<int> onOffsetChanged;

  const LyricsOffsetSheetWidget({
    super.key,
    required this.currentOffsetMs,
    required this.onOffsetChanged,
  });

  @override
  State<LyricsOffsetSheetWidget> createState() => _LyricsOffsetSheetWidgetState();
}

class _LyricsOffsetSheetWidgetState extends State<LyricsOffsetSheetWidget> {
  late double _offsetMs;

  @override
  void initState() {
    super.initState();
    _offsetMs = widget.currentOffsetMs.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.appColors.surfaces.surface3,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: context.appColors.borders.subtle.withValues(alpha: 0.6),
          width: 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                tr.tLyricsSyncOffset,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: context.appColors.text.primary,
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() => _offsetMs = 0);
                  widget.onOffsetChanged(0);
                },
                child: Text(
                  tr.tReset,
                  style: TextStyle(color: context.appColors.primary, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tr.tCurrentOffsetS((_offsetMs / 1000).toStringAsFixed(2)),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: context.appColors.text.secondary,
            ),
          ),
          const SizedBox(height: 12),
          Slider(
            value: _offsetMs.clamp(-5000, 5000),
            min: -5000,
            max: 5000,
            divisions: 100,
            activeColor: context.appColors.primary,
            inactiveColor: context.appColors.borders.subtle,
            label: "${(_offsetMs / 1000).toStringAsFixed(1)}s",
            onChanged: (value) {
              setState(() => _offsetMs = value);
              widget.onOffsetChanged(value.toInt());
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                icon: Icon(Icons.remove_rounded, color: context.appColors.text.primary),
                label: Text("-0.5s", style: TextStyle(color: context.appColors.text.primary)),
                onPressed: () {
                  setState(() => _offsetMs = (_offsetMs - 500).clamp(-5000, 5000));
                  widget.onOffsetChanged(_offsetMs.toInt());
                },
              ),
              TextButton.icon(
                icon: Icon(Icons.add_rounded, color: context.appColors.text.primary),
                label: Text(tr.t05s, style: TextStyle(color: context.appColors.text.primary)),
                onPressed: () {
                  setState(() => _offsetMs = (_offsetMs + 500).clamp(-5000, 5000));
                  widget.onOffsetChanged(_offsetMs.toInt());
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
