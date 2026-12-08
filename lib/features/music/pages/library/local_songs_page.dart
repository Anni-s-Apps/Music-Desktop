import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:desktop_music_player/core/notifications/unified_notification.dart';
import 'package:desktop_music_player/core/theme/app_icons.dart';
import 'package:desktop_music_player/core/theme/app_theme_utils.dart';
import 'package:desktop_music_player/features/music/providers/player_provider.dart';
import 'package:desktop_music_player/features/music/services/player/local_audio_scanner_service.dart';

class LocalSongsPage extends StatefulWidget {
  const LocalSongsPage({super.key});

  @override
  State<LocalSongsPage> createState() => _LocalSongsPageState();
}

class _LocalSongsPageState extends State<LocalSongsPage> {
  List<LocalAudioTrack> _tracks = const [];
  bool _loading = true;
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() => _loading = true);
    final found = await LocalAudioScannerService.instance.scanDeviceAudio();
    if (!mounted) return;
    setState(() {
      _tracks = found;
      _loading = false;
    });
  }

  Future<void> _pickFolder() async {
    final dirPath = await FilePicker.platform.getDirectoryPath();
    if (dirPath == null || dirPath.isEmpty) return;
    await LocalAudioScannerService.instance.addCustomFolder(dirPath);
    await _scan();
  }

  Future<void> _pickFiles() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp3', 'm4a', 'flac', 'wav', 'ogg', 'aac', 'opus'],
      allowMultiple: true,
    );
    if (res == null || res.paths.isEmpty) return;
    final picked = await LocalAudioScannerService.instance.tracksFromPaths(
      res.paths.whereType<String>().toList(),
    );
    if (!mounted || picked.isEmpty) return;
    final existingPaths = _tracks.map((t) => t.path).toSet();
    final merged = [
      ..._tracks,
      ...picked.where((t) => !existingPaths.contains(t.path)),
    ];
    setState(() => _tracks = merged);
    UnifiedNotification.show(
      context,
      message: 'Added ${picked.length} local audio file(s)',
      icon: AppIcons.checkCircle,
    );
  }

  Future<void> _playTrack(LocalAudioTrack track) async {
    final player = context.read<PlayerProvider>().aniplixPlayer;
    await player.playMediaItem(track.toMediaItemModel(), doPlay: true);
  }

  Future<void> _addToQueue(LocalAudioTrack track) async {
    final player = context.read<PlayerProvider>().aniplixPlayer;
    await player.addQueueItem(track.toMediaItemModel());
    if (!mounted) return;
    UnifiedNotification.show(
      context,
      message: 'Added "${track.title}" to queue',
      icon: AppIcons.queue,
    );
  }

  Future<void> _playAll(List<LocalAudioTrack> list) async {
    if (list.isEmpty) return;
    final player = context.read<PlayerProvider>().aniplixPlayer;
    final items = list.map((t) => t.toMediaItemModel()).toList();
    await player.updateQueue(items, doPlay: true);
  }

  String _formatSize(int bytes) {
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _query.trim().isEmpty
        ? _tracks
        : _tracks.where((t) {
            final q = _query.toLowerCase();
            return t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q);
          }).toList();

    return Scaffold(
      backgroundColor: context.appColors.pageBgColor,
      appBar: AppBar(
        automaticallyImplyLeading: Navigator.of(context).canPop(),
        title: const Text('Local Music'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Add Folder',
            icon: AppIcon(AppIcons.folder, color: context.appTextPrimaryColor),
            onPressed: _pickFolder,
          ),
          IconButton(
            tooltip: 'Pick Audio Files',
            icon: AppIcon(AppIcons.musicNote, color: context.appTextPrimaryColor),
            onPressed: _pickFiles,
          ),
          IconButton(
            tooltip: 'Rescan Device',
            icon: AppIcon(AppIcons.refresh, color: context.appTextPrimaryColor),
            onPressed: _scan,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Search local songs...',
                      prefixIcon: Padding(
                        padding: const EdgeInsets.all(12),
                        child: AppIcon(AppIcons.search,
                            size: 18, color: context.appTextSecondaryColor),
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: context.appColors.surfaces.surface2,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                if (filtered.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => _playAll(filtered),
                    icon: AppIcon(AppIcons.play, size: 16, color: Colors.white),
                    label: const Text('Play All'),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon(
                                AppIcons.musicNote,
                                size: 48,
                                color: context.appTextSecondaryColor,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No local audio files found',
                                style: TextStyle(
                                  color: context.appTextPrimaryColor,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tap the folder or file icon above to add local MP3/M4A/FLAC tracks and mix them into your online queue.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: context.appTextSecondaryColor,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 100),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 4),
                        itemBuilder: (context, index) {
                          final track = filtered[index];
                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: 44,
                                height: 44,
                                color: context.appColors.primary
                                    .withValues(alpha: 0.14),
                                child: track.artworkBytes != null
                                    ? Image.memory(
                                        track.artworkBytes!,
                                        fit: BoxFit.cover,
                                      )
                                    : (track.artUrl != null &&
                                            track.artUrl!.isNotEmpty)
                                        ? CachedNetworkImage(
                                            imageUrl: track.artUrl!,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, _, _) => Center(
                                              child: AppIcon(
                                                AppIcons.musicNote,
                                                color:
                                                    context.appColors.primary,
                                              ),
                                            ),
                                          )
                                        : Center(
                                            child: AppIcon(
                                              AppIcons.musicNote,
                                              color: context.appColors.primary,
                                            ),
                                          ),
                              ),
                            ),
                            title: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.appTextPrimaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${track.artist} • ${track.extension} • ${_formatSize(track.sizeBytes)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.appTextSecondaryColor,
                                fontSize: 12,
                              ),
                            ),
                            onTap: () => _playTrack(track),
                            trailing: IconButton(
                              tooltip: 'Add to Queue (Mix with Online)',
                              icon: AppIcon(AppIcons.queue,
                                  color: context.appTextPrimaryColor),
                              onPressed: () => _addToQueue(track),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
