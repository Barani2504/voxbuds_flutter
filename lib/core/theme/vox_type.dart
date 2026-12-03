import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Bundled Listening Room typography scale (`BricolageGrotesque` + `InstrumentSans`).
@immutable
class VoxType extends ThemeExtension<VoxType> {
  /// Creates a [VoxType] scale.
  const new({
    required this.display,
    required this.title,
    required this.sectionTitle,
    required this.body,
    required this.bodyStrong,
    required this.caption,
    required this.numeric,
  });

  /// Builds the default Listening Room type scale.
  factory fromColors({required Color textColor, required Color mutedColor}) {
    return VoxType(
      display: TextStyle(
        fontFamily: displayFamily,
        fontFamilyFallback: emojiFallback,
        fontSize: 34,
        height: 40 / 34,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.9,
        color: textColor,
        fontVariations: const [
          FontVariation('wght', 800),
          FontVariation('wdth', 100),
          FontVariation('opsz', 34),
        ],
      ),
      title: TextStyle(
        fontFamily: displayFamily,
        fontFamilyFallback: emojiFallback,
        fontSize: 24,
        height: 29 / 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: textColor,
        fontVariations: const [
          FontVariation('wght', 700),
          FontVariation('wdth', 100),
          FontVariation('opsz', 24),
        ],
      ),
      sectionTitle: TextStyle(
        fontFamily: displayFamily,
        fontFamilyFallback: emojiFallback,
        fontSize: 19,
        height: 24 / 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: textColor,
        fontVariations: const [
          FontVariation('wght', 700),
          FontVariation('wdth', 100),
          FontVariation('opsz', 19),
        ],
      ),
      body: TextStyle(
        fontFamily: bodyFamily,
        fontFamilyFallback: emojiFallback,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w400,
        color: textColor,
        fontVariations: const [
          FontVariation('wght', 400),
          FontVariation('wdth', 100),
        ],
      ),
      bodyStrong: TextStyle(
        fontFamily: bodyFamily,
        fontFamilyFallback: emojiFallback,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w600,
        color: textColor,
        fontVariations: const [
          FontVariation('wght', 600),
          FontVariation('wdth', 100),
        ],
      ),
      caption: TextStyle(
        fontFamily: bodyFamily,
        fontFamilyFallback: emojiFallback,
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w500,
        color: mutedColor,
        fontVariations: const [
          FontVariation('wght', 500),
          FontVariation('wdth', 100),
        ],
      ),
      numeric: TextStyle(
        fontFamily: displayFamily,
        fontFamilyFallback: emojiFallback,
        fontSize: 15,
        height: 20 / 15,
        fontWeight: FontWeight.w600,
        fontFeatures: const [ui.FontFeature.tabularFigures()],
        color: textColor,
        fontVariations: const [
          FontVariation('wght', 600),
          FontVariation('wdth', 100),
          FontVariation('opsz', 16),
        ],
      ),
    );
  }

  /// Asset font family for display headlines, kinetic lyrics, and numbers.
  static const String displayFamily = 'BricolageGrotesque';

  /// Asset font family for body copy, labels, and captions.
  static const String bodyFamily = 'InstrumentSans';

  /// OS & desktop emoji/glyph fallback fonts preventing missing-glyph boxes.
  static const List<String> emojiFallback = [
    'Noto Color Emoji',
    'Segoe UI Emoji',
    'Apple Color Emoji',
    'sans-serif',
  ];

  final TextStyle display;
  final TextStyle title;
  final TextStyle sectionTitle;
  final TextStyle body;
  final TextStyle bodyStrong;
  final TextStyle caption;
  final TextStyle numeric;

  /// Kinetic lyric style driven by `TextStyle.fontVariations` (`wght`, `wdth`, `opsz`).
  ///
  /// Only applied on the active line or word inside a `RepaintBoundary`.
  TextStyle kineticLyric({
    required double energy,
    required Color color,
    double fontSize = 30,
    bool activeWordBoost = false,
  }) {
    final e = energy.clamp(0.0, 1.0);
    final weight = (340 + e * 500 + (activeWordBoost ? 100 : 0)).clamp(
      200.0,
      900.0,
    );
    final width = (100 - e * 22).clamp(75.0, 100.0);
    final opsz = fontSize.clamp(12.0, 96.0);

    return TextStyle(
      fontFamily: displayFamily,
      fontSize: fontSize,
      height: 1.12,
      color: color,
      fontVariations: [
        FontVariation('wght', weight),
        FontVariation('wdth', width),
        FontVariation('opsz', opsz),
      ],
    );
  }

  @override
  VoxType copyWith({
    TextStyle? display,
    TextStyle? title,
    TextStyle? sectionTitle,
    TextStyle? body,
    TextStyle? bodyStrong,
    TextStyle? caption,
    TextStyle? numeric,
  }) {
    return VoxType(
      display: display ?? this.display,
      title: title ?? this.title,
      sectionTitle: sectionTitle ?? this.sectionTitle,
      body: body ?? this.body,
      bodyStrong: bodyStrong ?? this.bodyStrong,
      caption: caption ?? this.caption,
      numeric: numeric ?? this.numeric,
    );
  }

  @override
  VoxType lerp(ThemeExtension<VoxType>? other, double t) {
    if (other is! VoxType) return this;
    return VoxType(
      display: TextStyle.lerp(display, other.display, t)!,
      title: TextStyle.lerp(title, other.title, t)!,
      sectionTitle: TextStyle.lerp(sectionTitle, other.sectionTitle, t)!,
      body: TextStyle.lerp(body, other.body, t)!,
      bodyStrong: TextStyle.lerp(bodyStrong, other.bodyStrong, t)!,
      caption: TextStyle.lerp(caption, other.caption, t)!,
      numeric: TextStyle.lerp(numeric, other.numeric, t)!,
    );
  }
}
