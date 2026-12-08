import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/core/theme/app_typography.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/db_provider.dart';
import 'package:desktop_music_player/features/music/services/global_db.dart';
import 'package:desktop_music_player/features/music/widgets/player/up_next_sheet.dart';

class EditPlaylistPage extends StatefulWidget {
  final String playlistName;
  final List<MediaItemModel> songs;

  const EditPlaylistPage({
    super.key,
    required this.playlistName,
    required this.songs,
  });

  @override
  State<EditPlaylistPage> createState() => _EditPlaylistPageState();
}

class _EditPlaylistPageState extends State<EditPlaylistPage> {
  late final TextEditingController _nameCtrl;
  late String _activeName;
  late List<MediaItemModel> _songs;
  bool _savingName = false;

  bool get _isLikedPlaylist => _activeName == 'Liked';

  @override
  void initState() {
    super.initState();
    _activeName = widget.playlistName;
    _nameCtrl = TextEditingController(text: _activeName);
    _songs = List<MediaItemModel>.from(widget.songs);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveRename() async {
    final nextName = _nameCtrl.text.trim();
    if (_isLikedPlaylist || nextName.isEmpty || nextName == _activeName) return;
    setState(() => _savingName = true);
    try {
      await context.read<DBProvider>().renamePlaylist(_activeName, nextName);
      if (mounted) {
        setState(() => _activeName = nextName);
        UnifiedNotification.show(
          context,
          message: 'Renamed to "$nextName"',
          icon: AppIcons.check,
        );
      }
    } finally {
      if (mounted) setState(() => _savingName = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final primary = colors.primaryAccent;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _activeName);
      },
      child: Scaffold(
        backgroundColor: colors.pageBgColor,
        appBar: AppBar(
          backgroundColor: colors.pageBgColor,
          elevation: 0,
          leading: IconButton(
            onPressed: () => Navigator.pop(context, _activeName),
            icon: AppIcon(AppIcons.back, color: colors.textPrimaryColor),
          ),
          title: Text(
            tr.tEditPlaylist,
            style: AppTypography.outfit(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: colors.textPrimaryColor,
            ),
          ),
        ),
        body: Column(
          children: [
            if (!_isLikedPlaylist)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                child: Material(
                  color: Colors.transparent,
                  type: MaterialType.transparency,
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.only(left: 14, right: 5),
                    decoration: BoxDecoration(
                      color: colors.cardBgColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: colors.borderColorSubtle,
                        width: 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _nameCtrl,
                              onSubmitted: (_) => _saveRename(),
                              textAlignVertical: TextAlignVertical.center,
                              style: TextStyle(
                                color: colors.textPrimaryColor,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                errorBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                focusedErrorBorder: InputBorder.none,
                                fillColor: Colors.transparent,
                                filled: false,
                                hintText: tr.tPlaylistName,
                                hintStyle: TextStyle(
                                  fontSize: 14,
                                  color: colors.text.tertiary,
                                ),
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 11),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            height: 34,
                            child: FilledButton(
                              onPressed: _savingName ? null : _saveRename,
                              style: FilledButton.styleFrom(
                                backgroundColor: primary,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              child: _savingName
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      tr.tSavec9cc,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: _songs.isEmpty
                  ? Center(
                      child: Text(
                        'No tracks in this playlist',
                        style: TextStyle(color: colors.textSecondaryColor),
                      ),
                    )
                  : ReorderableListView.builder(
                      buildDefaultDragHandles: false,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(8, 2, 8, 90),
                      itemCount: _songs.length,
                      onReorderItem: (oldIndex, newIndex) async {
                        setState(() {
                          final item = _songs.removeAt(oldIndex);
                          _songs.insert(newIndex, item);
                        });
                        await context
                            .read<DBProvider>()
                            .reorderPositionOfItemInDB(
                              _activeName,
                              oldIndex,
                              newIndex,
                            );
                      },
                      itemBuilder: (context, index) {
                        final song = _songs[index];
                        return Column(
                          key: ValueKey('edit_${song.id}_$index'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Dismissible(
                              key: ValueKey('dismiss_${song.id}_$index'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 24),
                                color: Colors.red.withValues(alpha: 0.15),
                                child: AppIcon(
                                  AppIcons.delete,
                                  color: Colors.redAccent,
                                ),
                              ),
                              onDismissed: (_) async {
                                final removed = _songs[index];
                                setState(() => _songs.removeAt(index));
                                final db = context.read<DBProvider>();
                                if (_isLikedPlaylist) {
                                  await db.setLike(removed, isLiked: false);
                                } else {
                                  await db.removeMediaFromPlaylist(
                                    removed,
                                    MediaPlaylistDB(playlistName: _activeName),
                                  );
                                }
                              },
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: ReorderableDragStartListener(
                                  index: index,
                                  child: QueuePlainRow(
                                    song: song,
                                    onTap: () {},
                                  ),
                                ),
                              ),
                            ),
                            if (index < _songs.length - 1)
                              Divider(
                                height: 1,
                                indent: 12,
                                endIndent: 12,
                                color: colors.borderColorSubtle
                                    .withValues(alpha: 0.35),
                              ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
