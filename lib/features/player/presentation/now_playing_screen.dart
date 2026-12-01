import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/scrub_wave.dart';
import 'package:voxbuds/features/player/presentation/widgets/song_menu_sheet.dart';

/// Full-screen Listening Room player with isolate-extracted flat cover backdrop,
/// Cover/Vinyl toggle, Echo markers on `ScrubWave`, and playback sheets.
class NowPlayingScreen extends ConsumerStatefulWidget {
  /// Creates a [NowPlayingScreen].
  const new({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen> {
  Color? _resolvedBackdrop;
  String? _resolvedKey;

  void _ensureBackdrop({
    required Album album,
    required bool isDark,
  }) {
    final nextKey = '${album.id}_${isDark ? 'dark' : 'light'}';
    if (_resolvedKey == nextKey) return;
    _resolvedKey = nextKey;

    final cache = ref.read(dominantColorCacheProvider);
    _resolvedBackdrop = cache.peek(
      cacheKey: album.id,
      crewColors: album.crewColors,
      isDark: isDark,
    );
    unawaited(
      cache
          .resolveForCover(
            cacheKey: album.id,
            crewColors: album.crewColors,
            isDark: isDark,
            shapeIndex: album.shapeIndex,
          )
          .then((color) {
            if (!mounted || _resolvedKey != nextKey) return;
            if (_resolvedBackdrop != color) {
              setState(() => _resolvedBackdrop = color);
            }
          }),
    );
  }

  Future<void> _showPinEchoSheet(Song song, Duration position) async {
    final colors = context.voxColors;
    final textController = TextEditingController();
    var kind = EchoKind.text;
    var chosenEmoji = '✨';
    final atSec = position.inSeconds;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.raised,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final type = sheetContext.voxType;
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Pin Echo at ${formatTrackSeconds(atSec)}',
                      style: type.title,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Visible only inside your active circle.',
                      style: type.caption,
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Note'),
                          selected: kind == EchoKind.text,
                          onSelected: (_) =>
                              setSheetState(() => kind = EchoKind.text),
                        ),
                        ChoiceChip(
                          label: const Text('Emoji'),
                          selected: kind == EchoKind.emoji,
                          onSelected: (_) =>
                              setSheetState(() => kind = EchoKind.emoji),
                        ),
                        ChoiceChip(
                          label: const Text('Voice clip'),
                          selected: kind == EchoKind.voice,
                          onSelected: (_) =>
                              setSheetState(() => kind = EchoKind.voice),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (kind == EchoKind.text)
                      TextField(
                        controller: textController,
                        maxLength: EchoMarker.maxTextLength,
                        decoration: const InputDecoration(
                          hintText: 'Write a quick reaction (up to 80 chars)',
                          border: OutlineInputBorder(),
                        ),
                      )
                    else if (kind == EchoKind.emoji)
                      Wrap(
                        spacing: 10,
                        children: [
                          for (final emoji in const [
                            '✨',
                            '🔥',
                            '😭',
                            '💜',
                            '🥁',
                            '🪩',
                          ])
                            ChoiceChip(
                              label: Text(emoji),
                              selected: chosenEmoji == emoji,
                              onSelected: (_) =>
                                  setSheetState(() => chosenEmoji = emoji),
                            ),
                        ],
                      )
                    else
                      Text(
                        'Records up to ${EchoMarker.maxVoiceSeconds}s in crew color. Attaching a 6s sample clip for this circle.',
                        style: type.body,
                      ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        final controller = ref.read(
                          playerControllerProvider.notifier,
                        );
                        if (kind == EchoKind.text) {
                          final trimmed = textController.text.trim();
                          if (trimmed.isEmpty) return;
                          controller.addEcho(
                            songId: song.id,
                            atSeconds: atSec,
                            kind: EchoKind.text,
                            text: trimmed,
                          );
                        } else if (kind == EchoKind.emoji) {
                          controller.addEcho(
                            songId: song.id,
                            atSeconds: atSec,
                            kind: EchoKind.emoji,
                            emoji: chosenEmoji,
                          );
                        } else {
                          controller.addEcho(
                            songId: song.id,
                            atSeconds: atSec,
                            kind: EchoKind.voice,
                            voiceDurationSeconds: 6,
                          );
                        }
                        Navigator.of(sheetContext).pop();
                      },
                      child: const Text('Pin Echo'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    textController.dispose();
  }

  Future<void> _showDevicesSheet() async {
    final colors = context.voxColors;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.raised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final state = ref.watch(playerControllerProvider);
        final controller = ref.read(playerControllerProvider.notifier);
        final type = sheetContext.voxType;

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Text('Play on', style: type.title),
              ),
              for (final device in const [
                ('This phone', 'Connected', Icons.smartphone),
                ('Living room speaker', 'Wi-Fi', Icons.speaker),
                ('Desk monitor', 'Wired USB', Icons.laptop),
                ('Studio buds', 'Bluetooth, 82%', Icons.headphones),
              ])
                ListTile(
                  minTileHeight: 52,
                  leading: Icon(
                    device.$3,
                    color: state.activeDevice == device.$1
                        ? colors.brand
                        : colors.muted,
                  ),
                  title: Text(device.$1, style: type.body),
                  subtitle: Text(device.$2, style: type.caption),
                  trailing: state.activeDevice == device.$1
                      ? Icon(Icons.check, color: colors.brand)
                      : null,
                  onTap: () {
                    controller.setDevice(device.$1);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showSpeedSheet() async {
    final colors = context.voxColors;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.raised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final state = ref.watch(playerControllerProvider);
        final controller = ref.read(playerControllerProvider.notifier);
        final type = sheetContext.voxType;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Playback speed', style: type.title),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final speed in const [
                      0.5,
                      0.75,
                      1.0,
                      1.25,
                      1.5,
                      1.75,
                      2.0,
                    ])
                      ChoiceChip(
                        label: Text('${speed}x'),
                        selected: (state.speed - speed).abs() < 0.01,
                        onSelected: (_) {
                          unawaited(controller.setSpeed(speed));
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showQualitySheet() async {
    final colors = context.voxColors;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.raised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final state = ref.watch(playerControllerProvider);
        final controller = ref.read(playerControllerProvider.notifier);
        final type = sheetContext.voxType;

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Text('Audio quality', style: type.title),
              ),
              for (final tier in AudioQualityTier.values)
                ListTile(
                  minTileHeight: 52,
                  title: Text(tier.label, style: type.body),
                  subtitle: Text(tier.description, style: type.caption),
                  trailing: state.quality == tier
                      ? Icon(Icons.check, color: colors.brand)
                      : null,
                  onTap: () {
                    controller.setQuality(tier);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final catalog = ref.watch(catalogRepositoryProvider);
    final state = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);
    final motion = ref.watch(motionLevelProvider);

    final song = state.currentSong;
    final artist = catalog.artistById(song.artistId);
    final album = catalog.albumById(song.albumId);
    _ensureBackdrop(album: album, isDark: isDark);

    final backdrop = _resolvedBackdrop ?? colors.bg;
    final onBackdrop = VoxContrast.bestLabelOn(backdrop, ink: colors.ink);
    final mutedOnBackdrop = Color.lerp(onBackdrop, backdrop, 0.28) ?? onBackdrop;
    final seed = int.tryParse(song.id.replaceFirst('s', '')) ?? 1;
    final listeningFriends =
        catalog.friends.where((f) => f.online).take(3).toList();

    return Scaffold(
      backgroundColor: backdrop,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Close player',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => context.pop(),
                        icon: Icon(Icons.keyboard_arrow_down, color: onBackdrop),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'Playing from playlist',
                              style: type.caption.copyWith(
                                color: mutedOnBackdrop,
                              ),
                            ),
                            Text(
                              state.contextName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.body.copyWith(
                                color: onBackdrop,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'More options',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => showSongMenuSheet(context, song),
                        icon: Icon(Icons.more_horiz, color: onBackdrop),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Column(
                      children: [
                        if (state.artStyle == PlayerArtStyle.vinyl)
                          _VinylDisc(
                            album: album,
                            playing: state.playing && !motion.isStill,
                            ringColor: colors.line,
                          )
                        else
                          RepaintBoundary(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SonicFingerprintArt(
                                seedId: album.id,
                                size: math.min(
                                  310,
                                  MediaQuery.sizeOf(context).width - 64,
                                ),
                                palette: [
                                  for (final crew in album.crewColors)
                                    crew.color,
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: onBackdrop,
                            side: BorderSide(color: colors.line),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: controller.toggleArtStyle,
                          icon: Icon(
                            state.artStyle == PlayerArtStyle.vinyl
                                ? Icons.crop_square
                                : Icons.album_outlined,
                            size: 16,
                          ),
                          label: Text(
                            state.artStyle == PlayerArtStyle.vinyl
                                ? 'Cover'
                                : 'Vinyl',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: type.display.copyWith(color: onBackdrop),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${artist.name}, ${album.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.body.copyWith(color: mutedOnBackdrop),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Pin Echo',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () =>
                            _showPinEchoSheet(song, state.position),
                        icon: Icon(
                          Icons.add_comment_outlined,
                          color: onBackdrop,
                        ),
                      ),
                      IconButton(
                        tooltip: state.isLiked(song.id) ? 'Unlike' : 'Like',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => controller.toggleLike(song.id),
                        icon: Icon(
                          state.isLiked(song.id)
                              ? Icons.favorite
                              : Icons.favorite_border,
                          color: state.isLiked(song.id)
                              ? CrewIdentity.rose.color
                              : onBackdrop,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        side: BorderSide(color: colors.line),
                        backgroundColor: colors.surface,
                        label: Text(state.quality.label),
                        onPressed: _showQualitySheet,
                      ),
                      Chip(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        side: BorderSide(color: colors.line),
                        backgroundColor: colors.surface,
                        label: const Text('Crossfade 6s'),
                      ),
                      if ((state.speed - 1.0).abs() > 0.01)
                        ActionChip(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          side: BorderSide(color: colors.line),
                          backgroundColor: colors.surface,
                          label: Text('${state.speed}x'),
                          onPressed: _showSpeedSheet,
                        ),
                      if (state.sleepTimerLabel != null)
                        Chip(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          side: BorderSide(color: colors.line),
                          backgroundColor: colors.surface,
                          label: Text(state.sleepTimerLabel!),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ScrubWave(
                        progress: state.progress,
                        durationSeconds: song.durationSeconds,
                        playing: state.playing,
                        seed: seed,
                        echoes: state.visibleEchoes,
                        activeBarColor: colors.brand,
                        inactiveBarColor: colors.line,
                        onSeek: (p) => unawaited(controller.seekProgress(p)),
                        onScrubChanged: controller.setScrubbing,
                        onTapEcho: (echo) {
                          controller.notify(
                            '${echo.authorName} at ${formatTrackSeconds(echo.atSeconds)}: ${echo.summary}',
                          );
                        },
                      ),
                      if (state.activeEchoPreview != null)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: RingBurst(
                              trigger: state.echoBurstCount,
                              color: state.activeEchoPreview!.crew.color,
                              radius: 8,
                            ),
                          ),
                        ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        formatTrackSeconds(state.position.inSeconds),
                        style: type.caption.copyWith(color: onBackdrop),
                      ),
                      Text(
                        '-${formatTrackSeconds(song.durationSeconds - state.position.inSeconds)}',
                        style: type.caption.copyWith(color: mutedOnBackdrop),
                      ),
                    ],
                  ),
                  if (state.activeEchoPreview != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.raised,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: state.activeEchoPreview!.crew.color,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: state.activeEchoPreview!.crew.color,
                            child: Text(
                              state.activeEchoPreview!.crew.letterCode,
                              style: type.caption.copyWith(
                                color:
                                    state.activeEchoPreview!.crew.contrastLabel,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${state.activeEchoPreview!.authorName}: ${state.activeEchoPreview!.summary}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: type.body,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Dismiss Echo preview',
                            onPressed: controller.dismissEchoPreview,
                            icon: Icon(Icons.close, size: 18, color: colors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: 'Shuffle ${state.shuffle.name}',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: controller.cycleShuffle,
                        icon: Icon(
                          state.shuffle == ShuffleMode.smart
                              ? Icons.auto_awesome
                              : Icons.shuffle,
                          color: state.shuffle == ShuffleMode.off
                              ? mutedOnBackdrop
                              : colors.brand,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Previous',
                        constraints: const BoxConstraints(
                          minWidth: 52,
                          minHeight: 52,
                        ),
                        onPressed: () => unawaited(controller.prev()),
                        icon: Icon(
                          Icons.skip_previous,
                          size: 32,
                          color: onBackdrop,
                        ),
                      ),
                      SizedBox(
                        width: 68,
                        height: 68,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            shape: const CircleBorder(),
                            backgroundColor: colors.brand,
                            foregroundColor: colors.onBrand,
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: () => unawaited(controller.togglePlay()),
                          child: Icon(
                            state.playing ? Icons.pause : Icons.play_arrow,
                            size: 34,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next',
                        constraints: const BoxConstraints(
                          minWidth: 52,
                          minHeight: 52,
                        ),
                        onPressed: () => unawaited(controller.next()),
                        icon: Icon(
                          Icons.skip_next,
                          size: 32,
                          color: onBackdrop,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Repeat ${state.repeat.name}',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: controller.cycleRepeat,
                        icon: Icon(
                          state.repeat == RepeatMode.one
                              ? Icons.repeat_one
                              : Icons.repeat,
                          color: state.repeat == RepeatMode.off
                              ? mutedOnBackdrop
                              : colors.brand,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: onBackdrop,
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: _showDevicesSheet,
                        icon: const Icon(Icons.speaker_group_outlined),
                        label: Text(state.activeDevice),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Playback speed',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: _showSpeedSheet,
                        icon: Icon(Icons.speed, color: onBackdrop),
                      ),
                      IconButton(
                        tooltip: 'Lyrics',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => context.push('/lyrics'),
                        icon: Icon(Icons.lyrics_outlined, color: onBackdrop),
                      ),
                      IconButton(
                        tooltip: 'Queue',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => context.push('/queue'),
                        icon: Icon(Icons.queue_music, color: onBackdrop),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () => context.go('/live'),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.raised,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.line),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 72,
                            height: 32,
                            child: Stack(
                              children: [
                                for (var i = 0; i < listeningFriends.length; i++)
                                  Positioned(
                                    left: i * 18,
                                    child: PresenceOrb(
                                      name: listeningFriends[i].name,
                                      crewColor: listeningFriends[i].crew.color,
                                      labelColor:
                                          listeningFriends[i].crew.contrastLabel,
                                      glyph: listeningFriends[i].crew.glyph,
                                      size: 32,
                                      liveAmbientEnabled: false,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Listening with ${listeningFriends.map((f) => f.name.split(' ').first).join(', ')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.body.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'In sync, Late Night Drive',
                                  style: type.caption,
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: colors.sodium,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Join room',
                              style: type.caption.copyWith(
                                color: colors.onSodium,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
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
      ),
    );
  }
}

class _VinylDisc extends StatefulWidget {
  const new({
    required this.album,
    required this.playing,
    required this.ringColor,
  });

  final Album album;
  final bool playing;
  final Color ringColor;

  @override
  State<_VinylDisc> createState() => _VinylDiscState();
}

class _VinylDiscState extends State<_VinylDisc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
    if (widget.playing) {
      unawaited(_spin.repeat());
    }
  }

  @override
  void didUpdateWidget(_VinylDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_spin.isAnimating) {
      unawaited(_spin.repeat());
    } else if (!widget.playing && _spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: RotationTransition(
        turns: _spin,
        child: Container(
          width: 260,
          height: 260,
          decoration: BoxDecoration(
            color: const Color(0xFF15202E),
            shape: BoxShape.circle,
            border: Border.all(color: widget.ringColor, width: 2),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 112,
            height: 112,
            decoration: const BoxDecoration(shape: BoxShape.circle),
            clipBehavior: Clip.antiAlias,
            child: SonicFingerprintArt(
              seedId: widget.album.id,
              size: 112,
              palette: [
                for (final crew in widget.album.crewColors) crew.color,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
