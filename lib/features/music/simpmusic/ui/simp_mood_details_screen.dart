import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import '../models/simp_models.dart';
import '../repository/simp_repository.dart';
import './widgets/simp_section_widget.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/l10n/tr.dart';
class SimpMoodDetailsScreen extends StatefulWidget {
  final String title;
  final String params;
  final String? browseId;

  const SimpMoodDetailsScreen({
    super.key,
    required this.title,
    required this.params,
    this.browseId,
  });

  @override
  State<SimpMoodDetailsScreen> createState() => _SimpMoodDetailsScreenState();
}

class _SimpMoodDetailsScreenState extends State<SimpMoodDetailsScreen> {
  final SimpRepository _repository = SimpRepository();
  bool _isLoading = true;
  List<SimpHomeItem> _items = [];

  @override
  void initState() {
    super.initState();
    _loadMoodData();
  }

  Future<void> _loadMoodData() async {
    try {
      final result = await _repository.getMoodCategoryData(
        widget.params,
        browseId: widget.browseId,
      );
      if (mounted) {
        setState(() {
          _items = result;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("[SimpMoodDetailsScreen] Error loading mood items: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: AppIcon(AppIcons.back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(strokeWidth: 2))
          : _items.isEmpty
              ? Center(
                  child: Text(
                    tr.tNoItemsFoundFor(widget.title),
                    style: TextStyle(
                      color: theme.appColors.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 40),
                  itemCount: _items.length,
                  itemBuilder: (context, index) {
                    return SimpSectionWidget(item: _items[index]);
                  },
                ),
    );
  }
}
