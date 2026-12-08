import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';

class SearchBarInput extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final int placeholderIndex;
  final List<String> placeholders;
  final bool isFocused;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onRecognize;

  const SearchBarInput({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.placeholderIndex,
    required this.placeholders,
    required this.isFocused,
    required this.onSubmitted,
    required this.onClear,
    this.onChanged,
    this.onRecognize,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      type: MaterialType.transparency,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: isFocused
              ? context.appColors.cardBgColor
              : context.appColors.cardBgColor.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isFocused
                ? context.appColors.primaryAccent.withValues(alpha: 0.5)
                : context.appColors.borderColorSubtle,
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 14, right: 10),
                child: AppIcon(
                  AppIcons.search,
                  size: 19,
                  color: isFocused
                      ? context.appColors.primaryAccent
                      : context.appColors.textSecondaryColor,
                ),
              ),
              Expanded(
                child: Center(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    onChanged: onChanged,
                    style: TextStyle(
                      fontSize: 14,
                      color: context.appColors.textPrimaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                    textInputAction: TextInputAction.search,
                    onSubmitted: onSubmitted,
                    textAlignVertical: TextAlignVertical.center,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      fillColor: Colors.transparent,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      hintText: placeholders[placeholderIndex],
                      hintStyle: TextStyle(
                        fontSize: 14,
                        color: context.appColors.text.tertiary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  if (value.text.isNotEmpty) {
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onClear,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: AppIcon(
                            AppIcons.close,
                            size: 18,
                            color: context.appColors.textSecondaryColor,
                          ),
                        ),
                      ),
                    );
                  }
                  if (onRecognize != null) {
                    return Tooltip(
                      message: 'Recognize Song',
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onRecognize,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: AppIcon(
                              AppIcons.mic,
                              size: 19,
                              color: context.appColors.primaryAccent,
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return const SizedBox(width: 14);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
