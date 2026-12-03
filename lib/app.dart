import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/flavors/app_flavor.dart';
import 'package:voxbuds/core/l10n/generated/app_localizations.dart';
import 'package:voxbuds/core/router/app_router.dart';
import 'package:voxbuds/core/theme/theme_controller.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// Active build flavor exposed to providers and diagnostics.
final appFlavorProvider = Provider<AppFlavor>((ref) => AppFlavor.prod);

/// Root application widget configured with Riverpod, `GoRouter`, localization,
/// Listening Room themes, the persistent 1x1 hidden `YoutubePlayer` host, and
/// Vox Motion (`VoxMotionObserver`, `BeatClockScope`, `DropLayer`).
class VoxBudsApp extends ConsumerWidget {
  /// Creates [VoxBudsApp].
  const new({super.key, this.locale});

  /// Optional locale override (primarily used for tests).
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = ref.watch(motionLevelProvider);
    final themeMode = ref.watch(themeModeControllerProvider);
    final localeOverride = ref.watch(localeControllerProvider);
    final router = ref.watch(appRouterProvider);
    final ytController = ref.watch(youtubePlayerControllerProvider);

    return VoxMotionObserver(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (ytController != null)
              Positioned(
                left: 0,
                top: 0,
                width: 1,
                height: 1,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.01,
                    child: YoutubePlayer(
                      controller: ytController,
                      enableFullScreenOnVerticalDrag: false,
                      autoFullScreen: false,
                    ),
                  ),
                ),
              ),
            BeatClockScope(
              child: MaterialApp.router(
                routerConfig: router,
                locale: locale ?? localeOverride,
                scrollBehavior: const _VoxScrollBehavior(),
                onGenerateTitle: (context) =>
                    AppLocalizations.of(context).appTitle,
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
                  final brightness = Theme.of(context).brightness;
                  final isDark = brightness == Brightness.dark;
                  final overlayStyle = isDark
                      ? const SystemUiOverlayStyle(
                          statusBarColor: Colors.transparent,
                          statusBarIconBrightness: Brightness.light,
                          statusBarBrightness: Brightness.dark,
                          systemNavigationBarColor: Colors.transparent,
                          systemNavigationBarIconBrightness: Brightness.light,
                        )
                      : const SystemUiOverlayStyle(
                          statusBarColor: Colors.transparent,
                          statusBarIconBrightness: Brightness.dark,
                          statusBarBrightness: Brightness.light,
                          systemNavigationBarColor: Colors.transparent,
                          systemNavigationBarIconBrightness: Brightness.dark,
                        );
                  return AnnotatedRegion<SystemUiOverlayStyle>(
                    value: overlayStyle,
                    child: DropLayer(child: child ?? const SizedBox.shrink()),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cross-platform scroll behavior supporting mouse/trackpad drag on Web,
/// native Cupertino bouncing overscroll on iOS/macOS, and `.no-scrollbar`
/// clean edge visuals across viewports.
class _VoxScrollBehavior extends MaterialScrollBehavior {
  const new();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.unknown,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      return const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      );
    }
    return super.getScrollPhysics(context);
  }

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
