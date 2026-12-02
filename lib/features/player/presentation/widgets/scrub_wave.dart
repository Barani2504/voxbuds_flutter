import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';

/// Waveform scrubber matching React `ScrubWave.tsx` + circle [EchoMarker] pins:
/// 64 bars (`#22D3EE -> #EC4899 -> #7C3AED` played fill), ghost scrub trails
/// while dragging, crisp white playhead needle, near-head playback breathing,
/// and crew-colored Echo markers.
class ScrubWave extends ConsumerStatefulWidget {
  /// Creates a [ScrubWave].
  const new({
    required this.progress,
    required this.durationSeconds,
    required this.playing,
    required this.seed,
    required this.echoes,
    required this.onSeek,
    required this.onScrubChanged,
    super.key,
    this.activeBarColor,
    this.inactiveBarColor,
    this.onTapEcho,
  });

  /// Normalized playhead (`0.0..1.0`).
  final double progress;

  /// Track duration in seconds for converting [EchoMarker.atSeconds] to fraction.
  final int durationSeconds;

  /// Whether track is playing.
  final bool playing;

  /// Deterministic bar height seed per song.
  final int seed;

  /// Visible Echo markers pinned to timestamps inside the active circle.
  final List<EchoMarker> echoes;

  /// Fired when user taps or drags to a new normalized position.
  final ValueChanged<double> onSeek;

  /// Fired with `true` on scrub start and `false` on scrub end.
  final ValueChanged<bool> onScrubChanged;

  /// Override color for played waveform bars.
  final Color? activeBarColor;

  /// Override color for unplayed waveform bars.
  final Color? inactiveBarColor;

  /// Optional tap handler when tapping an Echo marker pin.
  final ValueChanged<EchoMarker>? onTapEcho;

  @override
  ConsumerState<ScrubWave> createState() => _ScrubWaveState();
}

class _ScrubWaveState extends ConsumerState<ScrubWave>
    with TickerProviderStateMixin {
  static const int _barCount = 64;
  double? _dragProgress;
  late final AnimationController _breathController;
  final List<_ScrubGhost> _ghosts = <_ScrubGhost>[];
  DateTime _lastGhostAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
  }

  @override
  void dispose() {
    _breathController.dispose();
    for (final g in _ghosts) {
      g.controller.dispose();
    }
    super.dispose();
  }

  List<double> get _heights => List<double>.generate(_barCount, (i) {
    final v =
        math.sin(i * 0.37 * widget.seed + widget.seed) *
        math.sin(i * 0.11 + widget.seed * 2);
    return 0.18 + v.abs() * 0.82;
  });

  double _fractionAt(double localX, double width) {
    if (width <= 0) return 0;
    return (localX / width).clamp(0.0, 0.999);
  }

  void _maybeSpawnGhost(double xFraction, CalmLevel calm) {
    if (calm != CalmLevel.full) return;
    final now = DateTime.now();
    if (now.difference(_lastGhostAt).inMilliseconds < 36) return;
    _lastGhostAt = now;
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    final ghost = _ScrubGhost(xFraction: xFraction, controller: controller);
    if (_ghosts.length >= 14) {
      final oldest = _ghosts.removeAt(0);
      oldest.controller.dispose();
    }
    _ghosts.add(ghost);
    controller
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _ghosts.remove(ghost));
          controller.dispose();
        }
      })
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final motion = ref.watch(motionLevelProvider);
    final effectiveProgress = _dragProgress ?? widget.progress;
    final restColor = widget.inactiveBarColor ?? colors.line;

    final animateBreath =
        widget.playing &&
        motion.isFull &&
        !Platform.environment.containsKey('FLUTTER_TEST');
    if (animateBreath && !_breathController.isAnimating) {
      _breathController.repeat();
    } else if (!animateBreath && _breathController.isAnimating) {
      _breathController.stop();
    }

    return Semantics(
      slider: true,
      label: 'Track scrubber',
      value: '${(effectiveProgress * 100).round()} percent',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final bars = _heights;
          final headIndex = (effectiveProgress * _barCount).floor();

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (details) {
              final next = _fractionAt(details.localPosition.dx, width);
              setState(() => _dragProgress = next);
              _maybeSpawnGhost(next, motion.effectiveLevel);
              widget.onScrubChanged(true);
              widget.onSeek(next);
              unawaited(HapticFeedback.selectionClick());
            },
            onHorizontalDragUpdate: (details) {
              final next = _fractionAt(details.localPosition.dx, width);
              setState(() => _dragProgress = next);
              _maybeSpawnGhost(next, motion.effectiveLevel);
              widget.onSeek(next);
            },
            onHorizontalDragEnd: (_) {
              setState(() => _dragProgress = null);
              widget.onScrubChanged(false);
            },
            onHorizontalDragCancel: () {
              setState(() => _dragProgress = null);
              widget.onScrubChanged(false);
            },
            onTapDown: (details) {
              final next = _fractionAt(details.localPosition.dx, width);
              _maybeSpawnGhost(next, motion.effectiveLevel);
              widget.onSeek(next);
            },
            child: SizedBox(
              height: 68,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  for (final g in _ghosts)
                    AnimatedBuilder(
                      animation: g.controller,
                      builder: (context, _) {
                        final t = VoxMotionCurves.easeOut.transform(
                          g.controller.value,
                        );
                        final tint = Color.lerp(
                          VoxPalette.lavender,
                          VoxPalette.cyan,
                          g.xFraction,
                        )!;
                        return Positioned(
                          left: (g.xFraction * width) - 10,
                          top: 10,
                          bottom: 10,
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: (0.70 * (1 - t)).clamp(0.0, 1.0),
                              child: Transform.scale(
                                scaleX: 1.0 + t * 1.4,
                                child: Container(
                                  width: 20,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    gradient: RadialGradient(
                                      colors: [
                                        tint.withValues(alpha: 0.55),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  SizedBox(
                    height: 48,
                    child: AnimatedBuilder(
                      animation: _breathController,
                      builder: (context, _) {
                        return Row(
                          children: [
                            for (var i = 0; i < _barCount; i++)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 0.75,
                                  ),
                                  child: Builder(
                                    builder: (context) {
                                      final dist = (i - headIndex).abs();
                                      final dragBoost =
                                          _dragProgress != null &&
                                              dist < 3 &&
                                              !motion.isStill
                                          ? 1.18
                                          : 1.0;
                                      final breathBoost =
                                          animateBreath && dist < 4
                                          ? 1.0 +
                                                0.16 *
                                                    math.sin(
                                                      _breathController.value *
                                                              2 *
                                                              math.pi -
                                                          dist * 0.5,
                                                    )
                                          : 1.0;
                                      final barHeight =
                                          (48 *
                                                  bars[i] *
                                                  dragBoost *
                                                  breathBoost)
                                              .clamp(6.0, 48.0);
                                      return AnimatedContainer(
                                        duration: motion.isStill
                                            ? Duration.zero
                                            : const Duration(milliseconds: 90),
                                        height: barHeight,
                                        decoration: BoxDecoration(
                                          gradient: i <= headIndex
                                              ? const LinearGradient(
                                                  begin: Alignment.topCenter,
                                                  end: Alignment.bottomCenter,
                                                  colors: [
                                                    VoxPalette.cyan,
                                                    VoxPalette.magenta,
                                                    VoxPalette.violet,
                                                  ],
                                                  stops: [0.0, 0.60, 1.0],
                                                )
                                              : null,
                                          color: i <= headIndex
                                              ? null
                                              : restColor,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  if (_dragProgress != null)
                    Positioned(
                      left: (_dragProgress! * width - 1).clamp(0.0, width - 2),
                      top: 8,
                      bottom: 8,
                      child: IgnorePointer(
                        child: Container(
                          width: 2,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.65),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (widget.durationSeconds > 0)
                    for (final echo in widget.echoes)
                      Positioned(
                        left:
                            ((echo.atSeconds / widget.durationSeconds).clamp(
                                  0.04,
                                  0.96,
                                ) *
                                width) -
                            12,
                        top: 0,
                        child: GestureDetector(
                          onTap: () => widget.onTapEcho?.call(echo),
                          child: Semantics(
                            button: true,
                            label:
                                'Echo by ${echo.authorName}: ${echo.summary}',
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                gradient: echo.crew.gradient,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.raised,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: echo.crew.color.withValues(
                                      alpha: 0.45,
                                    ),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                echo.kind == EchoKind.emoji
                                    ? (echo.emoji ?? '✨')
                                    : echo.crew.letterCode,
                                style: type.caption.copyWith(
                                  fontSize: 11,
                                  color: echo.crew.contrastLabel,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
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
    );
  }
}

class _ScrubGhost {
  new({required this.xFraction, required this.controller});

  final double xFraction;
  final AnimationController controller;
}
