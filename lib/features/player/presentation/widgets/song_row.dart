import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/song_menu_sheet.dart';

/// Full-bleed editorial track row following Listening Room tokens (radius 0, 48dp+ height).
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
    final isCurrent = playerState.currentSong.id == song.id;
    final isLiked = playerState.isLiked(song.id);

    final subtitle = showAlbum
        ? '${artist.name}, ${album.title}'
        : artist.name;

    return Semantics(
      button: true,
      selected: isCurrent || selected,
      label: '${song.title}, ${artist.name}',
      child: Material(
        color: selected
            ? colors.surface
            : isCurrent
            ? colors.raised
            : Colors.transparent,
        child: InkWell(
          onTap: () {
            if (onToggleSelect != null) {
              onToggleSelect!();
              return;
            }
            controller.playSong(
              song,
              contextIds: contextSongIds,
              contextName: contextName,
            );
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: colors.line, width: 1),
              ),
            ),
            child: Row(
              children: [
                if (onToggleSelect != null) ...[
                  Icon(
                    selected
                        ? Icons.check_box
                        : Icons.check_box_outline_blank,
                    color: selected ? colors.brand : colors.muted,
                  ),
                  const SizedBox(width: 12),
                ] else if (index != null) ...[
                  SizedBox(
                    width: 24,
                    child: isCurrent
                        ? Center(
                            child: EqTypingIndicator(
                              playing: playerState.playing,
                              bpm: song.bpm,
                              color: colors.ink,
                            ),
                          )
                        : Text(
                            '${index! + 1}',
                            textAlign: TextAlign.center,
                            style: type.caption,
                          ),
                  ),
                  const SizedBox(width: 12),
                ],
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SonicFingerprintArt(
                    seedId: album.id,
                    size: 48,
                    palette: [
                      for (final crew in album.crewColors) crew.color,
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          if (isCurrent) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: colors.sodium,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Now playing',
                                style: type.caption.copyWith(
                                  color: colors.onSodium,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          Expanded(
                            child: Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.body.copyWith(
                                fontWeight: isCurrent
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.caption,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatTrackSeconds(song.durationSeconds),
                  style: type.caption,
                ),
                IconButton(
                  tooltip: isLiked ? 'Unlike' : 'Like',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => controller.toggleLike(song.id),
                  icon: Icon(
                    isLiked ? Icons.favorite : Icons.favorite_border,
                    size: 20,
                    color: isLiked ? CrewIdentity.rose.color : colors.muted,
                  ),
                ),
                IconButton(
                  tooltip: 'More options',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => showSongMenuSheet(context, song),
                  icon: Icon(Icons.more_horiz, color: colors.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
