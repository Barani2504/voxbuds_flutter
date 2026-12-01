import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';

/// Placeholder cover art ("Sonic Fingerprint"): flat geometric shapes in crew colors.
///
/// Strictly flat color — no gradients, glow, or drop shadows.
class SonicFingerprintArt extends StatelessWidget {
  /// Creates a deterministic [SonicFingerprintArt] from [seedId].
  const new({
    required this.seedId,
    super.key,
    this.size = 64,
    this.radius = VoxRadii.coverArt,
    this.semanticLabel,
  });

  /// Track, playlist, or profile id used to pick flat crew geometry.
  final String seedId;

  /// Square dimension in logical pixels.
  final double size;

  /// Corner radius (`VoxRadii.coverArt` = 6 by default, or circular for stickers).
  final double radius;

  /// Optional TalkBack label.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.voxColors;
    return Semantics(
      label: semanticLabel ?? 'Sonic Fingerprint artwork',
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _SonicFingerprintPainter(seedId: seedId, baseBg: c.raised),
          ),
        ),
      ),
    );
  }
}

class _SonicFingerprintPainter extends CustomPainter {
  new({required this.seedId, required this.baseBg});

  final String seedId;
  final Color baseBg;

  @override
  void paint(Canvas canvas, Size size) {
    final hash = seedId.codeUnits.fold<int>(
      17,
      (acc, u) => (acc * 37 + u) & 0x7fffffff,
    );
    const crew = CrewIdentity.values;
    final primary = crew[hash % crew.length].color;
    final secondary = crew[(hash ~/ 7 + 2) % crew.length].color;
    final tertiary = crew[(hash ~/ 13 + 5) % crew.length].color;

    canvas.drawRect(Offset.zero & size, Paint()..color = primary);

    final w = size.width;
    final h = size.height;
    final motif = hash % 4;

    if (motif == 0) {
      canvas
        ..drawCircle(
          Offset(w * 0.72, h * 0.68),
          w * 0.42,
          Paint()..color = secondary,
        )
        ..drawRect(
          Rect.fromLTWH(w * 0.14, h * 0.14, w * 0.34, h * 0.34),
          Paint()..color = tertiary,
        );
    } else if (motif == 1) {
      final path = Path()
        ..moveTo(0, h)
        ..lineTo(w * 0.68, h * 0.18)
        ..lineTo(w, h)
        ..close();
      canvas
        ..drawPath(path, Paint()..color = secondary)
        ..drawCircle(
          Offset(w * 0.25, h * 0.28),
          w * 0.16,
          Paint()..color = tertiary,
        );
    } else if (motif == 2) {
      canvas
        ..drawRect(
          Rect.fromLTWH(0, h * 0.52, w, h * 0.48),
          Paint()..color = secondary,
        )
        ..drawCircle(
          Offset(w * 0.5, h * 0.52),
          w * 0.24,
          Paint()..color = tertiary,
        );
    } else {
      for (var i = 0; i < 3; i++) {
        final r = w * (0.38 - i * 0.10);
        canvas.drawCircle(
          Offset(w * 0.5, h * 0.5),
          math.max(4, r),
          Paint()..color = i.isEven ? secondary : tertiary,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SonicFingerprintPainter oldDelegate) =>
      oldDelegate.seedId != seedId || oldDelegate.baseBg != baseBg;
}
