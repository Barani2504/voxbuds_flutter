import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/library/presentation/controllers/library_controller.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/song_row.dart';

/// Playlist detail view with flat isolate-extracted dominant header color,
/// in-playlist filter, sort, drag-to-reorder, multi-select action bar,
/// and recommended additions.
class PlaylistScreen extends ConsumerStatefulWidget {
  /// Creates a [PlaylistScreen].
  const new({required this.playlistId, super.key});

  /// Target playlist id (`'liked'` synthesizes the user's liked collection).
  final String playlistId;

  @override
  ConsumerState<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends ConsumerState<PlaylistScreen> {
  String _query = '';
  PlaylistSortOption _sort = PlaylistSortOption.custom;
  bool _selecting = false;
  final Set<String> _selectedIds = <String>{};
  Color? _headerBackdrop;
  String? _resolvedKey;

  void _ensureBackdrop(Playlist playlist, bool isDark) {
    final key = '${playlist.id}_${isDark ? 'dark' : 'light'}';
    if (_resolvedKey == key) return;
    _resolvedKey = key;

    final cache = ref.read(dominantColorCacheProvider);
    _headerBackdrop = cache.peek(
      cacheKey: playlist.id,
      crewColors: playlist.crewColors,
      isDark: isDark,
    );
    unawaited(
      cache
          .resolveForCover(
            cacheKey: playlist.id,
            crewColors: playlist.crewColors,
            isDark: isDark,
            shapeIndex: playlist.shapeIndex,
          )
          .then((color) {
            if (!mounted || _resolvedKey != key) return;
            if (_headerBackdrop != color) {
              setState(() => _headerBackdrop = color);
            }
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final catalog = ref.watch(catalogRepositoryProvider);
    final playerState = ref.watch(playerControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);
    final libraryState = ref.watch(libraryControllerProvider);
    final libraryController = ref.read(libraryControllerProvider.notifier);

    final playlist = widget.playlistId == 'liked'
        ? Playlist(
            id: 'liked',
            title: 'Liked Songs',
            description: 'Everything you hearted, ready to queue.',
            crewColors: const [
              CrewIdentity.rose,
              CrewIdentity.orchid,
              CrewIdentity.sky,
            ],
            shapeIndex: 0,
            songIds: playerState.likedIds.toList(),
            ownerId: 'me',
            collaboratorIds: const [],
            privacy: PlaylistPrivacy.privateOnly,
            updatedLabel: 'today',
          )
        : (libraryState.byId(widget.playlistId) ??
              catalog.playlistById(widget.playlistId));

    _ensureBackdrop(playlist, isDark);
    final motion = ref.watch(motionLevelProvider);
    final headerBg = _headerBackdrop ?? VoxPalette.violet;

    final tracks = playlist.songIds.map(catalog.songById).toList();
    final filtered = tracks.where((song) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return song.title.toLowerCase().contains(q) ||
          catalog.artistById(song.artistId).name.toLowerCase().contains(q);
    }).toList();

    switch (_sort) {
      case PlaylistSortOption.custom:
        break;
      case PlaylistSortOption.title:
        filtered.sort((a, b) => a.title.compareTo(b.title));
      case PlaylistSortOption.artist:
        filtered.sort(
          (a, b) => catalog
              .artistById(a.artistId)
              .name
              .compareTo(catalog.artistById(b.artistId).name),
        );
      case PlaylistSortOption.album:
        filtered.sort(
          (a, b) => catalog
              .albumById(a.albumId)
              .title
              .compareTo(catalog.albumById(b.albumId).title),
        );
      case PlaylistSortOption.duration:
        filtered.sort((a, b) => a.durationSeconds.compareTo(b.durationSeconds));
    }

    final totalSec = tracks.fold<int>(0, (sum, s) => sum + s.durationSeconds);
    final totalMin = (totalSec / 60).round();
    final canReorder =
        widget.playlistId != 'liked' &&
        _sort == PlaylistSortOption.custom &&
        _query.trim().isEmpty &&
        !_selecting;
    final isPlayingThis =
        playerState.contextName == playlist.title && playerState.playing;
    final recommended = catalog.songs
        .where((s) => !playlist.songIds.contains(s.id))
        .take(5)
        .toList();

    return Scaffold(
      backgroundColor: colors.bg,
      body: AuroraBackdrop(
        tintColor: headerBg,
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: VoxCenteredStage(
          maxWidth: 820,
          child: Stack(
            children: [
              CustomScrollView(
                slivers: [
                  SliverAppBar(
                    pinned: true,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    backgroundColor: colors.surface.withValues(alpha: 0.72),
                    foregroundColor: colors.ink,
                    leading: IconButton(
                      tooltip: 'Back',
                      onPressed: () => context.pop(),
                      icon: Icon(Icons.chevron_left, color: colors.ink),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: widget.playlistId == 'liked'
                                ? Container(
                                    width: 196,
                                    height: 196,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(28),
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: VoxPalette.auroraCyanStops,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.45,
                                          ),
                                          blurRadius: 28,
                                          offset: const Offset(0, 12),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.favorite,
                                      color: Colors.white,
                                      size: 72,
                                    ),
                                  )
                                : SonicFingerprintArt(
                                    seedId: playlist.id,
                                    size: 196,
                                    radius: 28,
                                    showShadow: true,
                                  ),
                          ),
                          const SizedBox(height: 18),
                          Text(playlist.title, style: type.display),
                          const SizedBox(height: 6),
                          Text(
                            playlist.description,
                            style: type.body.copyWith(color: colors.muted),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${tracks.length} songs, $totalMin min',
                            style: type.caption.copyWith(color: colors.link),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: VoxGlass.readable(
                        borderRadius: 22,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (widget.playlistId != 'liked')
                                    IconButton(
                                      tooltip: playlist.downloaded
                                          ? 'Downloaded'
                                          : 'Download',
                                      constraints: const BoxConstraints(
                                        minWidth: 48,
                                        minHeight: 48,
                                      ),
                                      onPressed: () {
                                        libraryController.toggleDownload(
                                          playlist.id,
                                        );
                                        playerController.notify(
                                          playlist.downloaded
                                              ? 'Removed offline copy'
                                              : 'Saved offline in Lossless',
                                        );
                                      },
                                      icon: Icon(
                                        playlist.downloaded
                                            ? Icons.download_done
                                            : Icons.download_outlined,
                                        color: playlist.downloaded
                                            ? colors.cyan
                                            : colors.ink,
                                      ),
                                    ),
                                  VoxGlass.pill(
                                    darkOverlay: false,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    child: Text(
                                      playlist.privacy.label,
                                      style: type.caption.copyWith(
                                        color: colors.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Shuffle play',
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: tracks.isEmpty
                                  ? null
                                  : () {
                                      final shuffled = [...tracks]..shuffle();
                                      unawaited(
                                        playerController.playSong(
                                          shuffled.first,
                                          contextIds: shuffled
                                              .map((s) => s.id)
                                              .toList(),
                                          contextName: playlist.title,
                                        ),
                                      );
                                    },
                              icon: Icon(Icons.shuffle, color: colors.ink),
                            ),
                            const SizedBox(width: 8),
                            VoxAuroraButton(
                              label: isPlayingThis ? 'Pause' : 'Play',
                              icon: isPlayingThis
                                  ? Icons.pause
                                  : Icons.play_arrow,
                              height: 44,
                              onPressed: tracks.isEmpty
                                  ? null
                                  : () {
                                      if (isPlayingThis) {
                                        unawaited(
                                          playerController.togglePlay(),
                                        );
                                      } else {
                                        unawaited(
                                          playerController.playSong(
                                            tracks.first,
                                            contextIds: tracks
                                                .map((s) => s.id)
                                                .toList(),
                                            contextName: playlist.title,
                                          ),
                                        );
                                      }
                                    },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: VoxGlass.pill(
                              blurSigma: 14,
                              darkOverlay: false,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: TextField(
                                onChanged: (value) =>
                                    setState(() => _query = value),
                                style: type.body,
                                decoration: InputDecoration(
                                  hintText: 'Find in playlist',
                                  hintStyle: type.caption,
                                  prefixIcon: Icon(
                                    Icons.search,
                                    color: colors.muted,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          PopupMenuButton<PlaylistSortOption>(
                            tooltip: 'Sort playlist',
                            initialValue: _sort,
                            onSelected: (value) =>
                                setState(() => _sort = value),
                            itemBuilder: (_) => [
                              for (final option in PlaylistSortOption.values)
                                PopupMenuItem(
                                  value: option,
                                  child: Text(option.label),
                                ),
                            ],
                            child: VoxGlass.pill(
                              darkOverlay: false,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.swap_vert,
                                    size: 18,
                                    color: colors.ink,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _sort.label,
                                    style: type.caption.copyWith(
                                      color: colors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (widget.playlistId != 'liked') ...[
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Select songs',
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () {
                                setState(() {
                                  _selecting = !_selecting;
                                  _selectedIds.clear();
                                });
                              },
                              icon: Icon(
                                Icons.checklist,
                                color: _selecting ? colors.cyan : colors.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (filtered.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No matching tracks in this playlist.',
                          textAlign: TextAlign.center,
                          style: type.body.copyWith(color: colors.muted),
                        ),
                      ),
                    )
                  else if (canReorder)
                    SliverReorderableList(
                      itemCount: filtered.length,
                      onReorderItem: (oldIndex, newIndex) =>
                          libraryController.reorderPlaylistTrack(
                            playlist.id,
                            oldIndex,
                            newIndex,
                          ),
                      itemBuilder: (context, index) {
                        final song = filtered[index];
                        return KeyedSubtree(
                          key: ValueKey('pl_${playlist.id}_${song.id}'),
                          child: Row(
                            children: [
                              ReorderableDragStartListener(
                                index: index,
                                child: SizedBox(
                                  width: 40,
                                  height: 60,
                                  child: Icon(
                                    Icons.drag_handle,
                                    color: colors.muted,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: SongRow(
                                  song: song,
                                  index: index,
                                  contextSongIds: playlist.songIds,
                                  contextName: playlist.title,
                                  showAlbum: true,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    )
                  else
                    SliverList.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final song = filtered[index];
                        return SongRow(
                          song: song,
                          index: index,
                          contextSongIds: filtered.map((s) => s.id).toList(),
                          contextName: playlist.title,
                          showAlbum: true,
                          selected: _selectedIds.contains(song.id),
                          onToggleSelect: _selecting
                              ? () {
                                  setState(() {
                                    if (!_selectedIds.remove(song.id)) {
                                      _selectedIds.add(song.id);
                                    }
                                  });
                                }
                              : null,
                        );
                      },
                    ),
                  if (widget.playlistId != 'liked' &&
                      recommended.isNotEmpty) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 28, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Recommended songs to add', style: type.title),
                            Text(
                              'Based on the tracks already here',
                              style: type.caption,
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverList.builder(
                      itemCount: recommended.length,
                      itemBuilder: (context, index) {
                        final song = recommended[index];
                        final artist = catalog.artistById(song.artistId);
                        final album = catalog.albumById(song.albumId);
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: VoxGlass.readable(
                            borderRadius: 18,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                SonicFingerprintArt(
                                  seedId: album.id,
                                  size: 46,
                                  radius: 12,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: type.bodyStrong,
                                      ),
                                      Text(artist.name, style: type.caption),
                                    ],
                                  ),
                                ),
                                VoxGlassButton(
                                  label: 'Add',
                                  height: 40,
                                  onPressed: () {
                                    libraryController.addSongToPlaylist(
                                      playlist.id,
                                      song.id,
                                    );
                                    playerController.notify(
                                      'Added to ${playlist.title}',
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 96)),
                ],
              ),
              if (_selecting && _selectedIds.isNotEmpty)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: VoxGlass.readable(
                    borderRadius: 22,
                    glowColor: VoxPalette.violet,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_selectedIds.length} selected',
                            style: type.bodyStrong,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Add selected to queue',
                          onPressed: () {
                            for (final id in _selectedIds) {
                              playerController.addToQueue(catalog.songById(id));
                            }
                            setState(_selectedIds.clear);
                          },
                          icon: const Icon(Icons.add_to_queue),
                        ),
                        IconButton(
                          tooltip: 'Remove selected',
                          onPressed: () {
                            final count = _selectedIds.length;
                            libraryController.removeSongsFromPlaylist(
                              playlist.id,
                              _selectedIds,
                            );
                            playerController.notify('Removed $count songs');
                            setState(_selectedIds.clear);
                          },
                          icon: Icon(Icons.delete_outline, color: colors.error),
                        ),
                        IconButton(
                          tooltip: 'Done selecting',
                          onPressed: () {
                            setState(() {
                              _selecting = false;
                              _selectedIds.clear();
                            });
                          },
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
