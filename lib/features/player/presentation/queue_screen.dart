import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/song_row.dart';

/// Editable playback queue (`SliverReorderableList` + `Dismissible`, context queue,
/// and Autoplay toggle).
class QueueScreen extends ConsumerWidget {
  /// Creates a [QueueScreen].
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final state = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);

    final current = state.currentSong;
    final artist = catalog.artistById(current.artistId);
    final album = catalog.albumById(current.albumId);
    final autoplayTracks = state.autoplaySuggestions(catalog.songs);
    final onErrorLabel = VoxContrast.bestLabelOn(
      colors.error,
      ink: colors.text,
    );

    final motion = ref.watch(motionLevelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface.withValues(alpha: 0.72),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.keyboard_arrow_down),
        ),
        title: Text('Queue', style: type.title),
        actions: [
          TextButton(
            onPressed: () => controller.notify('Saved as playlist "Queue"'),
            child: const Text('Save playlist'),
          ),
        ],
      ),
      body: AuroraBackdrop(
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text('Now playing', style: type.title),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: VoxGlass.readable(
                  borderRadius: 20,
                  glowColor: VoxPalette.violet,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      SonicFingerprintArt(
                        seedId: album.id,
                        size: 52,
                        radius: 14,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              current.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.bodyStrong,
                            ),
                            Text(artist.name, style: type.caption),
                          ],
                        ),
                      ),
                      if (state.playing)
                        EqTyping(color: colors.cyan, bpm: current.bpm)
                      else
                        Icon(Icons.equalizer, size: 18, color: colors.cyan),
                      const SizedBox(width: 12),
                      Text(
                        formatTrackSeconds(current.durationSeconds),
                        style: type.caption,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Next in queue', style: type.title),
                          Text(
                            'Drag to reorder, swipe to remove',
                            style: type.caption,
                          ),
                        ],
                      ),
                    ),
                    if (state.userQueue.isNotEmpty)
                      TextButton(
                        onPressed: controller.clearQueue,
                        child: Text(
                          'Clear',
                          style: type.body.copyWith(color: colors.error),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (state.userQueue.isEmpty)
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.line),
                  ),
                  child: Text(
                    'Nothing queued yet. Open a song menu and choose Add to queue.',
                    textAlign: TextAlign.center,
                    style: type.body.copyWith(color: colors.muted),
                  ),
                ),
              )
            else
              SliverReorderableList(
                itemCount: state.userQueue.length,
                onReorderItem: controller.reorderUserQueue,
                itemBuilder: (context, index) {
                  final queued = state.userQueue[index];
                  final queuedArtist = catalog.artistById(queued.artistId);
                  final queuedAlbum = catalog.albumById(queued.albumId);

                  return Dismissible(
                    key: ValueKey('queue_${queued.id}_$index'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: colors.error,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      child: Text(
                        'Remove',
                        style: type.body.copyWith(color: onErrorLabel),
                      ),
                    ),
                    onDismissed: (_) => controller.removeFromQueue(queued.id),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => unawaited(controller.playSong(queued)),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 60),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: colors.line),
                            ),
                          ),
                          child: Row(
                            children: [
                              ReorderableDragStartListener(
                                index: index,
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Icon(
                                    Icons.drag_handle,
                                    color: colors.muted,
                                  ),
                                ),
                              ),
                              SonicFingerprintArt(
                                seedId: queuedAlbum.id,
                                size: 44,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      queued.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.body,
                                    ),
                                    Text(
                                      queuedArtist.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.caption,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                formatTrackSeconds(queued.durationSeconds),
                                style: type.caption,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                child: Text(
                  'Next from ${state.contextName}',
                  style: type.title,
                ),
              ),
            ),
            SliverList.builder(
              itemCount: state.contextQueue.take(8).length,
              itemBuilder: (context, index) {
                return SongRow(
                  song: state.contextQueue[index],
                  contextSongIds: state.contextQueue.map((s) => s.id).toList(),
                  contextName: state.contextName,
                );
              },
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Autoplay similar songs', style: type.title),
                          Text(
                            'Keep playing when your queue ends',
                            style: type.caption,
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: state.autoplay,
                      onChanged: controller.setAutoplay,
                    ),
                  ],
                ),
              ),
            ),
            if (state.autoplay)
              SliverList.builder(
                itemCount: autoplayTracks.length,
                itemBuilder: (context, index) {
                  return SongRow(song: autoplayTracks[index]);
                },
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }
}
