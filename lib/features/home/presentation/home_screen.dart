import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/l10n/generated/app_localizations.dart';
import 'package:voxbuds/core/share/share_card_exporter.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/home/presentation/controllers/daily_drop_controller.dart';
import 'package:voxbuds/features/library/presentation/controllers/library_controller.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/catalog_repository.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/profile/presentation/profile_sheet.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Home screen restyled to Midnight Violet Glass: glowing headphone wave logo,
/// tilt-reactive `PrismGlass` Now Layer hero card, Mood Compass + Session Arc,
/// Daily Drop ritual, Chat bridges, Jump back in, Daily Mix, and Live rooms.
class HomeScreen extends ConsumerStatefulWidget {
  /// Creates a [HomeScreen].
  const new({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _compassOpen = false;
  String _selectedArc = 'Party';
  String? _expandedMixId;
  late final Stream<Offset>? _tiltStream = createSafeTiltStream();

  String _greeting(DateTime now) {
    final hour = now.hour;
    if (hour < 5 || hour >= 22) return 'Up late';
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _showPickDailyDropSheet() async {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.read(catalogRepositoryProvider);
    final dropController = ref.read(dailyDropControllerProvider.notifier);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return VoxGlass.surface(
          borderRadius: 28,
          scrimOpacity: 0.90,
          child: SafeArea(
            child: SizedBox(
              height: 430,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Text("Pick today's Daily Drop", style: type.title),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: catalog.songs.take(10).length,
                      itemBuilder: (context, index) {
                        final song = catalog.songs[index];
                        final artist = catalog.artistById(song.artistId);
                        final album = catalog.albumById(song.albumId);
                        return ListTile(
                          minTileHeight: 58,
                          leading: SonicFingerprintArt(
                            seedId: album.id,
                            size: 46,
                            radius: 12,
                          ),
                          title: Text(
                            song.title,
                            style: type.bodyStrong.copyWith(color: colors.ink),
                          ),
                          subtitle: Text(artist.name, style: type.caption),
                          onTap: () {
                            dropController.postDrop(song);
                            Navigator.of(sheetContext).pop();
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showWeeklyRecapDialog() async {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.read(catalogRepositoryProvider);
    final dropState = ref.read(dailyDropControllerProvider);
    final cardKey = GlobalKey();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: colors.raised,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
            side: BorderSide(color: colors.line),
          ),
          title: Text('Weekly Daily Drop recap', style: type.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(
                key: cardKey,
                child: VoxGlass.readable(
                  borderRadius: 24,
                  glowColor: VoxPalette.violet,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${dropState.streakDays} day Daily Drop streak',
                        style: type.title,
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < dropState.weeklySongIds.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            'Day ${i + 1}, ${catalog.songById(dropState.weeklySongIds[i]).title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.body,
                          ),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        'voxbuds.app/drop',
                        style: type.caption.copyWith(color: colors.link),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
            VoxAuroraButton(
              label: 'Share recap card',
              height: 44,
              onPressed: () async {
                final shared = await ShareCardExporter.exportAndShare(
                  boundaryKey: cardKey,
                  fileName: 'voxbuds_weekly_drop_recap',
                  shareText:
                      'My ${dropState.streakDays}-day VoxBuds Daily Drop week',
                  deepLink: 'https://voxbuds.app/drop',
                );
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
                if (shared && mounted) {
                  ref
                      .read(playerControllerProvider.notifier)
                      .notify('Weekly recap ready to share');
                }
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.voxColors;
    final type = context.voxType;
    final motion = ref.watch(motionLevelProvider);
    final catalog = ref.watch(catalogRepositoryProvider);
    final social = ref.watch(socialRepositoryProvider);
    final playerState = ref.watch(playerControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);
    final libraryState = ref.watch(libraryControllerProvider);
    final dropState = ref.watch(dailyDropControllerProvider);
    final dropController = ref.read(dailyDropControllerProvider.notifier);
    final profile = ref.watch(userProfileControllerProvider);

    final currentSong = playerState.currentSong;
    final currentArtist = catalog.artistById(currentSong.artistId);
    final currentAlbum = catalog.albumById(currentSong.albumId);
    final arcPoints =
        sessionArcPresets[_selectedArc] ?? sessionArcPresets.values.first;
    final moodAccent = moodRampColor(motion.mood);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: VoxHeadphoneLogo(size: 32, showWordmark: true),
                  ),
                ),
                VoxGlass.pill(
                  darkOverlay: false,
                  child: IconButton(
                    tooltip: 'Search',
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    onPressed: () => context.go('/search'),
                    icon: Icon(Icons.search, color: colors.ink, size: 20),
                  ),
                ),
                const SizedBox(width: 8),
                VoxGlass.pill(
                  darkOverlay: false,
                  child: IconButton(
                    tooltip: 'Friend requests',
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    onPressed: () =>
                        unawaited(context.push('/contacts?panel=requests')),
                    icon: Icon(
                      Icons.notifications_none,
                      color: colors.ink,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PressSquish(
                  onTap: () => unawaited(showProfileSheet(context)),
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: profile.crew.gradient,
                      boxShadow: [
                        BoxShadow(
                          color: profile.crew.color.withValues(alpha: 0.35),
                          blurRadius: 14,
                        ),
                      ],
                    ),
                    child: PresenceOrb(
                      name: profile.displayName,
                      crewColor: profile.crew.color,
                      labelColor: profile.crew.contrastLabel,
                      glyph: profile.crew.glyph,
                      size: 34,
                      liveAmbientEnabled: false,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '${_greeting(DateTime.now())}, ${profile.displayName.split(' ').first}',
              style: type.display,
            ),
            const SizedBox(height: 2),
            Text(l10n.tagline, style: type.caption.copyWith(fontSize: 14)),
            const SizedBox(height: 18),
            AnimatedSize(
              duration: motion.isStill
                  ? Duration.zero
                  : VoxMotionDurations.standard,
              curve: VoxMotionCurves.easeOut,
              child: _compassOpen
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: VoxGlass.readable(
                        glowColor: VoxPalette.violet,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            MoodCompass(
                              value: motion.mood,
                              size: 196,
                              onChanged: (nextMood) => ref
                                  .read(motionLevelProvider.notifier)
                                  .setMood(nextMood),
                            ),
                            const SizedBox(height: 12),
                            Text(motion.mood.label, style: type.title),
                            const SizedBox(height: 4),
                            Text(
                              'Steers energy and motion pacing across the room',
                              textAlign: TextAlign.center,
                              style: type.caption,
                            ),
                            const SizedBox(height: 12),
                            VoxGlassButton(
                              label: 'Done steering',
                              onPressed: () =>
                                  setState(() => _compassOpen = false),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            PrismGlass(
              borderRadius: 26,
              glowColor: VoxPalette.violet,
              tiltStream: _tiltStream,
              child: Column(
                children: [
                  InkWell(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(26),
                    ),
                    onTap: () => unawaited(context.push('/now-playing')),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          SonicFingerprintArt(
                            seedId: currentAlbum.id,
                            size: 84,
                            radius: 18,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (playerState.playing)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    margin: const EdgeInsets.only(bottom: 6),
                                    decoration: BoxDecoration(
                                      color: VoxPalette.cyan.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: VoxPalette.cyan.withValues(
                                          alpha: 0.48,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: VoxPalette.cyan,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'Playing now',
                                          style: type.caption.copyWith(
                                            color: colors.cyan,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      'Pick up where you left off',
                                      style: type.caption.copyWith(
                                        color: colors.link,
                                      ),
                                    ),
                                  ),
                                Text(
                                  currentSong.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.title,
                                ),
                                Text(
                                  '${currentArtist.name}, ${playerState.contextName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.caption,
                                ),
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: Stack(
                                    children: [
                                      Container(height: 4, color: colors.line),
                                      FractionallySizedBox(
                                        widthFactor: playerState.progress.clamp(
                                          0.04,
                                          1.0,
                                        ),
                                        child: Container(
                                          height: 4,
                                          decoration: const BoxDecoration(
                                            gradient: LinearGradient(
                                              colors:
                                                  VoxPalette.auroraCyanStops,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          PressSquish(
                            onTap: () =>
                                unawaited(playerController.togglePlay()),
                            enableHaptic: true,
                            child: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: colors.auroraButtonGradient,
                                boxShadow: [
                                  BoxShadow(
                                    color: VoxPalette.violet.withValues(
                                      alpha: 0.45,
                                    ),
                                    blurRadius: 18,
                                    spreadRadius: -2,
                                  ),
                                ],
                              ),
                              child: Icon(
                                playerState.playing
                                    ? Icons.pause
                                    : Icons.play_arrow,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(height: 1, color: colors.line),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        MoodCompass(
                          value: motion.mood,
                          size: 64,
                          compact: true,
                          onChanged: (nextMood) => ref
                              .read(motionLevelProvider.notifier)
                              .setMood(nextMood),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Mood', style: type.caption),
                            Text(motion.mood.label, style: type.bodyStrong),
                            const SizedBox(height: 4),
                            PressSquish(
                              onTap: () =>
                                  setState(() => _compassOpen = !_compassOpen),
                              child: VoxGlass.pill(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                child: Text(
                                  _compassOpen ? 'Collapse' : 'Steer',
                                  style: type.caption.copyWith(
                                    color: colors.link,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final preset in sessionArcPresets.keys)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 6,
                                        ),
                                        child: PressSquish(
                                          onTap: () => setState(
                                            () => _selectedArc = preset,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              gradient: _selectedArc == preset
                                                  ? colors.auroraButtonGradient
                                                  : null,
                                              color: _selectedArc == preset
                                                  ? null
                                                  : colors.glassFill,
                                              border: Border.all(
                                                color: _selectedArc == preset
                                                    ? Colors.transparent
                                                    : colors.line,
                                              ),
                                            ),
                                            child: Text(
                                              preset,
                                              style: type.caption.copyWith(
                                                color: _selectedArc == preset
                                                    ? Colors.white
                                                    : colors.muted,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              SessionArc(
                                points: arcPoints,
                                color: moodAccent,
                                progress: playerState.progress * 0.25 + 0.08,
                                height: 38,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            _DailyDropCard(
              dropState: dropState,
              currentSong: currentSong,
              catalog: catalog,
              onShareCurrent: () => dropController.postDrop(currentSong),
              onPickSong: _showPickDailyDropSheet,
              onOpenRecap: _showWeeklyRecapDialog,
              onPlaySong: (song) {
                unawaited(playerController.playSong(song));
                unawaited(context.push('/now-playing'));
              },
            ),
            const SizedBox(height: 26),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'From your chats',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.title,
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/chats'),
                  child: const Text('See chats'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 162,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: social.fromChatBridges.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final bridge = social.fromChatBridges[index];
                  final sender = catalog.friendById(bridge.senderId);
                  final song = bridge.songId != null
                      ? catalog.songById(bridge.songId!)
                      : null;
                  final playlist = bridge.playlistId != null
                      ? catalog.playlistById(bridge.playlistId!)
                      : null;
                  final playTarget =
                      song ?? catalog.songById(playlist!.songIds.first);
                  final title = song?.title ?? playlist!.title;
                  final subtitle = song != null
                      ? catalog.artistById(song.artistId).name
                      : 'Playlist, ${playlist!.songIds.length} songs';

                  return SizedBox(
                    width: 256,
                    child: VoxGlass.readable(
                      borderRadius: 24,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () => unawaited(
                              context.push('/chats/thread/${bridge.chatId}'),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(1.5),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: sender.crew.gradient,
                                  ),
                                  child: PresenceOrb(
                                    name: sender.name,
                                    crewColor: sender.crew.color,
                                    labelColor: sender.crew.contrastLabel,
                                    glyph: sender.crew.glyph,
                                    size: 28,
                                    liveAmbientEnabled: false,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${sender.name.split(' ').first}, ${bridge.timeLabel}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: type.caption,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            bridge.note,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: type.body,
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              SonicFingerprintArt(
                                seedId: song != null
                                    ? song.albumId
                                    : playlist!.id,
                                size: 42,
                                radius: 12,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.bodyStrong,
                                    ),
                                    Text(
                                      subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.caption,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Play $title',
                                onPressed: () {
                                  unawaited(
                                    playerController.playSong(playTarget),
                                  );
                                  unawaited(context.push('/now-playing'));
                                },
                                icon: Icon(
                                  Icons.play_circle_filled,
                                  color: colors.link,
                                  size: 32,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 26),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Jump back in',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.title,
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/library'),
                  child: const Text('Library'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final playlist in libraryState.playlists.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PressSquish(
                  onTap: () => unawaited(
                    context.push('/library/playlist/${playlist.id}'),
                  ),
                  child: VoxGlass.readable(
                    borderRadius: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        SonicFingerprintArt(
                          seedId: playlist.id,
                          size: 48,
                          radius: 13,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(playlist.title, style: type.bodyStrong),
                              Text(
                                '${playlist.songIds.length} songs',
                                style: type.caption,
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: colors.muted),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 22),
            Text('Made for you', style: type.title),
            const SizedBox(height: 10),
            for (final mix in _dailyMixSeeds)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: VoxGlass.readable(
                  borderRadius: 22,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SonicFingerprintArt(
                            seedId: mix.id,
                            size: 54,
                            radius: 14,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(mix.title, style: type.bodyStrong),
                                Text(mix.blurb, style: type.caption),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Why this mix',
                            onPressed: () {
                              setState(
                                () => _expandedMixId = _expandedMixId == mix.id
                                    ? null
                                    : mix.id,
                              );
                            },
                            icon: Icon(Icons.info_outline, color: colors.muted),
                          ),
                          VoxAuroraButton(
                            label: 'Play',
                            height: 40,
                            horizontalPadding: 16,
                            onPressed: () {
                              unawaited(
                                playerController.playSong(
                                  catalog.songById(mix.songIds.first),
                                  contextIds: mix.songIds,
                                  contextName: mix.title,
                                ),
                              );
                              unawaited(context.push('/now-playing'));
                            },
                          ),
                        ],
                      ),
                      if (_expandedMixId == mix.id) ...[
                        const SizedBox(height: 8),
                        Text(mix.reason, style: type.caption),
                      ],
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Live now',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.title,
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/live'),
                  child: const Text('Sessions'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final room in social.liveNowRooms)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PressSquish(
                  onTap: () => context.go('/live'),
                  child: VoxGlass.readable(
                    borderRadius: 20,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: VoxPalette.cyan.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: VoxPalette.cyan.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: VoxPalette.cyan,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Live',
                                style: type.caption.copyWith(
                                  color: colors.cyan,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(room.title, style: type.bodyStrong),
                              Text(
                                '${room.modeLabel}, ${catalog.friendById(room.hostId).name}',
                                style: type.caption,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${room.listenerIds.length} listening',
                          style: type.caption,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DailyDropCard extends StatelessWidget {
  const new({
    required this.dropState,
    required this.currentSong,
    required this.catalog,
    required this.onShareCurrent,
    required this.onPickSong,
    required this.onOpenRecap,
    required this.onPlaySong,
  });

  final DailyDropState dropState;
  final Song currentSong;
  final CatalogRepository catalog;
  final VoidCallback onShareCurrent;
  final VoidCallback onPickSong;
  final VoidCallback onOpenRecap;
  final ValueChanged<Song> onPlaySong;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return VoxGlass.readable(
      borderRadius: 26,
      glowColor: VoxPalette.magenta,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: VoxPalette.amber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: VoxPalette.amber.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome, size: 13, color: colors.amber),
                    const SizedBox(width: 5),
                    Text(
                      'Daily Drop',
                      style: type.caption.copyWith(
                        color: colors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${dropState.streakDays} day streak',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.caption.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(onPressed: onOpenRecap, child: const Text('Recap')),
            ],
          ),
          const SizedBox(height: 10),
          if (!dropState.hasPostedToday) ...[
            Text(
              'Two-minute circle drop (${formatTrackSeconds(dropState.secondsRemaining)} left)',
              style: type.title,
            ),
            const SizedBox(height: 4),
            Text(
              'Post one track to reveal ${dropState.friendDrops.length} friend drops from today.',
              style: type.body.copyWith(color: colors.muted),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                VoxAuroraButton(
                  label: 'Share "${currentSong.title}"',
                  onPressed: onShareCurrent,
                ),
                VoxGlassButton(
                  label: 'Pick another song',
                  onPressed: onPickSong,
                ),
              ],
            ),
          ] else ...[
            Text(
              "Today's drop: ${dropState.postedSong!.title}",
              style: type.title,
            ),
            const SizedBox(height: 8),
            for (final entry in dropState.friendDrops) ...[
              Builder(
                builder: (context) {
                  final friend = catalog.friendById(entry.friendId);
                  final song = catalog.songById(entry.songId);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 54,
                    leading: Container(
                      padding: const EdgeInsets.all(1.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: friend.crew.gradient,
                      ),
                      child: PresenceOrb(
                        name: friend.name,
                        crewColor: friend.crew.color,
                        labelColor: friend.crew.contrastLabel,
                        glyph: friend.crew.glyph,
                        size: 36,
                        liveAmbientEnabled: false,
                      ),
                    ),
                    title: Text(
                      '${friend.name}, ${song.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.bodyStrong,
                    ),
                    subtitle: Text(
                      '${entry.note}, ${entry.droppedAtLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.caption,
                    ),
                    trailing: IconButton(
                      tooltip: 'Play ${song.title}',
                      onPressed: () => onPlaySong(song),
                      icon: Icon(
                        Icons.play_circle_filled,
                        color: colors.link,
                        size: 30,
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DailyMixSeed {
  const new({
    required this.id,
    required this.title,
    required this.blurb,
    required this.reason,
    required this.songIds,
  });

  final String id;
  final String title;
  final String blurb;
  final String reason;
  final List<String> songIds;
}

const List<_DailyMixSeed> _dailyMixSeeds = [
  _DailyMixSeed(
    id: 'm1',
    title: 'Daily Mix 1',
    blurb: 'Nova Lux, Neon Saints, Orbit Theory',
    reason:
        'Built from your late-night synth rotation and Mood Compass energy.',
    songIds: ['s1', 's25', 's27', 's2'],
  ),
  _DailyMixSeed(
    id: 'm2',
    title: 'Daily Mix 2',
    blurb: 'Kairo Blue, Rhea Monroe, Juno Reyes',
    reason: 'Tuned to warm low-end vocals and medium-tempo R&B cuts.',
    songIds: ['s4', 's29', 's15', 's5'],
  ),
];
