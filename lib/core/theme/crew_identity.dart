import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';

/// Deterministic identity color + shape glyph pair so color is never the sole signal.
enum CrewIdentity {
  persimmon(
    label: 'Persimmon',
    color: Color(0xFFE8552B),
    glyph: PresenceGlyph.ring,
    letterCode: 'P',
  ),
  marigold(
    label: 'Marigold',
    color: Color(0xFFF0A202),
    glyph: PresenceGlyph.diamond,
    letterCode: 'M',
  ),
  moss(
    label: 'Moss',
    color: Color(0xFF5E9E4F),
    glyph: PresenceGlyph.triangle,
    letterCode: 'S',
  ),
  lagoon(
    label: 'Lagoon',
    color: Color(0xFF1E9E9A),
    glyph: PresenceGlyph.square,
    letterCode: 'L',
  ),
  sky(
    label: 'Sky',
    color: Color(0xFF4FA3E0),
    glyph: PresenceGlyph.hexagon,
    letterCode: 'K',
  ),
  orchid(
    label: 'Orchid',
    color: Color(0xFF9B44AD),
    glyph: PresenceGlyph.star,
    letterCode: 'O',
  ),
  rose(
    label: 'Rose',
    color: Color(0xFFCC3462),
    glyph: PresenceGlyph.bar,
    letterCode: 'R',
  ),
  clay(
    label: 'Clay',
    color: Color(0xFF965A3E),
    glyph: PresenceGlyph.arch,
    letterCode: 'C',
  );

  new({
    required this.label,
    required this.color,
    required this.glyph,
    required this.letterCode,
  });

  /// Display name for color picker settings.
  final String label;

  /// Flat crew identity color.
  final Color color;

  /// Companion geometric glyph paired with [color].
  final PresenceGlyph glyph;

  /// Single-letter fallback badge code.
  final String letterCode;

  /// Label color (`Ink` or `white`) chosen dynamically by computed WCAG contrast.
  Color get contrastLabel => VoxContrast.bestLabelOn(color);

  /// Deterministically maps a stable [userId] to one of the 8 crew identities.
  static CrewIdentity forUserId(String userId) {
    var hash = 0;
    for (final unit in userId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return CrewIdentity.values[hash % CrewIdentity.values.length];
  }
}
