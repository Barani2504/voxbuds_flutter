import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// WCAG 2.1 contrast calculation utilities used at runtime (for crew label contrast)
/// and verified exhaustively by `test/contrast_test.dart`.
abstract final class VoxContrast {
  /// Relative luminance per WCAG 2.1 (`0.0` black .. `1.0` white).
  static double relativeLuminance(Color color) {
    double channel(double c) {
      return c <= 0.04045
          ? c / 12.92
          : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * channel(color.r) +
        0.7152 * channel(color.g) +
        0.0722 * channel(color.b);
  }

  /// WCAG 2.1 contrast ratio (`1.0 .. 21.0`).
  static double ratio(Color a, Color b) {
    final la = relativeLuminance(a);
    final lb = relativeLuminance(b);
    final lighter = math.max(la, lb);
    final darker = math.min(la, lb);
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// Picks whichever of [ink] or `Colors.white` has stronger WCAG contrast on [background].
  static Color bestLabelOn(Color background, {Color ink = VoxPalette.dayInk}) {
    final onInk = ratio(ink, background);
    final onWhite = ratio(Colors.white, background);
    return onInk >= onWhite ? ink : Colors.white;
  }
}

/// Raw Listening Room color constants.
abstract final class VoxPalette {
  // Day
  static const Color dayBg = Color(0xFFE6E9EB);
  static const Color daySurface = Color(0xFFF4F6F6);
  static const Color dayRaised = Color(0xFFFAFBFB);
  static const Color dayLine = Color(0xFFC9D0D5);
  static const Color dayUiBorder = Color(0xFF77818E);
  static const Color dayInk = Color(0xFF15202E);
  static const Color dayMuted = Color(0xFF5A6472);

  // Night
  static const Color nightBg = Color(0xFF18202C);
  static const Color nightSurface = Color(0xFF212B3A);
  static const Color nightRaised = Color(0xFF2A3648);
  static const Color nightLine = Color(0xFF364358);
  static const Color nightUiBorder = Color(0xFF7D8C9F);
  static const Color nightInk = Color(0xFFE8ECF1);
  static const Color nightMuted = Color(0xFF98A3B3);

  // Brand & Status
  static const Color dayBrand = Color(0xFF2340F0);
  static const Color nightBrand = Color(0xFF4A63FF);
  static const Color nightLink = Color(0xFF8FA2FF);
  static const Color sodium = Color(0xFFFFB300);

  // Semantic
  static const Color dayError = Color(0xFFB8302A);
  static const Color nightError = Color(0xFFFF7870);
  static const Color daySuccess = Color(0xFF286B43);
  static const Color nightSuccess = Color(0xFF5FCB8A);
}

/// Listening Room `ThemeExtension` carrying flat Day/Night surface, text, brand,
/// semantic, and role-based tokens.
@immutable
class VoxColors extends ThemeExtension<VoxColors> {
  /// Creates a [VoxColors] palette.
  const new({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.raised,
    required this.line,
    required this.uiBorder,
    required this.text,
    required this.muted,
    required this.brand,
    required this.onBrand,
    required this.link,
    required this.sodium,
    required this.onSodium,
    required this.error,
    required this.success,
    required this.moodAccent,
  });

  /// Listening Room Day palette (Fog / Ink).
  factory day({Color moodAccent = const Color(0xFF1E9E9A)}) {
    return VoxColors(
      brightness: Brightness.light,
      bg: VoxPalette.dayBg,
      surface: VoxPalette.daySurface,
      raised: VoxPalette.dayRaised,
      line: VoxPalette.dayLine,
      uiBorder: VoxPalette.dayUiBorder,
      text: VoxPalette.dayInk,
      muted: VoxPalette.dayMuted,
      brand: VoxPalette.dayBrand,
      onBrand: Colors.white,
      link: VoxPalette.dayBrand,
      sodium: VoxPalette.sodium,
      onSodium: VoxPalette.dayInk,
      error: VoxPalette.dayError,
      success: VoxPalette.daySuccess,
      moodAccent: moodAccent,
    );
  }

  /// Listening Room Night palette (Deep Sea).
  factory night({Color moodAccent = const Color(0xFF1E9E9A)}) {
    return VoxColors(
      brightness: Brightness.dark,
      bg: VoxPalette.nightBg,
      surface: VoxPalette.nightSurface,
      raised: VoxPalette.nightRaised,
      line: VoxPalette.nightLine,
      uiBorder: VoxPalette.nightUiBorder,
      text: VoxPalette.nightInk,
      muted: VoxPalette.nightMuted,
      brand: VoxPalette.nightBrand,
      onBrand: Colors.white,
      link: VoxPalette.nightLink,
      sodium: VoxPalette.sodium,
      onSodium: VoxPalette.dayInk,
      error: VoxPalette.nightError,
      success: VoxPalette.nightSuccess,
      moodAccent: moodAccent,
    );
  }

  final Brightness brightness;
  final Color bg;
  final Color surface;
  final Color raised;
  final Color line;
  final Color uiBorder;
  final Color text;
  final Color muted;
  final Color brand;
  final Color onBrand;
  final Color link;
  final Color sodium;
  final Color onSodium;
  final Color error;
  final Color success;
  final Color moodAccent;

  @override
  VoxColors copyWith({
    Brightness? brightness,
    Color? bg,
    Color? surface,
    Color? raised,
    Color? line,
    Color? uiBorder,
    Color? text,
    Color? muted,
    Color? brand,
    Color? onBrand,
    Color? link,
    Color? sodium,
    Color? onSodium,
    Color? error,
    Color? success,
    Color? moodAccent,
  }) {
    return VoxColors(
      brightness: brightness ?? this.brightness,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      raised: raised ?? this.raised,
      line: line ?? this.line,
      uiBorder: uiBorder ?? this.uiBorder,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      brand: brand ?? this.brand,
      onBrand: onBrand ?? this.onBrand,
      link: link ?? this.link,
      sodium: sodium ?? this.sodium,
      onSodium: onSodium ?? this.onSodium,
      error: error ?? this.error,
      success: success ?? this.success,
      moodAccent: moodAccent ?? this.moodAccent,
    );
  }

  @override
  VoxColors lerp(ThemeExtension<VoxColors>? other, double t) {
    if (other is! VoxColors) return this;
    return VoxColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      line: Color.lerp(line, other.line, t)!,
      uiBorder: Color.lerp(uiBorder, other.uiBorder, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      link: Color.lerp(link, other.link, t)!,
      sodium: Color.lerp(sodium, other.sodium, t)!,
      onSodium: Color.lerp(onSodium, other.onSodium, t)!,
      error: Color.lerp(error, other.error, t)!,
      success: Color.lerp(success, other.success, t)!,
      moodAccent: Color.lerp(moodAccent, other.moodAccent, t)!,
    );
  }
}
