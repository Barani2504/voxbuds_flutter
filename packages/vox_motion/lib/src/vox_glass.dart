import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Frosted Midnight Violet Glass panel matching Tailwind `.glass` and
/// `bg-black/45` / `bg-white/10` / `bg-surface/84` recipes with a 1px
/// specular gradient border, top inner gloss, and subtle micro-noise grain.
class VoxGlass extends StatelessWidget {
  /// Standard frosted glass card (`sigma 22`, `radius 24`).
  const new({
    required this.child,
    super.key,
    this.borderRadius = 24,
    this.blurSigma = 22,
    this.tintColor,
    this.scrimOpacity = 0.0,
    this.glowColor,
    this.padding,
    this.showBorder = true,
    this.showGloss = true,
    this.showGrain = true,
    this.darkOverlay = false,
  });

  /// Compact blurred pill (`sigma 12`, `radius 999`).
  const new pill({
    required this.child,
    super.key,
    this.borderRadius = 999,
    this.blurSigma = 12,
    this.tintColor,
    this.scrimOpacity = 0.0,
    this.glowColor,
    this.padding,
    this.showBorder = true,
    this.showGloss = true,
    this.showGrain = false,
    this.darkOverlay = true,
  });

  /// Surface-toned panel (`sigma 24`, e.g., sheets, headers, bottom bar).
  const new surface({
    required this.child,
    super.key,
    this.borderRadius = 24,
    this.blurSigma = 24,
    this.tintColor,
    this.scrimOpacity = 0.62,
    this.glowColor,
    this.padding,
    this.showBorder = true,
    this.showGloss = true,
    this.showGrain = true,
    this.darkOverlay = false,
  });

  /// Text-bearing card over bright aurora/album-art backdrops (>= 55% bg scrim,
  /// tuned to 78% so secondary/muted copy clears WCAG AA over lightest cover art).
  const new readable({
    required this.child,
    super.key,
    this.borderRadius = 26,
    this.blurSigma = 24,
    this.tintColor,
    this.scrimOpacity = 0.78,
    this.glowColor,
    this.padding,
    this.showBorder = true,
    this.showGloss = true,
    this.showGrain = true,
    this.darkOverlay = false,
  });

  /// Content laid out inside the glass panel.
  final Widget child;

  /// Rounded corner radius (typically 24-28 for cards, 999 for pills).
  final double borderRadius;

  /// Gaussian backdrop blur sigma (20-28 for surfaces, 12 for pills).
  final double blurSigma;

  /// Optional custom tint replacing the default violet-frosted glass wash.
  final Color? tintColor;

  /// Optional readability background scrim opacity (`0..1`) over bright art/orbs.
  final double scrimOpacity;

  /// Optional soft colored glow behind the card (blur 24, ~35% alpha).
  final Color? glowColor;

  /// Inner padding around [child].
  final EdgeInsetsGeometry? padding;

  /// Renders the 1px specular border gradient (`white 24%` -> `white 4%`).
  final bool showBorder;

  /// Renders the top 50% gloss highlight (`white 18%` -> transparent).
  final bool showGloss;

  /// Renders a subtle 2.5% grain pattern to prevent gradient banding.
  final bool showGrain;

  /// Uses dark `black 45%` backdrop tint (matching Tailwind `bg-black/45`).
  final bool darkOverlay;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);
    final bgScrimColor = isDark
        ? const Color(0xFF0B0B12)
        : const Color(0xFFF4F1FF);

    final baseFill =
        tintColor ??
        (darkOverlay
            ? (isDark
                  ? Colors.black.withValues(alpha: 0.45)
                  : const Color(0xFFF4F1FF).withValues(alpha: 0.80))
            : isDark
            ? Color.alphaBlend(
                const Color(0xFF7C3AED).withValues(alpha: 0.06),
                Colors.white.withValues(alpha: 0.08),
              )
            : Color.alphaBlend(
                const Color(0xFF7C3AED).withValues(alpha: 0.08),
                Colors.white.withValues(alpha: 0.62),
              ));

    final effectiveFill = scrimOpacity > 0
        ? Color.alphaBlend(
            baseFill,
            bgScrimColor.withValues(alpha: scrimOpacity),
          )
        : baseFill;

    Widget inner = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: ColoredBox(
          color: effectiveFill,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              if (padding != null)
                Padding(padding: padding!, child: child)
              else
                child,
              if (showGloss)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.center,
                          colors: [
                            Colors.white.withValues(
                              alpha: isDark ? 0.16 : 0.42,
                            ),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (showGrain)
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _MicroGrainPainter(isDark: isDark),
                      ),
                    ),
                  ),
                ),
              if (showBorder)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _GradientBorderPainter(
                        radius: borderRadius,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (glowColor != null) {
      inner = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: glowColor!.withValues(alpha: 0.35),
              blurRadius: 24,
              spreadRadius: -2,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: inner,
      );
    }

    return inner;
  }
}

class _GradientBorderPainter extends CustomPainter {
  const new({required this.radius, required this.isDark});

  final double radius;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(radius),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.24),
                Colors.white.withValues(alpha: 0.08),
                Colors.white.withValues(alpha: 0.04),
              ]
            : [
                Colors.white.withValues(alpha: 0.85),
                const Color(0xFF7C3AED).withValues(alpha: 0.18),
                const Color(0xFF7C3AED).withValues(alpha: 0.08),
              ],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_GradientBorderPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.isDark != isDark;
}

class _MicroGrainPainter extends CustomPainter {
  const new({required this.isDark});

  final bool isDark;

  static final List<Offset> _dots = _buildUnitDots();

  static List<Offset> _buildUnitDots() {
    final rand = math.Random(1337);
    return List<Offset>.generate(
      72,
      (_) => Offset(rand.nextDouble(), rand.nextDouble()),
      growable: false,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final lightPaint = Paint()
      ..color = Colors.white.withValues(alpha: isDark ? 0.025 : 0.03)
      ..strokeWidth = 1.1;
    final darkPaint = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.025 : 0.02)
      ..strokeWidth = 1.1;

    for (var i = 0; i < _dots.length; i++) {
      final dot = Offset(_dots[i].dx * size.width, _dots[i].dy * size.height);
      canvas.drawCircle(dot, 0.7, i.isEven ? lightPaint : darkPaint);
    }
  }

  @override
  bool shouldRepaint(_MicroGrainPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
