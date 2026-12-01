import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/library/presentation/controllers/library_controller.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';

enum _MenuPage { main, playlists, sleep, credits }

/// Opens the flat Listening Room track action sheet (`radius 28`).
Future<void> showSongMenuSheet(BuildContext context, Song song) {
  final colors = context.voxColors;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: colors.raised,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => _SongMenuContent(song: song),
  );
}

class _SongMenuContent extends ConsumerStatefulWidget {
  const new({required this.song});

  final Song song;

  @override
  ConsumerState<_SongMenuContent> createState() => _SongMenuContentState();
}

class _SongMenuContentState extends ConsumerState<_SongMenuContent> {
  _MenuPage _page = _MenuPage.main;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final playerController = ref.read(playerControllerProvider.notifier);
    final playerState = ref.watch(playerControllerProvider);
    final libraryState = ref.watch(libraryControllerProvider);
    final libraryController = ref.read(libraryControllerProvider.notifier);

    final artist = catalog.artistById(widget.song.artistId);
    final album = catalog.albumById(widget.song.albumId);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  if (_page != _MenuPage.main)
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => setState(() => _page = _MenuPage.main),
                      icon: Icon(Icons.chevron_left, color: colors.ink),
                    ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SonicFingerprintArt(
                      seedId: album.id,
                      size: 52,
                      palette: [
                        for (final crew in album.crewColors) crew.color,
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.title,
                        ),
                        Text(
                          '${artist.name}, ${album.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: colors.line),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: switch (_page) {
                  _MenuPage.main => Column(
                    children: [
                      _MenuActionRow(
                        icon: Icons.playlist_add,
                        label: 'Add to playlist',
                        onTap: () =>
                            setState(() => _page = _MenuPage.playlists),
                      ),
                      _MenuActionRow(
                        icon: Icons.queue_music,
                        label: 'Play next',
                        subtitle: 'Plays before your upcoming queue',
                        onTap: () {
                          playerController.playNext(widget.song);
                          Navigator.of(context).pop();
                        },
                      ),
                      _MenuActionRow(
                        icon: Icons.add_to_queue,
                        label: 'Add to queue',
                        subtitle: 'Plays after your queued songs',
                        onTap: () {
                          playerController.addToQueue(widget.song);
                          Navigator.of(context).pop();
                        },
                      ),
                      _MenuActionRow(
                        icon: Icons.send_outlined,
                        label: 'Send song',
                        subtitle: 'Share in a chat or circle',
                        onTap: () {
                          playerController.notify(
                            'Ready to send "${widget.song.title}" in Chats',
                          );
                          Navigator.of(context).pop();
                        },
                      ),
                      _MenuActionRow(
                        icon: Icons.nights_stay_outlined,
                        label: 'Sleep timer',
                        onTap: () => setState(() => _page = _MenuPage.sleep),
                      ),
                      _MenuActionRow(
                        icon: Icons.info_outline,
                        label: 'Song credits and license',
                        onTap: () => setState(() => _page = _MenuPage.credits),
                      ),
                      _MenuActionRow(
                        icon: Icons.visibility_off_outlined,
                        label: 'Hide song',
                        subtitle: 'Play less like this in Autoplay',
                        onTap: () {
                          playerController.hideSong(widget.song.id);
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                  _MenuPage.playlists => Column(
                    children: [
                      for (final playlist in libraryState.playlists)
                        _MenuActionRow(
                          icon: playlist.songIds.contains(widget.song.id)
                              ? Icons.check
                              : Icons.library_music_outlined,
                          label: playlist.title,
                          subtitle: '${playlist.songIds.length} songs',
                          onTap: () {
                            libraryController.addSongToPlaylist(
                              playlist.id,
                              widget.song.id,
                            );
                            playerController.notify(
                              'Added to ${playlist.title}',
                            );
                            Navigator.of(context).pop();
                          },
                        ),
                    ],
                  ),
                  _MenuPage.sleep => Column(
                    children: [
                      for (final option in const [
                        'Off',
                        '5 minutes',
                        '15 minutes',
                        '30 minutes',
                        '45 minutes',
                        '1 hour',
                        'End of track',
                      ])
                        _MenuActionRow(
                          icon: (playerState.sleepTimerLabel ?? 'Off') == option
                              ? Icons.check
                              : Icons.timer_outlined,
                          label: option,
                          onTap: () {
                            playerController.setSleepTimer(
                              option == 'Off' ? null : option,
                            );
                            Navigator.of(context).pop();
                          },
                        ),
                    ],
                  ),
                  _MenuPage.credits => Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Performed by', style: type.caption),
                        const SizedBox(height: 4),
                        Text(artist.name, style: type.body),
                        const SizedBox(height: 16),
                        Text('Release', style: type.caption),
                        const SizedBox(height: 4),
                        Text(
                          '${album.title}, ${album.year}',
                          style: type.body,
                        ),
                        const SizedBox(height: 16),
                        Text('Audio rights & stream', style: type.caption),
                        const SizedBox(height: 4),
                        Text(
                          '${widget.song.license}, ${widget.song.quality.label}, ${widget.song.bpm} BPM',
                          style: type.body,
                        ),
                      ],
                    ),
                  ),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuActionRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 22, color: colors.ink),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: type.body),
                    if (subtitle != null)
                      Text(subtitle!, style: type.caption),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
