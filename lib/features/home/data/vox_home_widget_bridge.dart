import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

/// Provider syncing Now Playing and Friends' Live Pulse state to the Android
/// home-screen `AppWidgetProvider` via `home_widget`.
final voxHomeWidgetBridgeProvider = Provider<VoxHomeWidgetBridge>(
  (ref) => const VoxHomeWidgetBridge(),
);

/// Bridges playback & live-session state to the Android v1.0 single-size
/// `VoxHomeWidgetProvider`.
class VoxHomeWidgetBridge {
  /// Creates a [VoxHomeWidgetBridge].
  const new();

  /// Android receiver class name registered in `AndroidManifest.xml`.
  static const String androidProviderName = 'VoxHomeWidgetProvider';

  /// Persists the latest Now Playing metadata and friends' live room pulse.
  Future<void> syncState({
    required String trackTitle,
    required String artistName,
    required bool playing,
    required String livePulseLabel,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    try {
      await Future.wait([
        HomeWidget.saveWidgetData<String>('vox_track_title', trackTitle),
        HomeWidget.saveWidgetData<String>('vox_track_artist', artistName),
        HomeWidget.saveWidgetData<bool>('vox_track_playing', playing),
        HomeWidget.saveWidgetData<String>('vox_live_pulse', livePulseLabel),
      ]);
      await HomeWidget.updateWidget(androidName: androidProviderName);
    } on MissingPluginException {
      // Safe no-op on targets without Android AppWidget bindings.
    } on PlatformException {
      // Safe no-op if launcher widget host is unavailable.
    }
  }
}
