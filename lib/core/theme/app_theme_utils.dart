import 'package:flutter/material.dart';
import './app_colors.dart';
export './app_colors.dart';
export './app_theme_compat.dart';

extension AppThemeContextX on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get cs => theme.colorScheme;
  TextTheme get tt => theme.textTheme;
  Brightness get brightness => theme.brightness;
  bool get isDark => brightness == Brightness.dark;

  // Extremely clean flat mapping
  AppColors get appColors => theme.extension<AppColors>()!;
  // Strict binary text colors: White in Dark, Black in Light.
  Color get appTextPrimaryColor => isDark ? Colors.white : Colors.black;
  Color get appTextSecondaryColor =>
      isDark ? Colors.white.withValues(alpha: 0.7) : Colors.black.withValues(alpha: 0.6);
  Color get appTextMutedColor =>
      isDark ? Colors.white.withValues(alpha: 0.5) : Colors.black.withValues(alpha: 0.45);
}

extension AppThemeDataX on ThemeData {
  AppColors get appColors => extension<AppColors>()!;
}
