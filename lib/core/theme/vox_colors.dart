import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// WCAG 2.1 contrast calculation utilities used at runtime (for crew/glass
/// contrast) and verified exhaustively by `test/contrast_test.dart`.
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

  /// Composites [foreground] over [background] using standard alpha blending.
  static Color alphaOver(Color foreground, Color background) {
    return Color.alphaBlend(foreground, background);
  }

  /// Computes worst-case backdrop seen behind a text-bearing `VoxGlass` card
  /// when sitting over bright album art or aurora orbs with at least
  /// [scrimOpacity] background scrim + [glassFill].
  static Color effectiveGlassBackdrop({
    required Color worstCaseBehind,
    required Color bg,
    required double scrimOpacity,
    required Color glassFill,
  }) {
    final scrimLayer = bg.withValues(alpha: scrimOpacity.clamp(0.55, 1.0));
    final scrimmed = alphaOver(scrimLayer, worstCaseBehind);
    return alphaOver(glassFill, scrimmed);
  }

  /// Picks whichever of [ink] or `Colors.white` has stronger WCAG contrast on [background].
  static Color bestLabelOn(Color background, {Color ink = VoxPalette.dayInk}) {
    final onInk = ratio(ink, background);
    final onWhite = ratio(Colors.white, background);
    return onInk >= onWhite ? ink : Colors.white;
  }
}

/// Raw Midnight Violet Glass (Dark, hero) and Lavender Mist (Light, secondary)
/// palette tokens matching React `src/iyU88ma32hEYGqiqEytQVy.prototype/index.css`.
abstract final class VoxPalette {
  // Base Dark ("Midnight Violet Glass")
  static const Color voidBg = Color(0xFF07070D);
  static const Color nightBg = Color(0xFF0B0B12);
  static const Color indigoWash = Color(0xFF0C0A24);
  static const Color nightSurface = Color(0xFF13131D);
  static const Color nightRaised = Color(0xFF1B1B28);
  static const Color nightLine = Color(0x1FFFFFFF); // white 12%
  static const Color nightUiBorder = Color(0xFF8D87B3);
  static const Color nightInk = Color(0xFFF5F3FF);
  static const Color nightMuted = Color(0xFFB3AED2);
  static const Color nightFaint = Color(0xFF938DB6);

  // Base Light ("Lavender Mist")
  static const Color dayBg = Color(0xFFF4F1FF);
  static const Color daySurface = Color(0xFFFFFFFF);
  static const Color dayRaised = Color(0xFFEBE5FF);
  static const Color dayLine = Color(0x266D28D9);
  static const Color dayUiBorder = Color(0xFF6D6298);
  static const Color dayInk = Color(0xFF17122B);
  static const Color dayMuted = Color(0xFF524975);
  static const Color dayFaint = Color(0xFF635A87);

  // Purples & Accents
  static const Color violet = Color(0xFF7C3AED);
  static const Color violetDeep = Color(0xFF6D28D9);
  static const Color violetAccessibleStop = Color(0xFF7C3AED);
  static const Color lavender = Color(0xFFA78BFA);
  static const Color paleLavender = Color(0xFFC4B5FD);
  static const Color magenta = Color(0xFFEC4899);
  static const Color magentaAccessibleStop = Color(0xFFBE185D);
  static const Color pink = Color(0xFFF472B6);
  static const Color orchid = Color(0xFFE879F9);
  static const Color cyan = Color(0xFF22D3EE);
  static const Color amber = Color(0xFFFBBF24);

  // Accessible light-mode text equivalents for cyan/magenta
  static const Color dayCyanText = Color(0xFF0A566B);
  static const Color dayMagentaText = Color(0xFF9D174D);

  // Backwards-compatible semantic names
  static const Color dayBrand = violetDeep;
  static const Color nightBrand = violet;
  static const Color nightLink = paleLavender;
  static const Color sodium = amber;

  // Semantic status
  static const Color dayError = Color(0xFFBE123C);
  static const Color nightError = Color(0xFFFF889C);
  static const Color daySuccess = Color(0xFF046C4E);
  static const Color nightSuccess = Color(0xFF34D399);

  // 3-stop Aurora gradients (never 2-stop purple->blue)
  static const List<Color> auroraStops = [lavender, violet, magenta];

  /// 3-stop gradient tuned so every stop exceeds 4.5:1 contrast with white text.
  static const List<Color> auroraButtonStops = [
    violetAccessibleStop,
    violetDeep,
    magentaAccessibleStop,
  ];

  /// 3-stop artwork/logo gradient matching `Art.tsx` and `index.css`.
  static const List<Color> auroraCyanStops = [violet, magenta, cyan];
}

/// Midnight Violet Glass `ThemeExtension` keeping React token names (`bg`,
/// `surface`, `line`, `ink`, `muted`, `faint`) alongside legacy accessors.
@immutable
class VoxColors extends ThemeExtension<VoxColors> {
  /// Creates a [VoxColors] palette.
  const new({
    required this.brightness,
    required this.voidBg,
    required this.bg,
    required this.indigoWash,
    required this.surface,
    required this.raised,
    required this.line,
    required this.uiBorder,
    required this.text,
    required this.muted,
    required this.faint,
    required this.brand,
    required this.onBrand,
    required this.link,
    required this.cyan,
    required this.magenta,
    required this.pink,
    required this.orchid,
    required this.lavender,
    required this.paleLavender,
    required this.sodium,
    required this.onSodium,
    required this.error,
    required this.success,
    required this.moodAccent,
  });

  /// Lavender Mist Light theme (secondary).
  factory day({Color moodAccent = VoxPalette.dayCyanText}) {
    return VoxColors(
      brightness: Brightness.light,
      voidBg: const Color(0xFFE9E2FF),
      bg: VoxPalette.dayBg,
      indigoWash: const Color(0xFFEBE4FF),
      surface: VoxPalette.daySurface,
      raised: VoxPalette.dayRaised,
      line: VoxPalette.dayLine,
      uiBorder: VoxPalette.dayUiBorder,
      text: VoxPalette.dayInk,
      muted: VoxPalette.dayMuted,
      faint: VoxPalette.dayFaint,
      brand: VoxPalette.dayBrand,
      onBrand: Colors.white,
      link: VoxPalette.dayBrand,
      cyan: VoxPalette.dayCyanText,
      magenta: VoxPalette.dayMagentaText,
      pink: VoxPalette.pink,
      orchid: VoxPalette.orchid,
      lavender: VoxPalette.lavender,
      paleLavender: VoxPalette.violetDeep,
      sodium: VoxPalette.amber,
      onSodium: VoxPalette.dayInk,
      error: VoxPalette.dayError,
      success: VoxPalette.daySuccess,
      moodAccent: moodAccent,
    );
  }

  /// Midnight Violet Glass Dark theme (default hero theme).
  factory night({Color moodAccent = VoxPalette.cyan}) {
    return VoxColors(
      brightness: Brightness.dark,
      voidBg: VoxPalette.voidBg,
      bg: VoxPalette.nightBg,
      indigoWash: VoxPalette.indigoWash,
      surface: VoxPalette.nightSurface,
      raised: VoxPalette.nightRaised,
      line: VoxPalette.nightLine,
      uiBorder: VoxPalette.nightUiBorder,
      text: VoxPalette.nightInk,
      muted: VoxPalette.nightMuted,
      faint: VoxPalette.nightFaint,
      brand: VoxPalette.nightBrand,
      onBrand: Colors.white,
      link: VoxPalette.nightLink,
      cyan: VoxPalette.cyan,
      magenta: VoxPalette.magenta,
      pink: VoxPalette.pink,
      orchid: VoxPalette.orchid,
      lavender: VoxPalette.lavender,
      paleLavender: VoxPalette.paleLavender,
      sodium: VoxPalette.sodium,
      onSodium: VoxPalette.dayInk,
      error: VoxPalette.nightError,
      success: VoxPalette.nightSuccess,
      moodAccent: moodAccent,
    );
  }

  final Brightness brightness;
  final Color voidBg;
  final Color bg;
  final Color indigoWash;
  final Color surface;
  final Color raised;
  final Color line;
  final Color uiBorder;
  final Color text;
  final Color muted;
  final Color faint;
  final Color brand;
  final Color onBrand;
  final Color link;
  final Color cyan;
  final Color magenta;
  final Color pink;
  final Color orchid;
  final Color lavender;
  final Color paleLavender;
  final Color sodium;
  final Color onSodium;
  final Color error;
  final Color success;
  final Color moodAccent;

  /// React `--vb-ink` alias matching [text].
  Color get ink => text;

  /// Tiny Amber highlight alias matching [sodium].
  Color get amber => sodium;

  /// Standard translucent glass fill matching `VoxGlass`.
  Color get glassFill => brightness == Brightness.dark
      ? Color.alphaBlend(
          VoxPalette.violet.withValues(alpha: 0.06),
          Colors.white.withValues(alpha: 0.08),
        )
      : Color.alphaBlend(
          VoxPalette.violet.withValues(alpha: 0.08),
          Colors.white.withValues(alpha: 0.62),
        );

  /// Active 3-stop Aurora gradient for artwork & decorative borders.
  LinearGradient get auroraGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: VoxPalette.auroraStops,
    stops: [0.0, 0.5, 1.0],
  );

  /// AA-verified 3-stop Aurora gradient for primary buttons carrying white labels.
  LinearGradient get auroraButtonGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: VoxPalette.auroraButtonStops,
    stops: [0.0, 0.5, 1.0],
  );

  @override
  VoxColors copyWith({
    Brightness? brightness,
    Color? voidBg,
    Color? bg,
    Color? indigoWash,
    Color? surface,
    Color? raised,
    Color? line,
    Color? uiBorder,
    Color? text,
    Color? muted,
    Color? faint,
    Color? brand,
    Color? onBrand,
    Color? link,
    Color? cyan,
    Color? magenta,
    Color? pink,
    Color? orchid,
    Color? lavender,
    Color? paleLavender,
    Color? sodium,
    Color? onSodium,
    Color? error,
    Color? success,
    Color? moodAccent,
  }) {
    return VoxColors(
      brightness: brightness ?? this.brightness,
      voidBg: voidBg ?? this.voidBg,
      bg: bg ?? this.bg,
      indigoWash: indigoWash ?? this.indigoWash,
      surface: surface ?? this.surface,
      raised: raised ?? this.raised,
      line: line ?? this.line,
      uiBorder: uiBorder ?? this.uiBorder,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      faint: faint ?? this.faint,
      brand: brand ?? this.brand,
      onBrand: onBrand ?? this.onBrand,
      link: link ?? this.link,
      cyan: cyan ?? this.cyan,
      magenta: magenta ?? this.magenta,
      pink: pink ?? this.pink,
      orchid: orchid ?? this.orchid,
      lavender: lavender ?? this.lavender,
      paleLavender: paleLavender ?? this.paleLavender,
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
      voidBg: Color.lerp(voidBg, other.voidBg, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      indigoWash: Color.lerp(indigoWash, other.indigoWash, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      line: Color.lerp(line, other.line, t)!,
      uiBorder: Color.lerp(uiBorder, other.uiBorder, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      link: Color.lerp(link, other.link, t)!,
      cyan: Color.lerp(cyan, other.cyan, t)!,
      magenta: Color.lerp(magenta, other.magenta, t)!,
      pink: Color.lerp(pink, other.pink, t)!,
      orchid: Color.lerp(orchid, other.orchid, t)!,
      lavender: Color.lerp(lavender, other.lavender, t)!,
      paleLavender: Color.lerp(paleLavender, other.paleLavender, t)!,
      sodium: Color.lerp(sodium, other.sodium, t)!,
      onSodium: Color.lerp(onSodium, other.onSodium, t)!,
      error: Color.lerp(error, other.error, t)!,
      success: Color.lerp(success, other.success, t)!,
      moodAccent: Color.lerp(moodAccent, other.moodAccent, t)!,
    );
  }
}
