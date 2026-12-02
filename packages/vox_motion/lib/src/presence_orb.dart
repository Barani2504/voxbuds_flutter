import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/beat_clock.dart';
import 'package:vox_motion/src/motion_level.dart';
import 'package:vox_motion/src/test_env_stub.dart'
    if (dart.library.io) 'package:vox_motion/src/test_env_io.dart';
import 'package:vox_motion/src/tokens.dart';

/// Geometric crew glyph kinds so color is never the sole identity signal.
enum PresenceGlyph {
  /// Concentric ring mark.
  ring,

  /// Rotated diamond mark.
  diamond,

  /// Upward triangle mark.
  triangle,

  /// Crisp frame square mark.
  square,

  /// Six-sided hexagon mark.
  hexagon,

  /// Four-point star mark.
  star,

  /// Horizontal bar mark.
  bar,

  /// Half arch mark.
  arch,
}

/// Presence Drift orb for live sessions and room headers.
///
/// Mirrors React `Avatar` + `PresenceOrb`: 145-degree gradient fill, clean dark
/// initials, optional speaking glow halo, one-shot `pulse` surge ring, and
/// BeatClock lean inside live rooms.
class PresenceOrb extends ConsumerStatefulWidget {
  /// Creates a [PresenceOrb].
  const new({
    required this.name,
    required this.crewColor,
    required this.labelColor,
    super.key,
    this.glyph = PresenceGlyph.ring,
    this.size = 44,
    this.pulse = 0,
    this.speaking = false,
    this.leanRadians = -math.pi / 2,
    this.seed = 0,
    this.liveAmbientEnabled = true,
    this.showGlyph = false,
    this.badge,
  });

  /// Member display name (used for initials and TalkBack semantics).
  final String name;

  /// Deterministic crew color.
  final Color crewColor;

  /// High-contrast label color (`Ink` or `white`) computed for [crewColor].
  final Color labelColor;

  /// Secondary non-color identity glyph (shown only when [showGlyph] is true).
  final PresenceGlyph glyph;

  /// Diameter in logical pixels.
  final double size;

  /// Increment on reaction or speech to trigger a one-shot surge.
  final int pulse;

  /// Shows a glowing crew-color speaking halo when `true`.
  final bool speaking;

  /// Direction toward the stage in radians.
  final double leanRadians;

  /// Deterministic seed staggering drift phase across members.
  final int seed;

  /// Enables ambient drift and BeatClock lean (true only inside live rooms).
  final bool liveAmbientEnabled;

  /// Whether to render the subtle top-right crew glyph badge inside the orb.
  final bool showGlyph;

  /// Optional small badge anchored at bottom-right (e.g., `AUX`).
  final Widget? badge;

  @override
  ConsumerState<PresenceOrb> createState() => _PresenceOrbState();
}

class _PresenceOrbState extends ConsumerState<PresenceOrb>
    with TickerProviderStateMixin {
  late final AnimationController _driftController;
  late final AnimationController _surgeController;
  late final AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    final periodMs = 5200 + (widget.seed.abs() % 5) * 900;
    _driftController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: periodMs),
    );
    _surgeController = AnimationController(
      vsync: this,
      duration: VoxMotionDurations.expressive,
    );
    _glowController = AnimationController(
      vsync: this,
      duration: VoxMotionDurations.hero,
    );
  }

  @override
  void didUpdateWidget(PresenceOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulse > oldWidget.pulse && widget.pulse > 0) {
      final motion = ref.read(motionLevelProvider);
      if (!motion.isStill) {
        _surgeController
          ..duration = motion.duration(VoxMotionDurations.expressive)
          ..forward(from: 0);
        _glowController
          ..duration = motion.duration(VoxMotionDurations.hero)
          ..forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _driftController.dispose();
    _surgeController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = ref.watch(motionLevelProvider);
    final beatSource = ref.watch(beatSourceProvider);
    final clock = BeatClockScope.maybeOf(context);
    final ambientOn =
        !isFlutterTestEnv &&
        widget.liveAmbientEnabled &&
        motion.isFull &&
        beatSource.playing;

    if (ambientOn) {
      if (!_driftController.isAnimating) {
        _driftController.repeat();
      }
    } else {
      if (_driftController.isAnimating) {
        _driftController.stop();
      }
    }

    final initials = widget.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    final lx = math.cos(widget.leanRadians);
    final ly = math.sin(widget.leanRadians);
    final gradientEnd = Color.lerp(widget.crewColor, Colors.white, 0.45)!;

    return Semantics(
      label: widget.speaking ? '${widget.name}, speaking' : widget.name,
      child: RepaintBoundary(
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: Listenable.merge([
              _driftController,
              _surgeController,
              _glowController,
              ?clock,
            ]),
            builder: (context, child) {
              var dx = 0.0;
              var dy = 0.0;
              var scale = 1.0;

              if (ambientOn) {
                final phase =
                    (_driftController.value + (widget.seed % 7) * 0.14) *
                    math.pi *
                    2;
                dx += math.sin(phase) * 1.5;
                dy += math.cos(phase) * 2.5;
                final beat = clock?.value.beat ?? 0.0;
                dx += lx * beat * 3.0;
                dy += ly * beat * 3.0;
                scale += beat * BeatMath.maxScaleBoost;
              }

              if (_surgeController.isAnimating && !motion.isStill) {
                final t = VoxMotionCurves.easeOut.transform(
                  _surgeController.value,
                );
                final envelope = math.sin(t * math.pi);
                dx += lx * envelope * 7.0;
                dy += ly * envelope * 7.0;
                scale += envelope * 0.12;
              }

              final pulseAlpha = _glowController.isAnimating
                  ? (1.0 - _glowController.value).clamp(0.0, 1.0) * 0.85
                  : 0.0;

              return Transform.translate(
                offset: Offset(dx, dy),
                child: Transform.scale(
                  scale: scale,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (pulseAlpha > 0.01)
                        Positioned.fill(
                          child: Transform.scale(
                            scale: 1.18,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: widget.crewColor.withValues(
                                      alpha: pulseAlpha,
                                    ),
                                    blurRadius: 18,
                                    spreadRadius: 3,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ?child,
                    ],
                  ),
                ),
              );
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (widget.speaking)
                  Positioned.fill(
                    child: Transform.scale(
                      scale: 1.14,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: widget.crewColor,
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: widget.crewColor.withValues(alpha: 0.65),
                              blurRadius: 14,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [widget.crewColor, gradientEnd],
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (widget.showGlyph)
                          Positioned(
                            top: widget.size * 0.12,
                            right: widget.size * 0.12,
                            child: CustomPaint(
                              size: Size.square(widget.size * 0.22),
                              painter: _GlyphPainter(
                                glyph: widget.glyph,
                                color: const Color(0xFF0B0B12)
                                    .withValues(alpha: 0.72),
                              ),
                            ),
                          ),
                        Text(
                          initials,
                          style: TextStyle(
                            color: const Color(0xFF0B0B12),
                            fontSize: widget.size * 0.38,
                            fontWeight: FontWeight.w600,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (widget.badge != null)
                  Positioned(right: -4, bottom: -4, child: widget.badge!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  new({required this.glyph, required this.color});

  final PresenceGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.42;

    switch (glyph) {
      case PresenceGlyph.ring:
        canvas.drawCircle(c, r, stroke);
      case PresenceGlyph.diamond:
        final p = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r, c.dy)
          ..close();
        canvas.drawPath(p, fill);
      case PresenceGlyph.triangle:
        final p = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy + r * 0.85)
          ..lineTo(c.dx - r, c.dy + r * 0.85)
          ..close();
        canvas.drawPath(p, fill);
      case PresenceGlyph.square:
        canvas.drawRect(
          Rect.fromCenter(center: c, width: r * 1.6, height: r * 1.6),
          stroke,
        );
      case PresenceGlyph.hexagon:
        final p = Path();
        for (var i = 0; i < 6; i++) {
          final a = (i * math.pi / 3) - math.pi / 6;
          final pt = Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r);
          if (i == 0) {
            p.moveTo(pt.dx, pt.dy);
          } else {
            p.lineTo(pt.dx, pt.dy);
          }
        }
        p.close();
        canvas.drawPath(p, stroke);
      case PresenceGlyph.star:
        final p = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r * 0.35, c.dy - r * 0.35)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx + r * 0.35, c.dy + r * 0.35)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r * 0.35, c.dy + r * 0.35)
          ..lineTo(c.dx - r, c.dy)
          ..lineTo(c.dx - r * 0.35, c.dy - r * 0.35)
          ..close();
        canvas.drawPath(p, fill);
      case PresenceGlyph.bar:
        canvas.drawLine(
          Offset(c.dx - r, c.dy),
          Offset(c.dx + r, c.dy),
          stroke..strokeWidth = 2.0,
        );
      case PresenceGlyph.arch:
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          math.pi,
          math.pi,
          false,
          stroke,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
