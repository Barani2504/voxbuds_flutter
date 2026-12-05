import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/drop_bus.dart';
import 'package:vox_motion/src/motion_level.dart';
import 'package:vox_motion/src/tokens.dart';

/// Drop-to-Send overlay using a bounded `CustomPainter` metaball pass
/// (`saveLayer` scoped tightly to the droplet path, never full-screen) +
/// `ColorFilter.matrix` alpha threshold with squash-and-stretch droplet physics
/// and landing haptics matching React `DropLayer.tsx`.
class DropLayer extends ConsumerStatefulWidget {
  /// Creates a [DropLayer] wrapping [child].
  const new({required this.child, super.key});

  /// Subtree rendered beneath the droplet overlay.
  final Widget child;

  @override
  ConsumerState<DropLayer> createState() => _DropLayerState();
}

class _DropLayerState extends ConsumerState<DropLayer>
    with TickerProviderStateMixin {
  final GlobalKey _layerKey = GlobalKey(debugLabel: 'dropLayerRoot');
  final List<_ActiveDrop> _drops = <_ActiveDrop>[];
  final List<_LandingRipple> _ripples = <_LandingRipple>[];
  VoidCallback? _unsubscribe;

  @override
  void initState() {
    super.initState();
    _unsubscribe = ref.read(dropBusProvider).onDrop(_handleDrop);
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    for (final d in _drops) {
      d.controller.dispose();
    }
    for (final r in _ripples) {
      r.controller.dispose();
    }
    super.dispose();
  }

  Offset? _centerInLayer(GlobalKey key) {
    final layerBox = _layerKey.currentContext?.findRenderObject() as RenderBox?;
    final targetBox = key.currentContext?.findRenderObject() as RenderBox?;
    if (layerBox == null ||
        targetBox == null ||
        !layerBox.attached ||
        !targetBox.attached) {
      return null;
    }
    final globalCenter = targetBox.localToGlobal(
      targetBox.size.center(Offset.zero),
    );
    return layerBox.globalToLocal(globalCenter);
  }

  void _handleDrop(DropRequest request) {
    final motion = ref.read(motionLevelProvider);
    if (motion.isStill) {
      request.onLand?.call();
      return;
    }

    final from = _centerInLayer(request.fromKey);
    final to = _centerInLayer(request.toKey);
    if (from == null || to == null) {
      request.onLand?.call();
      return;
    }

    if (request.fromOrb) {
      ref.read(dropBusProvider).emitOrb(OrbDropReaction.squeeze);
    }

    final arcDuration = Duration(
      milliseconds: (560 * motion.mood.tempoMultiplier).round().clamp(280, 640),
    );
    final controller = AnimationController(vsync: this, duration: arcDuration);

    final drop = _ActiveDrop(
      from: from,
      to: to,
      color: request.color,
      controller: controller,
      toOrb: request.toOrb,
    );

    setState(() => _drops.add(drop));

    controller
      ..addStatusListener((status) {
        if (status != AnimationStatus.completed || !mounted) return;
        unawaited(HapticFeedback.selectionClick());
        request.onLand?.call();
        if (request.toOrb) {
          ref.read(dropBusProvider).emitOrb(OrbDropReaction.gulp);
        }
        _spawnRipple(to, request.color);
        setState(() {
          _drops.remove(drop);
        });
        drop.controller.dispose();
      })
      ..forward();
  }

  void _spawnRipple(Offset center, Color color) {
    final controller = AnimationController(
      vsync: this,
      duration: VoxMotionDurations.expressive,
    );
    final ripple = _LandingRipple(
      center: center,
      color: color,
      controller: controller,
    );
    setState(() => _ripples.add(ripple));
    controller.addStatusListener((status) {
      if (status != AnimationStatus.completed || !mounted) return;
      setState(() => _ripples.remove(ripple));
      controller.dispose();
    });
    controller.forward();
  }

  @override
  Widget build(BuildContext context) {
    final animations = <Listenable>[
      for (final d in _drops) d.controller,
      for (final r in _ripples) r.controller,
    ];

    return Stack(
      key: _layerKey,
      fit: StackFit.expand,
      children: [
        widget.child,
        if (animations.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: Listenable.merge(animations),
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _DropMetaballPainter(
                        drops: _drops,
                        ripples: _ripples,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ActiveDrop {
  new({
    required this.from,
    required this.to,
    required this.color,
    required this.controller,
    required this.toOrb,
  });

  final Offset from;
  final Offset to;
  final Color color;
  final AnimationController controller;
  final bool toOrb;
}

class _LandingRipple {
  new({required this.center, required this.color, required this.controller});

  final Offset center;
  final Color color;
  final AnimationController controller;
}

class _DropMetaballPainter extends CustomPainter {
  new({required this.drops, required this.ripples});

  final List<_ActiveDrop> drops;
  final List<_LandingRipple> ripples;

  static const ColorFilter _gooThreshold = ColorFilter.matrix(<double>[
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    0,
    22,
    -10 * 255,
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    for (final drop in drops) {
      _paintDrop(canvas, drop);
    }
    for (final ripple in ripples) {
      _paintRipple(canvas, ripple);
    }
  }

  void _paintDrop(Canvas canvas, _ActiveDrop d) {
    final t = d.controller.value;
    final a = d.from;
    final b = d.to;

    final dist = (b - a).distance;
    final lift = math.max<double>(70, dist * 0.45);
    final control = Offset(
      a.dx + (b.dx - a.dx) * 0.52,
      math.min(a.dy, b.dy) - lift,
    );

    final arcT = VoxMotionCurves.easeInOut.transform(t);
    final inv = 1.0 - arcT;
    final pos = Offset(
      inv * inv * a.dx + 2 * inv * arcT * control.dx + arcT * arcT * b.dx,
      inv * inv * a.dy + 2 * inv * arcT * control.dy + arcT * arcT * b.dy,
    );

    final sourceRadius = t < 0.35 ? 24.0 * (0.5 + (t / 0.35) * 0.55) : 0.0;
    final puddleRadius = t > 0.72 ? 18.0 * ((t - 0.72) / 0.28) : 0.0;
    final stretchX = t < 0.5 ? (0.6 + t * 0.8) : (1.0 + (t - 0.5) * 0.7);
    final stretchY = t < 0.5 ? (0.6 + t * 1.1) : (1.15 - (t - 0.5) * 1.1);

    final minX = math.min(a.dx, math.min(b.dx, pos.dx)) - 48;
    final minY = math.min(a.dy, math.min(b.dy, pos.dy)) - 48;
    final maxX = math.max(a.dx, math.max(b.dx, pos.dx)) + 48;
    final maxY = math.max(a.dy, math.max(b.dy, pos.dy)) + 48;
    final bounds = Rect.fromLTRB(minX, minY, maxX, maxY);

    final layerPaint = Paint()..colorFilter = _gooThreshold;
    final blobPaint = Paint()
      ..color = d.color
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 7);

    canvas.saveLayer(bounds, layerPaint);
    if (sourceRadius > 1) {
      canvas.drawCircle(a, sourceRadius, blobPaint);
    }
    canvas.drawOval(
      Rect.fromCenter(center: pos, width: 24 * stretchX, height: 24 * stretchY),
      blobPaint,
    );
    if (puddleRadius > 1) {
      canvas.drawCircle(b, puddleRadius, blobPaint);
    }
    canvas.restore();
  }

  void _paintRipple(Canvas canvas, _LandingRipple r) {
    final eased = VoxMotionCurves.easeOut.transform(r.controller.value);
    final radius = 12.0 + eased * 32.0;
    final opacity = (0.70 * (1.0 - eased)).clamp(0.0, 1.0);
    if (opacity <= 0.01) return;

    final paint = Paint()
      ..color = r.color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawCircle(r.center, radius, paint);
  }

  @override
  bool shouldRepaint(_DropMetaballPainter oldDelegate) => true;
}
