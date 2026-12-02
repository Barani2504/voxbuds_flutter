import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/test_env_stub.dart'
    if (dart.library.io) 'package:vox_motion/src/test_env_io.dart';
import 'package:vox_motion/src/tokens.dart';

/// Slow-drifting 3-orb Aurora gradient wash behind Midnight Violet Glass and
/// Lavender Mist screens.
///
/// Renders Violet (`#7C3AED`), Magenta (`#EC4899`), and Cyan (`#22D3EE`)
/// radial glow orbs on a dark `#0B0B12` or light `#F4F1FF` base. When
/// [tintColor] is supplied (e.g., dominant album art color on NowPlaying), it
/// blends 60% toward Violet `#7C3AED` so screens remain cohesive on-brand.
class AuroraBackdrop extends StatefulWidget {
  /// Creates an [AuroraBackdrop].
  const new({
    required this.child,
    super.key,
    this.tintColor,
    this.calmLevel,
    this.isDark,
  });

  /// Foreground screen content rendered above the aurora wash.
  final Widget child;

  /// Optional dominant art tint blended 60% with `#7C3AED`.
  final Color? tintColor;

  /// Optional explicit calm level overriding `VoxMotionTheme.calmLevel`.
  final CalmLevel? calmLevel;

  /// Optional explicit dark/light mode override.
  final bool? isDark;

  @override
  State<AuroraBackdrop> createState() => _AuroraBackdropState();
}

class _AuroraBackdropState extends State<AuroraBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 26),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(AuroraBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.calmLevel != widget.calmLevel) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final themeCalm = Theme.of(context).extension<VoxMotionTheme>()?.calmLevel;
    final calm = widget.calmLevel ?? themeCalm ?? CalmLevel.full;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final inFlutterTest = isFlutterTestEnv;

    if (calm == CalmLevel.still || disableAnimations || inFlutterTest) {
      _controller
        ..stop()
        ..value = 0.22;
    } else {
      if (!_controller.isAnimating) {
        _controller.repeat();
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
    final dark =
        widget.isDark ?? (Theme.of(context).brightness == Brightness.dark);
    final themeCalm = Theme.of(context).extension<VoxMotionTheme>()?.calmLevel;
    final calm = widget.calmLevel ?? themeCalm ?? CalmLevel.full;
    final driftAmp = calm == CalmLevel.still
        ? 0.0
        : calm == CalmLevel.gentle
        ? 0.035
        : 0.085;

    const violetBase = Color(0xFF7C3AED);
    final primaryOrb = widget.tintColor == null
        ? violetBase
        : Color.lerp(widget.tintColor, violetBase, 0.60)!;

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                painter: _AuroraOrbsPainter(
                  phase: _controller.value * math.pi * 2,
                  driftAmplitude: driftAmp,
                  primaryColor: primaryOrb,
                  isDark: dark,
                ),
                child: const SizedBox.expand(),
              );
            },
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AuroraOrbsPainter extends CustomPainter {
  const new({
    required this.phase,
    required this.driftAmplitude,
    required this.primaryColor,
    required this.isDark,
  });

  final double phase;
  final double driftAmplitude;
  final Color primaryColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgColor = isDark ? const Color(0xFF0B0B12) : const Color(0xFFF4F1FF);
    final secondaryBg = isDark
        ? const Color(0xFF0C0A24)
        : const Color(0xFFEBE4FF);

    final topColor = isDark ? const Color(0xFF07070D) : bgColor;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, secondaryBg, bgColor],
          stops: const [0.0, 0.42, 1.0],
        ).createShader(rect),
    );

    final shortest = size.shortestSide;
    // Orb 1: Violet (or art-tinted violet) 35% dark / 18% light
    _drawOrb(
      canvas: canvas,
      size: size,
      center: Offset(
        size.width * (0.22 + math.sin(phase) * driftAmplitude),
        size.height * (0.16 + math.cos(phase * 0.8) * driftAmplitude),
      ),
      radius: shortest * 0.78,
      color: primaryColor.withValues(alpha: isDark ? 0.35 : 0.16),
    );

    // Orb 2: Magenta #EC4899 18% dark / 11% light
    _drawOrb(
      canvas: canvas,
      size: size,
      center: Offset(
        size.width * (0.86 + math.cos(phase * 0.7 + 1.4) * driftAmplitude),
        size.height * (0.44 + math.sin(phase * 0.9 + 0.6) * driftAmplitude),
      ),
      radius: shortest * 0.66,
      color: const Color(0xFFEC4899).withValues(alpha: isDark ? 0.18 : 0.11),
    );

    // Orb 3: Cyan #22D3EE 10% dark / 9% light
    _drawOrb(
      canvas: canvas,
      size: size,
      center: Offset(
        size.width * (0.36 + math.sin(phase * 0.6 + 2.8) * driftAmplitude),
        size.height * (0.86 + math.cos(phase * 0.5 + 1.9) * driftAmplitude),
      ),
      radius: shortest * 0.62,
      color: const Color(0xFF22D3EE).withValues(alpha: isDark ? 0.11 : 0.09),
    );
  }

  void _drawOrb({
    required Canvas canvas,
    required Size size,
    required Offset center,
    required double radius,
    required Color color,
  }) {
    final orbRect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color,
          color.withValues(alpha: color.a * 0.42),
          color.withValues(alpha: 0),
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(orbRect);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(_AuroraOrbsPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.driftAmplitude != driftAmplitude ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.isDark != isDark;
}
