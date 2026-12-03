import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/tokens.dart';

/// Tactile press-squish micro-interaction replacing flat tap wrappers.
class PressSquish extends StatefulWidget {
  /// Creates a [PressSquish].
  const new({
    required this.child,
    super.key,
    this.onTap,
    this.onLongPress,
    this.scaleDown = 0.965,
    this.enableHaptic = false,
  });

  /// Tap callback.
  final VoidCallback? onTap;

  /// Long-press callback.
  final VoidCallback? onLongPress;

  /// Pressed scale factor (`CalmLevel.still` stays `1.0`).
  final double scaleDown;

  /// Whether to emit a subtle selection click on tap down.
  final bool enableHaptic;

  /// Child widget to animate.
  final Widget child;

  @override
  State<PressSquish> createState() => _PressSquishState();
}

class _PressSquishState extends State<PressSquish> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final calm =
        Theme.of(context).extension<VoxMotionTheme>()?.calmLevel ??
        CalmLevel.full;
    final interactive = widget.onTap != null || widget.onLongPress != null;
    final targetScale = calm == CalmLevel.still || !interactive
        ? 1.0
        : _pressed
        ? widget.scaleDown
        : _hovered
        ? 1.012
        : 1.0;

    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: interactive ? (_) => setState(() => _hovered = true) : null,
      onExit: interactive
          ? (_) {
              if (_hovered) setState(() => _hovered = false);
            }
          : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: !interactive
            ? null
            : (_) {
                setState(() => _pressed = true);
                if (widget.enableHaptic && !kIsWeb) {
                  unawaited(HapticFeedback.selectionClick());
                }
              },
        onTapCancel: () {
          if (_pressed) setState(() => _pressed = false);
        },
        onTapUp: (_) {
          if (_pressed) setState(() => _pressed = false);
        },
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: targetScale,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}
