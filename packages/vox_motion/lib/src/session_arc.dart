import 'package:material_ui/material_ui.dart';

/// Preset energy envelopes for the next 60 minutes in `SessionArc`.
const Map<String, List<double>> sessionArcPresets = {
  'Workout': [0.35, 0.6, 0.85, 0.95, 0.9, 0.95, 0.7, 0.4],
  'Study': [0.35, 0.4, 0.42, 0.4, 0.45, 0.42, 0.4, 0.35],
  'Party': [0.4, 0.55, 0.7, 0.85, 0.95, 0.9, 0.98, 0.8],
  'Wind-down': [0.7, 0.6, 0.5, 0.42, 0.35, 0.28, 0.2, 0.12],
};

/// Smooth 3-stop Aurora energy curve showing upcoming 60-minute tempo trajectory,
/// matching React `MoodCompass.tsx` (`SessionArc`).
class SessionArc extends StatelessWidget {
  /// Creates a [SessionArc].
  const new({
    required this.points,
    required this.color,
    super.key,
    this.progress = 0.18,
    this.height = 44,
  });

  /// Normalized energy control points (`0.0..1.0`).
  final List<double> points;

  /// Fallback tint color for the subtle under-curve wash.
  final Color color;

  /// Playhead fraction along the curve (`0.0..1.0`).
  final double progress;

  /// Height in logical pixels.
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'Session Arc energy over the next hour',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _SessionArcPainter(
            points: points,
            fillColor: isDark
                ? Colors.white.withValues(alpha: 0.055)
                : color.withValues(alpha: 0.12),
            guideColor: scheme.onSurface.withValues(alpha: 0.32),
            dotColor: scheme.onSurface,
            progress: progress.clamp(0.0, 1.0),
          ),
        ),
      ),
    );
  }
}

class _SessionArcPainter extends CustomPainter {
  const new({
    required this.points,
    required this.fillColor,
    required this.guideColor,
    required this.dotColor,
    required this.progress,
  });

  final List<double> points;
  final Color fillColor;
  final Color guideColor;
  final Color dotColor;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final rect = Offset.zero & size;
    final coords = <Offset>[
      for (var i = 0; i < points.length; i++)
        Offset(
          (i / (points.length - 1)) * size.width,
          size.height - points[i].clamp(0.0, 1.0) * (size.height - 8) - 4,
        ),
    ];

    final path = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (var i = 1; i < coords.length; i++) {
      final prev = coords[i - 1];
      final curr = coords[i];
      final cx = (prev.dx + curr.dx) / 2;
      path.cubicTo(cx, prev.dy, cx, curr.dy, curr.dx, curr.dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas
      ..drawPath(fillPath, Paint()..color = fillColor)
      ..drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              Color(0xFF7C3AED),
              Color(0xFFEC4899),
              Color(0xFF22D3EE),
            ],
            stops: [0.0, 0.55, 1.0],
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );

    final playX = progress * size.width;
    final dashPaint = Paint()
      ..color = guideColor
      ..strokeWidth = 1;
    for (var y = 0.0; y < size.height; y += 4.5) {
      canvas.drawLine(
        Offset(playX, y),
        Offset(playX, (y + 2.2).clamp(0.0, size.height)),
        dashPaint,
      );
    }

    final scaled = progress * (coords.length - 1);
    final idx = scaled.floor().clamp(0, coords.length - 2);
    final localT = scaled - idx;
    final playY =
        coords[idx].dy + (coords[idx + 1].dy - coords[idx].dy) * localT;
    canvas.drawCircle(Offset(playX, playY), 3, Paint()..color = dotColor);
  }

  @override
  bool shouldRepaint(_SessionArcPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.progress != progress;
}
