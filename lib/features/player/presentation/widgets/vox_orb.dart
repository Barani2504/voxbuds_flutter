import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/song_menu_sheet.dart';

/// Floating frosted-glass Vox Orb anchored above the 5-tab bar.
///
/// Renders a 3-stop Aurora progress ring with soft violet glow, subtle `<=2%`
/// beat pulse via `BeatClockScope`, opens NowPlaying on tap, and opens Feel Mode
/// + frosted glass quick-action panel on long press.
class VoxOrb extends ConsumerStatefulWidget {
  /// Creates a [VoxOrb].
  const new({
    required this.onOpenNowPlaying,
    required this.onOpenQueue,
    super.key,
    this.bottomClearance = 92,
  });

  /// Navigation callback for opening `NowPlaying`.
  final VoidCallback onOpenNowPlaying;

  /// Navigation callback for opening `Queue`.
  final VoidCallback onOpenQueue;

  /// Bottom clearance kept above the navigation bar.
  final double bottomClearance;

  @override
  ConsumerState<VoxOrb> createState() => _VoxOrbState();
}

class _VoxOrbState extends ConsumerState<VoxOrb>
    with SingleTickerProviderStateMixin {
  static const double _orbSize = 60;
  static const double _margin = 16;

  bool _positioned = false;
  bool _dockRight = true;
  bool _panelOpen = false;
  bool _feeling = false;
  int _feelBurstTrigger = 0;
  Timer? _feelTimer;
  double _x = 0;
  double _y = 0;

  @override
  void dispose() {
    _feelTimer?.cancel();
    super.dispose();
  }

  void _ensureInitialPosition(Size bounds) {
    if (!_positioned && bounds.width > 0 && bounds.height > 0) {
      _x = bounds.width - _orbSize - _margin;
      _y = math.max(72, bounds.height - _orbSize - widget.bottomClearance);
      _positioned = true;
    } else if (_positioned) {
      _x = _dockRight ? bounds.width - _orbSize - _margin : _margin;
      _y = _y.clamp(
        72,
        math.max(72, bounds.height - _orbSize - widget.bottomClearance),
      );
    }
  }

  void _startFeelMode() {
    final player = ref.read(playerControllerProvider);
    final motion = ref.read(motionLevelProvider);
    setState(() {
      _feeling = true;
      _panelOpen = false;
      _feelBurstTrigger++;
    });
    unawaited(HapticFeedback.mediumImpact());
    _feelTimer?.cancel();
    if (!motion.isStill && player.playing) {
      final div = BeatMath.safeBeatDivisor(player.currentSong.bpm);
      final intervalMs = ((60000 / player.currentSong.bpm) * div).round();
      _feelTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
        if (!mounted || !_feeling) return;
        setState(() => _feelBurstTrigger++);
        unawaited(HapticFeedback.selectionClick());
      });
    }
  }

  void _endFeelMode() {
    _feelTimer?.cancel();
    _feelTimer = null;
    if (_feeling) {
      setState(() {
        _feeling = false;
        _panelOpen = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final motion = ref.watch(motionLevelProvider);
    final playerState = ref.watch(playerControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);
    final catalog = ref.watch(catalogRepositoryProvider);
    final dropBus = ref.watch(dropBusProvider);
    final clock = BeatClockScope.maybeOf(context);
    final album = catalog.albumById(playerState.currentSong.albumId);

    return LayoutBuilder(
      builder: (context, constraints) {
        final bounds = constraints.biggest;
        _ensureInitialPosition(bounds);

        return Stack(
          children: [
            if (_panelOpen || _feeling)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _panelOpen = false;
                    _feeling = false;
                  }),
                  child: ColoredBox(color: colors.bg.withValues(alpha: 0.72)),
                ),
              ),
            if (_feeling)
              Positioned(
                left: _x - 36,
                top: _y - 36,
                width: _orbSize + 72,
                height: _orbSize + 72,
                child: IgnorePointer(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      RingBurst(
                        trigger: _feelBurstTrigger,
                        color: VoxPalette.magenta,
                        radius: 999,
                        maxScale: 1.55,
                      ),
                      Positioned(
                        bottom: 0,
                        child: Text(
                          'Feeling ${playerState.currentSong.bpm} BPM',
                          style: type.caption.copyWith(color: colors.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_panelOpen)
              Positioned(
                left: 16,
                right: 16,
                top: math.max(16, _y - 246),
                child: VoxGlass.readable(
                  borderRadius: 28,
                  glowColor: VoxPalette.violet,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              playerState.currentSong.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.title,
                            ),
                          ),
                          VoxGlass.pill(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            child: Text(
                              '${playerState.currentSong.bpm} BPM',
                              style: type.caption.copyWith(color: colors.link),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _OrbQuickAction(
                            icon:
                                playerState.isLiked(playerState.currentSong.id)
                                ? Icons.favorite
                                : Icons.favorite_border,
                            color:
                                playerState.isLiked(playerState.currentSong.id)
                                ? VoxPalette.magenta
                                : null,
                            label:
                                playerState.isLiked(playerState.currentSong.id)
                                ? 'Unlike'
                                : 'Like',
                            onTap: () {
                              setState(() => _panelOpen = false);
                              playerController.toggleLike(
                                playerState.currentSong.id,
                              );
                            },
                          ),
                          _OrbQuickAction(
                            icon: playerState.playing
                                ? Icons.pause
                                : Icons.play_arrow,
                            label: playerState.playing ? 'Pause' : 'Play',
                            onTap: () {
                              setState(() => _panelOpen = false);
                              unawaited(playerController.togglePlay());
                            },
                          ),
                          _OrbQuickAction(
                            icon: Icons.skip_next,
                            label: 'Next',
                            onTap: () {
                              setState(() => _panelOpen = false);
                              unawaited(playerController.next());
                            },
                          ),
                          _OrbQuickAction(
                            icon: Icons.queue_music,
                            label: 'Queue',
                            onTap: () {
                              setState(() => _panelOpen = false);
                              widget.onOpenQueue();
                            },
                          ),
                          _OrbQuickAction(
                            icon: Icons.more_horiz,
                            label: 'More',
                            onTap: () {
                              setState(() => _panelOpen = false);
                              unawaited(
                                showSongMenuSheet(
                                  context,
                                  playerState.currentSong,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const CalmSwitch(compact: true),
                    ],
                  ),
                ),
              ),
            AnimatedPositioned(
              duration: motion.isStill
                  ? Duration.zero
                  : VoxMotionDurations.standard,
              curve: VoxMotionCurves.easeOut,
              left: _x,
              top: _y,
              width: _orbSize,
              height: _orbSize,
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() {
                    _panelOpen = false;
                    _x = (_x + details.delta.dx).clamp(
                      _margin,
                      math.max(_margin, bounds.width - _orbSize - _margin),
                    );
                    _y = (_y + details.delta.dy).clamp(
                      72,
                      math.max(
                        72,
                        bounds.height - _orbSize - widget.bottomClearance,
                      ),
                    );
                  });
                },
                onPanEnd: (_) {
                  setState(() {
                    _dockRight = _x + _orbSize / 2 > bounds.width / 2;
                    _x = _dockRight
                        ? bounds.width - _orbSize - _margin
                        : _margin;
                  });
                },
                onLongPressStart: (_) => _startFeelMode(),
                onLongPressEnd: (_) => _endFeelMode(),
                onLongPressCancel: _endFeelMode,
                onTap: () {
                  if (_panelOpen) {
                    setState(() => _panelOpen = false);
                    return;
                  }
                  widget.onOpenNowPlaying();
                },
                child: Semantics(
                  button: true,
                  label:
                      'Vox Orb, ${playerState.currentSong.title}. Tap to open player, hold to feel the beat.',
                  child: KeyedSubtree(
                    key: dropBus.orbKey,
                    child: _OrbCircleBody(
                      seedId: album.id,
                      progress: playerState.progress,
                      playing: playerState.playing,
                      clock: clock,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OrbCircleBody extends StatelessWidget {
  const new({
    required this.seedId,
    required this.progress,
    required this.playing,
    required this.clock,
  });

  final String seedId;
  final double progress;
  final bool playing;
  final BeatClock? clock;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;

    Widget buildOrb(BeatFrame frame) {
      return RepaintBoundary(
        child: Transform.scale(
          scale: frame.scale,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: colors.surface.withValues(alpha: 0.86),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: VoxPalette.violet.withValues(alpha: 0.42),
                  blurRadius: 24,
                  spreadRadius: -2,
                ),
                BoxShadow(
                  color: playing
                      ? VoxPalette.cyan.withValues(alpha: 0.25)
                      : VoxPalette.magenta.withValues(alpha: 0.18),
                  blurRadius: 16,
                  spreadRadius: -4,
                ),
              ],
            ),
            child: CustomPaint(
              painter: _OrbProgressPainter(
                progress: progress,
                trackColor: colors.line,
                strokeWidth: 3 * frame.ringThicknessScale,
              ),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: ClipOval(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      SonicFingerprintArt(seedId: seedId, size: 50, radius: 99),
                      ColoredBox(
                        color: Colors.black.withValues(alpha: 0.30),
                        child: Icon(
                          playing ? Icons.pause : Icons.play_arrow,
                          color: Colors.white,
                          size: 20,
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

    if (clock == null) return buildOrb(BeatFrame.zero);
    return ValueListenableBuilder<BeatFrame>(
      valueListenable: clock!,
      builder: (context, frame, _) => buildOrb(frame),
    );
  }
}

class _OrbProgressPainter extends CustomPainter {
  const new({
    required this.progress,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas
      ..drawCircle(
        center,
        radius,
        Paint()
          ..color = trackColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      )
      ..drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..shader = const SweepGradient(
            startAngle: -math.pi / 2,
            colors: [
              VoxPalette.cyan,
              VoxPalette.violet,
              VoxPalette.magenta,
              VoxPalette.cyan,
            ],
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = strokeWidth,
      );
  }

  @override
  bool shouldRepaint(_OrbProgressPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}

class _OrbQuickAction extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return PressSquish(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: color ?? colors.ink),
              const SizedBox(height: 4),
              Text(label, style: type.caption),
            ],
          ),
        ),
      ),
    );
  }
}
