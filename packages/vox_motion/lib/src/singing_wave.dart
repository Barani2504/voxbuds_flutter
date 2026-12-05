import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/motion_level.dart';

/// Tier 2 voice-note waveform matching React `SingingWave.tsx`:
/// 28 bars, unplayed bars compressed (`0.55x`), lit bars glow in [activeColor],
/// and tapping triggers an outward re-light wipe from the tap position.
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

  /// Color of played bars and glow.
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
    with TickerProviderStateMixin {
  static const int _barCount = 28;
  late final AnimationController _pulseController;
  late final AnimationController _wipeController;
  int _wipeOrigin = 0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _wipeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _wipeController.dispose();
    super.dispose();
  }

  void _sync(bool animate) {
    if (animate && !_pulseController.isAnimating) {
      _pulseController.repeat();
    } else if (!animate && _pulseController.isAnimating) {
      _pulseController.stop();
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
                  final f = (details.localPosition.dx / width).clamp(0.0, 1.0);
                  _wipeOrigin = (f * (_barCount - 1)).round();
                  if (!motion.isStill) {
                    _wipeController.forward(from: 0);
                  }
                  widget.onSeek!(f);
                },
          child: SizedBox(
            height: widget.height,
            child: AnimatedBuilder(
              animation: Listenable.merge([_pulseController, _wipeController]),
              builder: (context, _) {
                final head = (widget.progress.clamp(0.0, 1.0) * _barCount)
                    .floor();
                return Row(
                  children: [
                    for (var i = 0; i < _barCount; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: _WaveBar(
                            heightFactor: _barHeight(
                              index: i,
                              isLit: i <= head,
                              phase: shouldAnimate ? _pulseController.value : 0,
                              nearPlayhead:
                                  widget.playing && (i - head).abs() <= 2,
                              wipeBoost: _wipeFactor(i),
                            ),
                            isLit: i <= head,
                            activeColor: widget.activeColor,
                            inactiveColor: widget.inactiveColor,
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

  double _wipeFactor(int index) {
    if (!_wipeController.isAnimating) return 0;
    final delay = math.min(0.55, (index - _wipeOrigin).abs() * 0.04);
    final t = ((_wipeController.value - delay) / (1.0 - delay)).clamp(0.0, 1.0);
    return math.sin(t * math.pi) * 0.16;
  }

  double _barHeight({
    required int index,
    required bool isLit,
    required double phase,
    required bool nearPlayhead,
    required double wipeBoost,
  }) {
    final base =
        0.22 +
        (math.sin(index * 0.53 * widget.seed + widget.seed) *
                    math.cos(index * 0.21 + widget.seed))
                .abs() *
            0.78;
    final scaled = isLit ? base : base * 0.55;
    final pulse = nearPlayhead && phase > 0
        ? 0.14 * math.sin(phase * 2 * math.pi + index * 0.9)
        : 0.0;
    return (scaled + pulse + wipeBoost).clamp(0.18, 1.0);
  }
}

class _WaveBar extends StatelessWidget {
  const new({
    required this.heightFactor,
    required this.isLit,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double heightFactor;
  final bool isLit;
  final Color activeColor;
  final Color inactiveColor;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: heightFactor,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isLit ? Colors.white : inactiveColor,
          borderRadius: BorderRadius.circular(999),
          boxShadow: isLit
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.72),
                    blurRadius: 6,
                    spreadRadius: 0.5,
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}
