import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/widgets/global_search_bar.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';
const Map<String, String> supportedCountries = {
  "IN": "🇮🇳 India",
  "ZZ": "🌐 Global",
  "US": "🇺🇸 USA",
  "GB": "🇬🇧 UK",
  "JP": "🇯🇵 Japan",
  "KR": "🇰🇷 S. Korea",
  "BR": "🇧🇷 Brazil",
  "DE": "🇩🇪 Germany",
  "FR": "🇫🇷 France",
  "CA": "🇨🇦 Canada",
  "AU": "🇦🇺 Australia",
  "MX": "🇲🇽 Mexico",
  "ID": "🇮🇩 Indonesia",
  "AR": "🇦🇷 Argentina",
  "ES": "🇪🇸 Spain",
  "IT": "🇮🇹 Italy",
  "RU": "🇷🇺 Russia",
  "TR": "🇹🇷 Turkey",
  "SA": "🇸🇦 Saudi",
};

class CountryPickerBottomSheet extends StatefulWidget {
  final String currentCode;
  final ValueChanged<String> onSelectCountry;

  const CountryPickerBottomSheet({
    super.key,
    required this.currentCode,
    required this.onSelectCountry,
  });

  static void show(BuildContext context, String currentCode, ValueChanged<String> onSelect) {
    showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CountryPickerBottomSheet(
        currentCode: currentCode,
        onSelectCountry: onSelect,
      ),
    );
  }

  @override
  State<CountryPickerBottomSheet> createState() => _CountryPickerBottomSheetState();
}

class _CountryPickerBottomSheetState extends State<CountryPickerBottomSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final filteredCountries = supportedCountries.entries.where((e) {
      return e.value.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          e.key.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.60,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16161E) : const Color(0xFFFBF8F2),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: isDark ? const Color(0xFF2C2B38) : const Color(0xFFE2DED0),
          width: 1.0,
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          // Drag handle
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.18) : Colors.black.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                AppIcon(
                  AppIcons.language,
                  color: context.appColors.primaryAccent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  tr.tSelectChartRegion,
                  style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF181824),
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Spacer(),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: AppIcon(
                        AppIcons.close,
                        color: isDark ? Colors.white54 : Colors.black45,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Universal GlobalSearchBar with 3D Texture
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: GlobalSearchBar(
              controller: _searchController,
              hintText: tr.tSearchLocation,
              onChanged: (val) => setState(() => _searchQuery = val),
              height: 44,
              borderRadius: 16,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              backgroundColor: isDark ? const Color(0xFF1E1E26) : Colors.white,
              borderColor: isDark ? const Color(0xFF383748) : const Color(0xFFB4AFD0),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.40)
                      : const Color(0xFF7E769E).withValues(alpha: 0.28),
                  blurRadius: 4,
                  offset: const Offset(0, 2.5),
                ),
                BoxShadow(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.white.withValues(alpha: 0.95),
                  blurRadius: 0,
                  offset: const Offset(0, -1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4-Items-Per-Row 3D Grid (Sleek & Snug height)
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                childAspectRatio: 2.7,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: filteredCountries.length,
              itemBuilder: (context, idx) {
                final entry = filteredCountries[idx];
                final isSelected = widget.currentCode == entry.key;
                final accent = context.appColors.primaryAccent;

                final itemBg = isSelected
                    ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
                    : (isDark ? const Color(0xFF1E1E26) : Colors.white);

                final itemBorder = isSelected
                    ? accent
                    : (isDark ? const Color(0xFF383748) : const Color(0xFFC0BCDC));

                final shadowColor = isSelected
                    ? accent.withValues(alpha: 0.35)
                    : (isDark
                        ? Colors.black.withValues(alpha: 0.40)
                        : const Color(0xFF8880A4).withValues(alpha: 0.22));

                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      widget.onSelectCountry(entry.key);
                      Navigator.pop(context);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: itemBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: itemBorder,
                          width: isSelected ? 1.4 : 1.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: shadowColor,
                            blurRadius: 2.5,
                            offset: const Offset(0, 1.5),
                          ),
                          BoxShadow(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : Colors.white.withValues(alpha: 0.95),
                            blurRadius: 0,
                            offset: const Offset(0, -1),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _CountryFlagIcon(code: entry.key),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _countryLabel(entry.value),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isSelected
                                        ? accent
                                        : (isDark
                                            ? Colors.white.withValues(alpha: 0.95)
                                            : const Color(0xFF181824)),
                                    fontSize: 12,
                                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                                    letterSpacing: -0.2,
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
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}


String _countryLabel(String raw) {
  final idx = raw.indexOf(' ');
  return idx >= 0 ? raw.substring(idx + 1).trim() : raw;
}

class _CountryFlagIcon extends StatelessWidget {
  const _CountryFlagIcon({required this.code});
  final String code;

  @override
  Widget build(BuildContext context) {
    if (code == 'ZZ') {
      return const Icon(Icons.public_rounded, size: 16, color: Color(0xFF3B82F6));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: Container(
        width: 20,
        height: 14,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.black.withValues(alpha: 0.14), width: 0.5),
          borderRadius: BorderRadius.circular(3),
        ),
        child: CustomPaint(
          painter: _FlagPainter(code),
          size: const Size(20, 14),
        ),
      ),
    );
  }
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.code);
  final String code;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final p = Paint();

    void hStripes(List<Color> colors) {
      final sh = h / colors.length;
      for (var i = 0; i < colors.length; i++) {
        p.color = colors[i];
        canvas.drawRect(Rect.fromLTWH(0, i * sh, w, sh + 0.5), p);
      }
    }

    void vStripes(List<Color> colors) {
      final sw = w / colors.length;
      for (var i = 0; i < colors.length; i++) {
        p.color = colors[i];
        canvas.drawRect(Rect.fromLTWH(i * sw, 0, sw + 0.5, h), p);
      }
    }

    switch (code) {
      case 'IN':
        hStripes(const [Color(0xFFFF9933), Colors.white, Color(0xFF138808)]);
        p.color = const Color(0xFF000080);
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.14, p);
        break;
      case 'US':
        hStripes(const [Color(0xFFB22234), Colors.white, Color(0xFFB22234), Colors.white, Color(0xFFB22234)]);
        p.color = const Color(0xFF3C3B6E);
        canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.45, h * 0.55), p);
        break;
      case 'GB':
        p.color = const Color(0xFF012169);
        canvas.drawRect(Offset.zero & size, p);
        p.color = Colors.white;
        canvas.drawRect(Rect.fromLTWH(w * 0.40, 0, w * 0.20, h), p);
        canvas.drawRect(Rect.fromLTWH(0, h * 0.36, w, h * 0.28), p);
        p.color = const Color(0xFFC8102E);
        canvas.drawRect(Rect.fromLTWH(w * 0.44, 0, w * 0.12, h), p);
        canvas.drawRect(Rect.fromLTWH(0, h * 0.41, w, h * 0.18), p);
        break;
      case 'JP':
        p.color = Colors.white;
        canvas.drawRect(Offset.zero & size, p);
        p.color = const Color(0xFFBC002D);
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.28, p);
        break;
      case 'KR':
        p.color = Colors.white;
        canvas.drawRect(Offset.zero & size, p);
        p.color = const Color(0xFFCD2E3A);
        canvas.drawArc(Rect.fromCircle(center: Offset(w / 2, h / 2), radius: h * 0.27), 3.14159, 3.14159, true, p);
        p.color = const Color(0xFF0047A0);
        canvas.drawArc(Rect.fromCircle(center: Offset(w / 2, h / 2), radius: h * 0.27), 0, 3.14159, true, p);
        break;
      case 'BR':
        p.color = const Color(0xFF009C3B);
        canvas.drawRect(Offset.zero & size, p);
        p.color = const Color(0xFFFFDF00);
        final path = Path()
          ..moveTo(w / 2, h * 0.14)
          ..lineTo(w * 0.86, h / 2)
          ..lineTo(w / 2, h * 0.86)
          ..lineTo(w * 0.14, h / 2)
          ..close();
        canvas.drawPath(path, p);
        p.color = const Color(0xFF002776);
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.18, p);
        break;
      case 'DE':
        hStripes(const [Color(0xFF000000), Color(0xFFDD0000), Color(0xFFFFCE00)]);
        break;
      case 'FR':
        vStripes(const [Color(0xFF0055A4), Colors.white, Color(0xFFEF4135)]);
        break;
      case 'CA':
        vStripes(const [Color(0xFFFF0000), Colors.white, Color(0xFFFF0000)]);
        p.color = const Color(0xFFFF0000);
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.20, p);
        break;
      case 'AU':
        p.color = const Color(0xFF00008B);
        canvas.drawRect(Offset.zero & size, p);
        p.color = const Color(0xFFFF0000);
        canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.42, h * 0.48), p);
        p.color = Colors.white;
        canvas.drawCircle(Offset(w * 0.72, h * 0.50), h * 0.10, p);
        break;
      case 'MX':
        vStripes(const [Color(0xFF006847), Colors.white, Color(0xFFCE1126)]);
        p.color = const Color(0xFF795548);
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.14, p);
        break;
      case 'ID':
        hStripes(const [Color(0xFFFF0000), Colors.white]);
        break;
      case 'AR':
        hStripes(const [Color(0xFF74ACDF), Colors.white, Color(0xFF74ACDF)]);
        p.color = const Color(0xFFF6B40E);
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.14, p);
        break;
      case 'ES':
        hStripes(const [Color(0xFFAA151B), Color(0xFFF1BF00), Color(0xFFF1BF00), Color(0xFFAA151B)]);
        break;
      case 'IT':
        vStripes(const [Color(0xFF009246), Colors.white, Color(0xFFCE2B37)]);
        break;
      case 'RU':
        hStripes(const [Colors.white, Color(0xFF0039A6), Color(0xFFD52B1E)]);
        break;
      case 'TR':
        p.color = const Color(0xFFE30A17);
        canvas.drawRect(Offset.zero & size, p);
        p.color = Colors.white;
        canvas.drawCircle(Offset(w * 0.42, h / 2), h * 0.24, p);
        p.color = const Color(0xFFE30A17);
        canvas.drawCircle(Offset(w * 0.48, h / 2), h * 0.19, p);
        break;
      case 'SA':
        p.color = const Color(0xFF006C35);
        canvas.drawRect(Offset.zero & size, p);
        p.color = Colors.white;
        canvas.drawRect(Rect.fromLTWH(w * 0.22, h * 0.62, w * 0.56, h * 0.12), p);
        break;
      default:
        p.color = const Color(0xFF64748B);
        canvas.drawRect(Offset.zero & size, p);
    }
  }

  @override
  bool shouldRepaint(covariant _FlagPainter oldDelegate) => oldDelegate.code != code;
}
