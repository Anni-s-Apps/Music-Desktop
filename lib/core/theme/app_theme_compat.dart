import 'package:flutter/material.dart';
import './app_colors.dart';

// --- Compatibility Classes to avoid breaking existing code ---

class AppStatusColors {
  final Color success;
  final Color onSuccess;
  final Color warning;
  final Color onWarning;
  final Color info;
  final Color onInfo;
  final Color neutral;
  final Color onNeutral;

  const AppStatusColors({
    required this.success,
    required this.onSuccess,
    required this.warning,
    required this.onWarning,
    required this.info,
    required this.onInfo,
    required this.neutral,
    required this.onNeutral,
  });
}

class AppSurfaceColors {
  final Color card;
  final Color elevatedCard;
  final Color glass;
  final Color sheet;
  final Color bgBase;
  final Color bgElevated;
  final Color bgOverlay;
  final Color surface1;
  final Color surface2;
  final Color surface3;

  const AppSurfaceColors({
    required this.card,
    required this.elevatedCard,
    required this.glass,
    required this.sheet,
    required this.bgBase,
    required this.bgElevated,
    required this.bgOverlay,
    required this.surface1,
    required this.surface2,
    required this.surface3,
  });
}

class AppBorderColors {
  final Color defaultBorder;
  final Color subtle;
  final Color strong;
  final Color focus;
  final Color error;
  final Color disabled;

  const AppBorderColors({
    required this.defaultBorder,
    required this.subtle,
    required this.strong,
    required this.focus,
    required this.error,
    required this.disabled,
  });
}

class AppOverlayColors {
  final Color scrim;
  final Color scrimLight;
  final Color scrimMedium;
  final Color scrimDeep;
  final Color playerOverlay;
  final Color shimmerBase;
  final Color shimmerHighlight;

  const AppOverlayColors({
    required this.scrim,
    required this.scrimLight,
    required this.scrimMedium,
    required this.scrimDeep,
    required this.playerOverlay,
    required this.shimmerBase,
    required this.shimmerHighlight,
  });
}

class AppTextColors {
  final Color primary;
  final Color secondary;
  final Color tertiary;
  final Color disabled;
  final Color hint;
  final Color onAccent;

  const AppTextColors({
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.disabled,
    required this.hint,
    required this.onAccent,
  });
}

class AppInputColors {
  final Color fill;
  final Color border;
  final Color hoveredBorder;
  final Color focusedBorder;
  final Color errorBorder;
  final Color cursor;
  final Color label;
  final Color hint;

  const AppInputColors({
    required this.fill,
    required this.border,
    required this.hoveredBorder,
    required this.focusedBorder,
    required this.errorBorder,
    required this.cursor,
    required this.label,
    required this.hint,
  });
}

class AppInteractiveColors {
  final Color chipBackground;
  final Color chipSelectedBackground;
  final Color chipLabel;
  final Color disabledBackground;
  final Color disabledText;

  const AppInteractiveColors({
    required this.chipBackground,
    required this.chipSelectedBackground,
    required this.chipLabel,
    required this.disabledBackground,
    required this.disabledText,
  });
}

class AppDisplayColors {
  final Color subtitleText;
  final Color subtitleBackground;
  final Color subtitleShadow;
  final Color playerSkip;

  const AppDisplayColors({
    required this.subtitleText,
    required this.subtitleBackground,
    required this.subtitleShadow,
    required this.playerSkip,
  });
}

class AppBadgeColors {
  final Color active;
  final Color onActive;
  final Color premium;
  final Color onPremium;
  final Color muted;
  final Color onMuted;
  final Color alert;
  final Color onAlert;

  const AppBadgeColors({
    required this.active,
    required this.onActive,
    required this.premium,
    required this.onPremium,
    required this.muted,
    required this.onMuted,
    required this.alert,
    required this.onAlert,
  });
}

/// Theme-aware icon color tokens (White in Dark, Black in Light).
class AppIconColors {
  final Color primary;
  final Color secondary;
  final Color accent;

  const AppIconColors({
    required this.primary,
    required this.secondary,
    required this.accent,
  });
}

// --- Compatibility Extension mapping flat AppColors to old nested properties ---

extension AppColorsCompatX on AppColors {
  AppStatusColors get status => AppStatusColors(
    success: statusSuccess,
    onSuccess: onPrimaryAccent,
    warning: statusWarning,
    onWarning: onPrimaryAccent,
    info: statusInfo,
    onInfo: onPrimaryAccent,
    neutral: textTertiaryColor,
    onNeutral: textPrimaryColor,
  );

  AppSurfaceColors get surfaces => AppSurfaceColors(
    card: cardBgColor,
    elevatedCard: elevatedCardBgColor,
    glass: cardBgColor.withValues(alpha: 0.3),
    sheet: sheetBgColor,
    bgBase: pageBgColor,
    bgElevated: elevatedPageBgColor,
    bgOverlay: pageBgColor.withValues(alpha: 0.8),
    surface1: elevatedPageBgColor,
    surface2: cardBgColor,
    surface3: elevatedCardBgColor,
  );

  AppBorderColors get borders => AppBorderColors(
    defaultBorder: borderColorSubtle,
    subtle: borderColorSubtle,
    strong: borderColorStrong,
    focus: borderFocusColor,
    error: statusError,
    disabled: borderColorSubtle.withValues(alpha: 0.5),
  );

  AppOverlayColors get overlays => AppOverlayColors(
    scrim: Colors.black.withValues(alpha: 0.7),
    scrimLight: Colors.black.withValues(alpha: 0.5),
    scrimMedium: Colors.black.withValues(alpha: 0.7),
    scrimDeep: Colors.black.withValues(alpha: 0.85),
    playerOverlay: Colors.black.withValues(alpha: 0.65),
    shimmerBase: elevatedPageBgColor,
    shimmerHighlight: elevatedCardBgColor,
  );

  AppTextColors get text => AppTextColors(
    primary: textPrimaryColor,
    secondary: textSecondaryColor,
    tertiary: textTertiaryColor,
    disabled: textTertiaryColor.withValues(alpha: 0.6),
    hint: textTertiaryColor,
    onAccent: textOnAccentColor,
  );

  AppInputColors get inputs => AppInputColors(
    fill: elevatedPageBgColor,
    border: borderColorSubtle,
    hoveredBorder: borderColorStrong,
    focusedBorder: borderFocusColor,
    errorBorder: statusError,
    cursor: primaryAccent,
    label: textSecondaryColor,
    hint: textTertiaryColor,
  );

  AppInteractiveColors get interactive => AppInteractiveColors(
    chipBackground: elevatedPageBgColor,
    chipSelectedBackground: primaryAccent.withValues(alpha: 0.15),
    chipLabel: textPrimaryColor,
    disabledBackground: elevatedPageBgColor.withValues(alpha: 0.5),
    disabledText: textTertiaryColor,
  );

  AppDisplayColors get display => AppDisplayColors(
    subtitleText: Colors.white,
    subtitleBackground: Colors.black.withValues(alpha: 0.7),
    subtitleShadow: Colors.black.withValues(alpha: 0.85),
    playerSkip: statusWarning,
  );

  AppBadgeColors get badges => AppBadgeColors(
    active: statusSuccess.withValues(alpha: 0.2),
    onActive: statusSuccess,
    premium: statusWarning.withValues(alpha: 0.2),
    onPremium: statusWarning,
    muted: elevatedPageBgColor,
    onMuted: textSecondaryColor,
    alert: statusError.withValues(alpha: 0.2),
    onAlert: statusError,
  );

  AppIconColors get icons => AppIconColors(
    primary: iconPrimaryColor,
    secondary: iconSecondaryColor,
    accent: iconAccentColor,
  );

  // --- ColorScheme-mirroring compatibility getters ---
  // Allow `cs.primary`, `scheme.onSurface`, `theme.colorScheme.surface` etc.
  // to resolve through the flat AppColors tokens after migration.
  Brightness get brightness =>
      pageBgColor.computeLuminance() > 0.5 ? Brightness.light : Brightness.dark;
  Color get primary => primaryAccent;
  Color get onPrimary => onPrimaryAccent;
  Color get secondary => secondaryAccent;
  Color get onSecondary => onSecondaryAccent;
  Color get surface => pageBgColor;
  Color get onSurface => textPrimaryColor;
  Color get error => statusError;
  Color get onError => onPrimaryAccent;
  Color get tertiary => secondaryAccent;
  Color get onTertiary => onSecondaryAccent;
  Color get surfaceDim => pageBgColor;
  Color get surfaceBright => elevatedPageBgColor;
  Color get surfaceContainerLowest => pageBgColor;
  Color get surfaceContainerLow => elevatedPageBgColor;
  Color get surfaceContainer => cardBgColor;
  Color get surfaceContainerHigh => cardBgColor;
  Color get surfaceContainerHighest => elevatedCardBgColor;
  Color get surfaceVariant => cardBgColor;
  Color get onSurfaceVariant => textSecondaryColor;
  Color get outline => borderColorSubtle;
  Color get outlineVariant => borderColorSubtle;
  Color get primaryContainer => primaryAccent.withValues(alpha: 0.15);
  Color get onPrimaryContainer => primaryAccent;
  Color get secondaryContainer => secondaryAccent.withValues(alpha: 0.15);
  Color get onSecondaryContainer => secondaryAccent;
  Color get tertiaryContainer => secondaryAccent.withValues(alpha: 0.15);
  Color get onTertiaryContainer => secondaryAccent;
  Color get errorContainer => statusError.withValues(alpha: 0.15);
  Color get onErrorContainer => statusError;
  Color get inverseSurface => pageBgColor;
  Color get inversePrimary => primaryAccent;
  Color get inverseOnSurface => textPrimaryColor;
  Color get onInverseSurface => textPrimaryColor;
  Color get scrim => Colors.black.withValues(alpha: 0.7);
  Color get shadow => Colors.black;
}
