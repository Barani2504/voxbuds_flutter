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
    final song = player.currentSong;
    if (song != null && !motion.isStill && player.playing) {
      final div = BeatMath.safeBeatDivisor(song.bpm);
      final intervalMs = ((60000 / song.bpm) * div).round();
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
    final song = playerState.currentSong;
    final album = catalog.albumById(song?.albumId ?? '');
    final orbImageUrl =
        ref.watch(currentTrackArtworkProvider).value ??
        song?.effectiveThumbnailUrl;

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
                          'Feeling ${song?.bpm ?? 118} BPM',
                          style: type.caption.copyWith(color: colors.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_panelOpen) ...[
              Positioned(
                left: 16,
                right: 16,
                top: math.max(16, _y - 236),
                child: VoxGlass.readable(
                  borderRadius: 24,
                  glowColor: VoxPalette.violet,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'How much should it move?',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.bodyStrong,
                            ),
                          ),
                          Text(
                            '${song?.bpm ?? 118} BPM',
                            style: type.caption.copyWith(color: colors.muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const CalmSwitch(compact: true),
                    ],
                  ),
                ),
              ),
              for (var i = 0; i < 4; i++)
                _FanningOrbAction(
                  index: i,
                  total: 4,
                  orbX: _x,
                  orbY: _y,
                  dockRight: _dockRight,
                  isLiked: song != null && playerState.isLiked(song.id),
                  onAction: (actionIndex) {
                    setState(() => _panelOpen = false);
                    switch (actionIndex) {
                      case 0:
                        if (song != null) {
                          playerController.toggleLike(song.id);
                        }
                      case 1:
                        unawaited(playerController.next());
                      case 2:
                        widget.onOpenQueue();
                      default:
                        if (song != null) {
                          unawaited(showSongMenuSheet(context, song));
                        }
                    }
                  },
                ),
            ],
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
                      'Vox Orb, ${song?.title ?? 'Ready to play'}. Tap to open player, hold to feel the beat.',
                  child: KeyedSubtree(
                    key: dropBus.orbKey,
                    child: _OrbCircleBody(
                      seedId: album.id,
                      imageUrl: orbImageUrl,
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
    this.imageUrl,
  });

  final String seedId;
  final String? imageUrl;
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
                      SonicFingerprintArt(
                        seedId: seedId,
                        imageUrl: imageUrl,
                        size: 50,
                        radius: 99,
                      ),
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

class _FanningOrbAction extends StatelessWidget {
  const new({
    required this.index,
    required this.total,
    required this.orbX,
    required this.orbY,
    required this.dockRight,
    required this.isLiked,
    required this.onAction,
  });

  final int index;
  final int total;
  final double orbX;
  final double orbY;
  final bool dockRight;
  final bool isLiked;
  final ValueChanged<int> onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final dir = dockRight ? -1.0 : 1.0;
    final ang = (math.pi / 2) * (index / (total - 1));
    final dx = dir * math.cos(ang) * 92;
    final dy = -math.sin(ang) * 92;

    final (icon, label, color) = switch (index) {
      0 => (
        isLiked ? Icons.favorite : Icons.favorite_border,
        isLiked ? 'Unlike' : 'Like',
        isLiked ? VoxPalette.magenta : colors.ink,
      ),
      1 => (Icons.skip_next, 'Next', colors.ink),
      2 => (Icons.queue_music, 'Queue', colors.ink),
      _ => (Icons.send, 'More', colors.ink),
    };

    return Positioned(
      left: orbX + 8 + dx,
      top: orbY + 8 + dy,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 180 + index * 30),
        curve: VoxMotionCurves.easeOut,
        builder: (context, t, child) {
          return Opacity(
            opacity: t,
            child: Transform.scale(scale: 0.85 + 0.15 * t, child: child),
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PressSquish(
              onTap: () => onAction(index),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.raised,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.line),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: Icon(icon, size: 19, color: color),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
