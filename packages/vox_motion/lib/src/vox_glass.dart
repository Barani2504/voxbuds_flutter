import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

/// Frosted Midnight Violet Glass panel matching Tailwind `.glass`
/// (`rgba(255,255,255,0.055)` dark / `rgba(255,255,255,0.72)` light,
/// `blur(22px)`, and crisp `1px` `line` border) without heavy grey scrims or
/// bottom shadow lips.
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
    this.showGloss = false,
    this.showGrain = false,
    this.darkOverlay = false,
  });

  /// Compact blurred pill (`sigma 12`, `radius 999`, `black/45`).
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
    this.showGloss = false,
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
    this.scrimOpacity = 0.72,
    this.glowColor,
    this.padding,
    this.showBorder = true,
    this.showGloss = false,
    this.showGrain = false,
    this.darkOverlay = false,
  });

  /// Text-bearing card over bright aurora/album-art backdrops (`scrimOpacity`
  /// tuned so secondary/muted copy clears WCAG AA without heavy muddiness).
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
    this.showGloss = false,
    this.showGrain = false,
    this.darkOverlay = false,
  });

  /// Content laid out inside the glass panel.
  final Widget child;

  /// Rounded corner radius (typically 24-28 for cards, 999 for pills).
  final double borderRadius;

  /// Gaussian backdrop blur sigma (20-28 for surfaces, 12 for pills).
  final double blurSigma;

  /// Optional custom tint replacing the default glass wash.
  final Color? tintColor;

  /// Optional readability background scrim opacity (`0..1`) over bright art/orbs.
  final double scrimOpacity;

  /// Optional soft colored ambient glow behind the card.
  final Color? glowColor;

  /// Inner padding around [child].
  final EdgeInsetsGeometry? padding;

  /// Renders the crisp 1px border (`white 9%` dark / `ink 9%` light).
  final bool showBorder;

  /// Optional subtle top gloss highlight.
  final bool showGloss;

  /// Legacy parameter preserved for API compatibility.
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
                  : Colors.white.withValues(alpha: 0.78))
            : isDark
            ? Colors.white.withValues(alpha: 0.055)
            : Colors.white.withValues(alpha: 0.72));

    final effectiveFill = scrimOpacity > 0
        ? Color.alphaBlend(
            baseFill,
            bgScrimColor.withValues(alpha: scrimOpacity),
          )
        : baseFill;

    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFF141028).withValues(alpha: 0.09);

    // Web CanvasKit / Safari suffer frame drops when stacking large sigma blurs.
    final effectiveSigma = kIsWeb ? math.min<double>(blurSigma, 16) : blurSigma;

    Widget inner = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: effectiveSigma,
          sigmaY: effectiveSigma,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: effectiveFill,
            borderRadius: radius,
            border: showBorder ? Border.all(color: borderColor) : null,
          ),
          child: Material(
            type: MaterialType.transparency,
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
                                alpha: isDark ? 0.06 : 0.25,
                              ),
                              Colors.white.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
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
              color: glowColor!.withValues(alpha: 0.28),
              blurRadius: 28,
              spreadRadius: -4,
            ),
          ],
        ),
        child: inner,
      );
    }

    return inner;
  }
}
