import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import '../../models/simp_models.dart';
import '../simp_mood_details_screen.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';

Color _getMoodColor(String title) {
  final lower = title.toLowerCase();
  if (lower.contains("chill") || lower.contains("relax")) return const Color(0xFF00B4D8);
  if (lower.contains("energy") || lower.contains("boost") || lower.contains("power")) return const Color(0xFFFF9E00);
  if (lower.contains("workout") || lower.contains("gym") || lower.contains("fitness")) return const Color(0xFFFF3366);
  if (lower.contains("party") || lower.contains("dance") || lower.contains("club")) return const Color(0xFF9D4EDD);
  if (lower.contains("focus") || lower.contains("study") || lower.contains("work")) return const Color(0xFF3A86FF);
  if (lower.contains("romance") || lower.contains("love")) return const Color(0xFFFF5D8F);
  if (lower.contains("sleep") || lower.contains("bedtime") || lower.contains("night")) return const Color(0xFF5A189A);
  if (lower.contains("commute") || lower.contains("travel") || lower.contains("drive")) return const Color(0xFF06D6A0);
  if (lower.contains("feel good") || lower.contains("happy")) return const Color(0xFFFFB703);
  if (lower.contains("rock") || lower.contains("metal")) return const Color(0xFFD90429);
  if (lower.contains("pop")) return const Color(0xFFFF007F);
  if (lower.contains("hip-hop") || lower.contains("rap")) return const Color(0xFFF4A261);
  if (lower.contains("indie")) return const Color(0xFF2A9D8F);
  if (lower.contains("electronic")) return const Color(0xFF00BBF9);
  if (lower.contains("classical") || lower.contains("jazz")) return const Color(0xFFD4A373);
  if (lower.contains("bollywood") || lower.contains("punjabi") || lower.contains("desi")) return const Color(0xFFFF6B6B);
  if (lower.contains("bhojpuri")) return const Color(0xFFFF851B);
  if (lower.contains("bengali")) return const Color(0xFFE84393);
  if (lower.contains("arabic")) return const Color(0xFF00CEC9);
  if (lower.contains("african")) return const Color(0xFFE17055);
  final fallback = [
    const Color(0xFF6C5CE7),
    const Color(0xFF00CEC9),
    const Color(0xFFE84393),
    const Color(0xFFE17055),
    const Color(0xFF00B894),
    const Color(0xFF8E44AD),
    const Color(0xFF0984E3),
    const Color(0xFFD63031),
  ];
  return fallback[title.hashCode.abs() % fallback.length];
}

class SimpMoodAndGenreWidget extends StatelessWidget {
  final SimpMoodAndGenres moodAndGenres;

  const SimpMoodAndGenreWidget({
    super.key,
    required this.moodAndGenres,
  });

  Widget _buildGrid({
    required BuildContext context,
    required List<SimpMoodItem> items,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();

    // Distribute items across 2 rows
    final int mid = (items.length / 2).ceil();
    final row1 = items.sublist(0, mid);
    final row2 = items.sublist(mid);

    Widget buildChip(SimpMoodItem item) {
      return Padding(
        padding: const EdgeInsets.only(right: 10),
        child: _MoodPill3D(
          item: item,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SimpMoodDetailsScreen(
                title: item.title,
                params: item.params,
                browseId: item.browseId,
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: row1.map(buildChip).toList(),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: row2.map(buildChip).toList(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (moodAndGenres.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (moodAndGenres.moodsMoments.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.tLetSPickA,
                    style: TextStyle(
                      color: context.appColors.text.tertiary,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    tr.tMoodsMoments4cb1,
                    style: TextStyle(
                      color: context.appColors.textPrimaryColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildGrid(context: context, items: moodAndGenres.moodsMoments),
          ],

          if (moodAndGenres.genres.isNotEmpty) ...[
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                tr.tGenres4798,
                style: TextStyle(
                  color: context.appColors.textPrimaryColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildGrid(context: context, items: moodAndGenres.genres),
          ],
        ],
      ),
    );
  }
}

class _MoodPill3D extends StatelessWidget {
  final SimpMoodItem item;
  final VoidCallback onTap;

  const _MoodPill3D({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = _getMoodColor(item.title);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Colorful surface: soft colored tint blended with base
    final surfaceColor = isDark
        ? Color.lerp(const Color(0xFF1C1C24), color, 0.12)!
        : Color.lerp(Colors.white, color, 0.08)!;

    // Colorful border
    final borderColor = color.withValues(alpha: isDark ? 0.60 : 0.48);

    // Soft colorful 3D bottom drop shadow
    final bottomShadowColor = color.withValues(alpha: isDark ? 0.38 : 0.28);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: color.withValues(alpha: 0.12),
        splashColor: color.withValues(alpha: 0.20),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor,
              width: 1.2,
            ),
            boxShadow: [
              // Soft 3D bottom shadow (colored & diffused, no hard lines)
              BoxShadow(
                color: bottomShadowColor,
                blurRadius: 4,
                spreadRadius: 0,
                offset: const Offset(0, 2.5),
              ),
              // Subtle ambient glow
              BoxShadow(
                color: color.withValues(alpha: isDark ? 0.12 : 0.08),
                blurRadius: 6,
                offset: const Offset(0, 1.5),
              ),
              // Top specular light highlight
              BoxShadow(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.white.withValues(alpha: 0.95),
                blurRadius: 0,
                offset: const Offset(0, -1),
              ),
            ],
          ),
          child: Center(
            child: Text(
              item.title,
              style: TextStyle(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.95)
                    : const Color(0xFF181824),
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.15,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
