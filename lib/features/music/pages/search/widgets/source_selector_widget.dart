import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

class SourceSelectorWidget extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const SourceSelectorWidget({
    super.key,
    required this.selectedIndex,
    required this.onChanged,
  });

  static const _labels = ['YT Music', 'JioSaavn', 'YouTube'];
  static final _icons = [
    AppIcons.musicNote,
    AppIcons.queue,
    AppIcons.tv,
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 44,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: context.appColors.cardBgColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: context.appColors.borderColorSubtle,
            width: 1,
          ),
        ),
        child: Row(
          children: List.generate(_labels.length, (i) {
            final isSelected = i == selectedIndex;
            return Expanded(
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => onChanged(i),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 220),
                    curve: Curves.easeInOut,
                    decoration: BoxDecoration(
                      color: isSelected ? context.appColors.primaryAccent : Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: context.appColors.primaryAccent.withValues(alpha: 0.35),
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIcon(
                            _icons[i],
                            size: 16,
                            color: isSelected
                                ? Colors.white
                                : context.appColors.textSecondaryColor,
                          ),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected
                                    ? Colors.white
                                    : context.appColors.textSecondaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
