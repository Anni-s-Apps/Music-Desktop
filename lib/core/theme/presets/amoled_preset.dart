import 'package:flutter/material.dart';
import '../app_colors.dart';

const AppColors amoledDark = AppColors(
  primaryAccent: Color(0xFF67B1FF),
  onPrimaryAccent: Color(0xFF071A31),
  secondaryAccent: Color(0xFF9DD3FF),
  onSecondaryAccent: Color(0xFF09263D),
  pageBgColor: Color(0xFF000000),      // AMOLED Base, used as page background, watch_party_chat.dart
  elevatedPageBgColor: Color(0xFF050505), // Secondary pages or sections, global_segmented_tab_bar.dart
  cardBgColor: Color(0xFF0A0A0A),         // standard container backgrounds, watch_history_item_widget.dart
  streakCardBgColor: Color(0xFF121212),   // Profile Streak Card background, distinct from black pageBgColor
  elevatedCardBgColor: Color(0xFF101010), // sub-containers/elevated elements, watch_history_item_widget.dart
  sheetBgColor: Color(0xFF080808),        // bottom sheets or dialog base, watch_party_chat.dart
  watchPartyBtnColor: Color(0xFF0EA5E9),  // Watch Party quick action button
  musicJamBtnColor: Color(0xFF14B8A6),    // Music Jam quick action button
  customizeFeedBtnColor: Color(0xFF101010), // Customize Feed quick action button
  borderColorSubtle: Color(0xFF1F1F1F),   // divider lines, subtle borders, global_segmented_tab_bar.dart
  borderColorStrong: Color(0xFF343434),   // active boundaries or active inputs, global_search_bar.dart
  borderFocusColor: Color(0xFF67B1FF),    // focus indicator borders, watch_party_chat.dart
  textPrimaryColor: Color(0xFFFFFFFF),    // strict White primary text for Dark theme
  textSecondaryColor: Color(0xB3FFFFFF),  // White @ 70% secondary text for Dark theme
  textTertiaryColor: Color(0x80FFFFFF),   // White @ 50% muted text for Dark theme
  textOnAccentColor: Color(0xFF071A31),   // contrast text inside primary buttons
  iconPrimaryColor: Color(0xFFFFFFFF),    // strict White icons for Dark theme
  iconSecondaryColor: Color(0xB3FFFFFF),  // White @ 70% muted icons for Dark theme
  iconAccentColor: Color(0xFF67B1FF),     // interactive/selected icons accent
  statusSuccess: Color(0xFF43D496),       // success/positive states
  statusWarning: Color(0xFFF0B45C),       // warning/pending states
  statusError: Color(0xFFEF6A83),         // error/destructive actions
  statusInfo: Color(0xFF67B1FF),          // helpful alerts or info callouts
  notificationMinimal: Color(0xFF4F8EF7), // Minimal (blue)
  notificationCompact: Color(0xFF9B7BF7), // Compact (violet)
  notificationStandard: Color(0xFF3DCA8C), // Standard (green)
  notificationBanner: Color(0xFFF0A63D),  // Banner (amber)
  notificationToast: Color(0xFF45C4C9),   // Toast (cyan)
  notificationWideCard: Color(0xFFF06A8E), // Wide Card (rose)
  badgeBgColor: Color(0xFF1A1A1A),        // badge/chip pill background, profile STREAK/PREMIUM pills
  circularButtonBgColor: Color(0xFF1A1A1A),   // Circular buttons background (back/trailer play)
  onboardingBtnColor: Color(0xFFFAF9F6),
);

const AppColors amoledLight = AppColors(
  primaryAccent: Color(0xFF8B4513),
  onPrimaryAccent: Color(0xFFFFFFFF),
  secondaryAccent: Color(0xFF6B8E23),
  onSecondaryAccent: Color(0xFFFFFFFF),
  pageBgColor: Color(0xFFFFF3DB), // Kesar Milk (Saffron Cream), used as main page background on all screen bases
  elevatedPageBgColor: Color(0xFFF7F8FA),
  cardBgColor: Color(0xFFFFFFFF),
  streakCardBgColor: Color(0xFFFFFFFF), // Profile Streak Card background, white card distinct from cream pageBgColor
  elevatedCardBgColor: Color(0xFFF0F1F4),
  sheetBgColor: Color(0xFFFFFFFF),
  watchPartyBtnColor: Color(0xFF0EA5E9),  // Watch Party quick action button
  musicJamBtnColor: Color(0xFF14B8A6),    // Music Jam quick action button
  customizeFeedBtnColor: Color(0xFFF0F1F4), // Customize Feed quick action button
  borderColorSubtle: Color(0xFFE0E2E6),
  borderColorStrong: Color(0xFFB0B4C0),
  borderFocusColor: Color(0xFF8B4513),
  textPrimaryColor: Color(0xFF111111),    // strict Black primary text for Light theme
  textSecondaryColor: Color(0x99111111),  // Black @ 60% secondary text for Light theme
  textTertiaryColor: Color(0x73111111),   // Black @ 45% muted text for Light theme
  textOnAccentColor: Color(0xFFFFFFFF),
  iconPrimaryColor: Color(0xFF1D1B20),    // strict Black icons for Light theme
  iconSecondaryColor: Color(0x991D1B20),  // Black @ 60% muted icons for Light theme
  iconAccentColor: Color(0xFF8B4513),     // interactive/selected icons accent
  statusSuccess: Color(0xFF1B8A69),
  statusWarning: Color(0xFFB86E1F),
  statusError: Color(0xFFBF2E4D),
  statusInfo: Color(0xFF1E88A8),
  notificationMinimal: Color(0xFF2E6BD8), // Minimal (blue)
  notificationCompact: Color(0xFF6D4FD6), // Compact (violet)
  notificationStandard: Color(0xFF1B8A69), // Standard (green)
  notificationBanner: Color(0xFFC07A10),  // Banner (amber)
  notificationToast: Color(0xFF17848A),   // Toast (cyan)
  notificationWideCard: Color(0xFFC73E64), // Wide Card (rose)
  badgeBgColor: Color(0xFFFFFFFF),        // badge/chip pill background, profile STREAK/PREMIUM pills
  circularButtonBgColor: Color(0xFFFFFFFF),   // Circular buttons background (back/trailer play)
  onboardingBtnColor: Color(0xFFFAF9F6),
);
