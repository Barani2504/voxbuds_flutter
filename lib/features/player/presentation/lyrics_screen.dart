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

/// Synced kinetic lyrics screen aligned to React `Lyrics` (`1aayaqktM1p5xWz5j9rBmh.frame`):
/// `VoxMeshBackground`, clean header with Translate + Share actions, fade-masked
/// variable-font lines with glowing active word pulse, songwriter credits,
/// crisp white Play/Pause button, and interactive clickable gradient seek bar.
class LyricsScreen extends ConsumerStatefulWidget {
  /// Creates a [LyricsScreen].
  const new({super.key});

  @override
  ConsumerState<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends ConsumerState<LyricsScreen> {
  final ScrollController _scrollController = ScrollController();
  int _lastActiveIndex = -1;
  bool _translated = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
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
            tooltip: 'Back to player',
            onPressed: () => context.pop(),
            icon: Icon(Icons.keyboard_arrow_down, color: colors.ink, size: 28),
          ),
          title: Text('Lyrics', style: type.bodyStrong),
        ),
        body: Center(
          child: Text(
            'Play a track to view lyrics.',
            style: type.body.copyWith(color: colors.muted),
          ),
        ),
      );
    }
    final artist = catalog.artistById(song.artistId);
    final album = catalog.albumById(song.albumId);
    final lines = catalog.lyricsForSong(song.id);
    if (lines.isEmpty) {
      return Scaffold(
        backgroundColor: colors.bg,
        body: VoxMeshBackground(
          palette: album.crewColors.map((c) => c.color).toList(),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back to player',
                        onPressed: () => context.pop(),
                        icon: Icon(
                          Icons.keyboard_arrow_down,
                          color: colors.ink,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 4),
                      SonicFingerprintArt(
                        seedId: album.id,
                        imageUrl: song.effectiveThumbnailUrl,
                        size: 42,
                        radius: 10,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.bodyStrong.copyWith(
                                color: colors.ink,
                              ),
                            ),
                            Text(
                              artist.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.caption.copyWith(color: colors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Icon(Icons.lyrics_outlined, size: 44, color: colors.muted),
                const SizedBox(height: 12),
                Text('Lyrics unavailable', style: type.title),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'Timed lyrics are only shown when supplied by the active stream source.',
                    textAlign: TextAlign.center,
                    style: type.body.copyWith(color: colors.muted),
                  ),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      );
    }
    final moodColor = moodRampColor(motion.mood);

    final localSeconds = state.position.inSeconds % 78;
    var activeIndex = 0;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].seconds <= localSeconds) {
        activeIndex = i;
      }
    }

    if (activeIndex != _lastActiveIndex) {
      _lastActiveIndex = activeIndex;
      void scrollToActive() {
        if (!_scrollController.hasClients) return;
        final targetOffset = (activeIndex * 72.0 - 120).clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        );
        if (motion.isStill) {
          _scrollController.jumpTo(targetOffset);
        } else {
          _scrollController.animateTo(
            targetOffset,
            duration: VoxMotionDurations.standard,
            curve: VoxMotionCurves.easeOut,
          );
        }
      }

      if (_scrollController.hasClients) {
        scrollToActive();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) => scrollToActive());
      }
    }

    final activeSection = catalog.lyricSectionForIndex(activeIndex);
    final lineStart = lines[activeIndex].seconds;
    final lineEnd = activeIndex + 1 < lines.length
        ? lines[activeIndex + 1].seconds
        : lineStart + 5;
    final lineFraction =
        ((localSeconds - lineStart) / (lineEnd - lineStart).clamp(1, 30)).clamp(
          0.0,
          1.0,
        );

    return Scaffold(
      backgroundColor: colors.bg,
      body: VoxMeshBackground(
        palette: album.crewColors.map((c) => c.color).toList(),
        child: SafeArea(
          child: VoxCenteredStage(
            maxWidth: 720,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back to player',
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
                      const SizedBox(width: 4),
                      SonicFingerprintArt(
                        seedId: album.id,
                        size: 42,
                        radius: 10,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.bodyStrong.copyWith(
                                color: colors.ink,
                              ),
                            ),
                            Text(
                              artist.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.caption.copyWith(color: colors.muted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Translate lyrics',
                        onPressed: () {
                          setState(() => _translated = !_translated);
                          controller.notify(
                            _translated
                                ? 'Showing English + original cues'
                                : 'Original lyrics',
                          );
                        },
                        icon: Icon(
                          Icons.translate,
                          color: _translated ? colors.cyan : colors.ink,
                          size: 20,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Share lyrics',
                        onPressed: () => controller.notify(
                          'Lyric quote card copied for sharing',
                        ),
                        icon: Icon(
                          Icons.share_outlined,
                          color: colors.ink,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black,
                        Colors.black,
                        Colors.transparent,
                      ],
                      stops: [0.0, 0.14, 0.80, 1.0],
                    ).createShader(bounds),
                    blendMode: BlendMode.dstIn,
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 48,
                      ),
                      itemCount: lines.length + 1,
                      itemBuilder: (context, index) {
                        if (index == lines.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 24, bottom: 32),
                            child: Text(
                              'Lyrics by ${artist.name}, Elle Marchetti. Synced by VoxBuds.',
                              style: type.caption.copyWith(color: colors.muted),
                            ),
                          );
                        }

                        final line = lines[index];
                        final isCurrent = index == activeIndex;
                        final isPast = index < activeIndex;
                        final section = catalog.lyricSectionForIndex(index);

                        return InkWell(
                          onTap: () => unawaited(
                            controller.seekProgress(
                              line.seconds /
                                  song.durationSeconds.clamp(1, 9999),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: line.text == '♪'
                                ? Row(
                                    children: [
                                      Icon(
                                        Icons.graphic_eq,
                                        size: 20,
                                        color: isCurrent
                                            ? colors.cyan
                                            : colors.muted,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Instrumental',
                                        style: type.title.copyWith(
                                          color: isCurrent
                                              ? colors.ink
                                              : colors.muted.withValues(
                                                  alpha: 0.45,
                                                ),
                                        ),
                                      ),
                                    ],
                                  )
                                : isCurrent
                                ? RepaintBoundary(
                                    child: _KineticActiveLine(
                                      text: line.text,
                                      energy: section.energy,
                                      progress: lineFraction,
                                      fullMotion:
                                          motion.isFull && state.playing,
                                      activeColor: Colors.white,
                                      dimmedColor: Colors.white.withValues(
                                        alpha: 0.48,
                                      ),
                                      glowColor: moodColor,
                                    ),
                                  )
                                : Transform.scale(
                                    alignment: Alignment.centerLeft,
                                    scale: 0.97,
                                    child: Text(
                                      line.text,
                                      style: type.title.copyWith(
                                        fontSize: 26,
                                        color: colors.ink.withValues(
                                          alpha: isPast ? 0.32 : 0.52,
                                        ),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          PressSquish(
                            onTap: () => unawaited(controller.togglePlay()),
                            child: Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: colors.ink,
                              ),
                              child: Icon(
                                state.playing ? Icons.pause : Icons.play_arrow,
                                color: colors.bg,
                                size: 28,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    return GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTapDown: (d) {
                                        if (constraints.maxWidth <= 0) return;
                                        unawaited(
                                          controller.seekProgress(
                                            (d.localPosition.dx /
                                                    constraints.maxWidth)
                                                .clamp(0.0, 0.999),
                                          ),
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          child: Stack(
                                            children: [
                                              Container(
                                                height: 6,
                                                color: colors.line,
                                              ),
                                              FractionallySizedBox(
                                                widthFactor: state.progress
                                                    .clamp(0.02, 1.0),
                                                child: Container(
                                                  height: 6,
                                                  decoration:
                                                      const BoxDecoration(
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
                                    );
                                  },
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      formatTrackSeconds(
                                        state.position.inSeconds,
                                      ),
                                      style: type.numeric.copyWith(
                                        fontSize: 12,
                                        color: colors.muted,
                                      ),
                                    ),
                                    Text(
                                      formatTrackSeconds(song.durationSeconds),
                                      style: type.numeric.copyWith(
                                        fontSize: 12,
                                        color: colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${activeSection.name}, tap any line to jump',
                        style: type.caption.copyWith(color: colors.muted),
                      ),
                    ],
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

class _KineticActiveLine extends StatelessWidget {
  const new({
    required this.text,
    required this.energy,
    required this.progress,
    required this.fullMotion,
    required this.activeColor,
    required this.dimmedColor,
    required this.glowColor,
  });

  final String text;
  final double energy;
  final double progress;
  final bool fullMotion;
  final Color activeColor;
  final Color dimmedColor;
  final Color glowColor;

  @override
  Widget build(BuildContext context) {
    final words = text.split(' ');
    final litIndex = (progress * words.length).floor();
    final baseWeight = (420 + energy * 420).roundToDouble();
    final baseWidth = (112 - energy * 30).roundToDouble();

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (var i = 0; i < words.length; i++)
          AnimatedScale(
            scale: fullMotion && i == litIndex ? 1.05 : 1.0,
            duration: const Duration(milliseconds: 220),
            curve: VoxMotionCurves.easeOut,
            child: AnimatedDefaultTextStyle(
              duration: fullMotion
                  ? const Duration(milliseconds: 180)
                  : Duration.zero,
              style: TextStyle(
                fontFamily: 'BricolageGrotesque',
                fontSize: 30,
                height: 1.15,
                color: i <= litIndex ? activeColor : dimmedColor,
                shadows: fullMotion && i == litIndex
                    ? [
                        Shadow(
                          color: glowColor.withValues(alpha: 0.78),
                          blurRadius: 18,
                        ),
                      ]
                    : null,
                fontVariations: [
                  FontVariation(
                    'wght',
                    fullMotion && i == litIndex
                        ? (baseWeight + 140).clamp(100, 900)
                        : baseWeight,
                  ),
                  FontVariation('wdth', baseWidth),
                ],
              ),
              child: Text(words[i]),
            ),
          ),
      ],
    );
  }
}
