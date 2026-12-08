import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import './app_colors.dart';
import './app_theme_compat.dart';
import './app_typography.dart';
import './presets/amoled_preset.dart';

class AppTheme {
  const AppTheme._();

  static ThemeData get dark => _build(amoledDark);
  static ThemeData get light => _build(amoledLight);
  static ThemeData fromTokens(AppColors tokens) => _build(tokens);

  static ThemeData _build(AppColors tokens) {
    // Generate native Material 3 ColorScheme matching our theme
    final cs = ColorScheme(
      brightness: tokens.pageBgColor.computeLuminance() > 0.5
          ? Brightness.light
          : Brightness.dark,
      primary: tokens.primaryAccent,
      onPrimary: tokens.onPrimaryAccent,
      secondary: tokens.secondaryAccent,
      onSecondary: tokens.onSecondaryAccent,
      surface: tokens.pageBgColor,
      onSurface: tokens.textPrimaryColor,
      error: tokens.statusError,
      onError: tokens.onPrimaryAccent,
    );

    // Keep the strict White/Black typography policy in sync with this theme.
    AppTypography.activeBrightness = cs.brightness;

    return ThemeData(
      brightness: cs.brightness,
      useMaterial3: true,
      colorScheme: cs,
      fontFamily: AppTypography.activeFontFamily,
      scaffoldBackgroundColor: tokens.surfaces.bgBase,
      cardColor: tokens.surfaces.card,
      dividerColor: tokens.borders.subtle,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: tokens.surfaces.surface3.withValues(alpha: 0.98),
        contentTextStyle: AppTypography.bodyMedium.copyWith(
          color: AppTypography.textColorFor(cs.brightness),
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: AppTypography.textColorFor(cs.brightness)
                .withValues(alpha: 0.12),
          ),
        ),
        elevation: 12,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.surfaces.bgBase,
        foregroundColor: AppTypography.textColorFor(cs.brightness),
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: cs.brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark,
          statusBarBrightness: cs.brightness,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: cs.brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
          systemStatusBarContrastEnforced: false,
        ),
        iconTheme: IconThemeData(color: cs.primary),
        titleTextStyle: AppTypography.titleLarge.copyWith(
          color: AppTypography.textColorFor(cs.brightness),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: tokens.surfaces.bgElevated,
        selectedItemColor: cs.primary,
        unselectedItemColor: tokens.text.secondary,
        elevation: 8,
      ),
      cardTheme: CardThemeData(
        color: tokens.surfaces.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: tokens.borders.defaultBorder, width: 1),
        ),
        margin: const EdgeInsets.all(0),
      ),
      listTileTheme: ListTileThemeData(
        textColor: tokens.text.primary,
        iconColor: /* context.appColors.icons.primary */ tokens.text.secondary,
        mouseCursor: WidgetStateProperty.all(SystemMouseCursors.click),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          mouseCursor: WidgetStateProperty.all(SystemMouseCursors.click),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          mouseCursor: WidgetStateProperty.all(SystemMouseCursors.click),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          mouseCursor: WidgetStateProperty.all(SystemMouseCursors.click),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          mouseCursor: WidgetStateProperty.all(SystemMouseCursors.click),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          mouseCursor: WidgetStateProperty.all(SystemMouseCursors.click),
        ),
      ),
      switchTheme: SwitchThemeData(
        mouseCursor: WidgetStateProperty.all(SystemMouseCursors.click),
      ),
      checkboxTheme: CheckboxThemeData(
        mouseCursor: WidgetStateProperty.all(SystemMouseCursors.click),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 420),
        showDuration: const Duration(milliseconds: 1800),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        verticalOffset: 14,
        preferBelow: true,
        textStyle: AppTypography.inter(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTypography.textColorFor(cs.brightness),
          letterSpacing: 0.1,
        ),
        decoration: BoxDecoration(
          color: cs.brightness == Brightness.dark
              ? tokens.surfaces.surface3.withValues(alpha: 0.96)
              : tokens.surfaces.bgElevated.withValues(alpha: 0.98),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppTypography.textColorFor(cs.brightness).withValues(
              alpha: cs.brightness == Brightness.dark ? 0.14 : 0.10,
            ),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: cs.brightness == Brightness.dark ? 0.45 : 0.14,
              ),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.inputs.fill,
        labelStyle: AppTypography.bodyMedium.copyWith(
          color: AppTypography.textColorFor(cs.brightness)
              .withValues(alpha: 0.6),
        ),
        hintStyle: AppTypography.bodyMedium.copyWith(
          color: AppTypography.textColorFor(cs.brightness)
              .withValues(alpha: 0.45),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: tokens.inputs.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: tokens.inputs.focusedBorder,
            width: 1.4,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: tokens.inputs.errorBorder),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: tokens.inputs.errorBorder, width: 1.4),
        ),
      ),
      textTheme: AppTypography.buildTextTheme(cs.brightness),
      extensions: <ThemeExtension<dynamic>>[
        tokens, // Only register the single flat AppColors extension!
      ],
    );
  }
}
