import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_type.dart';

/// Role-based corner radii defined by Midnight Violet Glass (24-28 cards,
/// 999 pills/controls, 16-20 artwork & rows).
abstract final class VoxRadii {
  static const double pill = 999;
  static const double chip = 999;
  static const double card = 26;
  static const double coverArt = 16;
  static const double listRow = 18;
  static const double chatBubble = 20;
  static const double chatBubbleTail = 6;
  static const double sheet = 28;
}

/// Builds Material 3 [ThemeData] for Listening Room Day and Night modes.
abstract final class VoxTheme {
  /// Day theme (Fog / Ink).
  static ThemeData day({
    CalmLevel calmLevel = CalmLevel.full,
    MoodPoint mood = MoodPoint.neutral,
  }) {
    final c = VoxColors.day(moodAccent: moodRampColor(mood));
    final type = VoxType.fromColors(textColor: c.text, mutedColor: c.muted);
    return _build(colors: c, type: type, calmLevel: calmLevel, mood: mood);
  }

  /// Night theme (Deep Sea).
  static ThemeData night({
    CalmLevel calmLevel = CalmLevel.full,
    MoodPoint mood = MoodPoint.neutral,
  }) {
    final c = VoxColors.night(moodAccent: moodRampColor(mood));
    final type = VoxType.fromColors(textColor: c.text, mutedColor: c.muted);
    return _build(colors: c, type: type, calmLevel: calmLevel, mood: mood);
  }

  static ThemeData _build({
    required VoxColors colors,
    required VoxType type,
    required CalmLevel calmLevel,
    required MoodPoint mood,
  }) {
    final isDark = colors.brightness == Brightness.dark;
    final motionTheme = VoxMotionTheme(
      calmLevel: calmLevel,
      tempoMultiplier: mood.tempoMultiplier,
      mood: mood,
    );

    final colorScheme = ColorScheme(
      brightness: colors.brightness,
      primary: colors.brand,
      onPrimary: colors.onBrand,
      secondary: colors.sodium,
      onSecondary: colors.onSodium,
      error: colors.error,
      onError: isDark ? VoxPalette.dayInk : Colors.white,
      surface: colors.surface,
      onSurface: colors.text,
      onSurfaceVariant: colors.muted,
      surfaceContainerHighest: colors.raised,
      outline: colors.uiBorder,
      outlineVariant: colors.line,
      shadow: Colors.transparent,
      scrim: Colors.black54,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: colors.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.bg,
      canvasColor: colors.bg,
      dividerColor: colors.line,
      shadowColor: Colors.transparent,
      fontFamily: VoxType.bodyFamily,
      splashFactory: kIsWeb ? NoSplash.splashFactory : InkSparkle.splashFactory,
      hoverColor: colors.glassFill,
      highlightColor: colors.glassFill,
      pageTransitionsTheme: kIsWeb
          ? const PageTransitionsTheme(
              builders: <TargetPlatform, PageTransitionsBuilder>{
                TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
                TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
                TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
                TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
                TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
                TargetPlatform.fuchsia: FadeUpwardsPageTransitionsBuilder(),
              },
            )
          : null,
      textTheme: TextTheme(
        displaySmall: type.display,
        headlineSmall: type.title,
        titleMedium: type.sectionTitle,
        bodyLarge: type.body,
        bodyMedium: type.body,
        bodySmall: type.caption,
        labelLarge: type.bodyStrong,
        labelSmall: type.caption,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: colors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: type.title,
      ),
      cardTheme: CardThemeData(
        color: colors.surface.withValues(alpha: 0.78),
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VoxRadii.card),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(
        color: colors.line,
        thickness: 1,
        space: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.glassFill,
        selectedColor: colors.brand,
        labelStyle: type.caption.copyWith(color: colors.text),
        secondaryLabelStyle: type.caption.copyWith(color: colors.onBrand),
        side: BorderSide(color: colors.line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VoxRadii.pill),
        ),
        elevation: 0,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(VoxRadii.sheet),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.brand,
          foregroundColor: colors.onBrand,
          minimumSize: const Size(48, 48),
          elevation: 0,
          shadowColor: VoxPalette.violet.withValues(alpha: 0.35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(VoxRadii.pill),
          ),
          textStyle: type.bodyStrong,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.text,
          backgroundColor: colors.glassFill,
          minimumSize: const Size(48, 48),
          side: BorderSide(color: colors.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(VoxRadii.pill),
          ),
          textStyle: type.bodyStrong,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.link,
          minimumSize: const Size(48, 48),
          textStyle: type.bodyStrong,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: colors.raised,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return type.caption.copyWith(
            color: active ? colors.text : colors.muted,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          );
        }),
      ),
      extensions: <ThemeExtension<dynamic>>[colors, type, motionTheme],
    );
  }
}

/// Convenience accessor for Listening Room `ThemeExtension`s on [BuildContext].
extension VoxThemeContext on BuildContext {
  /// Active [VoxColors] extension.
  VoxColors get voxColors =>
      Theme.of(this).extension<VoxColors>() ?? VoxColors.day();

  /// Active [VoxType] extension.
  VoxType get voxType =>
      Theme.of(this).extension<VoxType>() ??
      VoxType.fromColors(
        textColor: voxColors.text,
        mutedColor: voxColors.muted,
      );

  /// Active [VoxMotionTheme] extension.
  VoxMotionTheme get voxMotion =>
      Theme.of(this).extension<VoxMotionTheme>() ??
      const VoxMotionTheme(calmLevel: CalmLevel.full, tempoMultiplier: 1);
}
