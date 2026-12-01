import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/motion_level.dart';
import 'package:vox_motion/src/tokens.dart';

/// Opens a Context Portal using an `OverlayEntry` that tweens an `RRect` clip
/// from [sourceKey]'s global rect to full screen, and collapses back into it
/// on close or downward swipe.
///
/// In [CalmLevel.still], performs a clean opacity crossfade.
OverlayEntry showContextPortal({
  required BuildContext context,
  required GlobalKey sourceKey,
  required Widget Function(VoidCallback close) builder,
  double sourceRadius = 12,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final sourceBox = sourceKey.currentContext?.findRenderObject() as RenderBox?;
  Rect? sourceRect;
  if (sourceBox != null && sourceBox.attached) {
    final origin = sourceBox.localToGlobal(Offset.zero);
    sourceRect = origin & sourceBox.size;
  }

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _ContextPortalOverlay(
      sourceRect: sourceRect,
      sourceRadius: sourceRadius,
      onRemoved: () {
        if (entry.mounted) entry.remove();
      },
      builder: builder,
    ),
  );
  overlay.insert(entry);
  return entry;
}

class _ContextPortalOverlay extends ConsumerStatefulWidget {
  const new({
    required this.sourceRect,
    required this.sourceRadius,
    required this.onRemoved,
    required this.builder,
  });

  final Rect? sourceRect;
  final double sourceRadius;
  final VoidCallback onRemoved;
  final Widget Function(VoidCallback close) builder;

  @override
  ConsumerState<_ContextPortalOverlay> createState() =>
      _ContextPortalOverlayState();
}

class _ContextPortalOverlayState extends ConsumerState<_ContextPortalOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _dragOffsetY = 0;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    final motion = ref.read(motionLevelProvider);
    _controller = AnimationController(
      vsync: this,
      duration: motion.duration(VoxMotionDurations.expressive),
    )..forward();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    final motion = ref.read(motionLevelProvider);
    _controller.duration = motion.duration(VoxMotionDurations.expressive);
    await _controller.reverse();
    widget.onRemoved();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = ref.watch(motionLevelProvider);
    final screenSize = MediaQuery.sizeOf(context);
    final fullRect = Offset.zero & screenSize;
    final startRect =
        widget.sourceRect ??
        Rect.fromCenter(
          center: fullRect.center,
          width: fullRect.width * 0.65,
          height: fullRect.height * 0.35,
        );
    final surface = Theme.of(context).scaffoldBackgroundColor;

    return GestureDetector(
      onVerticalDragUpdate: motion.isStill
          ? null
          : (details) {
              setState(() {
                _dragOffsetY = (_dragOffsetY + details.delta.dy).clamp(
                  0.0,
                  260.0,
                );
              });
            },
      onVerticalDragEnd: motion.isStill
          ? null
          : (details) {
              if (_dragOffsetY > 90 ||
                  details.velocity.pixelsPerSecond.dy > 600) {
                unawaited(_close());
              } else {
                setState(() => _dragOffsetY = 0);
              }
            },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = VoxMotionCurves.easeInOut.transform(_controller.value);
          if (motion.isStill) {
            return Opacity(
              opacity: t,
              child: ColoredBox(color: surface, child: child),
            );
          }

          final rect = Rect.lerp(startRect, fullRect, t)!;
          final radius = ui.lerpDouble(widget.sourceRadius, 0, t)!;
          final dragShift = Offset(0, _dragOffsetY);

          return Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.35 * t),
                ),
              ),
              Positioned.fromRect(
                rect: rect.shift(dragShift),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: ColoredBox(
                    color: surface,
                    child: Opacity(
                      opacity: ((t - 0.15) / 0.85).clamp(0.0, 1.0),
                      child: child,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: widget.builder(_close),
      ),
    );
  }
}
