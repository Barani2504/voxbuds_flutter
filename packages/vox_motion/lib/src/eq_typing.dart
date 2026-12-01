import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/motion_level.dart';
import 'package:vox_motion/src/tokens.dart';

/// Equalizer typing indicator: three bars bouncing at [bpm] in [color].
///
/// In `Gentle` (or when [bpm] is null), uses a slow even sway.
/// In `Still`, sits at a calm static height.
class EqTyping extends ConsumerStatefulWidget {
  /// Creates an [EqTyping] indicator.
  const new({
    required this.color,
    super.key,
    this.bpm,
    this.semanticLabel = 'Typing',
    this.height = 14,
  });

  /// Typer's crew color.
  final Color color;

  /// Song BPM when the typer is listening, or `null` for neutral sway.
  final int? bpm;

  /// Screen reader announcement for TalkBack.
  final String semanticLabel;

  /// Maximum bar height in logical pixels.
  final double height;

  @override
  ConsumerState<EqTyping> createState() => _EqTypingState();
}

class _EqTypingState extends ConsumerState<EqTyping>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _periodFor(CalmLevel.full),
    );
  }

  Duration _periodFor(CalmLevel level) {
    final bpm = widget.bpm;
    if (level == CalmLevel.full && bpm != null && bpm > 0) {
      final div = BeatMath.safeBeatDivisor(bpm);
      final ms = ((60.0 / bpm) * div * 1000).round().clamp(400, 1500);
      return Duration(milliseconds: ms);
    }
    return const Duration(milliseconds: 1200);
  }

  void _syncAnimation(CalmLevel level) {
    final target = _periodFor(level);
    if (_controller.duration != target) {
      _controller.duration = target;
    }
    if (level == CalmLevel.still) {
      if (_controller.isAnimating) _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(EqTyping oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bpm != widget.bpm) {
      final level = ref.read(motionLevelProvider).effectiveLevel;
      _syncAnimation(level);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = ref.watch(motionLevelProvider);
    _syncAnimation(motion.effectiveLevel);

    final onBeat = motion.isFull && widget.bpm != null && (widget.bpm ?? 0) > 0;

    return Semantics(
      label: widget.semanticLabel,
      liveRegion: true,
      child: RepaintBoundary(
        child: SizedBox(
          height: widget.height,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(3, (i) {
                  final double scaleY;
                  if (motion.isStill) {
                    scaleY = 0.55;
                  } else {
                    final offset = i / 3.0;
                    final t = (_controller.value + offset) % 1.0;
                    if (onBeat) {
                      scaleY = 0.30 + BeatMath.pulse(t) * 0.70;
                    } else {
                      scaleY =
                          0.42 + (0.5 + 0.5 * math.sin(t * math.pi * 2)) * 0.24;
                    }
                  }

                  return Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 3),
                    child: Container(
                      width: 3,
                      height: (widget.height * scaleY).clamp(
                        3.0,
                        widget.height,
                      ),
                      decoration: BoxDecoration(
                        color: widget.color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ),
    );
  }
}
