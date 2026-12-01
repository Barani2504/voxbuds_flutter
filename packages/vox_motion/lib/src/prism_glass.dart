import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/tokens.dart';
import 'package:vox_motion/src/vox_glass.dart';

/// Glass card that catches the light with device tilt ([tiltStream]) or pointer
/// hover/drag: a travelling specular highlight and chromatic violet->cyan edge
/// dispersion inside an optional subtle 3D perspective tilt.
///
/// Mirrors React `PrismGlass.tsx`. Automatically flattens specular motion and
/// parallax tilt whenever the effective [CalmLevel] is not [CalmLevel.full].
class PrismGlass extends StatefulWidget {
  /// Creates a [PrismGlass] card.
  const new({
    required this.child,
    super.key,
    this.borderRadius = 26,
    this.blurSigma = 24,
    this.scrimOpacity = 0.78,
    this.glowColor,
    this.padding,
    this.tiltStream,
  });

  /// Inner widget inside the glass surface.
  final Widget child;

  /// Corner radius matching hero cards (24-28).
  final double borderRadius;

  /// Glass blur radius.
  final double blurSigma;

  /// Background scrim opacity guaranteeing AA contrast over bright orbs/art.
  final double scrimOpacity;

  /// Optional colored outer glow under the card.
  final Color? glowColor;

  /// Optional inner padding.
  final EdgeInsetsGeometry? padding;

  /// Normalized `Offset(-1..1, -1..1)` device-tilt feed (e.g., accelerometer).
  final Stream<Offset>? tiltStream;

  @override
  State<PrismGlass> createState() => _PrismGlassState();
}

class _PrismGlassState extends State<PrismGlass> {
  StreamSubscription<Offset>? _tiltSub;
  Offset _tilt = Offset.zero;

  @override
  void initState() {
    super.initState();
    _subscribeTilt();
  }

  @override
  void didUpdateWidget(PrismGlass oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tiltStream != widget.tiltStream) {
      unawaited(_tiltSub?.cancel());
      _subscribeTilt();
    }
  }

  void _subscribeTilt() {
    final stream = widget.tiltStream;
    if (stream == null) return;
    _tiltSub = stream.listen(
      (next) {
        if (!mounted) return;
        final clamped = Offset(
          next.dx.clamp(-1.0, 1.0),
          next.dy.clamp(-1.0, 1.0),
        );
        if ((clamped - _tilt).distance > 0.015) {
          setState(() => _tilt = Offset.lerp(_tilt, clamped, 0.25)!);
        }
      },
      onError: (_) {},
      cancelOnError: false,
    );
  }

  @override
  void dispose() {
    unawaited(_tiltSub?.cancel());
    super.dispose();
  }

  void _onPointerMove(PointerEvent event, Size size) {
    if (size.isEmpty) return;
    final nx = ((event.localPosition.dx / size.width) - 0.5) * 2.0;
    final ny = ((event.localPosition.dy / size.height) - 0.5) * 2.0;
    setState(() {
      _tilt = Offset(nx.clamp(-1.0, 1.0), ny.clamp(-1.0, 1.0));
    });
  }

  @override
  Widget build(BuildContext context) {
    final calm =
        Theme.of(context).extension<VoxMotionTheme>()?.calmLevel ??
        CalmLevel.full;
    final parallaxEnabled = calm == CalmLevel.full;
    final effectiveTilt = parallaxEnabled ? _tilt : Offset.zero;
    final lightAlignment = Alignment(effectiveTilt.dx, effectiveTilt.dy);
    final edgeAngle = 1.95 + effectiveTilt.dx * 0.45 + effectiveTilt.dy * 0.25;

    final card = VoxGlass.readable(
      borderRadius: widget.borderRadius,
      blurSigma: widget.blurSigma,
      scrimOpacity: widget.scrimOpacity,
      glowColor: widget.glowColor,
      padding: widget.padding,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          if (parallaxEnabled)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                    gradient: RadialGradient(
                      center: lightAlignment,
                      radius: 0.95,
                      colors: [
                        Colors.white.withValues(alpha: 0.13),
                        Colors.white.withValues(alpha: 0),
                      ],
                      stops: const [0.0, 0.65],
                    ),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _PrismDispersionBorderPainter(
                  radius: widget.borderRadius,
                  angle: edgeAngle,
                  alpha: parallaxEnabled ? 0.50 : 0.28,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (!parallaxEnabled) {
      return card;
    }

    final rotX = (-effectiveTilt.dy * 0.045).clamp(-0.055, 0.055);
    final rotY = (effectiveTilt.dx * 0.045).clamp(-0.055, 0.055);
    final transform = Matrix4.identity()
      ..setEntry(3, 2, 0.001)
      ..rotateX(rotX)
      ..rotateY(rotY);

    return LayoutBuilder(
      builder: (context, constraints) {
        return Listener(
          onPointerMove: (event) => _onPointerMove(
            event,
            Size(
              constraints.maxWidth.isFinite ? constraints.maxWidth : 340,
              constraints.maxHeight.isFinite ? constraints.maxHeight : 220,
            ),
          ),
          onPointerUp: (_) {
            if (_tilt != Offset.zero) {
              setState(() => _tilt = Offset.zero);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            transformAlignment: Alignment.center,
            transform: transform,
            child: card,
          ),
        );
      },
    );
  }
}

class _PrismDispersionBorderPainter extends CustomPainter {
  const new({required this.radius, required this.angle, required this.alpha});

  final double radius;
  final double angle;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.6),
      Radius.circular(radius),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = SweepGradient(
        colors: [
          const Color(0xFFA78BFA).withValues(alpha: alpha),
          Colors.transparent,
          const Color(0xFF22D3EE).withValues(alpha: alpha),
          Colors.transparent,
          const Color(0xFFEC4899).withValues(alpha: alpha * 0.72),
          const Color(0xFFA78BFA).withValues(alpha: alpha),
        ],
        stops: const [0.0, 0.28, 0.50, 0.72, 0.88, 1.0],
        transform: GradientRotation(angle - math.pi / 4),
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_PrismDispersionBorderPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.angle != angle ||
      oldDelegate.alpha != alpha;
}
