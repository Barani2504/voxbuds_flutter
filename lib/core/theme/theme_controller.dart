import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// User theme preference provider (Midnight Violet Glass dark theme is hero/default).
final themeModeControllerProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

/// Updates active [ThemeMode] (`dark`, `light`, `system`).
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.dark;

  /// Active theme preference.
  ThemeMode get themeMode => state;

  set themeMode(ThemeMode mode) => state = mode;

  /// Toggles between Night (Midnight Violet Glass) and Day (Lavender Mist).
  void toggleDayNight(Brightness currentBrightness) {
    state = currentBrightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
  }
}

/// Optional runtime locale override provider (`null` follows device system locale).
final localeControllerProvider = NotifierProvider<LocaleController, Locale?>(
  LocaleController.new,
);

/// Updates runtime [Locale] override across all 18 bundled ARB translations.
class LocaleController extends Notifier<Locale?> {
  @override
  Locale? build() => null;

  /// Active app locale override (`null` follows system).
  Locale? get locale => state;

  set locale(Locale? nextLocale) => state = nextLocale;
}
