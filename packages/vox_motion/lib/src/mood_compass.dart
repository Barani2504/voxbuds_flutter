import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/tokens.dart';

/// Mood Compass dial matching React `MoodCompass.tsx`: subtle radial surface
/// dial with 3 concentric rings, crosshair axes, and a glowing white-ringed
/// puck in `moodRampColor`.
class MoodCompass extends StatelessWidget {
  /// Creates a [MoodCompass].
  const new({
    required this.value,
    required this.onChanged,
    super.key,
    this.size = 180,
    this.compact = false,
  });

  /// Current [MoodPoint] (`x` 0..1 calm->energetic, `y` 0..1 dark->bright).
  final MoodPoint value;

  /// Callback invoked as user taps or drags inside the circular dial.
  final ValueChanged<MoodPoint> onChanged;

  /// Dial diameter in logical pixels.
  final double size;

  /// Hides peripheral axis labels for compact embedded cards.
  final bool compact;

  void _updateFromLocal(Offset local) {
    final radius = size / 2;
    var nx = (local.dx / size) - 0.5;
    var ny = (local.dy / size) - 0.5;
    final dist = math.sqrt(nx * nx + ny * ny);
    const maxOffset = 0.42;
    if (dist > maxOffset && dist > 0) {
      nx = (nx / dist) * maxOffset;
      ny = (ny / dist) * maxOffset;
    }
    final nextX = (nx + 0.5).clamp(0.08, 0.92);
    final nextY = (1.0 - (ny + 0.5)).clamp(0.08, 0.92);
    if (radius > 0) {
      onChanged(MoodPoint(x: nextX, y: nextY));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final puckColor = moodRampColor(value);
    final puckSize = compact ? 14.0 : 24.0;
    final puckLeft = (value.x * size) - (puckSize / 2);
    final puckTop = ((1.0 - value.y) * size) - (puckSize / 2);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Bright',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!compact)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  'Calm',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            Semantics(
              slider: true,
              label: 'Mood Compass, ${value.label}',
              value: value.label,
              child: GestureDetector(
                onTapDown: (details) {
                  _updateFromLocal(details.localPosition);
                  unawaited(HapticFeedback.selectionClick());
                },
                onPanUpdate: (details) =>
                    _updateFromLocal(details.localPosition),
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Stack(
                    children: [
                      ClipOval(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                colorScheme.surfaceContainerHighest.withValues(
                                  alpha: 0.72,
                                ),
                                colorScheme.surface.withValues(alpha: 0.74),
                              ],
                            ),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.09)
                                  : colorScheme.outlineVariant,
                            ),
                          ),
                          child: CustomPaint(
                            size: Size.square(size),
                            painter: _CompassGridPainter(
                              lineColor: isDark
                                  ? Colors.white.withValues(alpha: 0.09)
                                  : colorScheme.outlineVariant,
                              glowColor: puckColor,
                              puckCenter: Offset(
                                value.x * size,
                                (1.0 - value.y) * size,
                              ),
                            ),
                          ),
                        ),
                      ),
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 120),
                        curve: Curves.easeOutCubic,
                        left: puckLeft,
                        top: puckTop,
                        child: Container(
                          width: puckSize,
                          height: puckSize,
                          decoration: BoxDecoration(
                            color: puckColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.85),
                              width: compact ? 1.5 : 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: puckColor.withValues(alpha: 0.7),
                                blurRadius: compact ? 12 : 24,
                                spreadRadius: compact ? 1 : 2,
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
            if (!compact)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  'Energetic',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
        if (!compact)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Dark',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _CompassGridPainter extends CustomPainter {
  const new({
    required this.lineColor,
    required this.glowColor,
    required this.puckCenter,
  });

  final Color lineColor;
  final Color glowColor;
  final Offset puckCenter;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;

    // Soft ambient mood aura behind the puck inside the dial.
    canvas.drawCircle(
      puckCenter,
      radius * 0.58,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glowColor.withValues(alpha: 0.22),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: puckCenter, radius: radius * 0.58)),
    );

    final gridPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (final factor in const [0.34, 0.62, 0.86]) {
      canvas.drawCircle(center, radius * factor, gridPaint);
    }
    canvas
      ..drawLine(
        Offset(center.dx - radius * 0.86, center.dy),
        Offset(center.dx + radius * 0.86, center.dy),
        gridPaint,
      )
      ..drawLine(
        Offset(center.dx, center.dy - radius * 0.86),
        Offset(center.dx, center.dy + radius * 0.86),
        gridPaint,
      );
  }

  @override
  bool shouldRepaint(_CompassGridPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.puckCenter != puckCenter;
}
