import 'dart:async';
import 'dart:math' as math;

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

/// Full-screen Midnight Violet Glass player with isolate-extracted album tint
/// blended 60% into Violet behind [AuroraBackdrop], `PrismGlass` hero artwork,
/// `CustomPainter` repeating-groove Vinyl toggle, Echo pins on [ScrubWave], and
/// frosted glass control sheets.
class NowPlayingScreen extends ConsumerStatefulWidget {
  /// Creates a [NowPlayingScreen].
  const new({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen> {
  Color? _resolvedBackdrop;
  String? _resolvedKey;
  late final Stream<Offset>? _tiltStream = createSafeTiltStream();

  void _ensureBackdrop({required Album album, required bool isDark}) {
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
    textController.dispose();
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
                          ? colors.cyan
                          : colors.muted,
                    ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final catalog = ref.watch(catalogRepositoryProvider);
    final state = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);
    final motion = ref.watch(motionLevelProvider);

    final song = state.currentSong;
    final artist = catalog.artistById(song.artistId);
    final album = catalog.albumById(song.albumId);
    _ensureBackdrop(album: album, isDark: isDark);

    final artTint = _resolvedBackdrop ?? VoxPalette.violet;
    final seed = int.tryParse(song.id.replaceFirst('s', '')) ?? 1;
    final listeningFriends = catalog.friends
        .where((f) => f.online)
        .take(3)
        .toList();
    final artSize = math.min<double>(
      290,
      MediaQuery.sizeOf(context).width - 80,
    );

    return Scaffold(
      backgroundColor: colors.bg,
      body: AuroraBackdrop(
        tintColor: artTint,
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        VoxGlass.pill(
                          darkOverlay: false,
                          child: IconButton(
                            tooltip: 'Close player',
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            onPressed: () => context.pop(),
                            icon: Icon(
                              Icons.keyboard_arrow_down,
                              color: colors.ink,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                'Playing from playlist',
                                style: type.caption.copyWith(
                                  color: colors.muted,
                                ),
                              ),
                              Text(
                                state.contextName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.bodyStrong.copyWith(
                                  color: colors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        VoxGlass.pill(
                          darkOverlay: false,
                          child: IconButton(
                            tooltip: 'More options',
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            onPressed: () => showSongMenuSheet(context, song),
                            icon: Icon(Icons.more_horiz, color: colors.ink),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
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
                            PrismGlass(
                              borderRadius: 28,
                              blurSigma: 20,
                              scrimOpacity: 0.56,
                              glowColor: artTint,
                              tiltStream: _tiltStream,
                              padding: const EdgeInsets.all(10),
                              child: RepaintBoundary(
                                child: SonicFingerprintArt(
                                  seedId: album.id,
                                  size: artSize,
                                  radius: 22,
                                ),
                              ),
                            ),
                          const SizedBox(height: 14),
                          PressSquish(
                            onTap: controller.toggleArtStyle,
                            child: VoxGlass.pill(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    state.artStyle == PlayerArtStyle.vinyl
                                        ? Icons.crop_square
                                        : Icons.album_outlined,
                                    size: 16,
                                    color: colors.link,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    state.artStyle == PlayerArtStyle.vinyl
                                        ? 'Cover'
                                        : 'Vinyl',
                                    style: type.caption.copyWith(
                                      color: colors.ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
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
                                style: type.display,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${artist.name}, ${album.title}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.body.copyWith(color: colors.muted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        VoxGlass.pill(
                          darkOverlay: false,
                          child: IconButton(
                            tooltip: 'Pin Echo',
                            constraints: const BoxConstraints(
                              minWidth: 46,
                              minHeight: 46,
                            ),
                            onPressed: () =>
                                _showPinEchoSheet(song, state.position),
                            icon: Icon(
                              Icons.add_comment_outlined,
                              color: colors.ink,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        VoxGlass.pill(
                          darkOverlay: false,
                          child: IconButton(
                            tooltip: state.isLiked(song.id) ? 'Unlike' : 'Like',
                            constraints: const BoxConstraints(
                              minWidth: 46,
                              minHeight: 46,
                            ),
                            onPressed: () => controller.toggleLike(song.id),
                            icon: Icon(
                              state.isLiked(song.id)
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: state.isLiked(song.id)
                                  ? VoxPalette.magenta
                                  : colors.ink,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PressSquish(
                          onTap: _showQualitySheet,
                          child: VoxGlass.pill(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: Text(
                              state.quality.label,
                              style: type.caption.copyWith(color: colors.ink),
                            ),
                          ),
                        ),
                        VoxGlass.pill(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Text(
                            'Crossfade 6s',
                            style: type.caption.copyWith(color: colors.muted),
                          ),
                        ),
                        if ((state.speed - 1.0).abs() > 0.01)
                          PressSquish(
                            onTap: _showSpeedSheet,
                            child: VoxGlass.pill(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: Text(
                                '${state.speed}x',
                                style: type.caption.copyWith(
                                  color: colors.cyan,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        if (state.sleepTimerLabel != null)
                          VoxGlass.pill(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: Text(
                              state.sleepTimerLabel!,
                              style: type.caption.copyWith(color: colors.link),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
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
                            fontSize: 13,
                            color: colors.ink,
                          ),
                        ),
                        Text(
                          '-${formatTrackSeconds(song.durationSeconds - state.position.inSeconds)}',
                          style: type.numeric.copyWith(
                            fontSize: 13,
                            color: colors.muted,
                          ),
                        ),
                      ],
                    ),
                    if (state.activeEchoPreview != null) ...[
                      const SizedBox(height: 10),
                      VoxGlass.readable(
                        borderRadius: 18,
                        glowColor: state.activeEchoPreview!.crew.color,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                gradient:
                                    state.activeEchoPreview!.crew.gradient,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                state.activeEchoPreview!.crew.letterCode,
                                style: type.caption.copyWith(
                                  color: state
                                      .activeEchoPreview!
                                      .crew
                                      .contrastLabel,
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
                    const SizedBox(height: 18),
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
                                ? colors.muted
                                : colors.cyan,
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
                          onTap: () => unawaited(controller.togglePlay()),
                          enableHaptic: true,
                          child: Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: colors.auroraButtonGradient,
                              boxShadow: [
                                BoxShadow(
                                  color: VoxPalette.violet.withValues(
                                    alpha: 0.45,
                                  ),
                                  blurRadius: 24,
                                  spreadRadius: -2,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.center,
                                          colors: [
                                            Colors.white.withValues(
                                              alpha: 0.24,
                                            ),
                                            Colors.white.withValues(alpha: 0),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Icon(
                                  state.playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 36,
                                  color: Colors.white,
                                ),
                              ],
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
                                : colors.cyan,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: colors.ink,
                            minimumSize: const Size(48, 48),
                          ),
                          onPressed: _showDevicesSheet,
                          icon: Icon(
                            Icons.speaker_group_outlined,
                            color: colors.cyan,
                            size: 20,
                          ),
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
                          icon: Icon(Icons.speed, color: colors.ink),
                        ),
                        IconButton(
                          tooltip: 'Lyrics',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: () => context.push('/lyrics'),
                          icon: Icon(Icons.lyrics_outlined, color: colors.ink),
                        ),
                        IconButton(
                          tooltip: 'Queue',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: () => context.push('/queue'),
                          icon: Icon(Icons.queue_music, color: colors.ink),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    PressSquish(
                      onTap: () => context.go('/live'),
                      child: VoxGlass.readable(
                        borderRadius: 22,
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 72,
                              height: 32,
                              child: Stack(
                                children: [
                                  for (
                                    var i = 0;
                                    i < listeningFriends.length;
                                    i++
                                  )
                                    Positioned(
                                      left: i * 18,
                                      child: Container(
                                        padding: const EdgeInsets.all(1.5),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient:
                                              listeningFriends[i].crew.gradient,
                                        ),
                                        child: PresenceOrb(
                                          name: listeningFriends[i].name,
                                          crewColor:
                                              listeningFriends[i].crew.color,
                                          labelColor: listeningFriends[i]
                                              .crew
                                              .contrastLabel,
                                          glyph: listeningFriends[i].crew.glyph,
                                          size: 28,
                                          liveAmbientEnabled: false,
                                        ),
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
                                    style: type.bodyStrong,
                                  ),
                                  Row(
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
                                      Expanded(
                                        child: Text(
                                          'In sync, Late Night Drive',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: type.caption.copyWith(
                                            color: colors.cyan,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            VoxAuroraButton(
                              label: 'Join room',
                              height: 38,
                              horizontalPadding: 14,
                              onPressed: () => context.go('/live'),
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
      _spin.repeat();
    }
  }

  @override
  void didUpdateWidget(_VinylDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_spin.isAnimating) {
      _spin.repeat();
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
          width: 268,
          height: 268,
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
                size: 108,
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
