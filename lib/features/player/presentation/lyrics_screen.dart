import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';

/// Synced kinetic lyrics screen using bundled `BricolageGrotesque`
/// `TextStyle.fontVariations` (`wght`, `wdth`) inside `RepaintBoundary`.
class LyricsScreen extends ConsumerStatefulWidget {
  /// Creates a [LyricsScreen].
  const new({super.key});

  @override
  ConsumerState<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends ConsumerState<LyricsScreen> {
  final ScrollController _scrollController = ScrollController();
  Color? _resolvedBackdrop;
  String? _resolvedKey;
  int _lastActiveIndex = -1;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _ensureBackdrop(Album album, bool isDark) {
    final key = '${album.id}_${isDark ? 'dark' : 'light'}';
    if (_resolvedKey == key) return;
    _resolvedKey = key;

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
            if (!mounted || _resolvedKey != key) return;
            if (_resolvedBackdrop != color) {
              setState(() => _resolvedBackdrop = color);
            }
          }),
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
    final lines = catalog.lyricsForSong(song.id);
    _ensureBackdrop(album, isDark);

    final artTint = _resolvedBackdrop ?? VoxPalette.violet;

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
        final targetOffset = (activeIndex * 76.0 - 120).clamp(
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
      body: AuroraBackdrop(
        tintColor: artTint,
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    VoxGlass.pill(
                      darkOverlay: false,
                      child: IconButton(
                        tooltip: 'Back to player',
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
                    const SizedBox(width: 10),
                    SonicFingerprintArt(seedId: album.id, size: 42, radius: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.bodyStrong.copyWith(color: colors.ink),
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
              Divider(height: 1, color: colors.line),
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
                      vertical: 44,
                    ),
                    itemCount: lines.length,
                    itemBuilder: (context, index) {
                      final line = lines[index];
                      final isCurrent = index == activeIndex;
                      final isPast = index < activeIndex;
                      final section = catalog.lyricSectionForIndex(index);

                      return InkWell(
                        onTap: () => unawaited(
                          controller.seekProgress(
                            line.seconds / song.durationSeconds.clamp(1, 9999),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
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
                                                alpha: 0.65,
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
                                    fullMotion: motion.isFull && state.playing,
                                    activeColor: colors.ink,
                                    dimmedColor: colors.muted,
                                  ),
                                )
                              : Text(
                                  line.text,
                                  style: type.title.copyWith(
                                    color: isPast
                                        ? colors.muted.withValues(alpha: 0.65)
                                        : colors.muted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              VoxGlass.surface(
                borderRadius: 0,
                scrimOpacity: 0.80,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        PressSquish(
                          onTap: () => unawaited(controller.togglePlay()),
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: colors.auroraButtonGradient,
                            ),
                            child: Icon(
                              state.playing ? Icons.pause : Icons.play_arrow,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: state.progress,
                                  minHeight: 5,
                                  backgroundColor: colors.line,
                                  color: colors.cyan,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    formatTrackSeconds(
                                      state.position.inSeconds,
                                    ),
                                    style: type.caption,
                                  ),
                                  Text(
                                    formatTrackSeconds(song.durationSeconds),
                                    style: type.caption,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${activeSection.name}, tap any line to jump',
                      style: type.caption,
                    ),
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

class _KineticActiveLine extends StatelessWidget {
  const new({
    required this.text,
    required this.energy,
    required this.progress,
    required this.fullMotion,
    required this.activeColor,
    required this.dimmedColor,
  });

  final String text;
  final double energy;
  final double progress;
  final bool fullMotion;
  final Color activeColor;
  final Color dimmedColor;

  @override
  Widget build(BuildContext context) {
    final words = text.split(' ');
    final litIndex = (progress * words.length).floor();
    final baseWeight = (450 + energy * 350).roundToDouble();
    final baseWidth = (108 - energy * 24).roundToDouble();

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (var i = 0; i < words.length; i++)
          AnimatedDefaultTextStyle(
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
                        color: VoxPalette.violet.withValues(alpha: 0.65),
                        blurRadius: 18,
                      ),
                    ]
                  : null,
              fontVariations: [
                FontVariation(
                  'wght',
                  fullMotion && i == litIndex
                      ? (baseWeight + 120).clamp(100, 900)
                      : baseWeight,
                ),
                FontVariation('wdth', baseWidth),
              ],
            ),
            child: Text(words[i]),
          ),
      ],
    );
  }
}
