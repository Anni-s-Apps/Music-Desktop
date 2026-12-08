import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/transitions/app_transitions.dart';
import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/models/song_model.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/utils/imgurl_formator.dart';
import 'package:desktop_music_player/features/music/widgets/player/music_album_art.dart';
import 'package:desktop_music_player/features/music/widgets/common/artist_avatar_stack.dart';
import 'package:desktop_music_player/features/music/widgets/common/song_playing_cover_indicator.dart';

import 'package:desktop_music_player/core/l10n/tr.dart';
void showUpNextSheet(BuildContext context, PlayerProvider player) {
  showModalBottomSheet(sheetAnimationStyle: kAnniSheetAnimationStyle, 
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return DraggableScrollableSheet(
        initialChildSize: 0.62,
        minChildSize: 0.34,
        maxChildSize: 0.85,
        expand: false,
        builder: (context, scrollController) {
          return _UpNextSheetContent(
            player: player,
            scrollController: scrollController,
            sheetContext: sheetContext,
          );
        },
      );
    },
  );
}

class _UpNextSheetContent extends StatefulWidget {
  final PlayerProvider player;
  final ScrollController scrollController;
  final BuildContext sheetContext;

  const _UpNextSheetContent({
    required this.player,
    required this.scrollController,
    required this.sheetContext,
  });

  @override
  State<_UpNextSheetContent> createState() => _UpNextSheetContentState();
}

class _UpNextSheetContentState extends State<_UpNextSheetContent> {
  final TextEditingController _searchController = TextEditingController();
  String _filterQuery = '';
  bool _isSelectMode = false;
  final Set<String> _selectedIds = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appColors.cardBgColor,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(26),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 24,
            offset: Offset(0, -10),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: context.appColors.borderColorSubtle,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Row(
              children: [
                if (_isSelectMode) ...[
                  IconButton(
                    tooltip: 'Cancel',
                    onPressed: () {
                      setState(() {
                        _isSelectMode = false;
                        _selectedIds.clear();
                      });
                    },
                    icon: AppIcon(AppIcons.close, color: context.appColors.textPrimaryColor),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${_selectedIds.length} Selected',
                      style: TextStyle(
                        color: context.appColors.textPrimaryColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Select All',
                    onPressed: () {
                      final currentQueue = widget.player.aniplixPlayer.queue.value;
                      setState(() {
                        if (_selectedIds.length == currentQueue.length) {
                          _selectedIds.clear();
                        } else {
                          _selectedIds.addAll(currentQueue.map((e) => e.id));
                        }
                      });
                    },
                    icon: AppIcon(AppIcons.checklist, color: context.appColors.textPrimaryColor),
                  ),
                  if (_selectedIds.isNotEmpty)
                    IconButton(
                      tooltip: 'Delete Selected',
                      onPressed: () async {
                        final count = _selectedIds.length;
                        final idsToRemove = Set<String>.from(_selectedIds);
                        await widget.player.aniplixPlayer.removeQueueItems(idsToRemove);
                        if (mounted) {
                          setState(() {
                            _selectedIds.clear();
                            _isSelectMode = false;
                          });
                          UnifiedNotification.show(
                            context,
                            message: 'Removed $count tracks from queue',
                          );
                        }
                      },
                      icon: AppIcon(AppIcons.delete, color: Colors.redAccent),
                    ),
                ] else ...[
                  AppIcon(
                    AppIcons.queue,
                    color: context.appColors.textPrimaryColor,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr.tUpNext9191,
                      style: TextStyle(
                        color: context.appColors.textPrimaryColor,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Select',
                    onPressed: () {
                      setState(() => _isSelectMode = true);
                    },
                    icon: AppIcon(AppIcons.checklist, color: context.appColors.textSecondaryColor),
                  ),
                  IconButton(
                    tooltip: tr.tClose,
                    onPressed: () => Navigator.pop(widget.sheetContext),
                    icon: AppIcon(AppIcons.close, color: context.appColors.textPrimaryColor),
                  ),
                ],
              ],
            ),
          ),

          // Queue Filter Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Container(
              height: 38,
              decoration: BoxDecoration(
                color: context.appColors.borderColorSubtle.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  AppIcon(
                    AppIcons.search,
                    size: 16,
                    color: context.appColors.textSecondaryColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) => setState(() => _filterQuery = val.trim()),
                      style: TextStyle(
                        fontSize: 13,
                        color: context.appColors.textPrimaryColor,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Filter queue...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: context.appColors.textSecondaryColor.withValues(alpha: 0.7),
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  if (_filterQuery.isNotEmpty)
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          setState(() => _filterQuery = '');
                        },
                        child: AppIcon(
                          AppIcons.close,
                          size: 16,
                          color: context.appColors.textSecondaryColor,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          Expanded(
            child: StreamBuilder<List<MediaItem>>(
              stream: widget.player.aniplixPlayer.queue,
              builder: (context, snapshot) {
                final allQueue = snapshot.data ?? [];
                final currentIdx = widget.player.aniplixPlayer.currentPlayingIdx;
                if (allQueue.isEmpty) {
                  return Center(
                    child: Text(
                      tr.tQueueIsEmpty,
                      style: TextStyle(
                        color: context.appColors.textSecondaryColor,
                      ),
                    ),
                  );
                }

                final isFiltering = _filterQuery.isNotEmpty;
                final displayedQueue = isFiltering
                    ? allQueue
                        .where((m) =>
                            m.title.toLowerCase().contains(_filterQuery.toLowerCase()) ||
                            (m.artist?.toLowerCase().contains(_filterQuery.toLowerCase()) ?? false))
                        .toList()
                    : allQueue;

                if (displayedQueue.isEmpty) {
                  return Center(
                    child: Text(
                      'No matching tracks in queue',
                      style: TextStyle(
                        color: context.appColors.textSecondaryColor,
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              isFiltering
                                  ? '${displayedQueue.length} matching of ${allQueue.length}'
                                  : tr.tItemsInQueue('${allQueue.length}'),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.appColors.textSecondaryColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (!isFiltering)
                            Text(
                              tr.tDragToReorder,
                              style: TextStyle(
                                color: context.appColors.text.tertiary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(height: 8),
                    Expanded(
                      child: _isSelectMode
                          ? ListView.builder(
                              controller: widget.scrollController,
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                              itemCount: displayedQueue.length,
                              itemBuilder: (context, index) {
                                final mediaItem = displayedQueue[index];
                                final song = mediaItem2MediaItemModel(mediaItem);
                                final isSelected = _selectedIds.contains(mediaItem.id);
                                return InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    setState(() {
                                      if (isSelected) {
                                        _selectedIds.remove(mediaItem.id);
                                      } else {
                                        _selectedIds.add(mediaItem.id);
                                      }
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    child: Row(
                                      children: [
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 180),
                                          width: 22,
                                          height: 22,
                                          margin: const EdgeInsets.symmetric(horizontal: 6),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isSelected
                                                ? context.appColors.primaryAccent
                                                : Colors.transparent,
                                            border: Border.all(
                                              color: isSelected
                                                  ? context.appColors.primaryAccent
                                                  : context.appColors.textSecondaryColor.withValues(alpha: 0.5),
                                              width: 2,
                                            ),
                                          ),
                                          child: isSelected
                                              ? const Icon(Icons.check, size: 14, color: Colors.white)
                                              : null,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: QueuePlainRow(
                                            song: song,
                                            onTap: () {
                                              setState(() {
                                                if (isSelected) {
                                                  _selectedIds.remove(mediaItem.id);
                                                } else {
                                                  _selectedIds.add(mediaItem.id);
                                                }
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            )
                          : isFiltering
                              ? ListView.builder(
                                  controller: widget.scrollController,
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
                                  itemCount: displayedQueue.length,
                                  itemBuilder: (context, index) {
                                    final mediaItem = displayedQueue[index];
                                    final actualIdx = allQueue.indexOf(mediaItem);
                                    final song = mediaItem2MediaItemModel(mediaItem);
                                    final isCurrent = actualIdx == currentIdx;
                                    return ListTile(
                                      leading: ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: SizedBox(
                                          width: 40,
                                          height: 40,
                                          child: MusicAlbumArt(
                                            artUriStr: song.artUri?.toString() ?? '',
                                            fit: BoxFit.cover,
                                            cacheWidth: 120,
                                          ),
                                        ),
                                      ),
                                      title: Text(
                                        song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                                          color: isCurrent
                                              ? context.appColors.primaryAccent
                                              : context.appColors.textPrimaryColor,
                                        ),
                                      ),
                                      subtitle: Text(
                                        song.artist ?? 'Unknown',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: context.appColors.textSecondaryColor,
                                        ),
                                      ),
                                      trailing: isCurrent ? QueueWaveIndicator() : null,
                                      onTap: () {
                                        if (actualIdx >= 0) {
                                          widget.player.aniplixPlayer.skipToQueueItem(actualIdx);
                                        }
                                        Navigator.pop(widget.sheetContext);
                                      },
                                      onLongPress: () {
                                        setState(() {
                                          _isSelectMode = true;
                                          _selectedIds.add(mediaItem.id);
                                        });
                                      },
                                    );
                                  },
                                )
                              : ReorderableListView.builder(
                                  scrollController: widget.scrollController,
                                  buildDefaultDragHandles: false,
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
                                  itemCount: allQueue.length,
                                  onReorderItem: (oldIndex, newIndex) {
                                    widget.player.aniplixPlayer.moveQueueItem(oldIndex, newIndex);
                                  },
                                  itemBuilder: (context, index) {
                                    final song = mediaItem2MediaItemModel(allQueue[index]);
                                    final isCurrent = index == currentIdx;
                                    return Dismissible(
                                      key: ValueKey(
                                        'queue_${allQueue[index].id}',
                                      ),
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
                                      onDismissed: (_) {
                                        final currentQueue = widget.player.aniplixPlayer.queue.value;
                                        final targetId = allQueue[index].id;
                                        final removeIdx = currentQueue.indexWhere((m) => m.id == targetId);
                                        if (removeIdx != -1) {
                                          widget.player.aniplixPlayer.removeQueueItemAt(removeIdx);
                                        }
                                      },
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Stack(
                                          children: [
                                            Row(
                                              children: [
                                                SizedBox(
                                                  width: 28,
                                                  child: isCurrent
                                                      ? QueueWaveIndicator()
                                                      : AppIcon(
                                                          AppIcons.moreVert,
                                                          color: context.appColors.textSecondaryColor,
                                                          size: 22,
                                                        ),
                                                ),
                                                Expanded(
                                                  child: ReorderableDelayedDragStartListener(
                                                    index: index,
                                                    child: QueuePlainRow(
                                                      song: song,
                                                      onTap: () {
                                                        widget.player.aniplixPlayer
                                                            .skipToQueueItem(index);
                                                        Navigator.pop(widget.sheetContext);
                                                      },
                                                    ),
                                                  ),
                                                ),
                                                ReorderableDragStartListener(
                                                  index: index,
                                                  child: Padding(
                                                    padding: const EdgeInsets.only(right: 8),
                                                    child: AppIcon(
                                                      AppIcons.moreVert,
                                                      color: context.appColors.textSecondaryColor,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class QueuePlainRow extends StatelessWidget {
  final MediaItemModel song;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const QueuePlainRow({
    super.key,
    required this.song,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final artUriStr = song.artUri?.toString() ?? '';

    Widget fallbackCover() {
      return Container(
        color: context.appColors.cardBgColor,
        child: AppIcon(
          AppIcons.musicNote,
          color: context.appColors.textSecondaryColor,
          size: 20,
        ),
      );
    }

    Widget cover = fallbackCover();

    if (artUriStr.isNotEmpty && artUriStr != 'null') {
      if (artUriStr.startsWith('data:')) {
        cover = Image.memory(
          Uri.parse(artUriStr).data!.contentAsBytes(),
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => fallbackCover(),
        );
      } else {
        cover = CachedNetworkImage(
          imageUrl: formatImgURL(artUriStr, ImageQuality.low),
          memCacheWidth: 100,
          fit: BoxFit.cover,
          placeholder: (context, url) =>
              Container(color: context.appColors.cardBgColor),
          errorWidget: (context, url, error) => fallbackCover(),
        );
      }
    }

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          cover,
                          SongPlayingCoverIndicator(
                            songId: song.id,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            color: context.appColors.textPrimaryColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Builder(
                          builder: (context) {
                            final split = ArtistSplitResult.fromString(song.artist);
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    split.primaryText,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: context.appColors.textSecondaryColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                if (split.remainingArtists.isNotEmpty) ...[
                                  const SizedBox(width: 4),
                                  ArtistAvatarStack(
                                    artists: split.remainingArtists,
                                    videoId: song.id,
                                    maxAvatars: 4,
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
  }
}

class QueueWaveIndicator extends StatefulWidget {
  const QueueWaveIndicator({super.key});

  @override
  State<QueueWaveIndicator> createState() => QueueWaveIndicatorState();
}

class QueueWaveIndicatorState extends State<QueueWaveIndicator>
    with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  static const _durations = [450, 550, 400];
  static const _minHeights = [4.0, 3.0, 5.0];
  static const _maxHeights = [18.0, 14.0, 20.0];

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(3, (i) {
      return AnimationController(
        duration: Duration(milliseconds: _durations[i]),
        vsync: this,
      );
    });
    _animations = List.generate(3, (i) {
      return Tween<double>(begin: _minHeights[i], end: _maxHeights[i])
          .animate(
        CurvedAnimation(parent: _controllers[i], curve: Curves.easeInOut),
      );
    });
    for (var i = 0; i < _controllers.length; i++) {
      Future.delayed(Duration(milliseconds: i * 120), () {
        if (mounted) _controllers[i].repeat(reverse: true);
      });
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = context.appColors.primaryAccent;
    return SizedBox(
      width: 22,
      height: 22,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(3, (i) {
          return AnimatedBuilder(
            animation: _animations[i],
            builder: (context, child) {
              return Container(
                width: 3,
                height: _animations[i].value,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
              );
            },
          );
        }),
      ),
    );
  }
}
