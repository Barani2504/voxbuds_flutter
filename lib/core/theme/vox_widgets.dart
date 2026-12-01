import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';

/// Shared `sensors_plus` normalized accelerometer tilt stream wrapped so headless
/// tests and devices without sensors degrade safely without errors.
Stream<Offset>? createSafeTiltStream() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) {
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
                child: ShaderMask(
                  shaderCallback: (bounds) =>
                      const LinearGradient(colors: VoxPalette.auroraCyanStops)
                          .createShader(bounds),
                  child: Text(
                    'Buds',
                    style: type.title.copyWith(
                      fontSize: size * 0.64,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      color: Colors.white,
                    ),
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

/// Primary pill CTA: 3-stop Aurora gradient + top gloss + violet glow + white
/// sentence-case text (zero arrows, zero flat outlines).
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
                        Colors.white.withValues(alpha: 0.22),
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

/// Secondary frosted glass pill button (replaces hard-outlined rectangular buttons).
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
