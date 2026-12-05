import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/scrub_wave.dart';
import 'package:voxbuds/features/player/presentation/widgets/song_menu_sheet.dart';

/// Full-screen player aligned to React `NowPlaying` (`bi3GkqYFirpdwssG5b9vnJ.frame`):
/// `VoxMeshBackground` album-colored wash, crisp full-bleed cover art with
/// overlapping `Vinyl` glass pill, Scrub-Trails ease-back while dragging,
/// `VoxHeartButton` burst, `LOSSLESS` cyan badge, crisp white Play/Pause orb,
/// and bottom `Listening with ...` live room card.
class NowPlayingScreen extends ConsumerStatefulWidget {
  /// Creates a [NowPlayingScreen].
  const new({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen> {
  Future<void> _showPinEchoSheet(Song song, Duration position) async {
    final colors = context.voxColors;
    final textController = TextEditingController();
    var kind = EchoKind.text;
    var chosenEmoji = '✨';
    final atSec = position.inSeconds;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final type = sheetContext.voxType;
            return VoxGlass.surface(
              borderRadius: 28,
              scrimOpacity: 0.90,
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    18,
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
                          decoration: InputDecoration(
                            hintText: 'Write a quick reaction (up to 80 chars)',
                            filled: true,
                            fillColor: colors.raised.withValues(alpha: 0.72),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(color: colors.line),
                            ),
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
                      VoxAuroraButton(
                        label: 'Pin Echo',
                        expand: true,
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
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showDevicesSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final state = ref.watch(playerControllerProvider);
        final controller = ref.read(playerControllerProvider.notifier);
        final colors = sheetContext.voxColors;
        final type = sheetContext.voxType;

        return VoxGlass.surface(
          borderRadius: 28,
          scrimOpacity: 0.90,
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Text('Play on device', style: type.title),
                ),
                for (final device in const [
                  ('This phone', 'Lossless ready', Icons.smartphone),
                  ('Studio Monitor', 'AirPlay / Wi-Fi', Icons.speaker),
                  ('Desk Laptop', 'VoxBuds Connect', Icons.laptop),
                ])
                  ListTile(
                    minTileHeight: 54,
                    leading: Icon(device.$3, color: colors.ink),
                    title: Text(device.$1, style: type.bodyStrong),
                    subtitle: Text(device.$2, style: type.caption),
                    trailing: state.activeDevice == device.$1
                        ? Icon(Icons.check, color: colors.cyan)
                        : null,
                    onTap: () {
                      controller.setDevice(device.$1);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showSpeedSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final state = ref.watch(playerControllerProvider);
        final controller = ref.read(playerControllerProvider.notifier);
        final type = sheetContext.voxType;

        return VoxGlass.surface(
          borderRadius: 28,
          scrimOpacity: 0.90,
          child: SafeArea(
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
          ),
        );
      },
    );
  }

  Future<void> _showSleepSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final state = ref.watch(playerControllerProvider);
        final controller = ref.read(playerControllerProvider.notifier);
        final colors = sheetContext.voxColors;
        final type = sheetContext.voxType;

        return VoxGlass.surface(
          borderRadius: 28,
          scrimOpacity: 0.90,
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Text('Sleep timer', style: type.title),
                ),
                for (final label in const [
                  '15 minutes',
                  '30 minutes',
                  'End of track',
                  'Off',
                ])
                  ListTile(
                    minTileHeight: 50,
                    title: Text(label, style: type.body),
                    trailing:
                        (label == 'Off' && state.sleepTimerLabel == null) ||
                            state.sleepTimerLabel == label
                        ? Icon(Icons.check, color: colors.cyan)
                        : null,
                    onTap: () {
                      controller.setSleepTimer(label == 'Off' ? null : label);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showQualitySheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final state = ref.watch(playerControllerProvider);
        final controller = ref.read(playerControllerProvider.notifier);
        final colors = sheetContext.voxColors;
        final type = sheetContext.voxType;

        return VoxGlass.surface(
          borderRadius: 28,
          scrimOpacity: 0.90,
          child: SafeArea(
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
                    title: Text(tier.label, style: type.bodyStrong),
                    subtitle: Text(tier.description, style: type.caption),
                    trailing: state.quality == tier
                        ? Icon(Icons.check, color: colors.cyan)
                        : null,
                    onTap: () {
                      controller.setQuality(tier);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final state = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);
    final motion = ref.watch(motionLevelProvider);

    final song = state.currentSong;
    if (song == null) {
      return Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            tooltip: 'Close player',
            onPressed: () => context.pop(),
            icon: Icon(Icons.keyboard_arrow_down, color: colors.ink, size: 28),
          ),
          title: Text('Now Playing', style: type.bodyStrong),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.music_note_rounded, size: 48, color: colors.muted),
                const SizedBox(height: 12),
                Text('No track selected', style: type.title),
                const SizedBox(height: 6),
                Text(
                  'Search or pick any track from Home to start listening.',
                  textAlign: TextAlign.center,
                  style: type.body.copyWith(color: colors.muted),
                ),
                const SizedBox(height: 16),
                VoxInkButton(
                  label: 'Browse music',
                  onPressed: () => context
                    ..pop()
                    ..go('/search'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final artist = catalog.artistById(song.artistId);
    final album = catalog.albumById(song.albumId);
    final seed = song.id.hashCode.abs() % 97 + 1;
    final listeningFriends = catalog.friends
        .where((f) => f.online)
        .take(3)
        .toList();
    final screenSize = MediaQuery.sizeOf(context);
    final artSize = math.min<double>(
      316,
      math.min(screenSize.width - 64, screenSize.height * 0.39),
    );
    final easeBack = state.scrubbing && !motion.isStill;
    final meshPalette = album.crewColors.map((c) => c.color).toList();
    final coverUrl =
        ref.watch(currentTrackArtworkProvider).value ??
        song.effectiveThumbnailUrl;

    return Scaffold(
      backgroundColor: colors.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (!isFlutterTestEnv && coverUrl.isNotEmpty)
            Positioned.fill(
              child: Opacity(
                opacity: colors.brightness == Brightness.dark ? 0.24 : 0.16,
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 32, sigmaY: 32),
                  child: Image.network(
                    coverUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          VoxMeshBackground(
            palette: meshPalette,
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Clean React TopBar
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'Close player',
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              onPressed: () => context.pop(),
                              icon: Icon(
                                Icons.keyboard_arrow_down,
                                color: colors.ink,
                                size: 28,
                              ),
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    'Playing from playlist',
                                    style: type.caption.copyWith(
                                      fontSize: 12,
                                      color: colors.muted,
                                    ),
                                  ),
                                  Text(
                                    state.contextName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: type.bodyStrong.copyWith(
                                      fontSize: 14,
                                      color: colors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'More options',
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              onPressed: () => showSongMenuSheet(context, song),
                              icon: Icon(Icons.more_horiz, color: colors.ink),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Full-bleed artwork with overlapping Vinyl pill + Scrub-Trails ease-back
                        Center(
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 220),
                            opacity: easeBack ? 0.60 : 1.0,
                            child: AnimatedScale(
                              duration: const Duration(milliseconds: 240),
                              curve: VoxMotionCurves.easeOut,
                              scale: easeBack
                                  ? 0.97
                                  : (state.artStyle == PlayerArtStyle.cover &&
                                            !state.playing
                                        ? 0.92
                                        : 1.0),
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.bottomCenter,
                                children: [
                                  if (state.artStyle == PlayerArtStyle.vinyl)
                                    _VinylDisc(
                                      album: album,
                                      imageUrl: coverUrl,
                                      playing: state.playing && !motion.isStill,
                                      ringColor: colors.line,
                                    )
                                  else
                                    SonicFingerprintArt(
                                      seedId: album.id,
                                      paletteOverride: meshPalette,
                                      shapeIndex: album.shapeIndex,
                                      imageUrl: coverUrl,
                                      size: artSize,
                                      radius: 28,
                                      showShadow: true,
                                    ),
                                  Positioned(
                                    bottom: -14,
                                    child: PressSquish(
                                      onTap: controller.toggleArtStyle,
                                      child: VoxGlass.pill(
                                        blurSigma: 14,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 7,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              state.artStyle ==
                                                      PlayerArtStyle.vinyl
                                                  ? Icons.crop_square
                                                  : Icons.album_outlined,
                                              size: 14,
                                              color: colors.ink,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              state.artStyle ==
                                                      PlayerArtStyle.vinyl
                                                  ? 'Cover'
                                                  : 'Vinyl',
                                              style: type.caption.copyWith(
                                                fontSize: 12,
                                                color: colors.ink,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),

                        // Title, Artist, Pin Echo / Like
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    song.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: type.title.copyWith(fontSize: 23),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${artist.name} · ${album.title}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: type.body.copyWith(
                                      color: colors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Pin Echo',
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              onPressed: () =>
                                  _showPinEchoSheet(song, state.position),
                              icon: Icon(
                                Icons.playlist_add,
                                color: colors.muted,
                                size: 24,
                              ),
                            ),
                            VoxHeartButton(
                              liked: state.isLiked(song.id),
                              size: 24,
                              onToggle: () => controller.toggleLike(song.id),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Badges: LOSSLESS cyan outlined, Crossfade 6s, Speed/Sleep
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            PressSquish(
                              onTap: _showQualitySheet,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color:
                                        state.quality ==
                                            AudioQualityTier.lossless
                                        ? colors.cyan.withValues(alpha: 0.55)
                                        : colors.line,
                                  ),
                                ),
                                child: Text(
                                  state.quality.label.toUpperCase(),
                                  style: type.caption.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        state.quality ==
                                            AudioQualityTier.lossless
                                        ? colors.cyan
                                        : colors.muted,
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: colors.line),
                              ),
                              child: Text(
                                'Crossfade 6s',
                                style: type.caption.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: colors.muted,
                                ),
                              ),
                            ),
                            if ((state.speed - 1.0).abs() > 0.01)
                              PressSquish(
                                onTap: _showSpeedSheet,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: VoxPalette.violet.withValues(
                                        alpha: 0.55,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    '${state.speed}×',
                                    style: type.caption.copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: colors.link,
                                    ),
                                  ),
                                ),
                              ),
                            if (state.sleepTimerLabel != null)
                              PressSquish(
                                onTap: _showSleepSheet,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: VoxPalette.violet.withValues(
                                        alpha: 0.55,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    state.sleepTimerLabel!,
                                    style: type.caption.copyWith(
                                      fontSize: 11,
                                      color: colors.link,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // ScrubWave + Echo pins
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
                              onSeek: (p) =>
                                  unawaited(controller.seekProgress(p)),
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
                                    radius: 12,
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
                              style: type.numeric.copyWith(
                                fontSize: 12.5,
                                color: state.scrubbing
                                    ? colors.ink
                                    : colors.muted,
                              ),
                            ),
                            Text(
                              '-${formatTrackSeconds(song.durationSeconds - state.position.inSeconds)}',
                              style: type.numeric.copyWith(
                                fontSize: 12.5,
                                color: colors.muted,
                              ),
                            ),
                          ],
                        ),
                        if (state.activeEchoPreview != null) ...[
                          const SizedBox(height: 10),
                          VoxGlass(
                            borderRadius: 18,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                VoxAvatar(
                                  name: state.activeEchoPreview!.authorName,
                                  color: state.activeEchoPreview!.crew.color,
                                  size: 28,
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
                                  icon: Icon(
                                    Icons.close,
                                    size: 18,
                                    color: colors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),

                        // Transport row with crisp white Play/Pause circle
                        AnimatedOpacity(
                          duration: const Duration(milliseconds: 220),
                          opacity: easeBack ? 0.60 : 1.0,
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 240),
                            curve: VoxMotionCurves.easeOut,
                            scale: easeBack ? 0.97 : 1.0,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton(
                                  tooltip: 'Shuffle ${state.shuffle.name}',
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  onPressed: controller.cycleShuffle,
                                  icon: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Icon(
                                        Icons.shuffle,
                                        color: state.shuffle == ShuffleMode.off
                                            ? colors.muted
                                            : colors.link,
                                      ),
                                      if (state.shuffle == ShuffleMode.smart)
                                        Positioned(
                                          right: -6,
                                          top: -4,
                                          child: Text(
                                            'AI',
                                            style: TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              color: colors.link,
                                            ),
                                          ),
                                        ),
                                    ],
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
                                    Icons.skip_previous_rounded,
                                    size: 34,
                                    color: colors.ink,
                                  ),
                                ),
                                PressSquish(
                                  onTap: () =>
                                      unawaited(controller.togglePlay()),
                                  enableHaptic: true,
                                  child: Container(
                                    width: 72,
                                    height: 72,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: colors.ink,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.35,
                                          ),
                                          blurRadius: 20,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      state.playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 34,
                                      color: colors.bg,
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
                                    Icons.skip_next_rounded,
                                    size: 34,
                                    color: colors.ink,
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
                                    state.repeat == VoxRepeatMode.one
                                        ? Icons.repeat_one
                                        : Icons.repeat,
                                    color: state.repeat == VoxRepeatMode.off
                                        ? colors.muted
                                        : colors.link,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Secondary controls row
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: colors.cyan,
                                    minimumSize: const Size(44, 44),
                                    padding: const EdgeInsets.only(right: 6),
                                  ),
                                  onPressed: _showDevicesSheet,
                                  icon: Icon(
                                    Icons.speaker_group_outlined,
                                    color: colors.cyan,
                                    size: 20,
                                  ),
                                  label: Text(
                                    state.activeDevice,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Playback speed',
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 38,
                                minHeight: 44,
                              ),
                              onPressed: _showSpeedSheet,
                              icon: Icon(
                                Icons.speed,
                                color: colors.muted,
                                size: 20,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Sleep timer',
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 38,
                                minHeight: 44,
                              ),
                              onPressed: _showSleepSheet,
                              icon: Icon(
                                Icons.nightlight_outlined,
                                color: state.sleepTimerLabel != null
                                    ? colors.link
                                    : colors.muted,
                                size: 20,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Share',
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 38,
                                minHeight: 44,
                              ),
                              onPressed: () => controller.notify(
                                'Link copied. Buds can play from the same second.',
                              ),
                              icon: Icon(
                                Icons.share_outlined,
                                color: colors.muted,
                                size: 20,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Lyrics',
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 38,
                                minHeight: 44,
                              ),
                              onPressed: () => context.push('/lyrics'),
                              icon: Icon(
                                Icons.mic_none,
                                color: colors.muted,
                                size: 21,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Queue',
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 38,
                                minHeight: 44,
                              ),
                              onPressed: () => context.push('/queue'),
                              icon: Icon(
                                Icons.queue_music,
                                color: colors.muted,
                                size: 21,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Bottom Listening with Buds card
                        PressSquish(
                          onTap: () => context.push('/vox-room'),
                          child: VoxGlass(
                            borderRadius: 22,
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 72,
                                  height: 28,
                                  child: Stack(
                                    children: [
                                      for (
                                        var i = 0;
                                        i < listeningFriends.length;
                                        i++
                                      )
                                        Positioned(
                                          left: i * 18.0,
                                          child: VoxAvatar(
                                            name: listeningFriends[i].name,
                                            color:
                                                listeningFriends[i].crew.color,
                                            size: 28,
                                            ring: true,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Listening with ${listeningFriends.map((f) => f.name.split(' ').first).join(', ')}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: type.bodyStrong.copyWith(
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        'In sync · ${state.contextName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: type.caption.copyWith(
                                          fontSize: 12,
                                          color: colors.cyan,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  'Open',
                                  style: type.bodyStrong.copyWith(
                                    fontSize: 13,
                                    color: colors.link,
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
          ),
        ],
      ),
    );
  }
}

class _VinylDisc extends StatefulWidget {
  const new({
    required this.album,
    required this.playing,
    required this.ringColor,
    this.imageUrl,
  });

  final Album album;
  final bool playing;
  final Color ringColor;
  final String? imageUrl;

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
    if (widget.playing && !isFlutterTestEnv) {
      _spin.repeat();
    }
  }

  @override
  void didUpdateWidget(_VinylDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    final inTest = isFlutterTestEnv;
    if (widget.playing && !inTest && !_spin.isAnimating) {
      _spin.repeat();
    } else if ((!widget.playing || inTest) && _spin.isAnimating) {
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
          width: 280,
          height: 280,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: VoxPalette.violet.withValues(alpha: 0.36),
                blurRadius: 28,
                spreadRadius: -2,
              ),
            ],
          ),
          child: CustomPaint(
            painter: _VinylGroovesPainter(ringColor: widget.ringColor),
            child: Center(
              child: SonicFingerprintArt(
                seedId: widget.album.id,
                paletteOverride: widget.album.crewColors
                    .map((c) => c.color)
                    .toList(),
                shapeIndex: widget.album.shapeIndex,
                imageUrl: widget.imageUrl,
                size: 112,
                radius: 99,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VinylGroovesPainter extends CustomPainter {
  const new({required this.ringColor});

  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final rect = Offset.zero & size;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF0A0A10), Color(0xFF171625), Color(0xFF0A0A10)],
          stops: [0.35, 0.72, 1.0],
        ).createShader(rect),
    );

    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = Colors.white.withValues(alpha: 0.08);
    for (var r = radius * 0.48; r < radius - 4; r += 6.5) {
      canvas.drawCircle(center, r, groovePaint);
    }

    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = ringColor,
    );
  }

  @override
  bool shouldRepaint(_VinylGroovesPainter oldDelegate) =>
      oldDelegate.ringColor != ringColor;
}
