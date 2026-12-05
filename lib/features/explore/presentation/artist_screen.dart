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
import 'package:voxbuds/features/player/presentation/widgets/song_row.dart';

/// Artist detail screen aligned to React `Artist` (`6Ckbfo5R22Q3tqpsurEi2N.frame`):
/// Mesh hero backdrop with verified artist badge, monthly listeners, Follow
/// toggle, Aurora Play/Pause, Popular tracks (`SongRow`), About, Discography,
/// and Fans also like.
class ArtistScreen extends ConsumerStatefulWidget {
  /// Creates an [ArtistScreen].
  const new({required this.artistId, super.key});

  /// Target [Artist.id].
  final String artistId;

  @override
  ConsumerState<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends ConsumerState<ArtistScreen> {
  bool _following = false;
  List<Song> _fetchedSongs = const <Song>[];

  @override
  void initState() {
    super.initState();
    _following = widget.artistId == 'a1';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final artist = ref
          .read(catalogRepositoryProvider)
          .artistById(widget.artistId);
      unawaited(
        ref.read(catalogRepositoryProvider).searchYouTube(artist.name).then((
          found,
        ) {
          if (!mounted || found.isEmpty) return;
          setState(() => _fetchedSongs = found);
        }),
      );
    });
  }

  String _compactListeners(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final playerState = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);

    final artist = catalog.artistById(widget.artistId);
    final catalogTracks = catalog.songs
        .where(
          (s) =>
              s.artistId == artist.id ||
              s.title.toLowerCase().contains(artist.name.toLowerCase()),
        )
        .toList();
    final seenIds = <String>{};
    final topSongs = <Song>[
      for (final s in [...catalogTracks, ..._fetchedSongs])
        if (seenIds.add(s.id)) s,
    ]..sort((a, b) => b.plays.compareTo(a.plays));
    final topIds = topSongs.map((s) => s.id).toList();
    final discography = catalog.albums
        .where((al) => al.artistId == artist.id)
        .toList();
    final albums = discography.isNotEmpty
        ? discography
        : catalog.albums.take(4).toList();
    final related = catalog.artists
        .where((x) => x.id != artist.id)
        .take(6)
        .toList();
    final playingThis =
        playerState.playing && playerState.currentSong?.artistId == artist.id;

    return Scaffold(
      backgroundColor: colors.bg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 310,
              child: VoxMeshBackground(
                palette: [
                  artist.crew.color,
                  VoxPalette.violet,
                  VoxPalette.cyan,
                ],
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      voxHorizontalInset(
                        context,
                        minPadding: 16,
                        maxWidth: 820,
                      ),
                      8,
                      voxHorizontalInset(
                        context,
                        minPadding: 16,
                        maxWidth: 820,
                      ),
                      20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => context.pop(),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(
                              alpha: 0.32,
                            ),
                          ),
                          icon: const Icon(
                            Icons.chevron_left,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Icon(Icons.verified, size: 18, color: colors.cyan),
                            const SizedBox(width: 6),
                            Text(
                              'Verified artist',
                              style: type.bodyStrong.copyWith(
                                color: Colors.white,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          artist.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: type.display.copyWith(
                            color: Colors.white,
                            fontSize: 38,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_compactListeners(artist.listeners)} monthly listeners',
                          style: type.caption.copyWith(
                            color: Colors.white.withValues(alpha: 0.82),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              voxHorizontalInset(context, minPadding: 18, maxWidth: 820),
              16,
              voxHorizontalInset(context, minPadding: 18, maxWidth: 820),
              40,
            ),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    VoxGlassButton(
                      label: _following ? 'Following' : 'Follow',
                      icon: _following ? Icons.check : Icons.person_add_alt,
                      height: 40,
                      onPressed: () {
                        setState(() => _following = !_following);
                        controller.notify(
                          _following
                              ? 'Following ${artist.name}'
                              : 'Unfollowed ${artist.name}',
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Artist radio',
                      onPressed: () =>
                          controller.notify('${artist.name} Radio is up next'),
                      icon: Icon(Icons.radio, color: colors.muted),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Shuffle',
                      onPressed: controller.cycleShuffle,
                      icon: Icon(
                        Icons.shuffle,
                        color: playerState.shuffle != ShuffleMode.off
                            ? colors.link
                            : colors.muted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    PressSquish(
                      onTap: () {
                        if (playingThis) {
                          unawaited(controller.togglePlay());
                        } else if (topSongs.isNotEmpty) {
                          unawaited(
                            controller.playSong(
                              topSongs.first,
                              contextIds: topIds,
                              contextName: 'This is ${artist.name}',
                            ),
                          );
                        }
                      },
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: colors.auroraButtonGradient,
                        ),
                        child: Icon(
                          playingThis ? Icons.pause : Icons.play_arrow,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text('Popular', style: type.title),
                const SizedBox(height: 8),
                for (var i = 0; i < topSongs.take(8).length; i++)
                  SongRow(
                    song: topSongs[i],
                    index: i,
                    contextSongIds: topIds,
                    contextName: 'This is ${artist.name}',
                  ),
                const SizedBox(height: 22),
                Text('About', style: type.sectionTitle),
                const SizedBox(height: 6),
                Text(
                  artist.bio,
                  style: type.body.copyWith(color: colors.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  artist.genre,
                  style: type.caption.copyWith(color: colors.faint),
                ),
                const SizedBox(height: 24),
                Text('Discography', style: type.title),
                const SizedBox(height: 12),
                SizedBox(
                  height: 214,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: albums.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      final album = albums[index];
                      final albumSongs = catalog.songs
                          .where((s) => s.albumId == album.id)
                          .toList();
                      return PressSquish(
                        onTap: () {
                          if (albumSongs.isNotEmpty) {
                            unawaited(
                              controller.playSong(
                                albumSongs.first,
                                contextIds: albumSongs
                                    .map((s) => s.id)
                                    .toList(),
                                contextName: album.title,
                              ),
                            );
                          }
                        },
                        child: SizedBox(
                          width: 144,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SonicFingerprintArt(
                                seedId: album.id,
                                paletteOverride: album.crewColors
                                    .map((c) => c.color)
                                    .toList(),
                                shapeIndex: album.shapeIndex,
                                imageUrl: albumSongs.isNotEmpty
                                    ? albumSongs.first.effectiveThumbnailUrl
                                    : null,
                                size: 144,
                                radius: 20,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                album.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.bodyStrong.copyWith(fontSize: 13.5),
                              ),
                              Text(
                                '${album.year} · ${album.type.label}',
                                style: type.caption.copyWith(
                                  color: colors.faint,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
                Text('Fans also like', style: type.title),
                const SizedBox(height: 12),
                SizedBox(
                  height: 178,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: related.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      final rel = related[index];
                      return PressSquish(
                        onTap: () => context.push('/artist/${rel.id}'),
                        child: SizedBox(
                          width: 112,
                          child: Column(
                            children: [
                              SonicFingerprintArt(
                                seedId: rel.id,
                                paletteOverride: [
                                  rel.crew.color,
                                  VoxPalette.violet,
                                  VoxPalette.cyan,
                                ],
                                shapeIndex: index % 5,
                                size: 112,
                                radius: 999,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                rel.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.bodyStrong.copyWith(fontSize: 13),
                              ),
                              Text(
                                rel.genre,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.caption.copyWith(
                                  fontSize: 11.5,
                                  color: colors.faint,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
