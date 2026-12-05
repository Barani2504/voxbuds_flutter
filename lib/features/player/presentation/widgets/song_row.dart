import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/song_menu_sheet.dart';

/// Clean borderless track row matching React `SongRow.tsx`: crisp artwork,
/// live equalizer when active, subtle highlight only when current/selected,
/// duration, `VoxHeartButton` burst, and overflow menu.
class SongRow extends ConsumerWidget {
  /// Creates a [SongRow].
  const new({
    required this.song,
    super.key,
    this.index,
    this.contextSongIds,
    this.contextName,
    this.showAlbum = false,
    this.selected = false,
    this.onToggleSelect,
  });

  /// Track to display.
  final Song song;

  /// Optional 0-based track index shown on the left.
  final int? index;

  /// Optional context track IDs queued when tapped.
  final List<String>? contextSongIds;

  /// Optional context name shown in NowPlaying / Queue.
  final String? contextName;

  /// Whether to append the album title after the artist name.
  final bool showAlbum;

  /// Selection state when multi-select mode is active in Playlist view.
  final bool selected;

  /// Callback when multi-select mode intercepts taps.
  final VoidCallback? onToggleSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final playerState = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);

    final artist = catalog.artistById(song.artistId);
    final album = catalog.albumById(song.albumId);
    final isCurrent = playerState.currentSong?.id == song.id;
    final isLiked = playerState.isLiked(song.id);

    final subtitle = showAlbum ? '${artist.name} · ${album.title}' : artist.name;

    return Semantics(
      button: true,
      selected: isCurrent || selected,
      label: '${song.title}, ${artist.name}',
      child: PressSquish(
        scaleDown: 0.985,
        onTap: () {
          if (onToggleSelect != null) {
            onToggleSelect!();
            return;
          }
          unawaited(
            controller.playSong(
              song,
              contextIds: contextSongIds,
              contextName: contextName,
            ),
          );
        },
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 2),
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: selected
                ? colors.brand.withValues(alpha: 0.16)
                : isCurrent
                ? colors.glassFill
                : Colors.transparent,
          ),
          child: Row(
            children: [
              if (onToggleSelect != null) ...[
                Icon(
                  selected ? Icons.check_box : Icons.check_box_outline_blank,
                  color: selected ? colors.link : colors.muted,
                ),
                const SizedBox(width: 10),
              ] else if (index != null) ...[
                SizedBox(
                  width: 22,
                  child: isCurrent
                      ? Center(
                          child: VoxEqualizer(
                            playing: playerState.playing,
                            bars: 3,
                            color: colors.cyan,
                          ),
                        )
                      : Text(
                          '${index! + 1}',
                          textAlign: TextAlign.center,
                          style: type.caption,
                        ),
                ),
                const SizedBox(width: 10),
              ],
              SonicFingerprintArt(
                seedId: album.id,
                paletteOverride: album.crewColors
                    .map((c) => c.color)
                    .toList(),
                shapeIndex: album.shapeIndex,
                imageUrl: song.effectiveThumbnailUrl,
                size: 48,
                radius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.body.copyWith(
                        color: isCurrent ? colors.cyan : colors.ink,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.caption.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatTrackSeconds(song.durationSeconds),
                style: type.caption.copyWith(color: colors.faint),
              ),
              VoxHeartButton(
                liked: isLiked,
                size: 20,
                onToggle: () => controller.toggleLike(song.id),
              ),
              IconButton(
                tooltip: 'More options',
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                onPressed: () => unawaited(showSongMenuSheet(context, song)),
                icon: Icon(Icons.more_horiz, color: colors.muted, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
