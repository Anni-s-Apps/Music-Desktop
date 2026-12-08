import 'package:flutter/material.dart';

// --- New Flat AppColors ThemeExtension ---
// This file is the single source of truth for all color tokens in AniPlix.

@immutable
class AppColors extends ThemeExtension<AppColors> {
  // --- 1. Token Definitions (IDs) ---
  final Color primaryAccent;
  final Color onPrimaryAccent;
  final Color secondaryAccent;
  final Color onSecondaryAccent;
  
  // Surfaces
  final Color pageBgColor;
  final Color elevatedPageBgColor;
  final Color cardBgColor;
  final Color streakCardBgColor;
  final Color elevatedCardBgColor;
  final Color sheetBgColor;

  // New buttons & components with hot-reload fallbacks
  final Color? _watchPartyBtnColor;
  final Color? _musicJamBtnColor;
  final Color? _customizeFeedBtnColor;
  final Color? _circularButtonBgColor;
  final Color? _onboardingBtnColor;
  
  Color get watchPartyBtnColor => _watchPartyBtnColor ?? const Color(0xFF0EA5E9);
  Color get musicJamBtnColor => _musicJamBtnColor ?? const Color(0xFF14B8A6);
  Color get customizeFeedBtnColor => _customizeFeedBtnColor ?? const Color(0xFF101010);
  Color get circularButtonBgColor => _circularButtonBgColor ?? const Color(0x73000000);
  Color get onboardingBtnColor => _onboardingBtnColor ?? primaryAccent;
  
  // Borders
  final Color borderColorSubtle;
  final Color borderColorStrong;
  final Color borderFocusColor;
  
  // Text
  final Color textPrimaryColor;
  final Color textSecondaryColor;
  final Color textTertiaryColor;
  final Color textOnAccentColor;

  // Icons (strict theme-aware, see AppIcons)
  final Color? _iconPrimaryColor;
  final Color? _iconSecondaryColor;
  final Color? _iconAccentColor;

  Color get iconPrimaryColor => _iconPrimaryColor ?? const Color(0xFFFFFFFF);
  Color get iconSecondaryColor => _iconSecondaryColor ?? const Color(0xB3FFFFFF);
  Color get iconAccentColor => _iconAccentColor ?? primaryAccent;
  
  // Status
  final Color statusSuccess;
  final Color statusWarning;
  final Color statusError;
  final Color statusInfo;

  // Notifications — one token per display style
  final Color notificationMinimal;
  final Color notificationCompact;
  final Color notificationStandard;
  final Color notificationBanner;
  final Color notificationToast;
  final Color notificationWideCard;

  // Badges with hot-reload fallbacks
  final Color? _badgeBgColor;

  Color get badgeBgColor => _badgeBgColor ?? const Color(0xFF1A1A1A);

  const AppColors({
    required this.primaryAccent,
    required this.onPrimaryAccent,
    required this.secondaryAccent,
    required this.onSecondaryAccent,
    required this.pageBgColor,
    required this.elevatedPageBgColor,
    required this.cardBgColor,
    required this.streakCardBgColor,
    required this.elevatedCardBgColor,
    required this.sheetBgColor,
    Color? watchPartyBtnColor,
    Color? musicJamBtnColor,
    Color? customizeFeedBtnColor,
    required this.borderColorSubtle,
    required this.borderColorStrong,
    required this.borderFocusColor,
    required this.textPrimaryColor,
    required this.textSecondaryColor,
    required this.textTertiaryColor,
    required this.textOnAccentColor,
    Color? iconPrimaryColor,
    Color? iconSecondaryColor,
    Color? iconAccentColor,
    required this.statusSuccess,
    required this.statusWarning,
    required this.statusError,
    required this.statusInfo,
    required this.notificationMinimal,
    required this.notificationCompact,
    required this.notificationStandard,
    required this.notificationBanner,
    required this.notificationToast,
    required this.notificationWideCard,
    Color? badgeBgColor,
    Color? circularButtonBgColor,
    Color? onboardingBtnColor,
  }) :
       _watchPartyBtnColor = watchPartyBtnColor,
       _musicJamBtnColor = musicJamBtnColor,
       _customizeFeedBtnColor = customizeFeedBtnColor,
       _badgeBgColor = badgeBgColor,
       _iconPrimaryColor = iconPrimaryColor,
       _iconSecondaryColor = iconSecondaryColor,
       _iconAccentColor = iconAccentColor,
       _circularButtonBgColor = circularButtonBgColor,
       _onboardingBtnColor = onboardingBtnColor;

  // --- 4. Required overrides for ThemeExtension ---
  @override
  AppColors copyWith({
    Color? primaryAccent,
    Color? onPrimaryAccent,
    Color? secondaryAccent,
    Color? onSecondaryAccent,
    Color? pageBgColor,
    Color? elevatedPageBgColor,
    Color? cardBgColor,
    Color? streakCardBgColor,
    Color? elevatedCardBgColor,
    Color? sheetBgColor,
    Color? watchPartyBtnColor,
    Color? musicJamBtnColor,
    Color? customizeFeedBtnColor,
    Color? borderColorSubtle,
    Color? borderColorStrong,
    Color? borderFocusColor,
    Color? textPrimaryColor,
    Color? textSecondaryColor,
    Color? textTertiaryColor,
    Color? textOnAccentColor,
    Color? iconPrimaryColor,
    Color? iconSecondaryColor,
    Color? iconAccentColor,
    Color? statusSuccess,
    Color? statusWarning,
    Color? statusError,
    Color? statusInfo,
    Color? notificationMinimal,
    Color? notificationCompact,
    Color? notificationStandard,
    Color? notificationBanner,
    Color? notificationToast,
    Color? notificationWideCard,
    Color? badgeBgColor,
    Color? circularButtonBgColor,
    Color? onboardingBtnColor,
  }) {
    return AppColors(
      primaryAccent: primaryAccent ?? this.primaryAccent,
      onPrimaryAccent: onPrimaryAccent ?? this.onPrimaryAccent,
      secondaryAccent: secondaryAccent ?? this.secondaryAccent,
      onSecondaryAccent: onSecondaryAccent ?? this.onSecondaryAccent,
      pageBgColor: pageBgColor ?? this.pageBgColor,
      elevatedPageBgColor: elevatedPageBgColor ?? this.elevatedPageBgColor,
      cardBgColor: cardBgColor ?? this.cardBgColor,
      streakCardBgColor: streakCardBgColor ?? this.streakCardBgColor,
      elevatedCardBgColor: elevatedCardBgColor ?? this.elevatedCardBgColor,
      sheetBgColor: sheetBgColor ?? this.sheetBgColor,
      watchPartyBtnColor: watchPartyBtnColor ?? this.watchPartyBtnColor,
      musicJamBtnColor: musicJamBtnColor ?? this.musicJamBtnColor,
      customizeFeedBtnColor: customizeFeedBtnColor ?? this.customizeFeedBtnColor,
      borderColorSubtle: borderColorSubtle ?? this.borderColorSubtle,
      borderColorStrong: borderColorStrong ?? this.borderColorStrong,
      borderFocusColor: borderFocusColor ?? this.borderFocusColor,
      textPrimaryColor: textPrimaryColor ?? this.textPrimaryColor,
      textSecondaryColor: textSecondaryColor ?? this.textSecondaryColor,
      textTertiaryColor: textTertiaryColor ?? this.textTertiaryColor,
      textOnAccentColor: textOnAccentColor ?? this.textOnAccentColor,
      iconPrimaryColor: iconPrimaryColor ?? this.iconPrimaryColor,
      iconSecondaryColor: iconSecondaryColor ?? this.iconSecondaryColor,
      iconAccentColor: iconAccentColor ?? this.iconAccentColor,
      statusSuccess: statusSuccess ?? this.statusSuccess,
      statusWarning: statusWarning ?? this.statusWarning,
      statusError: statusError ?? this.statusError,
      statusInfo: statusInfo ?? this.statusInfo,
      notificationMinimal: notificationMinimal ?? this.notificationMinimal,
      notificationCompact: notificationCompact ?? this.notificationCompact,
      notificationStandard: notificationStandard ?? this.notificationStandard,
      notificationBanner: notificationBanner ?? this.notificationBanner,
      notificationToast: notificationToast ?? this.notificationToast,
      notificationWideCard: notificationWideCard ?? this.notificationWideCard,
      badgeBgColor: badgeBgColor ?? this.badgeBgColor,
      circularButtonBgColor: circularButtonBgColor ?? this.circularButtonBgColor,
      onboardingBtnColor: onboardingBtnColor ?? this.onboardingBtnColor,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      primaryAccent: Color.lerp(primaryAccent, other.primaryAccent, t) ?? primaryAccent,
      onPrimaryAccent: Color.lerp(onPrimaryAccent, other.onPrimaryAccent, t) ?? onPrimaryAccent,
      secondaryAccent: Color.lerp(secondaryAccent, other.secondaryAccent, t) ?? secondaryAccent,
      onSecondaryAccent: Color.lerp(onSecondaryAccent, other.onSecondaryAccent, t) ?? onSecondaryAccent,
      pageBgColor: Color.lerp(pageBgColor, other.pageBgColor, t) ?? pageBgColor,
      elevatedPageBgColor: Color.lerp(elevatedPageBgColor, other.elevatedPageBgColor, t) ?? elevatedPageBgColor,
      cardBgColor: Color.lerp(cardBgColor, other.cardBgColor, t) ?? cardBgColor,
      streakCardBgColor: Color.lerp(streakCardBgColor, other.streakCardBgColor, t) ?? streakCardBgColor,
      elevatedCardBgColor: Color.lerp(elevatedCardBgColor, other.elevatedCardBgColor, t) ?? elevatedCardBgColor,
      sheetBgColor: Color.lerp(sheetBgColor, other.sheetBgColor, t) ?? sheetBgColor,
      watchPartyBtnColor: Color.lerp(watchPartyBtnColor, other.watchPartyBtnColor, t) ?? watchPartyBtnColor,
      musicJamBtnColor: Color.lerp(musicJamBtnColor, other.musicJamBtnColor, t) ?? musicJamBtnColor,
      customizeFeedBtnColor: Color.lerp(customizeFeedBtnColor, other.customizeFeedBtnColor, t) ?? customizeFeedBtnColor,
      borderColorSubtle: Color.lerp(borderColorSubtle, other.borderColorSubtle, t) ?? borderColorSubtle,
      borderColorStrong: Color.lerp(borderColorStrong, other.borderColorStrong, t) ?? borderColorStrong,
      borderFocusColor: Color.lerp(borderFocusColor, other.borderFocusColor, t) ?? borderFocusColor,
      textPrimaryColor: Color.lerp(textPrimaryColor, other.textPrimaryColor, t) ?? textPrimaryColor,
      textSecondaryColor: Color.lerp(textSecondaryColor, other.textSecondaryColor, t) ?? textSecondaryColor,
      textTertiaryColor: Color.lerp(textTertiaryColor, other.textTertiaryColor, t) ?? textTertiaryColor,
      textOnAccentColor: Color.lerp(textOnAccentColor, other.textOnAccentColor, t) ?? textOnAccentColor,
      iconPrimaryColor: Color.lerp(iconPrimaryColor, other.iconPrimaryColor, t) ?? iconPrimaryColor,
      iconSecondaryColor: Color.lerp(iconSecondaryColor, other.iconSecondaryColor, t) ?? iconSecondaryColor,
      iconAccentColor: Color.lerp(iconAccentColor, other.iconAccentColor, t) ?? iconAccentColor,
      statusSuccess: Color.lerp(statusSuccess, other.statusSuccess, t) ?? statusSuccess,
      statusWarning: Color.lerp(statusWarning, other.statusWarning, t) ?? statusWarning,
      statusError: Color.lerp(statusError, other.statusError, t) ?? statusError,
      statusInfo: Color.lerp(statusInfo, other.statusInfo, t) ?? statusInfo,
      notificationMinimal: Color.lerp(notificationMinimal, other.notificationMinimal, t) ?? notificationMinimal,
      notificationCompact: Color.lerp(notificationCompact, other.notificationCompact, t) ?? notificationCompact,
      notificationStandard: Color.lerp(notificationStandard, other.notificationStandard, t) ?? notificationStandard,
      notificationBanner: Color.lerp(notificationBanner, other.notificationBanner, t) ?? notificationBanner,
      notificationToast: Color.lerp(notificationToast, other.notificationToast, t) ?? notificationToast,
      notificationWideCard: Color.lerp(notificationWideCard, other.notificationWideCard, t) ?? notificationWideCard,
      badgeBgColor: Color.lerp(badgeBgColor, other.badgeBgColor, t) ?? badgeBgColor,
      circularButtonBgColor: Color.lerp(circularButtonBgColor, other.circularButtonBgColor, t) ?? circularButtonBgColor,
      onboardingBtnColor: Color.lerp(onboardingBtnColor, other.onboardingBtnColor, t) ?? onboardingBtnColor,
    );
  }
}
