import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/flavors/app_flavor.dart';
import 'package:voxbuds/core/l10n/generated/app_localizations.dart';
import 'package:voxbuds/core/router/app_router.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';

/// Active build flavor exposed to providers and diagnostics.
final appFlavorProvider = Provider<AppFlavor>((ref) => AppFlavor.prod);

/// Active theme mode (follows system; Day on first launch when system matches or light).
final themeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.system);

/// Root application widget configured with Riverpod, `GoRouter`, localization,
/// Listening Room themes, and Vox Motion (`VoxMotionObserver`, `BeatClockScope`, `DropLayer`).
class VoxBudsApp extends ConsumerWidget {
  /// Creates [VoxBudsApp].
  const new({super.key, this.locale});

  /// Optional locale override (primarily used for settings & tests).
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = ref.watch(motionLevelProvider);
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(appRouterProvider);

    return VoxMotionObserver(
      child: BeatClockScope(
        child: MaterialApp.router(
          routerConfig: router,
          locale: locale,
          onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
          debugShowCheckedModeBanner: false,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          themeMode: themeMode,
          theme: VoxTheme.day(
            calmLevel: motion.effectiveLevel,
            mood: motion.mood,
          ),
          darkTheme: VoxTheme.night(
            calmLevel: motion.effectiveLevel,
            mood: motion.mood,
          ),
          builder: (context, child) {
            return DropLayer(child: child ?? const SizedBox.shrink());
          },
        ),
      ),
    );
  }
}
