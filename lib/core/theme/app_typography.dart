import 'package:flutter/material.dart';


/// A single registered font family.
///
/// - [family]: the family string used by [TextStyle.fontFamily].
/// - [isBundled]: true when the font ships as a bundled asset (e.g. SukajanBrush).
/// - [asset]: optional pubspec asset path for bundled fonts.
class AppFont {
  final String id;
  final String family;
  final bool isBundled;
  final String? asset;

  const AppFont({
    required this.id,
    required this.family,
    this.isBundled = false,
    this.asset,
  });
}

/// Registry of every font family available in the app.
///
/// To add a font: add a const [AppFont] here (and register the asset under
/// `flutter.fonts` in `pubspec.yaml` if it is bundled).
abstract final class AppFonts {
  // Family name constants (usable in const TextStyle contexts)
  static const String sukajanBrushFamily = 'SukajanBrush';
  static const String interFamily = 'Inter';
  static const String outfitFamily = 'Outfit';
  static const String playfairDisplayFamily = 'Playfair Display';
  static const String dancingScriptFamily = 'Dancing Script';
  static const String robotoMonoFamily = 'Roboto Mono';
  static const String jetBrainsMonoFamily = 'JetBrains Mono';
  static const String orbitronFamily = 'Orbitron';
  static const String spaceMonoFamily = 'Space Mono';
  static const String nunitoFamily = 'Nunito';
  static const String shojumaruFamily = 'Shojumaru';
  static const String shareTechMonoFamily = 'Share Tech Mono';
  static const String cinzelFamily = 'Cinzel';
  static const String specialEliteFamily = 'Special Elite';
  static const String pressStart2pFamily = 'Press Start 2P';
  static const String sacramentoFamily = 'Sacramento';
  static const String bungeeFamily = 'Bungee';
  static const String courierPrimeFamily = 'Courier Prime';
  static const String caveatFamily = 'Caveat';

  // Bundled custom fonts
  static const AppFont sukajanBrush = AppFont(
    id: 'sukajanBrush',
    family: sukajanBrushFamily,
    isBundled: true,
    asset: 'assets/fonts/SukajanBrush.otf',
  );

  // Google Fonts (fetched at runtime by google_fonts)
  static const AppFont inter = AppFont(id: 'inter', family: interFamily);
  static const AppFont outfit = AppFont(id: 'outfit', family: outfitFamily);
  static const AppFont playfairDisplay = AppFont(
    id: 'playfairDisplay',
    family: playfairDisplayFamily,
  );
  static const AppFont dancingScript = AppFont(
    id: 'dancingScript',
    family: dancingScriptFamily,
  );
  static const AppFont robotoMono = AppFont(
    id: 'robotoMono',
    family: robotoMonoFamily,
  );
  static const AppFont jetBrainsMono = AppFont(
    id: 'jetBrainsMono',
    family: jetBrainsMonoFamily,
  );
  static const AppFont orbitron = AppFont(id: 'orbitron', family: orbitronFamily);
  static const AppFont spaceMono = AppFont(id: 'spaceMono', family: spaceMonoFamily);
  static const AppFont nunito = AppFont(id: 'nunito', family: nunitoFamily);
  static const AppFont shojumaru = AppFont(id: 'shojumaru', family: shojumaruFamily);
  static const AppFont shareTechMono = AppFont(
    id: 'shareTechMono',
    family: shareTechMonoFamily,
  );
  static const AppFont cinzel = AppFont(id: 'cinzel', family: cinzelFamily);
  static const AppFont specialElite = AppFont(
    id: 'specialElite',
    family: specialEliteFamily,
  );
  static const AppFont pressStart2p = AppFont(
    id: 'pressStart2p',
    family: pressStart2pFamily,
  );
  static const AppFont sacramento = AppFont(
    id: 'sacramento',
    family: sacramentoFamily,
  );
  static const AppFont bungee = AppFont(id: 'bungee', family: bungeeFamily);
  static const AppFont courierPrime = AppFont(
    id: 'courierPrime',
    family: courierPrimeFamily,
  );
  static const AppFont caveat = AppFont(id: 'caveat', family: caveatFamily);

  static const Map<String, AppFont> _all = {
    'sukajanBrush': sukajanBrush,
    'inter': inter,
    'outfit': outfit,
    'playfairDisplay': playfairDisplay,
    'dancingScript': dancingScript,
    'robotoMono': robotoMono,
    'jetBrainsMono': jetBrainsMono,
    'orbitron': orbitron,
    'spaceMono': spaceMono,
    'nunito': nunito,
    'shojumaru': shojumaru,
    'shareTechMono': shareTechMono,
    'cinzel': cinzel,
    'specialElite': specialElite,
    'pressStart2p': pressStart2p,
    'sacramento': sacramento,
    'bungee': bungee,
    'courierPrime': courierPrime,
    'caveat': caveat,
  };

  static AppFont byId(String id) => _all[id] ?? inter;

  static List<AppFont> get all => List.unmodifiable(_all.values);
}

/// Centralized typography API.
///
/// This is the single source of truth for every font family and text style in
/// AniPlix. It exposes GoogleFonts-compatible helpers so existing call sites
/// can migrate with a pure `GoogleFonts.` -> `AppTypography.` prefix swap.
class AppTypography {
  const AppTypography._();

  /// Active theme brightness used to resolve strict White/Black text colors
  /// from the static (context-free) font helpers. Kept in sync by [AppTheme].
  static Brightness activeBrightness = Brightness.dark;

  /// Global override for font family.
  static String? activeFontFamily = AppFonts.shareTechMonoFamily;

  /// Script font(s) of the language the user chose (empty for English).
  /// Only that language's font is listed, so only it is ever used.
  static List<String> scriptFallback = const [];

  static List<String> get fontFallback =>
      [...scriptFallback, 'Inter', 'Roboto', 'sans-serif'];

  static TextStyle _applyFamily(TextStyle style) {
    if (activeFontFamily != null) {
      return style.copyWith(
        fontFamily: activeFontFamily,
        fontFamilyFallback: fontFallback,
      );
    }
    if (scriptFallback.isNotEmpty) {
      return style.copyWith(fontFamilyFallback: fontFallback);
    }
    return style;
  }

  // ---------------------------------------------------------------------------
  // Strict White/Black color resolution
  // ---------------------------------------------------------------------------

  /// Strict text color for a theme brightness: White in dark, Black in light.
  static Color textColorFor(Brightness brightness) =>
      brightness == Brightness.dark ? Colors.white : Colors.black;

  /// Text color (Black or White) that contrasts with [background].
  static Color textColorOn(Color background) =>
      background.computeLuminance() > 0.5 ? Colors.black : Colors.white;

  /// Context-aware strict text color resolved from the active theme.
  static Color textColor(BuildContext context) =>
      textColorFor(Theme.of(context).brightness);

  /// Enforces the strict White/Black text policy:
  ///
  /// - null passes through unchanged (theme DefaultTextStyle already resolves
  ///   to strict White/Black).
  /// - White/Black/gray opacity variants are preserved as-is.
  /// - Saturated primary colors (blue, red, green, gold, pink, ...) are snapped
  ///   to White (dark theme) or Black (light theme), preserving alpha.
  static Color? _enforceTextColor(Color? color) {
    if (color == null) return null;
    final hsv = HSVColor.fromColor(color);
    if (hsv.saturation < 0.35) return color;
    final alpha = color.a;
    return textColorFor(activeBrightness).withValues(alpha: alpha);
  }

  // ---------------------------------------------------------------------------
  // Semantic text styles
  // ---------------------------------------------------------------------------

  static Color get _primary => textColorFor(activeBrightness);
  static Color get _secondary =>
      activeBrightness == Brightness.dark
          ? Colors.white.withValues(alpha: 0.7)
          : Colors.black.withValues(alpha: 0.6);
  static Color get _tertiary =>
      activeBrightness == Brightness.dark
          ? Colors.white.withValues(alpha: 0.45)
          : Colors.black.withValues(alpha: 0.45);

  /// Brand display style using the bundled SukajanBrush custom font.
  static TextStyle get brand => _applyFamily(TextStyle(
        fontFamily: AppFonts.sukajanBrushFamily,
        color: _primary,
        fontSize: 42,
        height: 1.15,
        letterSpacing: 1.0,
      ));

  static TextStyle get displayLarge => _applyFamily(TextStyle(
        fontFamily: AppFonts.outfitFamily,
        color: _primary,
        fontSize: 34,
        fontWeight: FontWeight.w800,
        height: 1.1,
      ));

  static TextStyle get headlineLarge => _applyFamily(TextStyle(
        fontFamily: AppFonts.outfitFamily,
        color: _primary,
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ));

  static TextStyle get headlineMedium => _applyFamily(TextStyle(
        fontFamily: AppFonts.outfitFamily,
        color: _primary,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.25,
      ));

  static TextStyle get headlineSmall => _applyFamily(TextStyle(
        fontFamily: AppFonts.outfitFamily,
        color: _primary,
        fontSize: 19,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ));

  static TextStyle get titleLarge => _applyFamily(TextStyle(
        fontFamily: AppFonts.outfitFamily,
        color: _primary,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ));

  static TextStyle get titleMedium => _applyFamily(TextStyle(
        fontFamily: AppFonts.outfitFamily,
        color: _secondary,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ));

  static TextStyle get titleSmall => _applyFamily(TextStyle(
        fontFamily: AppFonts.interFamily,
        color: _secondary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.4,
      ));

  static TextStyle get bodyLarge => _applyFamily(TextStyle(
        fontFamily: AppFonts.interFamily,
        color: _primary,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ));

  static TextStyle get bodyMedium => _applyFamily(TextStyle(
        fontFamily: AppFonts.interFamily,
        color: _secondary,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ));

  static TextStyle get bodySmall => _applyFamily(TextStyle(
        fontFamily: AppFonts.interFamily,
        color: _tertiary,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.45,
      ));

  static TextStyle get labelLarge => _applyFamily(TextStyle(
        fontFamily: AppFonts.outfitFamily,
        color: _primary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
      ));

  static TextStyle get labelMedium => _applyFamily(TextStyle(
        fontFamily: AppFonts.interFamily,
        color: _secondary,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
      ));

  static TextStyle get labelSmall => _applyFamily(TextStyle(
        fontFamily: AppFonts.interFamily,
        color: _tertiary,
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.3,
      ));

  static TextStyle get caption => _applyFamily(TextStyle(
        fontFamily: AppFonts.interFamily,
        color: _tertiary,
        fontSize: 11,
        fontWeight: FontWeight.w400,
        height: 1.4,
      ));

  static TextStyle get button => _applyFamily(TextStyle(
        fontFamily: AppFonts.outfitFamily,
        color: _primary,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ));

  /// Material [TextTheme] built from the strict White/Black typography system.
  static TextTheme buildTextTheme(Brightness brightness) {
    final previous = activeBrightness;
    activeBrightness = brightness;
    final theme = TextTheme(
      displayLarge: displayLarge,
      displayMedium: headlineLarge,
      displaySmall: headlineMedium,
      headlineLarge: headlineLarge,
      headlineMedium: headlineMedium,
      headlineSmall: headlineSmall,
      titleLarge: titleLarge,
      titleMedium: titleMedium,
      titleSmall: titleSmall,
      bodyLarge: bodyLarge,
      bodyMedium: bodyMedium,
      bodySmall: bodySmall,
      labelLarge: labelLarge,
      labelMedium: labelMedium,
      labelSmall: labelSmall,
    );
    activeBrightness = previous;
    return theme;
  }

  // ---------------------------------------------------------------------------
  // GoogleFonts-compatible font helpers.
  // Each method mirrors the GoogleFonts API for the parameters actually used in
  // the codebase and routes color through the strict White/Black enforcement.
  // ---------------------------------------------------------------------------

  static TextStyle _bundled(
    AppFont font, {
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) {
    final base = textStyle ?? const TextStyle();
    return _applyFamily(base.copyWith(
      fontFamily: font.family,
      color: _enforceTextColor(color),
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      letterSpacing: letterSpacing,
      height: height,
      shadows: shadows,
      decoration: decoration,
    ));
  }

  // Bundled custom fonts
  static TextStyle sukajanBrush({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.sukajanBrush,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  // Google Fonts families
  static TextStyle inter({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.inter,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle outfit({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.outfit,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle playfairDisplay({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.playfairDisplay,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle dancingScript({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.dancingScript,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle robotoMono({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.robotoMono,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle jetBrainsMono({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.jetBrainsMono,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle orbitron({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.orbitron,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle spaceMono({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.spaceMono,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle nunito({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.nunito,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle shojumaru({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.shojumaru,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle shareTechMono({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.shareTechMono,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle cinzel({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.cinzel,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle specialElite({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.specialElite,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle pressStart2p({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.pressStart2p,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle sacramento({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.sacramento,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle bungee({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.bungee,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle courierPrime({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.courierPrime,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );

  static TextStyle caveat({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) => _bundled(
    AppFonts.caveat,
    textStyle: textStyle,
    color: color,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: height,
    shadows: shadows,
    decoration: decoration,
  );
}

/// Context helpers for resolving strict text colors and typography.
extension AppTypographyContextX on BuildContext {
  /// Strict White/Black text color resolved from the active theme.
  Color get appTextColor => AppTypography.textColorFor(Theme.of(this).brightness);

  /// Contrasting strict text color for [background].
  Color appTextColorOn(Color background) => AppTypography.textColorOn(background);

  /// Material [TextTheme] for the active brightness.
  TextTheme get appTextTheme =>
      AppTypography.buildTextTheme(Theme.of(this).brightness);
}
