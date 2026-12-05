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
import 'package:voxbuds/features/player/domain/catalog_repository.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/profile/presentation/profile_sheet.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// User Library tab supporting Playlists, Albums, Artists, Podcasts, and
/// Downloads views with list/grid toggle and sorting.
class LibraryScreen extends ConsumerWidget {
  /// Creates a [LibraryScreen].
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final playerState = ref.watch(playerControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);
    final libraryState = ref.watch(libraryControllerProvider);
    final libraryController = ref.read(libraryControllerProvider.notifier);

    final profile = ref.watch(userProfileControllerProvider);
    final items = _buildItems(catalog: catalog, libraryState: libraryState);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 132),
          children: [
            Row(
              children: [
                PressSquish(
                  onTap: () => unawaited(showProfileSheet(context)),
                  child: Semantics(
                    button: true,
                    label: 'Open profile',
                    child: VoxAvatar(
                      name: profile.displayName.isEmpty
                          ? 'You'
                          : profile.displayName,
                      color: profile.crew.color,
                      size: 36,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Your Library',
                    style: type.title.copyWith(fontSize: 28),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Create playlist',
                  child: PressSquish(
                    onTap: () => unawaited(context.push('/library/create')),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: VoxPalette.auroraCyanStops,
                        ),
                      ),
                      child: const Icon(
                        Icons.add,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            VoxPills<LibraryTabFilter>(
              items: LibraryTabFilter.values,
              value: libraryState.activeTab,
              labelOf: (t) => t.label,
              onChanged: libraryController.setTab,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                TextButton.icon(
                  onPressed: libraryController.cycleSort,
                  icon: Icon(Icons.swap_vert, size: 18, color: colors.muted),
                  label: Text(libraryState.sort.label),
                ),
                const Spacer(),
                IconButton(
                  tooltip: libraryState.isGrid ? 'List view' : 'Grid view',
                  onPressed: libraryController.toggleViewMode,
                  icon: Icon(
                    libraryState.isGrid
                        ? Icons.view_list_outlined
                        : Icons.grid_view_outlined,
                    color: colors.muted,
                  ),
                ),
              ],
            ),
            if (libraryState.activeTab == LibraryTabFilter.playlists) ...[
              _LibraryEntryTile(
                title: 'Liked Songs',
                subtitle:
                    '${playerState.likedIds.length} songs · updated today',
                seedId: 'liked',
                accentColor: CrewIdentity.rose.color,
                leadingIcon: Icons.favorite,
                pinned: true,
                onTap: () => unawaited(context.push('/library/playlist/liked')),
              ),
              _LibraryEntryTile(
                title: 'Moods',
                subtitle: 'Folder · 3 playlists',
                seedId: 'folder_moods',
                accentColor: CrewIdentity.lagoon.color,
                leadingIcon: Icons.folder_outlined,
                trailingChevron: true,
                onTap: () =>
                    playerController.notify('Folder Moods · 3 playlists'),
              ),
            ],
            const SizedBox(height: 4),
            if (libraryState.isGrid)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.78,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return PressSquish(
                    onTap: () => item.onOpen(context, playerController),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: SonicFingerprintArt(
                              seedId: item.seedId,
                              paletteOverride: item.paletteOverride,
                              shapeIndex: item.shapeIndex,
                              size: 180,
                              radius: item.isArtist ? 99 : 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (item.pinned) ...[
                              Icon(
                                Icons.push_pin,
                                size: 13,
                                color: colors.cyan,
                              ),
                              const SizedBox(width: 4),
                            ],
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.bodyStrong,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          item.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.caption,
                        ),
                      ],
                    ),
                  );
                },
              )
            else
              for (var i = 0; i < items.length; i++)
                VoxStagger(
                  index: i,
                  child: _LibraryEntryTile(
                    title: items[i].title,
                    subtitle: items[i].subtitle,
                    seedId: items[i].seedId,
                    paletteOverride: items[i].paletteOverride,
                    shapeIndex: items[i].shapeIndex,
                    accentColor: colors.brand,
                    pinned: items[i].pinned,
                    downloaded: items[i].downloaded,
                    isRound: items[i].isArtist,
                    onTap: () => items[i].onOpen(context, playerController),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  List<_LibraryEntry> _buildItems({
    required CatalogRepository catalog,
    required LibraryState libraryState,
  }) {
    final entries = <_LibraryEntry>[];

    switch (libraryState.activeTab) {
      case LibraryTabFilter.playlists:
        for (final playlist in libraryState.playlists.where(
          (p) => p.folder == null,
        )) {
          final by = playlist.ownerId == 'me' ? 'You' : 'Friend';
          entries.add(
            _LibraryEntry(
              title: playlist.title,
              subtitle:
                  '${playlist.collaboratorIds.isEmpty ? 'Playlist' : 'Collab'}, $by',
              seedId: playlist.id,
              paletteOverride: playlist.crewColors.map((c) => c.color).toList(),
              shapeIndex: playlist.shapeIndex,
              pinned: playlist.pinned,
              downloaded: playlist.downloaded,
              creator: by,
              onOpen: (context, _) =>
                  unawaited(context.push('/library/playlist/${playlist.id}')),
            ),
          );
        }
      case LibraryTabFilter.albums:
        for (final album in catalog.albums) {
          final artist = catalog.artistById(album.artistId).name;
          entries.add(
            _LibraryEntry(
              title: album.title,
              subtitle: '${album.type.label}, $artist',
              seedId: album.id,
              paletteOverride: album.crewColors.map((c) => c.color).toList(),
              shapeIndex: album.shapeIndex,
              creator: artist,
              onOpen: (context, controller) {
                final albumSongs = catalog.songs
                    .where((s) => s.albumId == album.id)
                    .toList();
                if (albumSongs.isNotEmpty) {
                  unawaited(
                    controller.playSong(
                      albumSongs.first,
                      contextIds: albumSongs.map((s) => s.id).toList(),
                      contextName: album.title,
                    ),
                  );
                  unawaited(context.push('/now-playing'));
                }
              },
            ),
          );
        }
      case LibraryTabFilter.artists:
        for (final artist in catalog.artists) {
          entries.add(
            _LibraryEntry(
              title: artist.name,
              subtitle: artist.genre,
              seedId: artist.id,
              creator: artist.name,
              isArtist: true,
              onOpen: (context, _) =>
                  unawaited(context.push('/artist/${artist.id}')),
            ),
          );
        }
      case LibraryTabFilter.podcasts:
        for (final show in catalog.podcasts) {
          entries.add(
            _LibraryEntry(
              title: show.title,
              subtitle: '${show.category}, ${show.host}',
              seedId: show.id,
              creator: show.host,
              onOpen: (_, controller) =>
                  controller.notify('Selected podcast ${show.title}'),
            ),
          );
        }
      case LibraryTabFilter.downloads:
        for (final playlist in libraryState.playlists.where(
          (p) => p.downloaded,
        )) {
          entries.add(
            _LibraryEntry(
              title: playlist.title,
              subtitle: 'Downloaded, ${playlist.songIds.length} songs',
              seedId: playlist.id,
              downloaded: true,
              creator: 'You',
              onOpen: (context, _) =>
                  unawaited(context.push('/library/playlist/${playlist.id}')),
            ),
          );
        }
    }

    if (libraryState.sort == LibrarySortOption.alphabetical) {
      entries.sort((a, b) => a.title.compareTo(b.title));
    } else if (libraryState.sort == LibrarySortOption.creator) {
      entries.sort((a, b) => a.creator.compareTo(b.creator));
    }
    return entries;
  }
}

class _LibraryEntry {
  const new({
    required this.title,
    required this.subtitle,
    required this.seedId,
    required this.creator,
    required this.onOpen,
    this.paletteOverride,
    this.shapeIndex,
    this.pinned = false,
    this.downloaded = false,
    this.isArtist = false,
  });

  final String title;
  final String subtitle;
  final String seedId;
  final List<Color>? paletteOverride;
  final int? shapeIndex;
  final String creator;
  final bool pinned;
  final bool downloaded;
  final bool isArtist;
  final void Function(BuildContext context, PlayerController controller) onOpen;
}

class _LibraryEntryTile extends StatelessWidget {
  const new({
    required this.title,
    required this.subtitle,
    required this.seedId,
    required this.accentColor,
    required this.onTap,
    this.paletteOverride,
    this.shapeIndex,
    this.leadingIcon,
    this.pinned = false,
    this.downloaded = false,
    this.isRound = false,
    this.trailingChevron = false,
  });

  final String title;
  final String subtitle;
  final String seedId;
  final List<Color>? paletteOverride;
  final int? shapeIndex;
  final Color accentColor;
  final IconData? leadingIcon;
  final bool pinned;
  final bool downloaded;
  final bool isRound;
  final bool trailingChevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return PressSquish(
      scaleDown: 0.985,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            if (leadingIcon != null)
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: leadingIcon == Icons.favorite
                        ? VoxPalette.auroraCyanStops
                        : [colors.raised, colors.surface],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  leadingIcon,
                  color: leadingIcon == Icons.favorite
                      ? Colors.white
                      : colors.link,
                ),
              )
            else
              SonicFingerprintArt(
                seedId: seedId,
                paletteOverride: paletteOverride,
                shapeIndex: shapeIndex,
                size: 60,
                radius: isRound ? 99 : 16,
              ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (pinned) ...[
                        Icon(Icons.push_pin, size: 14, color: colors.cyan),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.bodyStrong,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (downloaded) ...[
                        Icon(Icons.download_done, size: 14, color: colors.cyan),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.caption,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (trailingChevron)
              Icon(Icons.chevron_right, color: colors.faint, size: 20),
          ],
        ),
      ),
    );
  }
}
