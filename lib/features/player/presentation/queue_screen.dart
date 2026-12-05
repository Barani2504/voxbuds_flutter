import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';

/// Editable playback queue aligned to React `Queue` (`gXghLKQ8CjdKDL5iwkzoRP.frame`):
/// `Now playing` glass card with `VoxGradientText` & `VoxEqualizer`,
/// drag-reorderable + swipe/X-removable `Next in queue`, gradient context header,
/// `VoxToggle` Autoplay, and clean borderless context rows.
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
    final artist = catalog.artistById(current?.artistId ?? '');
    final album = catalog.albumById(current?.albumId ?? '');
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
        backgroundColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.keyboard_arrow_down, size: 28),
        ),
        title: Text('Queue', style: type.title),
        actions: [
          TextButton.icon(
            onPressed: () => controller.notify('Saved as playlist "Queue"'),
            icon: Icon(Icons.save_outlined, size: 17, color: colors.ink),
            label: Text(
              'Save as playlist',
              style: type.caption.copyWith(color: colors.ink),
            ),
          ),
        ],
      ),
      body: AuroraBackdrop(
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: VoxCenteredStage(
          maxWidth: 740,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                  child: Text(
                    'Now playing',
                    style: type.caption.copyWith(color: colors.muted),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: VoxGlass(
                    borderRadius: 22,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        SonicFingerprintArt(
                          seedId: album.id,
                          paletteOverride: album.crewColors
                              .map((c) => c.color)
                              .toList(),
                          shapeIndex: album.shapeIndex,
                          imageUrl: current?.effectiveThumbnailUrl,
                          size: 56,
                          radius: 12,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              VoxGradientText(
                                current?.title ?? 'No track selected',
                                style: type.bodyStrong.copyWith(fontSize: 16),
                              ),
                              Text(
                                current == null
                                    ? 'Queue is empty'
                                    : artist.name,
                                style: type.caption,
                              ),
                            ],
                          ),
                        ),
                        VoxEqualizer(
                          playing: state.playing,
                          color: colors.cyan,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          formatTrackSeconds(current?.durationSeconds ?? 0),
                          style: type.caption.copyWith(color: colors.faint),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 24, 18, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Next in queue', style: type.sectionTitle),
                            Text(
                              'Songs you added play first. Drag to reorder, swipe to remove.',
                              style: type.caption,
                            ),
                          ],
                        ),
                      ),
                      if (state.userQueue.isNotEmpty)
                        TextButton.icon(
                          onPressed: controller.clearQueue,
                          icon: Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: colors.muted,
                          ),
                          label: Text(
                            'Clear',
                            style: type.caption.copyWith(color: colors.muted),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (state.userQueue.isEmpty)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 18),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(20),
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
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                ReorderableDragStartListener(
                                  index: index,
                                  child: SizedBox(
                                    width: 34,
                                    height: 44,
                                    child: Icon(
                                      Icons.drag_indicator,
                                      color: colors.faint,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                SonicFingerprintArt(
                                  seedId: queuedAlbum.id,
                                  size: 46,
                                  radius: 10,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                IconButton(
                                  tooltip: 'Remove from queue',
                                  onPressed: () =>
                                      controller.removeFromQueue(queued.id),
                                  icon: Icon(
                                    Icons.close,
                                    size: 18,
                                    color: colors.muted,
                                  ),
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
                  padding: const EdgeInsets.fromLTRB(18, 24, 18, 8),
                  child: Row(
                    children: [
                      Text('Next from: ', style: type.sectionTitle),
                      Expanded(
                        child: VoxGradientText(
                          state.contextName,
                          style: type.sectionTitle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: state.contextQueue.length,
                itemBuilder: (context, index) {
                  final track = state.contextQueue[index];
                  final trackArtist = catalog.artistById(track.artistId);
                  final trackAlbum = catalog.albumById(track.albumId);
                  return InkWell(
                    onTap: () => unawaited(controller.playSong(track)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          SonicFingerprintArt(
                            seedId: trackAlbum.id,
                            size: 46,
                            radius: 10,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.body,
                                ),
                                Text(
                                  trackArtist.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.caption,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatTrackSeconds(track.durationSeconds),
                            style: type.caption.copyWith(color: colors.faint),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Autoplay', style: type.bodyStrong),
                            Text(
                              'Keep playing similar tracks when queue ends',
                              style: type.caption,
                            ),
                          ],
                        ),
                      ),
                      VoxToggle(
                        value: state.autoplay,
                        semanticLabel: 'Autoplay',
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
                    final track = autoplayTracks[index];
                    final trackArtist = catalog.artistById(track.artistId);
                    final trackAlbum = catalog.albumById(track.albumId);
                    return Opacity(
                      opacity: 0.78,
                      child: InkWell(
                        onTap: () => unawaited(controller.playSong(track)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 7,
                          ),
                          child: Row(
                            children: [
                              SonicFingerprintArt(
                                seedId: trackAlbum.id,
                                size: 44,
                                radius: 10,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(track.title, style: type.body),
                                    Text(trackArtist.name, style: type.caption),
                                  ],
                                ),
                              ),
                              Text(
                                formatTrackSeconds(track.durationSeconds),
                                style: type.caption.copyWith(
                                  color: colors.faint,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
            ],
          ),
        ),
      ),
    );
  }
}
