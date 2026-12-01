import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';

/// 6 crew gradient identity pairs from Midnight Violet Glass so avatar rings,
/// presence orbs, and Echo markers pair gradient identity with an initial + glyph.
enum CrewIdentity {
  violetMagenta(
    label: 'Violet Magenta',
    color: Color(0xFF7C3AED),
    secondaryColor: Color(0xFFEC4899),
    glyph: PresenceGlyph.ring,
    letterCode: 'V',
  ),
  cyanViolet(
    label: 'Cyan Violet',
    color: Color(0xFF22D3EE),
    secondaryColor: Color(0xFF7C3AED),
    glyph: PresenceGlyph.square,
    letterCode: 'C',
  ),
  pinkAmber(
    label: 'Pink Amber',
    color: Color(0xFFF472B6),
    secondaryColor: Color(0xFFFBBF24),
    glyph: PresenceGlyph.diamond,
    letterCode: 'P',
  ),
  skyCyan(
    label: 'Sky Cyan',
    color: Color(0xFF38BDF8),
    secondaryColor: Color(0xFF22D3EE),
    glyph: PresenceGlyph.hexagon,
    letterCode: 'S',
  ),
  orchidViolet(
    label: 'Orchid Violet',
    color: Color(0xFFE879F9),
    secondaryColor: Color(0xFF7C3AED),
    glyph: PresenceGlyph.star,
    letterCode: 'O',
  ),
  roseAmber(
    label: 'Rose Amber',
    color: Color(0xFFFB7185),
    secondaryColor: Color(0xFFFBBF24),
    glyph: PresenceGlyph.triangle,
    letterCode: 'R',
  );

  new({
    required this.label,
    required this.color,
    required this.secondaryColor,
    required this.glyph,
    required this.letterCode,
  });

  /// Display name for color picker settings.
  final String label;

  /// Primary stop of the crew gradient pair.
  final Color color;

  /// Secondary stop of the crew gradient pair.
  final Color secondaryColor;

  /// Companion geometric glyph paired with [color].
  final PresenceGlyph glyph;

  /// Single-letter fallback badge code.
  final String letterCode;

  /// 3-stop jewel crew gradient built from the pair.
  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [color, Color.lerp(color, secondaryColor, 0.5)!, secondaryColor],
    stops: const [0.0, 0.5, 1.0],
  );

  /// Label color (`Ink` or `white`) chosen dynamically by computed WCAG contrast.
  Color get contrastLabel => VoxContrast.bestLabelOn(color);

  /// Compatibility aliases preserving seeded fixture references cleanly.
  static const CrewIdentity persimmon = roseAmber;
  static const CrewIdentity marigold = pinkAmber;
  static const CrewIdentity moss = cyanViolet;
  static const CrewIdentity lagoon = skyCyan;
  static const CrewIdentity sky = skyCyan;
  static const CrewIdentity orchid = orchidViolet;
  static const CrewIdentity rose = violetMagenta;
  static const CrewIdentity clay = orchidViolet;

  /// Deterministically maps a stable [userId] to one of the 6 crew identities.
  static CrewIdentity forUserId(String userId) {
    var hash = 0;
    for (final unit in userId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return CrewIdentity.values[hash % CrewIdentity.values.length];
  }
}
