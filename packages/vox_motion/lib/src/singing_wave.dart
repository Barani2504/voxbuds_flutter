import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/motion_level.dart';

/// Tier 2 voice-note waveform with flat crew colors and tap-to-seek support.
///
/// Animates softly while [playing] when `CalmLevel` is not `Still`, and sits
/// crisp and static when paused or in `Still` mode.
class SingingWave extends ConsumerStatefulWidget {
  /// Creates a [SingingWave].
  const new({
    required this.activeColor,
    required this.inactiveColor,
    super.key,
    this.playing = false,
    this.progress = 0,
    this.seed = 1,
    this.onSeek,
    this.height = 28,
  });

  /// Color of played bars.
  final Color activeColor;

  /// Color of unplayed bars.
  final Color inactiveColor;

  /// Whether voice note is currently playing.
  final bool playing;

  /// Playback progress (`0.0..1.0`).
  final double progress;

  /// Deterministic shape seed.
  final int seed;

  /// Optional seek callback (`0.0..1.0`).
  final ValueChanged<double>? onSeek;

  /// Height in logical pixels.
  final double height;

  @override
  ConsumerState<SingingWave> createState() => _SingingWaveState();
}

class _SingingWaveState extends ConsumerState<SingingWave>
    with SingleTickerProviderStateMixin {
  static const int _barCount = 24;
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _sync(bool animate) {
    if (animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final motion = ref.watch(motionLevelProvider);
    final shouldAnimate = widget.playing && !motion.isStill;
    _sync(shouldAnimate);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.onSeek == null
              ? null
              : (details) {
                  if (width <= 0) return;
                  widget.onSeek!(
                    (details.localPosition.dx / width).clamp(0.0, 1.0),
                  );
                },
          child: SizedBox(
            height: widget.height,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final head = (widget.progress.clamp(0.0, 1.0) * _barCount)
                    .floor();
                return Row(
                  children: [
                    for (var i = 0; i < _barCount; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: FractionallySizedBox(
                            heightFactor: _barHeight(
                              index: i,
                              phase: shouldAnimate ? _controller.value : 0,
                              nearPlayhead:
                                  widget.playing && (i - head).abs() <= 2,
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: i <= head
                                    ? widget.activeColor
                                    : widget.inactiveColor,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  double _barHeight({
    required int index,
    required double phase,
    required bool nearPlayhead,
  }) {
    final base =
        0.26 +
        (math.sin(index * 0.72 + widget.seed) * math.cos(index * 0.35)).abs() *
            0.7;
    if (!nearPlayhead || phase == 0) return base.clamp(0.22, 1.0);
    final pulse = 0.14 * math.sin(phase * 2 * math.pi + index * 0.9);
    return (base + pulse).clamp(0.22, 1.0);
  }
}
