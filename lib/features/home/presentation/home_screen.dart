import 'dart:async';

import 'package:flutter/physics.dart';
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
import 'package:voxbuds/features/sessions/domain/session_models.dart';
import 'package:voxbuds/features/sessions/presentation/controllers/sessions_controller.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Home screen aligned to React `src/k3YYrFysJT8mgHVaPPGGRa.frame`:
/// Compact greeting top bar, Pull-to-Steer rubber-edge Mood Compass,
/// `PrismGlass` Now Layer hero deck with Session Arc, `From your chats`,
/// `Jump back in` 2-col tiles, `Daily Drop`, `Made for you`, and `Live now`.
class HomeScreen extends ConsumerStatefulWidget {
  /// Creates a [HomeScreen].
  const new({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  bool _compassOpen = false;
  double _pullOffset = 0;
  String _selectedArc = 'Party';
  String? _expandedMixId;
  late final Stream<Offset>? _tiltStream = createSafeTiltStream();
  late final AnimationController _pullSpringController;

  @override
  void initState() {
    super.initState();
    _pullSpringController = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        if (!mounted) return;
        setState(() {
          _pullOffset = _pullSpringController.value.clamp(0.0, 140.0);
        });
      });
  }

  @override
  void dispose() {
    _pullSpringController.dispose();
    super.dispose();
  }

  void _releasePullSpring() {
    if (_pullOffset <= 0.1) {
      if (_pullOffset != 0) {
        setState(() => _pullOffset = 0);
      }
      return;
    }
    const spring = SpringDescription(mass: 1, stiffness: 280, damping: 24);
    final simulation = SpringSimulation(spring, _pullOffset, 0, 0);
    _pullSpringController.animateWith(simulation);
  }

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
    final colors = context.voxColors;
    final type = context.voxType;
    final motion = ref.watch(motionLevelProvider);
    final catalog = ref.watch(catalogRepositoryProvider);
    final chatsState = ref.watch(chatsControllerProvider);
    final activeSessions =
        ref.watch(activeSessionsProvider).value ??
        const <LiveSessionSnapshot>[];
    final playerState = ref.watch(playerControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);
    final libraryState = ref.watch(libraryControllerProvider);
    final dropState = ref.watch(dailyDropControllerProvider);
    final dropController = ref.read(dailyDropControllerProvider.notifier);
    final profile = ref.watch(userProfileControllerProvider);
    final liveCatalogAsync = ref.watch(liveCatalogProvider);
    final liveSongs = liveCatalogAsync.value ?? catalog.songs;

    // Derive `From your chats` dynamically from real thread messages!
    final dynamicChatBridges = <ChatMusicBridgeItem>[];
    for (final thread in chatsState.threads) {
      final msgs =
          chatsState.messagesByChat[thread.id] ?? const <ChatMessage>[];
      for (final msg in msgs.reversed) {
        if ((msg.type == ChatMessageType.song && msg.songId != null) ||
            (msg.type == ChatMessageType.playlist && msg.playlistId != null)) {
          dynamicChatBridges.add(
            ChatMusicBridgeItem(
              chatId: thread.id,
              senderId: msg.senderId == 'me'
                  ? (thread.friendId ?? 'f1')
                  : msg.senderId,
              songId: msg.songId,
              playlistId: msg.playlistId,
              note: msg.text?.isNotEmpty ?? false ? msg.text! : thread.title,
              timeLabel: msg.timeLabel,
            ),
          );
          if (dynamicChatBridges.length >= 8) break;
        }
      }
      if (dynamicChatBridges.length >= 8) break;
    }

    final currentSong = playerState.currentSong;
    final currentArtist = catalog.artistById(currentSong?.artistId ?? '');
    final currentAlbum = catalog.albumById(currentSong?.albumId ?? '');
    final heroCoverUrl =
        ref.watch(currentTrackArtworkProvider).value ??
        currentSong?.effectiveThumbnailUrl ??
        '';
    final arcPoints =
        sessionArcPresets[_selectedArc] ?? sessionArcPresets.values.first;
    final moodAccent = moodRampColor(motion.mood);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (_compassOpen) return false;
            if (notification is ScrollUpdateNotification) {
              final dy = notification.dragDetails?.delta.dy;
              final delta = dy != null && dy > 0
                  ? dy
                  : ((notification.scrollDelta ?? 0) < 0
                        ? -(notification.scrollDelta ?? 0)
                        : 0.0);
              if (notification.metrics.pixels <= 0 && delta > 0) {
                if (_pullSpringController.isAnimating) {
                  _pullSpringController.stop();
                }
                setState(() {
                  _pullOffset = (_pullOffset + delta).clamp(0.0, 140.0);
                  if (_pullOffset > 68) {
                    _compassOpen = true;
                    _pullOffset = 0;
                  }
                });
              }
            } else if (notification is OverscrollNotification) {
              if (notification.overscroll < 0 &&
                  notification.metrics.pixels <= 0) {
                if (_pullSpringController.isAnimating) {
                  _pullSpringController.stop();
                }
                setState(() {
                  _pullOffset = (_pullOffset - notification.overscroll).clamp(
                    0.0,
                    140.0,
                  );
                  if (_pullOffset > 68) {
                    _compassOpen = true;
                    _pullOffset = 0;
                  }
                });
              }
            } else if (notification is ScrollEndNotification) {
              _releasePullSpring();
            }
            return false;
          },
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 132),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Compact React TopBar
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RichText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              style: type.body.copyWith(
                                fontSize: 14,
                                color: colors.muted,
                              ),
                              children: [
                                TextSpan(
                                  text: '${_greeting(DateTime.now())}, ',
                                ),
                                TextSpan(
                                  text: profile.displayName.split(' ').first,
                                  style: type.bodyStrong.copyWith(
                                    fontSize: 14,
                                    color: colors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            AppLocalizations.of(context).tagline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.caption.copyWith(
                              fontSize: 11,
                              height: 1.25,
                              color: colors.faint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Search',
                      constraints: const BoxConstraints(
                        minWidth: 42,
                        minHeight: 42,
                      ),
                      onPressed: () => context.push('/search'),
                      icon: Icon(Icons.search, color: colors.muted, size: 22),
                    ),
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        IconButton(
                          tooltip: 'Friend requests',
                          constraints: const BoxConstraints(
                            minWidth: 42,
                            minHeight: 42,
                          ),
                          onPressed: () => unawaited(
                            context.push('/contacts?panel=requests'),
                          ),
                          icon: Icon(
                            Icons.notifications_none,
                            color: colors.muted,
                            size: 22,
                          ),
                        ),
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: VoxPalette.magenta,
                              border: Border.all(color: colors.bg, width: 1.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 4),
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
                  ],
                ),
                const SizedBox(height: 10),

                // Pull-to-Steer Full Mood Compass reveal
                AnimatedSize(
                  duration: motion.isStill
                      ? Duration.zero
                      : VoxMotionDurations.standard,
                  curve: VoxMotionCurves.easeOut,
                  child: _compassOpen
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            children: [
                              MoodCompass(
                                value: motion.mood,
                                size: 204,
                                onChanged: (nextMood) => ref
                                    .read(motionLevelProvider.notifier)
                                    .setMood(nextMood),
                              ),
                              const SizedBox(height: 12),
                              Text(motion.mood.label, style: type.title),
                              const SizedBox(height: 2),
                              Text(
                                'Corners ${motion.mood.x > 0.6
                                    ? 'crisp'
                                    : motion.mood.x < 0.4
                                    ? 'soft'
                                    : 'balanced'} · Up Next re-sorts',
                                textAlign: TextAlign.center,
                                style: type.caption,
                              ),
                              const SizedBox(height: 10),
                              TextButton.icon(
                                onPressed: () =>
                                    setState(() => _compassOpen = false),
                                icon: const Icon(
                                  Icons.keyboard_arrow_up,
                                  size: 18,
                                ),
                                label: const Text('Done'),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),

                // Now Layer hero card (PrismGlass)
                Transform.translate(
                  offset: Offset(0, _pullOffset * 0.35),
                  child: PrismGlass(
                    borderRadius: 28,
                    glowColor: moodAccent,
                    tiltStream: _tiltStream,
                    child: Column(
                      children: [
                        InkWell(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                          onTap: () => unawaited(context.push('/now-playing')),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                SonicFingerprintArt(
                                  seedId: currentAlbum.id,
                                  paletteOverride: currentAlbum.crewColors
                                      .map((c) => c.color)
                                      .toList(),
                                  shapeIndex: currentAlbum.shapeIndex,
                                  imageUrl: heroCoverUrl,
                                  size: 80,
                                  radius: 16,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        playerState.playing
                                            ? 'Playing now'
                                            : 'Pick up where you left off',
                                        style: type.caption.copyWith(
                                          color: playerState.playing
                                              ? colors.cyan
                                              : colors.link,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        currentSong?.title ?? 'Pick any track',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: type.title.copyWith(
                                          fontSize: 20,
                                        ),
                                      ),
                                      Text(
                                        currentSong == null
                                            ? 'VibeTube · Audius · Jamendo · iTunes'
                                            : '${currentArtist.name} · ${playerState.contextName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: type.caption,
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              child: Stack(
                                                children: [
                                                  Container(
                                                    height: 4,
                                                    color: colors.line,
                                                  ),
                                                  FractionallySizedBox(
                                                    widthFactor: playerState
                                                        .progress
                                                        .clamp(0.04, 1.0),
                                                    child: Container(
                                                      height: 4,
                                                      decoration: const BoxDecoration(
                                                        gradient: LinearGradient(
                                                          colors: VoxPalette
                                                              .auroraCyanStops,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${formatTrackSeconds(playerState.position.inSeconds)} / ${formatTrackSeconds(currentSong?.durationSeconds ?? 0)}',
                                            style: type.caption.copyWith(
                                              fontSize: 11,
                                              color: colors.faint,
                                            ),
                                          ),
                                        ],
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
                                    width: 54,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: colors.ink,
                                    ),
                                    child: Icon(
                                      playerState.playing
                                          ? Icons.pause
                                          : Icons.play_arrow,
                                      color: colors.bg,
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
                                size: 68,
                                compact: true,
                                onChanged: (nextMood) => ref
                                    .read(motionLevelProvider.notifier)
                                    .setMood(nextMood),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Mood',
                                    style: type.caption.copyWith(
                                      fontSize: 11,
                                      color: colors.faint,
                                    ),
                                  ),
                                  Text(
                                    motion.mood.label,
                                    style: type.bodyStrong,
                                  ),
                                  const SizedBox(height: 2),
                                  GestureDetector(
                                    onTap: () => setState(
                                      () => _compassOpen = !_compassOpen,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.open_in_full,
                                          size: 12,
                                          color: colors.link,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _compassOpen ? 'Done' : 'Expand',
                                          style: type.caption.copyWith(
                                            fontSize: 12,
                                            color: colors.link,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          'Next 60m',
                                          style: type.caption.copyWith(
                                            fontSize: 11,
                                            color: colors.faint,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: Row(
                                              children: [
                                                for (final preset
                                                    in sessionArcPresets.keys)
                                                  PressSquish(
                                                    onTap: () => setState(
                                                      () =>
                                                          _selectedArc = preset,
                                                    ),
                                                    child: Container(
                                                      margin:
                                                          const EdgeInsets.only(
                                                            right: 4,
                                                          ),
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 8,
                                                            vertical: 4,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              999,
                                                            ),
                                                        color:
                                                            _selectedArc ==
                                                                preset
                                                            ? colors.ink
                                                            : Colors
                                                                  .transparent,
                                                      ),
                                                      child: Text(
                                                        preset,
                                                        style: type.caption
                                                            .copyWith(
                                                              fontSize: 11,
                                                              color:
                                                                  _selectedArc ==
                                                                      preset
                                                                  ? colors.bg
                                                                  : colors
                                                                        .muted,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    SessionArc(
                                      points: arcPoints,
                                      color: moodAccent,
                                      progress:
                                          playerState.progress * 0.14 + 0.06,
                                      height: 44,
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
                ),
                if (!_compassOpen)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Pull down for the full Mood Compass',
                      textAlign: TextAlign.center,
                      style: type.caption.copyWith(
                        fontSize: 11.5,
                        color: colors.faint,
                      ),
                    ),
                  ),
                const SizedBox(height: 24),

                // Trending on VibeTube (Live YouTube Music global & Indian catalog)
                VoxSectionHeader(
                  title: 'Trending · Global & India',
                  subtitle: liveCatalogAsync.isLoading
                      ? 'Loading live YouTube Music hits…'
                      : 'All India & global hits via VibeTube',
                  actionLabel: 'Search all',
                  onAction: () => context.push('/search'),
                ),
                if (liveCatalogAsync.isLoading) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      minHeight: 2,
                      color: colors.cyan,
                      backgroundColor: colors.line,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  height: 176,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: liveSongs.take(20).length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final song = liveSongs[index];
                      final artist = catalog.artistById(song.artistId);
                      final songAlbum = catalog.albumById(song.albumId);
                      return PressSquish(
                        onTap: () {
                          unawaited(
                            playerController.playSong(
                              song,
                              contextIds: liveSongs.map((s) => s.id).toList(),
                              contextName: 'Trending · Global & India',
                            ),
                          );
                        },
                        child: SizedBox(
                          width: 132,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SonicFingerprintArt(
                                seedId: song.albumId,
                                paletteOverride: songAlbum.crewColors
                                    .map((c) => c.color)
                                    .toList(),
                                shapeIndex: songAlbum.shapeIndex,
                                imageUrl: song.effectiveThumbnailUrl,
                                size: 124,
                                radius: 16,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.bodyStrong.copyWith(fontSize: 13),
                              ),
                              Text(
                                artist.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.caption.copyWith(fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),

                // From your chats
                VoxSectionHeader(
                  title: 'From your chats',
                  subtitle: 'Sent by Buds, not played yet',
                  onAction: () => context.go('/chats'),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 164,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: dynamicChatBridges.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final bridge = dynamicChatBridges[index];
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
                          : 'Playlist · ${playlist!.songIds.length} songs';

                      return VoxStagger(
                        index: index,
                        child: SizedBox(
                          width: 260,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: colors.line),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                InkWell(
                                  onTap: () => unawaited(
                                    context.push(
                                      '/chats/thread/${bridge.chatId}',
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      VoxAvatar(
                                        name: sender.name,
                                        color: sender.crew.color,
                                        size: 26,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${sender.name.split(' ').first} · ${bridge.timeLabel}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: type.caption.copyWith(
                                            color: colors.ink,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '“${bridge.note}”',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.caption.copyWith(
                                    fontSize: 13,
                                    color: colors.muted,
                                  ),
                                ),
                                const Spacer(),
                                Row(
                                  children: [
                                    SonicFingerprintArt(
                                      seedId: song != null
                                          ? song.albumId
                                          : playlist!.id,
                                      size: 44,
                                      radius: 12,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                    PressSquish(
                                      onTap: () {
                                        unawaited(
                                          playerController.playSong(playTarget),
                                        );
                                        unawaited(context.push('/now-playing'));
                                      },
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: colors.auroraButtonGradient,
                                        ),
                                        child: const Icon(
                                          Icons.play_arrow,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 26),

                // Jump back in (2-column compact React tiles)
                VoxSectionHeader(
                  title: 'Jump back in',
                  subtitle: 'Your last six',
                  onAction: () => context.go('/library'),
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: libraryState.playlists.take(6).length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 3.1,
                  ),
                  itemBuilder: (context, index) {
                    final playlist = libraryState.playlists[index];
                    return PressSquish(
                      onTap: () => unawaited(
                        context.push('/library/playlist/${playlist.id}'),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colors.line),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          children: [
                            SonicFingerprintArt(
                              seedId: playlist.id,
                              size: 56,
                              radius: 0,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Text(
                                  playlist.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.bodyStrong.copyWith(
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),

                // Daily Drop ritual card (compact below Jump back in)
                _DailyDropCard(
                  dropState: dropState,
                  currentSong: currentSong,
                  catalog: catalog,
                  onShareCurrent: currentSong == null
                      ? null
                      : () => dropController.postDrop(currentSong),
                  onPickSong: _showPickDailyDropSheet,
                  onOpenRecap: _showWeeklyRecapDialog,
                  onPlaySong: (song) {
                    unawaited(playerController.playSong(song));
                    unawaited(context.push('/now-playing'));
                  },
                ),
                const SizedBox(height: 24),

                // Made for you (generated dynamically from live API catalog)
                const VoxSectionHeader(
                  title: 'Made for you',
                  subtitle: 'Updated from live streams',
                  actionLabel: null,
                ),
                const SizedBox(height: 10),
                if (liveSongs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      'Search or play songs to generate personalized mixes.',
                      style: type.caption.copyWith(color: colors.muted),
                    ),
                  )
                else
                  for (final mix in _buildLiveMixes(liveSongs, catalog))
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: colors.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SonicFingerprintArt(
                                seedId: mix.id,
                                imageUrl: mix.songs.first.effectiveThumbnailUrl,
                                size: 54,
                                radius: 12,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(mix.title, style: type.bodyStrong),
                                    Text(
                                      mix.blurb,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.caption,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Why this mix',
                                onPressed: () => setState(
                                  () => _expandedMixId =
                                      _expandedMixId == mix.id ? null : mix.id,
                                ),
                                icon: Icon(
                                  Icons.info_outline,
                                  color: colors.muted,
                                ),
                              ),
                              VoxInkButton(
                                label: 'Play',
                                height: 38,
                                onPressed: () {
                                  unawaited(
                                    playerController.playSong(
                                      mix.songs.first,
                                      contextIds: mix.songs
                                          .map((s) => s.id)
                                          .toList(),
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
                const SizedBox(height: 20),

                // Live now
                VoxSectionHeader(
                  title: 'Live now',
                  subtitle: 'Listen with your circle',
                  actionLabel: 'Sessions',
                  onAction: () => context.go('/sessions'),
                ),
                const SizedBox(height: 8),
                for (final room in activeSessions)
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => context.push('/vox-room?id=${room.id}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: VoxPalette.cyan,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(room.title, style: type.bodyStrong),
                                Text(
                                  '${room.mode.label} · ${room.hostParticipant?.name ?? catalog.friendById(room.hostUid).name}',
                                  style: type.caption,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'Join',
                            style: type.bodyStrong.copyWith(color: colors.link),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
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
  final Song? currentSong;
  final CatalogRepository catalog;
  final VoidCallback? onShareCurrent;
  final VoidCallback onPickSong;
  final VoidCallback onOpenRecap;
  final ValueChanged<Song> onPlaySong;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, size: 15, color: colors.amber),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Daily Drop · ${dropState.streakDays} day streak',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.caption.copyWith(
                    color: colors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpenRecap,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('Recap'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (!dropState.hasPostedToday) ...[
            Text(
              'Two-minute circle drop (${formatTrackSeconds(dropState.secondsRemaining)} left)',
              style: type.sectionTitle,
            ),
            const SizedBox(height: 4),
            Text(
              'Post one track to reveal ${dropState.friendDrops.length} friend drops from today.',
              style: type.caption,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (currentSong != null && onShareCurrent != null)
                  VoxAuroraButton(
                    label: 'Share "${currentSong!.title}"',
                    height: 42,
                    onPressed: onShareCurrent,
                  ),
                VoxGlassButton(
                  label: currentSong == null
                      ? 'Pick a song'
                      : 'Pick another song',
                  height: 42,
                  onPressed: onPickSong,
                ),
              ],
            ),
          ] else ...[
            Text(
              "Today's drop: ${dropState.postedSong!.title}",
              style: type.sectionTitle,
            ),
            const SizedBox(height: 8),
            for (final entry in dropState.friendDrops)
              Builder(
                builder: (context) {
                  final friend = catalog.friendById(entry.friendId);
                  final song = catalog.songById(entry.songId);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 50,
                    leading: VoxAvatar(
                      name: friend.name,
                      color: friend.crew.color,
                      size: 36,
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
                        size: 28,
                      ),
                    ),
                  );
                },
              ),
          ],
        ],
      ),
    );
  }
}

class _LiveMix {
  const new({
    required this.id,
    required this.title,
    required this.blurb,
    required this.reason,
    required this.songs,
  });

  final String id;
  final String title;
  final String blurb;
  final String reason;
  final List<Song> songs;
}

List<_LiveMix> _buildLiveMixes(
  List<Song> feedSongs,
  CatalogRepository catalog,
) {
  final firstSlice = feedSongs.take(6).toList();
  final secondSlice = feedSongs.skip(6).take(6).toList();
  String blurbFor(List<Song> list) => list
      .take(3)
      .map((s) => catalog.artistById(s.artistId).name)
      .where((name) => name.isNotEmpty)
      .join(', ');

  return [
    if (firstSlice.isNotEmpty)
      _LiveMix(
        id: 'live_mix_1',
        title: 'Live Discovery Mix',
        blurb: blurbFor(firstSlice),
        reason: 'Assembled live from VibeTube, Audius, Jamendo & iTunes.',
        songs: firstSlice,
      ),
    if (secondSlice.isNotEmpty)
      _LiveMix(
        id: 'live_mix_2',
        title: 'Afterglow Radar',
        blurb: blurbFor(secondSlice),
        reason: 'Trending global & Indian tracks tuned to your Mood Compass.',
        songs: secondSlice,
      ),
  ];
}
