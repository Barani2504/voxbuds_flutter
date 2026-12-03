import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_type.dart';

/// Shared `sensors_plus` normalized accelerometer tilt stream wrapped so headless
/// tests and devices without sensors degrade safely without errors.
Stream<Offset>? createSafeTiltStream() {
  if (isFlutterTestEnv) {
    return null;
  }
  try {
    return accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval)
        .map((event) {
          final nx = (-event.x / 6.0).clamp(-1.0, 1.0);
          final ny = ((event.y - 4.0) / 6.0).clamp(-1.0, 1.0);
          return Offset(nx, ny);
        })
        .handleError((_) {});
  } on Object catch (_) {
    return null;
  }
}

/// Custom-painted VoxBuds headphone waveform mark ported directly from
/// React `Art.tsx` (`Logo`) with the 3-stop `#7C3AED -> #EC4899 -> #22D3EE`
/// gradient and soft violet glow.
class VoxHeadphoneLogo extends StatelessWidget {
  /// Creates a [VoxHeadphoneLogo].
  const new({super.key, this.size = 34, this.showWordmark = false});

  /// Mark width/height in logical pixels.
  final double size;

  /// Whether to render the `'VoxBuds'` wordmark next to the headphone icon.
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final type = context.voxType;

    final mark = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: VoxPalette.violet.withValues(alpha: 0.35),
            blurRadius: 18,
            spreadRadius: -4,
          ),
        ],
      ),
      child: CustomPaint(
        size: Size.square(size),
        painter: _HeadphoneMarkPainter(),
      ),
    );

    if (!showWordmark) return mark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 9),
        RichText(
          text: TextSpan(
            style: type.title.copyWith(
              fontSize: size * 0.64,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
            children: [
              const TextSpan(text: 'Vox'),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: VoxGradientText(
                  'Buds',
                  style: type.title.copyWith(
                    fontSize: size * 0.64,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeadphoneMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 40.0;
    final scaleY = size.height / 40.0;
    final rect = Offset.zero & size;
    final shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: VoxPalette.auroraCyanStops,
      stops: [0.0, 0.55, 1.0],
    ).createShader(rect);

    canvas
      ..save()
      ..scale(scaleX, scaleY);

    final arcPath = Path()
      ..moveTo(6.5, 25)
      ..lineTo(6.5, 20)
      ..arcToPoint(const Offset(33.5, 20), radius: const Radius.circular(13.5))
      ..lineTo(33.5, 25);

    canvas.drawPath(
      arcPath,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round,
    );

    const bars = [6.0, 11.0, 16.0, 11.0, 7.0];
    for (var i = 0; i < bars.length; i++) {
      final h = bars[i];
      final opacity = (i == 0 || i == 4) ? 0.55 : 1.0;
      final barPaint = Paint()
        ..shader = shader
        ..color = Colors.white.withValues(alpha: opacity);
      final leftRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(1.7 + i * 2.1, 28 - h / 2, 1.5, h),
        const Radius.circular(0.75),
      );
      final rightRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(26.7 + i * 2.1, 28 - h / 2, 1.5, h),
        const Radius.circular(0.75),
      );
      canvas
        ..drawRRect(leftRect, barPaint)
        ..drawRRect(rightRect, barPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeadphoneMarkPainter oldDelegate) => false;
}

/// Gradient text matching CSS `.vb-grad-text` (`#A78BFA -> #EC4899 -> #22D3EE`).
class VoxGradientText extends StatelessWidget {
  const new(
    this.text, {
    required this.style,
    super.key,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  final String text;
  final TextStyle style;
  final int? maxLines;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => const LinearGradient(
        colors: [VoxPalette.lavender, VoxPalette.magenta, VoxPalette.cyan],
        stops: [0.0, 0.5, 1.0],
      ).createShader(bounds),
      child: Text(
        text,
        maxLines: maxLines,
        overflow: overflow,
        style: style.copyWith(color: Colors.white),
      ),
    );
  }
}

/// Clean React `Art.tsx` `Avatar`: 145-degree gradient circle (`color` -> white
/// tint), dark `#0B0B12` initials, optional cyan online dot and ring border.
class VoxAvatar extends StatelessWidget {
  const new({
    required this.name,
    required this.color,
    super.key,
    this.size = 40,
    this.online,
    this.ring = false,
  });

  final String name;
  final Color color;
  final double size;
  final bool? online;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final tint = Color.lerp(color, Colors.white, 0.45)!;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color, tint],
                ),
                border: ring ? Border.all(color: colors.bg, width: 2) : null,
              ),
              child: Center(
                child: Text(
                  initials,
                  style: TextStyle(
                    fontFamily: 'BricolageGrotesque',
                    fontSize: size * 0.38,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF0B0B12),
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
          if (online != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: math.max<double>(9, size * 0.26),
                height: math.max<double>(9, size * 0.26),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: online! ? VoxPalette.cyan : colors.faint,
                  border: Border.all(color: colors.bg, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Primary pill CTA: 3-stop Aurora gradient + top gloss + violet glow + white
/// sentence-case text.
class VoxAuroraButton extends StatelessWidget {
  /// Creates a [VoxAuroraButton].
  const new({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.height = 48,
    this.horizontalPadding = 20,
    this.expand = false,
  });

  /// Button text label.
  final String label;

  /// Callback triggered on tap (`null` dims button).
  final VoidCallback? onPressed;

  /// Optional leading icon.
  final IconData? icon;

  /// Minimum height (48dp+ touch target).
  final double height;

  /// Horizontal padding.
  final double horizontalPadding;

  /// Stretches full available width when true.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    final pill = AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: onPressed == null ? 0.45 : 1.0,
      child: Container(
        constraints: BoxConstraints(minHeight: height),
        width: expand ? double.infinity : null,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: colors.auroraButtonGradient,
          boxShadow: [
            BoxShadow(
              color: VoxPalette.violet.withValues(alpha: 0.36),
              blurRadius: 24,
              spreadRadius: -3,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: [
                        Colors.white.withValues(alpha: 0.18),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 12,
              ),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: Colors.white),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.bodyStrong.copyWith(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: PressSquish(
        onTap: onPressed,
        enableHaptic: onPressed != null,
        child: pill,
      ),
    );
  }
}

/// Crisp high-contrast primary white-ink button matching React `bg-ink text-bg`.
class VoxInkButton extends StatelessWidget {
  const new({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.height = 48,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: PressSquish(
        onTap: onPressed,
        enableHaptic: onPressed != null,
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: colors.ink,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: colors.bg),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.bodyStrong.copyWith(color: colors.bg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Secondary frosted glass pill button.
class VoxGlassButton extends StatelessWidget {
  /// Creates a [VoxGlassButton].
  const new({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.height = 48,
    this.expand = false,
  });

  /// Button text label.
  final String label;

  /// Callback triggered on tap.
  final VoidCallback? onPressed;

  /// Optional leading icon.
  final IconData? icon;

  /// Minimum touch height.
  final double height;

  /// Stretches full width when true.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: PressSquish(
        onTap: onPressed,
        child: VoxGlass.pill(
          darkOverlay: false,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height - 24),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: colors.ink),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.bodyStrong.copyWith(color: colors.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Scrollable pill tabs matching React `Ui.tsx` (`Pills`) with smooth active
/// gradient background transition.
class VoxPills<T> extends StatelessWidget {
  const new({
    required this.items,
    required this.value,
    required this.labelOf,
    required this.onChanged,
    super.key,
    this.badgeOf,
    this.padding = EdgeInsets.zero,
  });

  final List<T> items;
  final T value;
  final String Function(T item) labelOf;
  final String? Function(T item)? badgeOf;
  final ValueChanged<T> onChanged;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final motion = context.voxMotion;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _VoxPillItem(
              label: labelOf(items[i]),
              badge: badgeOf?.call(items[i]),
              selected: items[i] == value,
              colors: colors,
              type: type,
              duration: motion.calmLevel == CalmLevel.still
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              onTap: () => onChanged(items[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _VoxPillItem extends StatelessWidget {
  const new({
    required this.label,
    required this.selected,
    required this.colors,
    required this.type,
    required this.duration,
    required this.onTap,
    this.badge,
  });

  final String label;
  final String? badge;
  final bool selected;
  final VoxColors colors;
  final VoxType type;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressSquish(
      onTap: onTap,
      child: AnimatedContainer(
        duration: duration,
        curve: VoxMotionCurves.easeOut,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: VoxPalette.auroraButtonStops,
                )
              : null,
          color: selected ? null : colors.glassFill,
          border: Border.all(
            color: selected ? Colors.transparent : colors.line,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: type.caption.copyWith(
                fontSize: 13.5,
                color: selected ? Colors.white : colors.ink,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            if (badge != null) ...[
              const SizedBox(width: 6),
              Text(
                badge!,
                style: type.caption.copyWith(
                  fontSize: 12,
                  color: selected
                      ? Colors.white.withValues(alpha: 0.85)
                      : colors.link,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Custom toggle switch matching React `Ui.tsx` (`Toggle`) with `.vb-grad`
/// active fill and animated white thumb.
class VoxToggle extends StatelessWidget {
  const new({
    required this.value,
    required this.onChanged,
    super.key,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final motion = context.voxMotion;

    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: AnimatedContainer(
            duration: motion.calmLevel == CalmLevel.still
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: VoxMotionCurves.easeOut,
            width: 48,
            height: 28,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: value
                  ? const LinearGradient(
                      colors: VoxPalette.auroraCyanStops,
                    )
                  : null,
              color: value ? null : colors.line,
            ),
            child: AnimatedAlign(
              duration: motion.calmLevel == CalmLevel.still
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: VoxMotionCurves.easeOut,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Like heart button with a 10-particle burst matching React `Motion.tsx`
/// (`HeartButton`).
class VoxHeartButton extends StatefulWidget {
  const new({
    required this.liked,
    required this.onToggle,
    super.key,
    this.size = 22,
  });

  final bool liked;
  final VoidCallback onToggle;
  final double size;

  @override
  State<VoxHeartButton> createState() => _VoxHeartButtonState();
}

class _VoxHeartButtonState extends State<VoxHeartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const List<Color> _burstColors = [
    VoxPalette.magenta,
    VoxPalette.violet,
    VoxPalette.cyan,
    VoxPalette.pink,
    VoxPalette.lavender,
    VoxPalette.amber,
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final motion = context.voxMotion;

    return Semantics(
      button: true,
      label: widget.liked ? 'Unlike' : 'Like',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!widget.liked && motion.calmLevel != CalmLevel.still) {
            _controller.forward(from: 0);
          }
          widget.onToggle();
        },
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  if (!_controller.isAnimating) return const SizedBox.shrink();
                  final t = VoxMotionCurves.easeOut.transform(_controller.value);
                  return Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      for (var i = 0; i < 10; i++)
                        Transform.translate(
                          offset: Offset(
                            math.cos((i / 10) * math.pi * 2) * 22 * t,
                            math.sin((i / 10) * math.pi * 2) * 22 * t,
                          ),
                          child: Opacity(
                            opacity: (1.0 - t).clamp(0.0, 1.0),
                            child: Transform.scale(
                              scale: 1.0 - 0.6 * t,
                              child: Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _burstColors[i % _burstColors.length],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              AnimatedScale(
                scale: widget.liked ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.elasticOut,
                child: Icon(
                  widget.liked ? Icons.favorite : Icons.favorite_border,
                  size: widget.size,
                  color: widget.liked ? VoxPalette.magenta : colors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Live 4-bar equalizer matching React `Motion.tsx` (`Equalizer`).
class VoxEqualizer extends ConsumerStatefulWidget {
  const new({
    super.key,
    this.playing = true,
    this.bars = 4,
    this.color = VoxPalette.cyan,
    this.height = 14,
  });

  final bool playing;
  final int bars;
  final Color color;
  final double height;

  @override
  ConsumerState<VoxEqualizer> createState() => _VoxEqualizerState();
}

class _VoxEqualizerState extends ConsumerState<VoxEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = ref.watch(motionLevelProvider);
    final animate =
        widget.playing && !motion.isStill && !isFlutterTestEnv;

    if (animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!animate && _controller.isAnimating) {
      _controller.stop();
    }

    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < widget.bars; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                Builder(
                  builder: (context) {
                    final factor = animate
                        ? 0.30 +
                              (math.sin(
                                        (_controller.value * 2 * math.pi) +
                                            i * 1.15,
                                      ) *
                                      0.5 +
                                  0.5) *
                                  0.70
                        : 0.35 + (i % 2) * 0.2;
                    return Container(
                      width: 3,
                      height: widget.height * factor,
                      decoration: BoxDecoration(
                        color: widget.color,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    );
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Full-width pseudo-spectrum audio visualizer matching React `Motion.tsx`
/// (`Visualizer`).
class VoxVisualizer extends ConsumerStatefulWidget {
  const new({
    required this.playing,
    super.key,
    this.count = 32,
    this.height = 40,
    this.color,
  });

  final bool playing;
  final int count;
  final double height;
  final Color? color;

  @override
  ConsumerState<VoxVisualizer> createState() => _VoxVisualizerState();
}

class _VoxVisualizerState extends ConsumerState<VoxVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = ref.watch(motionLevelProvider);
    final animate =
        widget.playing && !motion.isStill && !isFlutterTestEnv;
    if (animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!animate && _controller.isAnimating) {
      _controller.stop();
    }
    final barColor = widget.color ?? Colors.white.withValues(alpha: 0.70);

    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < widget.count; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Builder(
                      builder: (context) {
                        final base =
                            0.25 +
                            (math.sin(i * 1.7) * math.cos(i * 0.6)).abs() *
                                0.75;
                        final factor = animate
                            ? base *
                                  (0.45 +
                                      0.55 *
                                          (0.5 +
                                              0.5 *
                                                  math.sin(
                                                    _controller.value *
                                                            2 *
                                                            math.pi +
                                                        i * 0.65,
                                                  )))
                            : base * 0.35;
                        return FractionallySizedBox(
                          heightFactor: factor.clamp(0.15, 1.0),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Staggered list item entrance (40ms per item, capped) matching React
/// `Motion.tsx` (`stagger`).
class VoxStagger extends StatefulWidget {
  const new({
    required this.index,
    required this.child,
    super.key,
  });

  final int index;
  final Widget child;

  @override
  State<VoxStagger> createState() => _VoxStaggerState();
}

class _VoxStaggerState extends State<VoxStagger>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    const inTest = false;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: isFlutterTestEnv || inTest ? 1.0 : 0.0,
    );
    if (!isFlutterTestEnv) {
      final delayMs = math.min(widget.index, 8) * 40;
      if (delayMs == 0) {
        _controller.forward();
      } else {
        _delayTimer = Timer(Duration(milliseconds: delayMs), () {
          if (mounted) _controller.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = context.voxMotion;
    if (motion.calmLevel == CalmLevel.still) return widget.child;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = VoxMotionCurves.easeOut.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - t)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Animated 3-blob album-palette wash matching React `MeshBackground`.
class VoxMeshBackground extends ConsumerStatefulWidget {
  const new({
    required this.palette,
    required this.child,
    super.key,
  });

  final List<Color> palette;
  final Widget child;

  @override
  ConsumerState<VoxMeshBackground> createState() => _VoxMeshBackgroundState();
}

class _VoxMeshBackgroundState extends ConsumerState<VoxMeshBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final motion = ref.watch(motionLevelProvider);
    final animate = !motion.isStill && !isFlutterTestEnv;

    if (animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!animate && _controller.isAnimating) {
      _controller.stop();
    }

    final p = widget.palette.length >= 3
        ? widget.palette
        : [VoxPalette.violet, VoxPalette.magenta, VoxPalette.cyan];

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: colors.bg),
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return ImpellerMeshShader(
                phase: animate ? _controller.value * math.pi * 2 : 0.6,
                palette: p,
                scrimColor: colors.bg.withValues(alpha: 0.52),
              );
            },
          ),
        ),
        widget.child,
      ],
    );
  }
}

/// Impeller AOT fragment-shader mesh background wrapper loading
/// `shaders/mesh_wash.frag` via `FutureBuilder<FragmentProgram>`, falling back
/// cleanly to [_MeshBlobsPainter] `CustomPaint` while loading or on headless runners.
class ImpellerMeshShader extends StatefulWidget {
  /// Creates an [ImpellerMeshShader].
  const new({
    required this.phase,
    required this.palette,
    required this.scrimColor,
    super.key,
  });

  final double phase;
  final List<Color> palette;
  final Color scrimColor;

  @override
  State<ImpellerMeshShader> createState() => _ImpellerMeshShaderState();
}

class _ImpellerMeshShaderState extends State<ImpellerMeshShader> {
  static Future<ui.FragmentProgram?>? _programFuture;

  Future<ui.FragmentProgram?>? _resolveProgram() {
    if (isFlutterTestEnv) return null;
    return _programFuture ??= ui.FragmentProgram.fromAsset(
      'shaders/mesh_wash.frag',
    ).then<ui.FragmentProgram?>((p) => p).catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    final fallback = CustomPaint(
      painter: _MeshBlobsPainter(
        phase: widget.phase,
        palette: widget.palette,
        scrimColor: widget.scrimColor,
      ),
    );
    final future = _resolveProgram();
    if (future == null) return fallback;

    return FutureBuilder<ui.FragmentProgram?>(
      future: future,
      builder: (context, snapshot) {
        final program = snapshot.data;
        if (program == null) return fallback;
        return CustomPaint(
          painter: _ShaderMeshPainter(
            program: program,
            phase: widget.phase,
            palette: widget.palette,
            scrimColor: widget.scrimColor,
          ),
        );
      },
    );
  }
}

class _ShaderMeshPainter extends CustomPainter {
  const new({
    required this.program,
    required this.phase,
    required this.palette,
    required this.scrimColor,
  });

  final ui.FragmentProgram program;
  final double phase;
  final List<Color> palette;
  final Color scrimColor;

  @override
  void paint(Canvas canvas, Size size) {
    final p0 = palette[0];
    final p1 = palette[1];
    final p2 = palette[2];
    final shader = program.fragmentShader()
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, phase)
      ..setFloat(3, p0.r)
      ..setFloat(4, p0.g)
      ..setFloat(5, p0.b)
      ..setFloat(6, p0.a)
      ..setFloat(7, p1.r)
      ..setFloat(8, p1.g)
      ..setFloat(9, p1.b)
      ..setFloat(10, p1.a)
      ..setFloat(11, p2.r)
      ..setFloat(12, p2.g)
      ..setFloat(13, p2.b)
      ..setFloat(14, p2.a)
      ..setFloat(15, scrimColor.r)
      ..setFloat(16, scrimColor.g)
      ..setFloat(17, scrimColor.b)
      ..setFloat(18, scrimColor.a);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_ShaderMeshPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.palette != palette ||
      oldDelegate.scrimColor != scrimColor;
}

class _MeshBlobsPainter extends CustomPainter {
  const new({
    required this.phase,
    required this.palette,
    required this.scrimColor,
  });

  final double phase;
  final List<Color> palette;
  final Color scrimColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final blobs = [
      (
        palette[0],
        Offset(
          w * (0.15 + math.sin(phase) * 0.14),
          h * (0.14 + math.cos(phase * 0.8) * 0.08),
        ),
      ),
      (
        palette[1],
        Offset(
          w * (0.86 + math.cos(phase * 0.9) * 0.14),
          h * (0.42 + math.sin(phase * 1.1) * 0.10),
        ),
      ),
      (
        palette[2],
        Offset(
          w * (0.28 + math.sin(phase * 0.7 + 1.2) * 0.12),
          h * (0.86 + math.cos(phase * 0.85) * 0.09),
        ),
      ),
    ];

    for (final (color, center) in blobs) {
      final radius = w * 0.72;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: 0.45),
              color.withValues(alpha: 0.16),
              Colors.transparent,
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }
    canvas.drawRect(Offset.zero & size, Paint()..color = scrimColor);
  }

  @override
  bool shouldRepaint(_MeshBlobsPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.palette != palette ||
      oldDelegate.scrimColor != scrimColor;
}

/// Clean section heading matching React `Ui.tsx` (`SectionTitle`).
class VoxSectionHeader extends StatelessWidget {
  const new({
    required this.title,
    super.key,
    this.subtitle,
    this.actionLabel = 'See all',
    this.onAction,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.sectionTitle.copyWith(fontSize: 20),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.caption,
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
                child: Text(
                actionLabel!,
                style: type.bodyStrong.copyWith(
                  fontSize: 13.5,
                  color: colors.link,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Centers full-screen or desktop-web route content inside a comfortable
/// reading width ([maxWidth]) while letting edge-to-edge backdrops bleed
/// behind it.
class VoxCenteredStage extends StatelessWidget {
  /// Creates a [VoxCenteredStage].
  const new({
    required this.child,
    super.key,
    this.maxWidth = 760,
  });

  /// Inner screen content.
  final Widget child;

  /// Maximum width before centering on wide tablets and Web desktops.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Computes symmetrical horizontal inset so scrollable pages stay within
/// [maxWidth] on desktop Web & iPad while keeping exact [minPadding] on phones.
double voxHorizontalInset(
  BuildContext context, {
  double minPadding = 18,
  double maxWidth = 760,
}) {
  final width = MediaQuery.sizeOf(context).width;
  return math.max(minPadding, (width - maxWidth) / 2);
}
