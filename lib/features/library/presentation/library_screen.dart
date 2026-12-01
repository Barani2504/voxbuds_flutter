import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/library/presentation/controllers/library_controller.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';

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

    final items = _buildItems(
      catalog: catalog,
      libraryState: libraryState,
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Row(
              children: [
                PresenceOrb(
                  name: 'Ari Vance',
                  crewColor: CrewIdentity.forUserId('me').color,
                  labelColor: CrewIdentity.forUserId('me').contrastLabel,
                  glyph: CrewIdentity.forUserId('me').glyph,
                  size: 36,
                  liveAmbientEnabled: false,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text('Your Library', style: type.display)),
                IconButton(
                  tooltip: libraryState.isGrid ? 'List view' : 'Grid view',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: libraryController.toggleViewMode,
                  icon: Icon(
                    libraryState.isGrid
                        ? Icons.view_list_outlined
                        : Icons.grid_view_outlined,
                    color: colors.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final tab in LibraryTabFilter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        label: Text(tab.label),
                        selected: libraryState.activeTab == tab,
                        onSelected: (_) => libraryController.setTab(tab),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton.icon(
                  onPressed: libraryController.cycleSort,
                  icon: Icon(Icons.swap_vert, size: 18, color: colors.muted),
                  label: Text(libraryState.sort.label),
                ),
              ],
            ),
            if (libraryState.activeTab == LibraryTabFilter.playlists) ...[
              _LibraryEntryTile(
                title: 'Liked Songs',
                subtitle: 'Playlist, ${playerState.likedIds.length} songs',
                seedId: 'liked',
                palette: [
                  CrewIdentity.rose.color,
                  CrewIdentity.orchid.color,
                  CrewIdentity.sky.color,
                ],
                leadingIcon: Icons.favorite,
                pinned: true,
                onTap: () => context.push('/library/playlist/liked'),
              ),
              _LibraryEntryTile(
                title: 'Moods',
                subtitle: 'Folder, 3 playlists',
                seedId: 'folder_moods',
                palette: [
                  CrewIdentity.lagoon.color,
                  CrewIdentity.moss.color,
                  CrewIdentity.clay.color,
                ],
                leadingIcon: Icons.folder_outlined,
                onTap: () =>
                    playerController.notify('Folder Moods, 3 playlists'),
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
                  crossAxisSpacing: 16,
                  childAspectRatio: 0.78,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return InkWell(
                    onTap: () => item.onOpen(context, playerController),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              item.isArtist ? 999 : 6,
                            ),
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: SonicFingerprintArt(
                                seedId: item.seedId,
                                size: 180,
                                palette: item.palette,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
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
              for (final item in items)
                _LibraryEntryTile(
                  title: item.title,
                  subtitle: item.subtitle,
                  seedId: item.seedId,
                  palette: item.palette,
                  pinned: item.pinned,
                  downloaded: item.downloaded,
                  isRound: item.isArtist,
                  onTap: () => item.onOpen(context, playerController),
                ),
          ],
        ),
      ),
    );
  }

  List<_LibraryEntry> _buildItems({
    required dynamic catalog,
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
              palette: [for (final c in playlist.crewColors) c.color],
              pinned: playlist.pinned,
              downloaded: playlist.downloaded,
              creator: by,
              onOpen: (context, _) =>
                  context.push('/library/playlist/${playlist.id}'),
            ),
          );
        }
      case LibraryTabFilter.albums:
        for (final album in catalog.albums as List<Album>) {
          final artist = (catalog.artistById(album.artistId) as Artist).name;
          entries.add(
            _LibraryEntry(
              title: album.title,
              subtitle: '${album.type.label}, $artist',
              seedId: album.id,
              palette: [for (final c in album.crewColors) c.color],
              creator: artist,
              onOpen: (context, controller) {
                final albumSongs = (catalog.songs as List<Song>)
                    .where((s) => s.albumId == album.id)
                    .toList();
                if (albumSongs.isNotEmpty) {
                  controller.playSong(
                    albumSongs.first,
                    contextIds: albumSongs.map((s) => s.id).toList(),
                    contextName: album.title,
                  );
                  context.push('/now-playing');
                }
              },
            ),
          );
        }
      case LibraryTabFilter.artists:
        for (final artist in catalog.artists as List<Artist>) {
          entries.add(
            _LibraryEntry(
              title: artist.name,
              subtitle: artist.genre,
              seedId: artist.id,
              palette: [artist.crew.color, CrewIdentity.sky.color],
              creator: artist.name,
              isArtist: true,
              onOpen: (context, controller) {
                final artistSongs = (catalog.songs as List<Song>)
                    .where((s) => s.artistId == artist.id)
                    .toList();
                if (artistSongs.isNotEmpty) {
                  controller.playSong(
                    artistSongs.first,
                    contextIds: artistSongs.map((s) => s.id).toList(),
                    contextName: artist.name,
                  );
                  context.push('/now-playing');
                }
              },
            ),
          );
        }
      case LibraryTabFilter.podcasts:
        for (final show in catalog.podcasts as List<PodcastShow>) {
          entries.add(
            _LibraryEntry(
              title: show.title,
              subtitle: '${show.category}, ${show.host}',
              seedId: show.id,
              palette: [show.crew.color, CrewIdentity.lagoon.color],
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
              palette: [for (final c in playlist.crewColors) c.color],
              downloaded: true,
              creator: 'You',
              onOpen: (context, _) =>
                  context.push('/library/playlist/${playlist.id}'),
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
    required this.palette,
    required this.creator,
    required this.onOpen,
    this.pinned = false,
    this.downloaded = false,
    this.isArtist = false,
  });

  final String title;
  final String subtitle;
  final String seedId;
  final List<Color> palette;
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
    required this.palette,
    required this.onTap,
    this.leadingIcon,
    this.pinned = false,
    this.downloaded = false,
    this.isRound = false,
  });

  final String title;
  final String subtitle;
  final String seedId;
  final List<Color> palette;
  final IconData? leadingIcon;
  final bool pinned;
  final bool downloaded;
  final bool isRound;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.line)),
        ),
        child: Row(
          children: [
            if (leadingIcon != null)
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: palette.first,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(leadingIcon, color: Colors.white),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(isRound ? 999 : 6),
                child: SonicFingerprintArt(
                  seedId: seedId,
                  size: 56,
                  palette: palette,
                ),
              ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (pinned) ...[
                        Icon(Icons.push_pin, size: 14, color: colors.brand),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (downloaded) ...[
                        Icon(
                          Icons.download_done,
                          size: 14,
                          color: colors.success,
                        ),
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
          ],
        ),
      ),
    );
  }
}
