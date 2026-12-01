import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';

/// Procedural layered artwork matching React `Art.tsx` (`Cover` radial pools +
/// 5 distinct geometric `Motif` patterns). Every seed renders unique glossy
/// Midnight Violet Glass artwork rather than repetitive flat icons.
class SonicFingerprintArt extends StatelessWidget {
  /// Creates a [SonicFingerprintArt] cover tile.
  const new({
    required this.seedId,
    super.key,
    this.size = 64,
    this.radius = 16,
    this.semanticLabel,
    this.paletteOverride,
  });

  /// Stable seed (track ID, album ID, playlist ID, or user ID).
  final String seedId;

  /// Square dimension in logical pixels.
  final double size;

  /// Corner radius (`14-20` on cards/thumbnails, `999` on discs).
  final double radius;

  /// Optional accessible description.
  final String? semanticLabel;

  /// Optional explicit `[base, primaryOrb, accentOrb]` palette override.
  final List<Color>? paletteOverride;

  @override
  Widget build(BuildContext context) {
    final colors = paletteOverride ?? _paletteForSeed(seedId);
    final motifIndex = _hash(seedId) % 5;

    return Semantics(
      image: true,
      label: semanticLabel ?? 'Cover artwork for $seedId',
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: colors[1].withValues(alpha: 0.28),
                blurRadius: size >= 110 ? 22 : 10,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  size: Size.square(size),
                  painter: _LayeredCoverPainter(
                    seedHash: _hash(seedId),
                    motifIndex: motifIndex,
                    baseColor: colors[0],
                    primaryGlow: colors[1],
                    secondaryGlow: colors[2],
                  ),
                ),
                // Top-edge glass specular sheen
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.14),
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.18),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static int _hash(String value) {
    var h = 2166136261;
    for (final unit in value.codeUnits) {
      h ^= unit;
      h = (h * 16777619) & 0x7fffffff;
    }
    return h;
  }

  static const List<List<Color>> _curatedPalettes = [
    [Color(0xFF100A28), VoxPalette.violet, VoxPalette.magenta],
    [Color(0xFF0A1628), VoxPalette.cyan, VoxPalette.violet],
    [Color(0xFF210920), VoxPalette.magenta, VoxPalette.amber],
    [Color(0xFF140B29), VoxPalette.lavender, VoxPalette.cyan],
    [Color(0xFF1D0D26), VoxPalette.orchid, VoxPalette.pink],
    [Color(0xFF0B132B), Color(0xFF38BDF8), VoxPalette.magenta],
    [Color(0xFF1A0B2E), VoxPalette.pink, VoxPalette.cyan],
    [Color(0xFF160E24), VoxPalette.amber, VoxPalette.violet],
  ];

  static List<Color> _paletteForSeed(String seedId) {
    return _curatedPalettes[_hash(seedId) % _curatedPalettes.length];
  }
}

class _LayeredCoverPainter extends CustomPainter {
  const new({
    required this.seedHash,
    required this.motifIndex,
    required this.baseColor,
    required this.primaryGlow,
    required this.secondaryGlow,
  });

  final int seedHash;
  final int motifIndex;
  final Color baseColor;
  final Color primaryGlow;
  final Color secondaryGlow;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            baseColor,
            Color.lerp(baseColor, primaryGlow, 0.28)!,
            const Color(0xFF07070D),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    final fx1 = 0.20 + ((seedHash & 0x1F) / 31.0) * 0.45;
    final fy1 = 0.18 + (((seedHash >> 5) & 0x1F) / 31.0) * 0.35;
    final p1 = Offset(w * fx1, h * fy1);
    canvas.drawCircle(
      p1,
      w * 0.72,
      Paint()
        ..shader = RadialGradient(
          colors: [
            primaryGlow.withValues(alpha: 0.92),
            primaryGlow.withValues(alpha: 0.32),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: p1, radius: w * 0.72)),
    );

    final p2 = Offset(w * (0.95 - fx1 * 0.45), h * (0.92 - fy1 * 0.35));
    canvas.drawCircle(
      p2,
      w * 0.62,
      Paint()
        ..shader = RadialGradient(
          colors: [
            secondaryGlow.withValues(alpha: 0.78),
            secondaryGlow.withValues(alpha: 0.25),
            Colors.transparent,
          ],
          stops: const [0.0, 0.50, 1.0],
        ).createShader(Rect.fromCircle(center: p2, radius: w * 0.62)),
    );

    final inkStroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, w * 0.024);

    final inkFill = Paint()..color = Colors.white.withValues(alpha: 0.14);

    switch (motifIndex) {
      case 0:
        for (final factor in const [0.36, 0.24, 0.12]) {
          canvas.drawCircle(Offset(w * 0.58, h * 0.48), w * factor, inkStroke);
        }
      case 1:
        canvas
          ..drawCircle(Offset(w * 0.38, h * 0.44), w * 0.28, inkFill)
          ..drawCircle(
            Offset(w * 0.64, h * 0.56),
            w * 0.24,
            Paint()..color = secondaryGlow.withValues(alpha: 0.24),
          );
      case 2:
        canvas
          ..drawArc(
            Rect.fromCircle(
              center: Offset(w * 0.5, h * 0.78),
              radius: w * 0.48,
            ),
            math.pi,
            math.pi,
            false,
            inkStroke,
          )
          ..drawLine(
            Offset(0, h * 0.72),
            Offset(w, h * 0.72),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.20)
              ..strokeWidth = math.max(1, w * 0.018),
          );
      case 3:
        for (var i = 0; i < 4; i++) {
          final dy = h * (0.24 + i * 0.17);
          canvas.drawLine(
            Offset(w * 0.15, dy),
            Offset(w * 0.85, dy - h * 0.12),
            inkStroke,
          );
        }
      default:
        final path = Path()
          ..moveTo(w * 0.5, h * 0.18)
          ..lineTo(w * 0.82, h * 0.5)
          ..lineTo(w * 0.5, h * 0.82)
          ..lineTo(w * 0.18, h * 0.5)
          ..close();
        canvas
          ..drawPath(path, inkFill)
          ..drawPath(path, inkStroke);
    }
  }

  @override
  bool shouldRepaint(_LayeredCoverPainter oldDelegate) =>
      oldDelegate.seedHash != seedHash ||
      oldDelegate.motifIndex != motifIndex ||
      oldDelegate.baseColor != baseColor ||
      oldDelegate.primaryGlow != primaryGlow ||
      oldDelegate.secondaryGlow != secondaryGlow;
}
