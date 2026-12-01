import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/motion_level.dart';
import 'package:vox_motion/src/tokens.dart';

/// Delivery status states for chat messages and Echo-ripple ticks.
enum EchoTickState {
  /// In flight: tiny travelling sine wave.
  sending,

  /// Accepted by server: single check.
  sent,

  /// Delivered to recipient device: double check.
  delivered,

  /// Read by recipient: double check in crew color + one-shot Echo ripple.
  read,
}

/// Echo rings: [count] flat outlines expanding outward once per [trigger] bump.
///
/// Suppressed automatically when [CalmLevel.still] is active.
class RingBurst extends ConsumerStatefulWidget {
  /// Creates a [RingBurst].
  const new({
    required this.trigger,
    required this.color,
    super.key,
    this.count = 2,
    this.radius = 18,
    this.maxScale = 1.24,
  });

  /// Increment to fire one burst. Zero or unchanging values do not animate.
  final int trigger;

  /// Flat stroke color for the rings (typically crew color or accent).
  final Color color;

  /// Number of staggered rings (`2` for reactions, `1` for read ticks).
  final int count;

  /// Corner radius of the host shape.
  final double radius;

  /// Maximum expansion scale factor.
  final double maxScale;

  @override
  ConsumerState<RingBurst> createState() => _RingBurstState();
}

class _RingBurstState extends ConsumerState<RingBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: VoxMotionDurations.expressive,
    );
  }

  @override
  void didUpdateWidget(RingBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger > oldWidget.trigger && widget.trigger > 0) {
      final motion = ref.read(motionLevelProvider);
      if (!motion.isStill) {
        _controller
          ..duration = motion.duration(VoxMotionDurations.expressive)
          ..forward(from: 0);
      }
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
    if (motion.isStill || widget.trigger <= 0) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            if (!_controller.isAnimating && _controller.value == 0) {
              return const SizedBox.shrink();
            }
            if (_controller.isCompleted) {
              return const SizedBox.shrink();
            }
            return Stack(
              fit: StackFit.expand,
              children: List.generate(widget.count, (i) {
                final delay = (i * 0.16).clamp(0.0, 0.5);
                final localT = ((_controller.value - delay) / (1 - delay))
                    .clamp(0.0, 1.0);
                final eased = VoxMotionCurves.easeOut.transform(localT);
                final scale = 1.0 + (widget.maxScale + i * 0.12 - 1.0) * eased;
                final opacity = (0.75 * (1.0 - eased)).clamp(0.0, 1.0);
                if (opacity <= 0.01) return const SizedBox.shrink();
                return Transform.scale(
                  scale: scale,
                  child: Opacity(
                    opacity: opacity,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(widget.radius),
                        border: Border.all(color: widget.color, width: 2),
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}

/// Echo-ripple read ticks:
/// - [EchoTickState.sending]: travelling wave.
/// - [EchoTickState.sent]: single tick.
/// - [EchoTickState.delivered]: double tick.
/// - [EchoTickState.read]: double tick in [readColor] + one-shot Echo ripple on live transition.
class EchoTicks extends ConsumerStatefulWidget {
  /// Creates an [EchoTicks] indicator.
  const new({
    required this.state,
    required this.idleColor,
    required this.readColor,
    super.key,
  });

  /// Current message delivery state.
  final EchoTickState state;

  /// Color used for sending/sent/delivered ticks.
  final Color idleColor;

  /// Crew or status color used once read.
  final Color readColor;

  @override
  ConsumerState<EchoTicks> createState() => _EchoTicksState();
}

class _EchoTicksState extends ConsumerState<EchoTicks>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;
  bool _sawLiveLifecycle = false;
  int _readRingTrigger = 0;

  @override
  void initState() {
    super.initState();
    _sawLiveLifecycle = widget.state == EchoTickState.sending;
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _syncWave();
  }

  void _syncWave() {
    final still = ref.read(motionLevelProvider).isStill;
    if (widget.state == EchoTickState.sending && !still) {
      if (!_waveController.isAnimating) {
        _waveController.repeat();
      }
    } else {
      if (_waveController.isAnimating) {
        _waveController.stop();
      }
    }
  }

  @override
  void didUpdateWidget(EchoTicks oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state == EchoTickState.sending) {
      _sawLiveLifecycle = true;
    }
    if (oldWidget.state != EchoTickState.read &&
        widget.state == EchoTickState.read &&
        _sawLiveLifecycle) {
      _readRingTrigger++;
    }
    _syncWave();
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = ref.watch(motionLevelProvider);
    _syncWave();

    final isRead = widget.state == EchoTickState.read;
    final color = isRead ? widget.readColor : widget.idleColor;

    return Semantics(
      label: 'Message ${widget.state.name}',
      child: SizedBox(
        width: 20,
        height: 14,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (_readRingTrigger > 0 && !motion.isStill)
              Positioned.fill(
                child: RingBurst(
                  trigger: _readRingTrigger,
                  color: widget.readColor,
                  count: 1,
                  radius: 999,
                  maxScale: 1.85,
                ),
              ),
            AnimatedBuilder(
              animation: _waveController,
              builder: (context, _) {
                return CustomPaint(
                  size: const Size(18, 12),
                  painter: _TicksPainter(
                    state: widget.state,
                    color: color,
                    wavePhase: motion.isStill ? 0 : _waveController.value,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TicksPainter extends CustomPainter {
  new({required this.state, required this.color, required this.wavePhase});

  final EchoTickState state;
  final Color color;
  final double wavePhase;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (state == EchoTickState.sending) {
      final path = Path();
      final shift = wavePhase * 8;
      for (var x = 0.0; x <= size.width; x += 1) {
        final y =
            size.height / 2 +
            (x % 8 < 4 ? -1.8 : 1.8) * ((x + shift) % 8 < 4 ? 1.0 : -1.0) * 0.7;
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
      return;
    }

    final first = Path()
      ..moveTo(1.5, 6.5)
      ..lineTo(4.5, 9.5)
      ..lineTo(9.5, 2.5);
    canvas.drawPath(first, paint);

    if (state == EchoTickState.delivered || state == EchoTickState.read) {
      final second = Path()
        ..moveTo(6.5, 6.5)
        ..lineTo(9.5, 9.5)
        ..lineTo(14.5, 2.5);
      canvas.drawPath(second, paint);
    }
  }

  @override
  bool shouldRepaint(_TicksPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.color != color ||
      oldDelegate.wavePhase != wavePhase;
}
