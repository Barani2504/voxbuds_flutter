import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';

/// Procedural layered artwork matching React `Art.tsx` (`Cover` radial light
/// pools + 5 geometric `Motif` patterns) with a crisp 1px inner ring.
class SonicFingerprintArt extends StatelessWidget {
  /// Creates a [SonicFingerprintArt] cover tile.
  const new({
    required this.seedId,
    super.key,
    this.size = 64,
    this.radius = 16,
    this.semanticLabel,
    this.paletteOverride,
    this.showShadow = false,
  });

  /// Stable seed (track ID, album ID, playlist ID, or user ID).
  final String seedId;

  /// Square dimension in logical pixels.
  final double size;

  /// Corner radius (`14-28` on cards/thumbnails, `999` on discs).
  final double radius;

  /// Optional accessible description.
  final String? semanticLabel;

  /// Optional explicit `[primaryOrb, secondaryOrb, tertiaryOrb]` palette override.
  final List<Color>? paletteOverride;

  /// Adds subtle ambient shadow behind hero-sized covers.
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final colors = paletteOverride ?? _paletteForSeed(seedId);
    final hash = _hash(seedId);
    final motifIndex = hash % 5;

    return Semantics(
      image: true,
      label: semanticLabel ?? 'Cover artwork for $seedId',
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: showShadow || size >= 180
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.48),
                      blurRadius: 28,
                      spreadRadius: -4,
                      offset: const Offset(0, 12),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  size: Size.square(size),
                  painter: _LayeredCoverPainter(
                    motifIndex: motifIndex,
                    colorA: colors[0],
                    colorB: colors[1],
                    colorC: colors[2],
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.10),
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

  // Matches React `src/shared/data.ts` album & song palettes directly.
  static const List<List<Color>> _curatedPalettes = [
    [VoxPalette.violet, VoxPalette.magenta, VoxPalette.cyan],
    [Color(0xFFF59E0B), VoxPalette.magenta, VoxPalette.cyan],
    [Color(0xFF10B981), VoxPalette.violet, Color(0xFF1E1B4B)],
    [VoxPalette.cyan, Color(0xFF3B82F6), VoxPalette.violetDeep],
    [VoxPalette.magenta, VoxPalette.cyan, Color(0xFFF59E0B)],
    [Color(0xFF6366F1), Color(0xFF94A3B8), Color(0xFF1E293B)],
    [Color(0xFFF97316), VoxPalette.orchid, Color(0xFFFEF08A)],
    [VoxPalette.lavender, Color(0xFF38BDF8), VoxPalette.magenta],
  ];

  static List<Color> _paletteForSeed(String seedId) {
    return _curatedPalettes[_hash(seedId) % _curatedPalettes.length];
  }
}

class _LayeredCoverPainter extends CustomPainter {
  const new({
    required this.motifIndex,
    required this.colorA,
    required this.colorB,
    required this.colorC,
  });

  final int motifIndex;
  final Color colorA;
  final Color colorB;
  final Color colorC;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;

    // Deep `#0D0D16` base matching React `Art.tsx`.
    canvas.drawRect(rect, Paint()..color = const Color(0xFF0D0D16));

    // Three layered radial color pools matching React CSS `radial-gradient(...)`.
    void drawPool(Offset center, double radius, Color color) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: 0.96),
              color.withValues(alpha: 0.42),
              Colors.transparent,
            ],
            stops: const [0.0, 0.48, 1.0],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    drawPool(Offset(w * 0.12, h * 0.08), w * 0.85, colorA);
    drawPool(Offset(w * 0.92, h * 0.18), w * 0.72, colorB);
    drawPool(Offset(w * 0.50, h * 1.05), w * 0.80, colorC);

    final unit = w / 100.0;
    final strokePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.75, 0.85 * unit);

    switch (motifIndex) {
      case 0:
        // 5 concentric circles centered at (70, 66)
        for (final r in const [10.0, 18.0, 26.0, 34.0, 42.0]) {
          canvas.drawCircle(
            Offset(70 * unit, 66 * unit),
            r * unit,
            strokePaint,
          );
        }
      case 1:
        // 14 crisp diagonal parallel lines
        final linePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.34)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.65, 0.75 * unit);
        for (var i = 0; i < 14; i++) {
          canvas.drawLine(
            Offset((-20 + i * 9) * unit, 100 * unit),
            Offset((30 + i * 9) * unit, 0),
            linePaint,
          );
        }
      case 2:
        // Soft glowing orb at (32, 36)
        canvas.drawCircle(
          Offset(32 * unit, 36 * unit),
          26 * unit,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.30)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 * unit),
        );
      case 3:
        // Horizon sun with dark horizontal scanline slices
        canvas.drawCircle(
          Offset(50 * unit, 58 * unit),
          22 * unit,
          Paint()..color = Colors.white.withValues(alpha: 0.34),
        );
        const sliceYs = [62.0, 68.0, 74.0, 80.0];
        for (var i = 0; i < sliceYs.length; i++) {
          canvas.drawRect(
            Rect.fromLTWH(0, sliceYs[i] * unit, w, (1.5 + i * 0.6) * unit),
            Paint()..color = Colors.black.withValues(alpha: 0.36),
          );
        }
      default:
        // 7x7 dot matrix grid
        final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.42);
        for (var i = 0; i < 49; i++) {
          final cx = (14 + (i % 7) * 12) * unit;
          final cy = (14 + (i ~/ 7) * 12) * unit;
          final r = (0.9 + ((i * 7) % 5) * 0.35) * unit;
          canvas.drawCircle(Offset(cx, cy), r, dotPaint);
        }
    }
  }

  @override
  bool shouldRepaint(_LayeredCoverPainter oldDelegate) =>
      oldDelegate.motifIndex != motifIndex ||
      oldDelegate.colorA != colorA ||
      oldDelegate.colorB != colorB ||
      oldDelegate.colorC != colorC;
}
