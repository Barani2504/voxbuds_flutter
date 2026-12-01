
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/song_menu_sheet.dart';

/// Translucent Midnight Violet Glass track row with rounded corners, cyan live
/// playing signal dot, and magenta heart micro-burst.
class SongRow extends ConsumerStatefulWidget {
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
  ConsumerState<SongRow> createState() => _SongRowState();
}

class _SongRowState extends ConsumerState<SongRow> {
  int _heartBurst = 0;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final playerState = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);

    final artist = catalog.artistById(widget.song.artistId);
    final album = catalog.albumById(widget.song.albumId);
    final isCurrent = playerState.currentSong.id == widget.song.id;
    final isLiked = playerState.isLiked(widget.song.id);

    final subtitle = widget.showAlbum
        ? '${artist.name}, ${album.title}'
        : artist.name;

    return Semantics(
      button: true,
      selected: isCurrent || widget.selected,
      label: '${widget.song.title}, ${artist.name}',
      child: PressSquish(
        scaleDown: 0.985,
        onTap: () {
          if (widget.onToggleSelect != null) {
            widget.onToggleSelect!();
            return;
          }
          unawaited(
            controller.playSong(
              widget.song,
              contextIds: widget.contextSongIds,
              contextName: widget.contextName,
            ),
          );
        },
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          constraints: const BoxConstraints(minHeight: 62),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(VoxRadii.listRow),
            color: widget.selected
                ? colors.brand.withValues(alpha: 0.16)
                : isCurrent
                ? VoxPalette.violet.withValues(alpha: 0.15)
                : colors.glassFill.withValues(alpha: 0.35),
            border: Border.all(
              color: isCurrent
                  ? VoxPalette.lavender.withValues(alpha: 0.36)
                  : widget.selected
                  ? colors.brand.withValues(alpha: 0.45)
                  : colors.line.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              if (widget.onToggleSelect != null) ...[
                Icon(
                  widget.selected
                      ? Icons.check_box
                      : Icons.check_box_outline_blank,
                  color: widget.selected ? colors.link : colors.muted,
                ),
                const SizedBox(width: 10),
              ] else if (widget.index != null) ...[
                SizedBox(
                  width: 24,
                  child: isCurrent
                      ? Center(
                          child: playerState.playing
                              ? EqTyping(
                                  color: colors.cyan,
                                  bpm: widget.song.bpm,
                                )
                              : Icon(
                                  Icons.equalizer,
                                  size: 18,
                                  color: colors.cyan,
                                ),
                        )
                      : Text(
                          '${widget.index! + 1}',
                          textAlign: TextAlign.center,
                          style: type.caption,
                        ),
                ),
                const SizedBox(width: 10),
              ],
              SonicFingerprintArt(
                seedId: album.id,
                size: 48,
                radius: 14,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      widget.song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.body.copyWith(
                        color: isCurrent ? colors.ink : colors.ink,
                        fontWeight: isCurrent
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final showBadge =
                            isCurrent && constraints.maxWidth >= 130;
                        return Row(
                          children: [
                            if (showBadge)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                margin: const EdgeInsets.only(right: 6),
                                decoration: BoxDecoration(
                                  color: VoxPalette.cyan.withValues(
                                    alpha: 0.16,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: VoxPalette.cyan.withValues(
                                      alpha: 0.45,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'Playing',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.caption.copyWith(
                                        color: colors.cyan,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 5,
                                      height: 5,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: VoxPalette.cyan,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Playing',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.caption.copyWith(
                                        color: colors.cyan,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Expanded(
                              child: Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.caption,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatTrackSeconds(widget.song.durationSeconds),
                style: type.caption,
              ),
              Stack(
                alignment: Alignment.center,
                children: [
                  RingBurst(
                    trigger: _heartBurst,
                    color: VoxPalette.magenta,
                    radius: 20,
                    maxScale: 1.8,
                  ),
                  IconButton(
                    tooltip: isLiked ? 'Unlike' : 'Like',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () {
                      if (!isLiked) setState(() => _heartBurst++);
                      controller.toggleLike(widget.song.id);
                    },
                    icon: Icon(
                      isLiked ? Icons.favorite : Icons.favorite_border,
                      size: 20,
                      color: isLiked ? VoxPalette.magenta : colors.muted,
                    ),
                  ),
                ],
              ),
              IconButton(
                tooltip: 'More options',
                constraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                ),
                onPressed: () =>
                    unawaited(showSongMenuSheet(context, widget.song)),
                icon: Icon(Icons.more_horiz, color: colors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
